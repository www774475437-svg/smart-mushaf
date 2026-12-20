import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../ui/watch_kit.dart';
import 'audio.dart';
import 'settings.dart';

/// «المشاهدة» in the phone's own floating window, like a video: it plays inside the app and over other
/// apps, has its own close and return buttons, and its return button opens «المشاهدة» again.
class NativePip {
  NativePip._();
  static const _ch = MethodChannel('tibyan/pip');
  static bool? _ok;
  static bool _wired = false;
  static bool active = false;

  /// What to do when its return button is pressed (set by the app: open «المشاهدة»).
  static VoidCallback? onRestore;

  static bool get _ios => !kIsWeb && Platform.isIOS;

  static Future<bool> supported() async {
    if (!_ios) return false;
    try {
      return _ok ??= (await _ch.invokeMethod<bool>('supported')) ?? false;
    } catch (_) {
      return _ok = false;
    }
  }

  static void _wire() {
    if (_wired) return;
    _wired = true;
    _ch.setMethodCallHandler((c) async {
      final a = AudioCtl.I;
      switch (c.method) {
        case 'toggle':
          final play = c.arguments == true;
          if (play != a.playing) a.toggle();
        case 'skip':
          final s = (c.arguments as num?)?.toDouble() ?? 0;
          s >= 0 ? a.next() : a.previous();
        case 'restore':
          onRestore?.call();
        case 'state':
          active = c.arguments == true;
      }
      return null;
    });
    AudioCtl.I.addListener(push);
    WatchBgs.I.addListener(push);
  }

  /// Opens the floating window now. False if this phone has none.
  static Future<bool> start() async {
    if (!await supported()) return false;
    _wire();
    await push();
    try {
      await _ch.invokeMethod('start');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ready to open by itself when the app is left while «المشاهدة» is open.
  static Future<void> arm(bool on) async {
    if (!await supported()) return;
    _wire();
    if (on) await push();
    try {
      await _ch.invokeMethod('arm', {'on': on});
    } catch (_) {}
  }

  static Future<void> stop() async {
    if (!_ios || _ok != true) return;
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }

  static String _last = '';

  /// Tells the window what to show: the ayah now, the surah, the reciter and page, the background.
  static Future<void> push() async {
    if (!_ios || _ok != true) return;
    final a = AudioCtl.I;
    final q = QuranData.I;
    final g = a.currentG;
    final r = a.playingReciter ?? Reciters.I.current;
    final s = g != null ? q.ayahs[g].s : a.surahPlaying;
    final bg = WatchBgs.I.current;
    final m = <String, Object?>{
      'ayah': g != null ? '${q.ayahs[g].text} ${ayahMark(q.ayahs[g].a)}' : (a.customTitle ?? (s != null ? 'سورة ${surahName(s)}' : '')),
      'title': s != null ? 'سورة ${surahName(s)}' : (a.customTitle ?? ''),
      'foot': [if (a.customTitle == null) r.name, if (g != null) 'ص ${q.ayahs[g].page} · الجزء ${q.ayahs[g].juz}'].join('   ·   '),
      'light': bg.light,
      'paused': !a.playing,
      'bg': bg.path ?? '',
      'url': bg.url ?? '',
      'grad': bg.light ? [0xF7F1E3, 0xE9DFC8] : [0x123026, 0x05090A],
    };
    final key = m.toString();
    if (key == _last) return;
    _last = key;
    try {
      await _ch.invokeMethod('update', m);
    } catch (_) {}
    if (!a.active && active) stop();
  }

  static String ayahMark(int n) => '﴿$n﴾';
}

/// Kept here so the setting reads the same everywhere.
bool get pipAuto => AppSettings.I.numOf('pipAuto', 1) == 1;
