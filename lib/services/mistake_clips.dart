import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'settings.dart';

/// His own voice at the ayahs he erred in: the stretch of recitation in which the mistake came, a few seconds long,
/// kept on this phone alone and sent nowhere. One for each ayah, the latest; the oldest go when there are many, and a
/// clip goes with its mistake.
class MistakeClips extends ChangeNotifier {
  MistakeClips._();
  static final MistakeClips I = MistakeClips._();

  /// About eighty clips are some fifteen megabytes at the most.
  static const int most = 80;

  String? _dir;
  final Set<int> _have = {};
  bool _read = false;

  /// For the tests: a folder in place of the phone's own.
  @visibleForTesting
  static String? testDir;

  Future<void> load() async {
    if (_read || kIsWeb) return;
    _read = true;
    try {
      final d = Directory(testDir ?? '${(await getApplicationSupportDirectory()).path}/mistakes');
      if (!await d.exists()) await d.create(recursive: true);
      _dir = d.path;
      for (final f in d.listSync()) {
        final g = int.tryParse(f.path.split('/').last.split('.').first);
        if (g != null) _have.add(g);
      }
      notifyListeners();
    } catch (_) {}
  }

  bool has(int g) => _have.contains(g);
  int get count => _have.length;
  String pathOf(int g) => '$_dir/$g.wav';

  /// Keeps the stretch [pcm] (16 bits, 16 kHz, one channel) for the ayah [g].
  Future<void> keep(int g, Uint8List pcm) async {
    if (!AppSettings.I.tasClips || pcm.length < 8000) return;
    await load();
    if (_dir == null) return;
    try {
      await File(pathOf(g)).writeAsBytes(wavOf(pcm), flush: true);
      _have.add(g);
      if (_have.length > most) {
        final l = [for (final x in _have) (x, File(pathOf(x)))].where((e) => e.$2.existsSync()).toList()
          ..sort((a, b) => a.$2.lastModifiedSync().compareTo(b.$2.lastModifiedSync()));
        for (final e in l.take(l.length - most)) {
          e.$2.deleteSync();
          _have.remove(e.$1);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> drop(int g) async {
    if (!_have.remove(g)) return;
    try {
      await File(pathOf(g)).delete();
    } catch (_) {}
    notifyListeners();
  }

  /// Only the clips of the mistakes that are still there stay.
  Future<void> keepOnly(Set<int> gs) async {
    await load();
    for (final g in _have.difference(gs).toList()) {
      await drop(g);
    }
  }

  Future<void> clear() => keepOnly(const {});

  static Uint8List wavOf(Uint8List pcm, {int rate = 16000}) {
    final h = ByteData(44);
    void tag(int at, String s) {
      for (var i = 0; i < s.length; i++) {
        h.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    tag(8, 'WAVEfmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, rate, Endian.little);
    h.setUint32(28, rate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);
    return Uint8List.fromList([...h.buffer.asUint8List(), ...pcm]);
  }
}
