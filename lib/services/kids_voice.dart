import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/quran.dart';
import 'audio.dart';
import 'kids.dart';
import 'tts.dart';

/// The voices of «وضع الأطفال»: the teacher's recordings, and the ayat from the reciter the parent chose.
///
/// The recordings come in a few parcels. The first is inside the app, so the first stages speak with no internet
/// at all. While the child is on the road what the next twenty stages need is brought quietly, a parcel or an
/// ayah at a time; the parent may bring all of it at once. What has not come is read by the phone's own voice,
/// with a word asking for the internet, and is asked for again by itself until it comes.
class KidsVoice extends ChangeNotifier {
  KidsVoice._();
  static final KidsVoice I = KidsVoice._();

  static const String base = 'https://kalima.tibyanalquran.com/kids/v1/';
  static const String _assets = 'assets/kids/voice/';
  static const int ahead = 20;

  /// For the tests: another folder, another way to the network.
  static Directory? debugDir;
  static Future<Uint8List?> Function(Uri u)? debugGet;

  Directory? _dir;
  final Map<String, int> _sizes = {};
  final Set<int> _have = {};
  Future<void>? _loading;

  /// Something needed was not here and could not be brought: the pages show a word asking for the internet.
  bool needNet = false;

  /// While all of it is being brought: how many pieces are done, of how many.
  int doneAll = 0, wantAll = 0;
  bool get busyAll => _all;
  bool _all = false, _stop = false;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final d = debugDir ?? Directory('${(await getApplicationSupportDirectory()).path}/kids_voice_v1');
      await d.create(recursive: true);
      _dir = d;
      final idx = jsonDecode(await rootBundle.loadString('${_assets}index.json')) as Map<String, dynamic>;
      _sizes.addAll({for (final e in (idx['size'] as Map<String, dynamic>).entries) e.key: (e.value as num).toInt()});
      for (var k = 0; k < kKidPacks; k++) {
        // a parcel made anew in a later version has another size, and is opened again
        final f = File('${d.path}/p$k.ok');
        if (f.existsSync() && f.readAsStringSync() == '${_sizes['p$k'] ?? 1}') _have.add(k);
      }
      if (!_have.contains(0)) {
        final b = await rootBundle.load('${_assets}p0.bin');
        await _open(0, b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
      }
    } catch (_) {}
  }

  /// A parcel: the length of its table (four bytes), the table (name -> [from, length]), then the recordings.
  static Map<String, Uint8List> unpack(Uint8List b) {
    final n = ByteData.sublistView(b, 0, 4).getUint32(0);
    final t = jsonDecode(utf8.decode(Uint8List.sublistView(b, 4, 4 + n))) as Map<String, dynamic>;
    return {
      for (final e in t.entries)
        e.key: Uint8List.sublistView(b, 4 + n + ((e.value as List)[0] as num).toInt(), 4 + n + ((e.value as List)[0] as num).toInt() + ((e.value as List)[1] as num).toInt()),
    };
  }

  Future<void> _open(int k, Uint8List b) async {
    final d = _dir;
    if (d == null) return;
    for (final e in unpack(b).entries) {
      await File('${d.path}/${e.key}.mp3').writeAsBytes(e.value);
    }
    await File('${d.path}/p$k.ok').writeAsString('${_sizes['p$k'] ?? 1}');
    _have.add(k);
  }

  Future<Uint8List?> _get(Uri u, {Duration limit = const Duration(seconds: 60)}) async {
    if (debugGet != null) return debugGet!(u);
    try {
      final r = await http.get(u).timeout(limit);
      return r.statusCode == 200 && r.bodyBytes.isNotEmpty ? r.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }

  /// Its files are leaving the phone; the first of them is opened again from inside the app when it is next asked for.
  Future<void> forget() async {
    await hush();
    _stop = true;
    _have.clear();
    _loading = null;
    notifyListeners();
  }

  bool hasPack(int k) => _have.contains(k);

  Future<bool> _bring(int k) async {
    if (_have.contains(k)) return true;
    final b = await _get(Uri.parse('${base}p$k.bin'));
    // a parcel cut on its way is not opened
    if (b == null || (_sizes['p$k'] != null && b.length != _sizes['p$k'])) return false;
    try {
      await _open(k, b);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── the ayat

  static String _ayahName(int g) {
    final a = QuranData.I.ayahs[g];
    return '${a.s.toString().padLeft(3, '0')}${a.a.toString().padLeft(3, '0')}';
  }

  File? _ayahFile(int g) => _dir == null ? null : File('${_dir!.path}/a_${KidsStore.I.reciter}_${_ayahName(g)}.mp3');

  Future<bool> _bringAyah(int g, {bool small = false}) async {
    final f = _ayahFile(g);
    if (f == null) return false;
    if (f.existsSync()) return true;
    // all of them at once come from the lighter copy of the same recitation, where there is one
    final from = small && KidsStore.I.reciter == 'Minshawy_Murattal_128kbps' ? 'Menshawi_32kbps' : KidsStore.I.reciter;
    final b = await _get(Uri.parse('https://everyayah.com/data/$from/${_ayahName(g)}.mp3'));
    if (b == null || b.length < 1000) return false;
    try {
      final t = File('${f.path}.part');
      await t.writeAsBytes(b);
      await t.rename(f.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── bringing what is ahead

  bool _busy = false;
  Timer? _retry;
  int _at = 0, _watchers = 0;

  /// The road or a lesson is open: what is ahead of stage [i] is brought, and asked for again until it comes.
  void enter(int i) {
    _watchers++;
    near(i);
  }

  void leave() {
    _watchers--;
    if (_watchers <= 0) {
      _retry?.cancel();
      _retry = null;
    }
  }

  Future<void> near(int i) async {
    _at = i;
    if (_busy || _all) return;
    _busy = true;
    try {
      await load();
      final road = KidsStore.I.road;
      final to = (_at + ahead).clamp(0, road.length);
      var short = false;
      final packs = {for (var k = _at; k < to; k++) kidPackFor(road[k])};
      for (final k in packs) {
        if (!await _bring(k)) short = true;
      }
      for (var k = _at; k < to && !short; k++) {
        final s = road[k];
        if (s.kind == KidKind.ayah || s.kind == KidKind.opening) {
          if (!await _bringAyah(s.g)) short = true;
        }
      }
      if (!short && needNet) {
        needNet = false;
        notifyListeners();
      }
      _retry?.cancel();
      _retry = null;
      // no internet, or it was cut: it is tried again by itself while the page is open
      if (short && _watchers > 0) _retry = Timer(const Duration(seconds: 15), () => near(_at));
    } finally {
      _busy = false;
    }
  }

  /// How much bringing everything weighs, in megabytes: the teacher's voice, and with it the ayat of the last
  /// two parts of the Quran and الفاتحة.
  double get voiceMb => [for (var k = 1; k < kKidPacks; k++) if (!_have.contains(k)) _sizes['p$k'] ?? 0].fold(0, (a, b) => a + b) / 1e6;
  double get ayatMb => switch (KidsStore.I.reciter) { 'Minshawy_Murattal_128kbps' => 29, 'Ayman_Sowaid_64kbps' => 95, _ => 170 };

  bool get allVoice => _have.length == kKidPacks;

  /// Everything at once, for a child who will be where there is no internet. True when all of it has come.
  Future<bool> bringAll({bool ayat = false}) async {
    if (_all) return false;
    _all = true;
    _stop = false;
    doneAll = 0;
    var ok = true;
    try {
      await load();
      final q = QuranData.I;
      final gs = ayat ? [for (var g = q.surahStart[1]; g < q.surahStart[2]; g++) g, for (var g = q.surahStart[67]; g < q.ayahs.length; g++) g] : const <int>[];
      wantAll = kKidPacks - 1 + gs.length;
      notifyListeners();
      for (var k = 1; k < kKidPacks && !_stop; k++) {
        if (!await _bring(k)) ok = false;
        doneAll++;
        notifyListeners();
      }
      // four ayat at a time
      for (var i = 0; i < gs.length && !_stop && ok; i += 4) {
        final r = await Future.wait([for (final g in gs.skip(i).take(4)) _bringAyah(g, small: true)]);
        if (r.contains(false)) ok = false;
        doneAll += r.length;
        notifyListeners();
      }
      if (_stop) ok = false;
      if (ok) needNet = false;
    } finally {
      _all = false;
      notifyListeners();
    }
    return ok;
  }

  void stopAll() => _stop = true;

  // ── speaking

  int _turn = 0;

  /// The recordings [clips] said one after another; one that is not here is read by the phone's own voice from
  /// [words]. A later call takes the place of an earlier one. False when it was cut short.
  Future<bool> say(List<String> clips, {Map<String, String>? words}) async {
    final me = ++_turn;
    await Tts.I.stop();
    await load();
    for (final c in clips) {
      if (me != _turn) return false;
      final f = _dir == null ? null : File('${_dir!.path}/$c.mp3');
      if (f != null && f.existsSync() && await AudioCtl.I.clipFile(f.path)) continue;
      if (me != _turn) return false;
      final text = words?[c] ?? (_words ??= kidClips())[c];
      if (text == null) continue;
      if (!needNet && !_have.contains(kidPackOf(c))) {
        needNet = true;
        notifyListeners();
        near(_at);
      }
      await Tts.I.speak(text);
    }
    return me == _turn;
  }

  static Map<String, String>? _words;

  /// The ayah heard to its end. False when it could not be heard.
  Future<bool> ayah(int g) async {
    final me = ++_turn;
    await Tts.I.stop();
    await load();
    final f = _ayahFile(g);
    if (!await _bringAyah(g) || f == null) {
      if (!needNet) {
        needNet = true;
        notifyListeners();
      }
      return false;
    }
    if (me != _turn) return false;
    return await AudioCtl.I.clipFile(f.path, limit: const Duration(minutes: 6)) && me == _turn;
  }

  Future<void> hush() async {
    _turn++;
    await Tts.I.stop();
    await AudioCtl.I.clipStop();
  }
}
