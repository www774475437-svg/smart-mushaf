import 'dart:async';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/animation.dart' show AnimationController;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/common.dart' show rootTab, kTabBrowse, kTabListen, kTabMajlis, kTabLibrary, kTabSettings, kTabMushaf, kTabDurar;
import 'err_log.dart';

/// The light way for a weak phone: where drawing lags, the frosted glass (the heaviest thing a weak phone
/// is asked to draw) becomes a plain face of the same colour, and nothing else of the look changes. The
/// app finds this out by itself, on Android alone: a phone of little memory (four gigabytes or less, since
/// 2026-12-28; it was three) starts light, and another is
/// asked whether to turn light when most of its drawing lagged through an opening of the app. The reader
/// can also turn it on or off himself in the settings, and his own choice is never changed for him. An
/// iPhone is never touched, and neither is a strong phone that only stumbled now and then.
///
/// The light way also holds still the motion that never ends and only adorns (lights drifting behind a
/// page, a card that breathes): on a weak phone such motion makes the whole screen be drawn again sixty
/// times a second for as long as the page is open. See [Endless].
class Lite {
  Lite._();

  /// True on a phone that is drawn the light way.
  static final ValueNotifier<bool> on = ValueNotifier<bool>(false);

  /// True when the drawing lagged through this opening and the reader has not chosen yet: the app asks him
  /// once whether to turn the light way on.
  static final ValueNotifier<bool> ask = ValueNotifier<bool>(false);

  /// Only an Android phone has the choice.
  static bool get canChoose => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// The reader's own choice, in the settings or in answer to the question.
  static Future<void> choose(bool v) async {
    ask.value = false;
    on.value = v;
    _watching = false;
    try {
      final p = _p ??= await SharedPreferences.getInstance();
      await p.setBool('liteHand', v);
    } catch (_) {}
  }

  /// «ليس الآن»: he is not asked again for two weeks.
  static Future<void> notNow() async {
    ask.value = false;
    try {
      final p = _p ??= await SharedPreferences.getInstance();
      await p.setInt('liteAskAt', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  static SharedPreferences? _p;
  static int _all = 0, _bad = 0, _n = 0, _slow = 0, _stalls = 0;
  static DateTime _born = DateTime.now();
  static bool _watching = false;

  /// On an iPhone the drawing is only watched, never changed: where it lagged is told to the developer.
  /// So it is on a phone already drawn the light way, to know whether the light way was enough for it.
  static bool _onlyTell = false;
  static int _told = 0;

  /// Of the slow frames of a stretch: the time their making took in the app, and their drawing on the screen.
  static int _buildMs = 0, _rasterMs = 0;

  static void _tellOnly() {
    if (!kReleaseMode) return;
    _onlyTell = true;
    _born = DateTime.now();
    _watching = true;
    SchedulerBinding.instance.addTimingsCallback(_frames);
  }

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      final p = _p = await SharedPreferences.getInstance();
      // what the first way of measuring decided is forgotten: it kept every slow moment a phone ever had,
      // and so in time took the frosted glass from strong phones too
      if (p.containsKey('liteOn') || p.containsKey('liteStrikes')) {
        await p.remove('liteOn');
        await p.remove('liteStrikes');
      }
      if (defaultTargetPlatform != TargetPlatform.android) {
        _tellOnly();
        return;
      }
      // what he chose himself stands, whatever the phone is
      final hand = p.getBool('liteHand');
      if (hand != null) {
        on.value = hand;
        if (hand) _tellOnly();
        return;
      }
      if (_smallMemory() || p.getBool('liteSlow') == true) {
        on.value = true;
        _tellOnly();
        return;
      }
      // measured only in the app as readers have it: a test build is slow on every phone
      if (!kReleaseMode) return;
      _born = DateTime.now();
      _watching = true;
      SchedulerBinding.instance.addTimingsCallback(_frames);
    } catch (_) {}
  }

  static String _tabName() {
    const names = {kTabBrowse: 'تصفح', kTabListen: 'استمع', kTabMajlis: 'المقرأة', kTabLibrary: 'المكتبة', kTabSettings: 'الإعدادات', kTabMushaf: 'المصحف', kTabDurar: 'درر'};
    final n = names[rootTab.value];
    return n == null ? 'الصفحات الرئيسية' : 'قسم «$n»';
  }

  /// A phone of four gigabytes of memory or less (Android says a little less than what is written on its
  /// box). It was three until the faults told of lag were mostly from phones of four (2026-12-28).
  static bool _smallMemory() {
    try {
      for (final l in File('/proc/meminfo').readAsLinesSync()) {
        if (l.startsWith('MemTotal')) {
          final kb = int.tryParse(RegExp(r'[0-9]+').firstMatch(l)?.group(0) ?? '') ?? 0;
          return kb > 0 && kb <= 4300000;
        }
      }
    } catch (_) {}
    return false;
  }

  /// Every stretch of motion is weighed: where more than a third of its frames took longer than two and
  /// a half frames' time, or four of them hung for a moment each, the stretch lagged. An opening of the app
  /// in which at least six stretches lagged, and they were half of all its stretches or more, was a slow
  /// opening: the reader is then asked whether to turn the light way on. The first seconds after opening are slow on every
  /// phone and are not weighed, nor is a long stall, which is loading or a return from behind, not drawing.
  static void _frames(List<FrameTiming> l) {
    try {
      if (!_watching || (on.value && !_onlyTell)) return;
      if (DateTime.now().difference(_born).inSeconds < 12) return;
      for (final f in l) {
        final ms = f.totalSpan.inMilliseconds;
        if (ms > 700) continue;
        _n++;
        if (ms > 42) {
          _slow++;
          _buildMs += f.buildDuration.inMilliseconds;
          _rasterMs += f.rasterDuration.inMilliseconds;
        }
        if (ms > 150) _stalls++;
      }
      if (_n < 90) return;
      final lagged = _slow * 100 >= _n * 34 || _stalls >= 4;
      final n = _n, stalls = _stalls, slow = _slow, b = _buildMs, ra = _rasterMs;
      _n = _slow = _stalls = _buildMs = _rasterMs = 0;
      // where the drawing lagged goes to the developer's list of faults (twice in an opening at most),
      // so the lag is mended in its own place
      // only what he could truly feel is told: most of the frames late, or many of them hung
      if ((slow * 100 >= n * 60 || stalls >= 8) && _told < 2) {
        _told++;
        // on a main page its section is named, and with every telling goes what the slow frames cost: their
        // making in the app, and their drawing on the screen, so the one who mends knows which of the two it is
        final at = ErrLog.where;
        ErrLog.note('تأخر الرسم${at.isEmpty ? ' في ${_tabName()}' : ''}${on.value ? ' (الوضع الخفيف)' : ''}', null,
            more: slow > 0 ? 'بناء ${b ~/ slow} • رسم ${ra ~/ slow} مللي' : '');
      }
      if (_onlyTell) return;
      _all++;
      if (lagged) _bad++;
      if (_all < 12 || _bad < 6 || _bad * 2 < _all) return;
      // this opening was a slow one: nothing is changed for him, he is asked (once in two weeks at most)
      _watching = false;
      SchedulerBinding.instance.removeTimingsCallback(_frames);
      final asked = _p?.getInt('liteAskAt') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - asked < 14 * 86400000) return;
      // not in the middle of a frame
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!on.value) ask.value = true;
      });
    } catch (_) {}
  }
}

/// A motion that never ends and only adorns: it runs as it always did, and stands still on a phone drawn
/// the light way (and starts or stops at once when the light way is turned on or off). Made in the
/// state's initState with its controller, and closed in its dispose before the controller is.
class Endless {
  final AnimationController c;
  final bool reverse;
  Endless(this.c, {this.reverse = false}) {
    Lite.on.addListener(_set);
    _still.addListener(_set);
    _set();
  }

  /// While a page moves under the finger the ornaments stand still: every moment of theirs had the whole
  /// screen drawn once more, on top of the page's own motion. They go on from where they stood a moment after.
  static final ValueNotifier<bool> _still = ValueNotifier<bool>(false);
  static Timer? _rest;
  static void pageMoves() {
    _rest?.cancel();
    _rest = Timer(const Duration(milliseconds: 280), () => _still.value = false);
    _still.value = true;
  }

  void _set() {
    try {
      if (Lite.on.value || _still.value) {
        c.stop();
      } else if (!c.isAnimating) {
        c.repeat(reverse: reverse);
      }
    } catch (_) {}
  }

  void dispose() {
    Lite.on.removeListener(_set);
    _still.removeListener(_set);
  }
}
