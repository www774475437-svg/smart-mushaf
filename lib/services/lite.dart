import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The light way for a weak phone: where drawing lags, the frosted glass (the heaviest thing a weak phone
/// is asked to draw) becomes a plain face of the same colour, and nothing else of the look changes. The
/// app finds this out by itself: a phone of little memory starts light, and any other phone turns light
/// once its drawing has been seen to lag badly, more than once. A strong phone is never touched.
class Lite {
  Lite._();

  /// True on a phone that is drawn the light way.
  static final ValueNotifier<bool> on = ValueNotifier<bool>(false);

  static SharedPreferences? _p;
  static int _strikes = 0, _n = 0, _slow = 0, _stalls = 0;
  static DateTime _born = DateTime.now();
  static bool _watching = false;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      final p = _p = await SharedPreferences.getInstance();
      if (p.getBool('liteOn') == true) {
        on.value = true;
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.android && _smallMemory()) {
        on.value = true;
        await p.setBool('liteOn', true);
        return;
      }
      // measured only in the app as readers have it: a test build is slow on every phone
      if (!kReleaseMode) return;
      _strikes = p.getInt('liteStrikes') ?? 0;
      _born = DateTime.now();
      _watching = true;
      SchedulerBinding.instance.addTimingsCallback(_frames);
    } catch (_) {}
  }

  /// A phone of three gigabytes of memory or less (Android says a little less than what is written on its box).
  static bool _smallMemory() {
    try {
      for (final l in File('/proc/meminfo').readAsLinesSync()) {
        if (l.startsWith('MemTotal')) {
          final kb = int.tryParse(RegExp(r'[0-9]+').firstMatch(l)?.group(0) ?? '') ?? 0;
          return kb > 0 && kb <= 3300000;
        }
      }
    } catch (_) {}
    return false;
  }

  /// Every stretch of motion is weighed: where more than a third of its frames took longer than two and
  /// a half frames' time, or four of them hung for a moment each, the stretch lagged. Three such stretches (kept between openings) turn the phone
  /// light. The first seconds after opening are slow on every phone and are not weighed, nor is a long
  /// stall, which is loading or a return from behind, not drawing.
  static void _frames(List<FrameTiming> l) {
    try {
      if (on.value || !_watching) return;
      if (DateTime.now().difference(_born).inSeconds < 12) return;
      for (final f in l) {
        final ms = f.totalSpan.inMilliseconds;
        if (ms > 700) continue;
        _n++;
        if (ms > 42) _slow++;
        if (ms > 150) _stalls++;
      }
      if (_n < 90) return;
      final lagged = _slow * 100 >= _n * 34 || _stalls >= 4;
      _n = _slow = _stalls = 0;
      if (!lagged) return;
      _strikes++;
      _p?.setInt('liteStrikes', _strikes);
      if (_strikes >= 3) {
        _watching = false;
        _p?.setBool('liteOn', true);
        // not in the middle of a frame: the faces change at the next one
        SchedulerBinding.instance.addPostFrameCallback((_) => on.value = true);
        SchedulerBinding.instance.removeTimingsCallback(_frames);
      }
    } catch (_) {}
  }
}
