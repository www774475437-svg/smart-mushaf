import 'dart:async';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/common.dart' show rootTab, kTabBrowse, kTabListen, kTabMajlis, kTabLibrary, kTabSettings, kTabMushaf, kTabDurar, kTabHifz;
import 'err_log.dart';
import 'offline_asr.dart' show OfflineAsr;
import 'settings.dart' show AppSettings;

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
      // a phone of very little memory keeps fewer pictures ready and listens with one model: what filled its memory
      // until the system shut the app while it was open (whatever way of drawing he chose)
      final kb = _memKb();
      if (kb > 0 && kb <= 3300000) {
        OfflineAsr.tight = true;
        try {
          PaintingBinding.instance.imageCache
            ..maximumSizeBytes = 40 << 20
            ..maximumSize = 300;
        } catch (_) {}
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

  /// The section in sight, by its name.
  static String tabName() => _tabName();

  static String _tabName() {
    const names = {kTabBrowse: 'تصفح', kTabListen: 'استمع', kTabMajlis: 'المقرأة', kTabLibrary: 'المكتبة', kTabSettings: 'الإعدادات', kTabMushaf: 'المصحف', kTabDurar: 'درر', kTabHifz: 'سمّع'};
    final n = names[rootTab.value];
    return n == null ? 'الصفحات الرئيسية' : 'قسم «$n»';
  }

  /// A phone of four gigabytes of memory or less (Android says a little less than what is written on its
  /// box). It was three until the faults told of lag were mostly from phones of four (2026-12-28).
  static bool _smallMemory() {
    final kb = _memKb();
    return kb > 0 && kb <= 4300000;
  }

  /// The phone's whole memory in kilobytes; zero where it cannot be read.
  static int _memKb() {
    try {
      for (final l in File('/proc/meminfo').readAsLinesSync()) {
        if (l.startsWith('MemTotal')) return int.tryParse(RegExp(r'[0-9]+').firstMatch(l)?.group(0) ?? '') ?? 0;
      }
    } catch (_) {}
    return 0;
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

/// An ornament of a card that moves without end: its colours drifting, its light passing, its rings opening, its
/// rosette turning. Until 2026-12-29 each ran by itself, and had the screen drawn again sixty times a second (a
/// hundred and twenty on some phones) whether it was in sight or not; they were stilled for that, and he asked for
/// them back (2026-12-30). Now all of them go by one clock, thirty times a second, which their slowness never shows;
/// and each stands still while it is out of sight, while its page is scrolled, while another page or a sheet is over
/// it, and on a phone that is drawn the light way.
class Endless {
  final AnimationController c;

  /// Whose ornament it is: where it stands on the screen is asked of him.
  final State of;
  final bool reverse;

  /// Moves at one beat of so many: what covers a whole page goes ten times a second.
  final int every;

  /// In a test and in the store pictures nothing moves by itself.
  static bool still = AppSettings.shots || WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Endless(this.c, this.of, {this.reverse = false, this.every = 1}) {
    if (still) return;
    _at = c.value;
    _all.add(this);
    _clock ??= Timer.periodic(const Duration(milliseconds: 33), (_) => _beat());
  }

  static final Set<Endless> _all = {};
  static Timer? _clock;
  static final Stopwatch _w = Stopwatch()..start();
  static int _last = 0, _n = 0;

  static void _beat() {
    final now = _w.elapsedMicroseconds;
    // a long pause is not made up for with a leap
    final dt = (now - _last).clamp(0, 100000);
    _last = now;
    _n++;
    if (Lite.on.value) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    // whether each is in sight is asked four times a second
    final look = _n % 8 == 0;
    for (final e in _all.toList()) {
      if (look) e._seen = e._inSight();
      if (!e._seen || e._scrolled) continue;
      e._due += dt;
      if (_n % e.every != 0) continue;
      e._go(e._due);
      e._due = 0;
    }
  }

  bool _seen = false;
  double _at = 0;
  int _due = 0;

  void _go(int dt) {
    final all = c.duration?.inMicroseconds ?? 0;
    if (all <= 0) return;
    _at = (_at + dt / all) % (reverse ? 2 : 1);
    try {
      c.value = reverse && _at > 1 ? 2 - _at : _at;
    } catch (_) {}
  }

  bool get _scrolled {
    if (!of.mounted) return false;
    try {
      return Scrollable.maybeOf(of.context)?.position.isScrollingNotifier.value ?? false;
    } catch (_) {
      return false;
    }
  }

  bool _inSight() {
    if (!of.mounted) return false;
    try {
      final x = of.context;
      if (!TickerMode.of(x) || !(ModalRoute.of(x)?.isCurrent ?? true)) return false;
      final r = x.findRenderObject();
      if (r is! RenderBox || !r.attached || !r.hasSize) return false;
      final y = r.localToGlobal(Offset.zero).dy;
      return y < MediaQuery.sizeOf(x).height && y + r.size.height > 0;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _all.remove(this);
    if (_all.isEmpty) {
      _clock?.cancel();
      _clock = null;
    }
  }
}
