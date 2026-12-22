import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/pip.dart';
import '../services/cloud.dart';
import '../services/settings.dart';
import '../services/surah_dur.dart';
import '../services/tr.dart';
import '../services/word_timing.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
import 'common.dart';
import 'hints.dart';
import 'mushaf_ayah.dart';
import 'stage_controls.dart';
import 'chroma_page.dart' show ChromaName;
import 'watch_card.dart' show FloatingWatch;
import 'reciter_sheet.dart';
import 'repeat_sheet.dart';
import 'watch_kit.dart';

String _mmss(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Where the reciter is: the surah, and the ayah when it is known.
(String, String) _nowTitles() {
  final a = AudioCtl.I;
  final q = QuranData.I;
  final r = a.playingReciter ?? Reciters.I.current;
  if (a.customTitle != null) return (a.customTitle!, a.customSub ?? '');
  if (a.currentG != null) {
    final ay = q.ayahs[a.currentG!];
    return (r.name, '${surahName(ay.s)}: ${ay.a}');
  }
  if (a.surahPlaying != null) return (r.name, 'سورة ${surahName(a.surahPlaying!)}');
  return (r.name, '');
}

int? _nowSurah() {
  final a = AudioCtl.I;
  if (a.currentG != null) return QuranData.I.ayahs[a.currentG!].s;
  return a.surahPlaying;
}

/// The surah before or after the one being recited, by the same reciter.
void _stepSurah(int d) {
  final a = AudioCtl.I;
  final s = _nowSurah();
  if (s == null) return;
  final r = a.playingReciter ?? Reciters.I.current;
  var n = s + d;
  while (n >= 1 && n <= 114 && !r.hasSurah(n)) {
    n += d;
  }
  if (n < 1 || n > 114) return;
  a.playSurah(n, reciter: a.playingReciter);
}

void _cycleSpeed() {
  const speeds = [1.0, 1.25, 1.5];
  final i = speeds.indexOf(AppSettings.I.speed);
  AudioCtl.I.setSpeed(speeds[(i + 1) % speeds.length]);
}

String _speedLabel() => '${AppSettings.I.speed == 1.0 ? '1' : AppSettings.I.speed}×';

/// Opens the full player: «استماع» and «مشاهدة». It rises from the small player and goes back down to it.
Future<void> openNowPlaying(BuildContext context, {bool watch = false}) {
  HapticFeedback.selectionClick();
  return Navigator.of(context).push(PageRouteBuilder<void>(
    fullscreenDialog: true,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, __, ___) => NowPlayingPage(watch: watch),
    transitionsBuilder: (_, anim, __, child) {
      final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c), child: child);
    },
  ));
}

/// The small player over the page while something is recited: one slim pane of glass.
/// The name opens the full player; the little screen opens «المشاهدة» at once.
class MiniPlayer extends StatelessWidget {
  final int? page;
  final VoidCallback? onLocate;
  final bool dark;

  /// While the pages move: a small capsule with the play button and the name, out of the way.
  final bool compact;
  const MiniPlayer({super.key, this.page, this.onLocate, required this.dark, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final ink = dark ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810);
    final soft = ink.withValues(alpha: 0.55);
    final (title, where) = _nowTitles();
    final away = onLocate != null && a.currentG != null && page != null && q.ayahs[a.currentG!].page != page;

    Widget btn(IconData i, VoidCallback? f, {double size = 21, String? tip, double w = 36}) {
      final b = InkResponse(
        radius: 22,
        onTap: f == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                f();
              },
        child: SizedBox(width: w, height: 46, child: Icon(i, size: size, color: ink)),
      );
      return tip == null ? b : Tooltip(message: tr(tip), child: b);
    }

    final small = Center(
      child: Glass(
        dark: dark,
        radius: 21,
        child: InkWell(
          onTap: () => openNowPlaying(context),
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, end: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                btn(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, a.toggle, size: 19, w: 36),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Text(where.isNotEmpty ? where : title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13.5)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (c, an) => FadeTransition(opacity: an, child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(an), child: c)),
      child: compact ? KeyedSubtree(key: const ValueKey('small'), child: small) : KeyedSubtree(key: const ValueKey('full'), child: _full(context, ink, soft, title, where, away, btn)),
    );
  }

  Widget _full(BuildContext context, Color ink, Color soft, String title, String where, bool away, Widget Function(IconData, VoidCallback?, {double size, String? tip, double w}) btn) {
    final a = AudioCtl.I;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GestureDetector(
        // a pull upwards opens the full player, as the hand expects
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -220) openNowPlaying(context);
        },
        child: Glass(
          dark: dark,
          radius: 26,
          child: SizedBox(
            height: 52,
            child: Stack(children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6, end: 4),
                child: Row(children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => openNowPlaying(context),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
                        child: Row(children: [
                          Flexible(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.25)),
                              if (where.isNotEmpty) Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, height: 1.3)),
                            ]),
                          ),
                          const SizedBox(width: 3),
                          Icon(CupertinoIcons.chevron_up, size: 12, color: soft),
                        ]),
                      ),
                    ),
                  ),
                  if (away)
                    Pulse(
                      low: 0.88,
                      child: Tooltip(
                        message: tr('العودة إلى ما يقرؤه القارئ'),
                        child: GestureDetector(
                          onTap: onLocate,
                          child: Container(
                            width: 30,
                            height: 30,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF34C759)),
                            child: const Icon(CupertinoIcons.arrow_uturn_left, size: 15, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  btn(CupertinoIcons.forward_fill, a.previous, tip: 'الآية السابقة'),
                  btn(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, a.toggle, size: 25, w: 40),
                  btn(CupertinoIcons.backward_fill, a.next, tip: 'الآية التالية'),
                  btn(Icons.smart_display_rounded, () => openNowPlaying(context, watch: true), size: 20, tip: 'المشاهدة'),
                  Tooltip(
                    message: tr('إيقاف'),
                    child: InkResponse(
                      radius: 20,
                      onTap: a.stop,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: 0.09)),
                          child: Icon(CupertinoIcons.xmark, size: 12, color: soft),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              // the time passed: a thin line along the lower edge
              Positioned(
                left: 24,
                right: 24,
                bottom: 3,
                child: StreamBuilder<Duration>(
                  stream: a.player.positionStream,
                  builder: (context, snap) {
                    final pos = snap.data ?? Duration.zero;
                    final dur = a.player.duration ?? Duration.zero;
                    final v = dur.inMilliseconds <= 0 ? 0.0 : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0).toDouble();
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        height: 2.5,
                        child: Stack(children: [
                          Positioned.fill(child: ColoredBox(color: ink.withValues(alpha: 0.10))),
                          FractionallySizedBox(widthFactor: v, alignment: AlignmentDirectional.centerStart, child: ColoredBox(color: ink.withValues(alpha: 0.7))),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The full player. «استماع»: the recitation and its controls. «مشاهدة»: the ayah shown as it is recited.
class NowPlayingPage extends StatefulWidget {
  final bool watch;
  const NowPlayingPage({super.key, this.watch = false});
  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  late int tab = widget.watch ? 1 : 0;
  final GlobalKey _stageKey = GlobalKey();
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    WatchBgs.I.load();
    AudioCtl.I.addListener(_on);
    Reciters.I.addListener(_on);
    AppSettings.I.addListener(_on);
    if (widget.watch) WidgetsBinding.instance.addPostFrameCallback((_) => _firstTime());
    _armPip();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Hints.show(context, 'watch_tap', tr('اضغط على المقطع مرة لتظهر أزراره، ومرتين ليملأ الشاشة. واختر أي سورة من القائمة تحته لتُتلى هنا.'),
          icon: Sf.touch_app_rounded);
    });
  }

  @override
  void dispose() {
    Hints.drop('watch_tap');
    AudioCtl.I.removeListener(_on);
    Reciters.I.removeListener(_on);
    AppSettings.I.removeListener(_on);
    if (!NativePip.active) NativePip.arm(false);
    super.dispose();
  }

  bool _armed = false;

  /// While «المشاهدة» is open and playing, leaving the app carries it on in the phone's floating window.
  void _armPip() {
    final on = tab == 1 && AudioCtl.I.active;
    if (on == _armed) return;
    _armed = on;
    if (on) {
      NativePip.onRestore = () {
        final c = BarRoutes.navKey.currentContext;
        if (c != null) openNowPlaying(c, watch: true);
      };
    }
    NativePip.arm(on);
  }

  void _on() {
    _armPip();
    if (mounted) setState(() {});
  }

  /// The first time «المشاهدة» is opened it asks, once, how the reader wants it.
  void _firstTime() {
    if (_asked || !mounted || AppSettings.I.numOf('wSetup') == 1 || AppSettings.shots) return;
    _asked = true;
    showWatchSetup(context);
  }

  Future<void> _snap() async {
    try {
      final b = _stageKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final g = AudioCtl.I.currentG;
      final ay = g == null ? null : QuranData.I.ayahs[g];
      await Share.shareXFiles([XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png', name: ay == null ? 'ayah.png' : 'ayah_${ay.s}_${ay.a}.png')],
          text: ay == null ? null : 'سورة ${surahName(ay.s)}: ${ay.a}');
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    keepBarAway(context);
    final a = AudioCtl.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          // the grip, and under it the way down, the two faces of the player, and the stop
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 250) Navigator.of(context).maybePop();
            },
            child: Column(children: [
              Container(
                width: 38,
                height: 5,
                margin: const EdgeInsets.only(top: 6, bottom: 8),
                decoration: BoxDecoration(color: ink.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(3)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Row(children: [
                  GlassCircle(CupertinoIcons.chevron_down, size: kTopH, tip: tr('إغلاق'), onTap: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: 230,
                        child: LensTabs(
                          items: [(null, tr('استماع')), (null, tr('مشاهدة'))],
                          selected: tab,
                          onChanged: (i) {
                            setState(() => tab = i);
                            _armPip();
                            if (i == 1) _firstTime();
                          },
                        ),
                      ),
                    ),
                  ),
                  GlassCircle(CupertinoIcons.stop_fill, size: kTopH, color: const Color(0xFFFF3B30), tip: tr('إيقاف'), onTap: () {
                    a.stop();
                    Navigator.of(context).maybePop();
                  }),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: tab == 0 ? _Listen(key: const ValueKey('l'), onWatch: () {
                    setState(() => tab = 1);
                    _armPip();
                  }) : _Watch(key: const ValueKey('w'), stageKey: _stageKey, onSnap: _snap),
                ),
              ),
              // what scrolls up fades softly into the buttons above it, with no line between
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 26,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Theme.of(context).scaffoldBackgroundColor,
                          Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Scrub extends StatelessWidget {
  final bool slim;
  const _Scrub({this.slim = false});
  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final acc = brownOf(context);
    final soft = softInk(context);
    return StreamBuilder<Duration>(
      stream: a.player.positionStream,
      builder: (context, snap) {
        final pos = snap.data ?? Duration.zero;
        final dur = a.player.duration ?? Duration.zero;
        final max = dur.inMilliseconds <= 0 ? 1.0 : dur.inMilliseconds.toDouble();
        final v = pos.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
        final bar = SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: slim ? 4 : 6,
            activeTrackColor: acc,
            inactiveTrackColor: acc.withValues(alpha: 0.16),
            thumbColor: Colors.white,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: slim ? 7 : 9, elevation: 2),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(min: 0, max: max, value: v, onChanged: (x) => a.player.seek(Duration(milliseconds: x.round()))),
        );
        final t = TextStyle(fontSize: 12, color: soft, fontFeatures: const [ui.FontFeature.tabularFigures()]);
        if (slim) {
          return Row(children: [
            SizedBox(width: 40, child: Text(_mmss(pos), style: t)),
            Expanded(child: bar),
            SizedBox(width: 48, child: Text(dur == Duration.zero ? '' : '-${_mmss(dur - pos)}', textAlign: TextAlign.end, style: t)),
          ]);
        }
        return Column(children: [
          bar,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Text(_mmss(pos), style: t),
              const Spacer(),
              Text(dur == Duration.zero ? '' : '-${_mmss(dur - pos)}', style: t),
            ]),
          ),
        ]);
      },
    );
  }
}

class _Listen extends StatelessWidget {
  final VoidCallback onWatch;
  const _Listen({super.key, required this.onWatch});

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final st = AppSettings.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final r = a.playingReciter ?? Reciters.I.current;
    final s = _nowSurah();
    final g = a.currentG;
    final big = a.customTitle ?? (s != null ? surahName(s) : r.name);
    final line = a.customTitle != null
        ? (a.customSub ?? '')
        : [if (g != null) '${tr('الآية')} ${ar(q.ayahs[g].a)}', if (g != null) '${tr('الصفحة')} ${ar(q.ayahs[g].page)}'].join('  ·  ');
    final repeating = a.looping || st.repeatAyah > 1 || st.repeatRange > 1;
    final dl = s == null ? null : a.downloads['${r.id}|$s'];
    final have = s != null && a.customTitle == null && a.isSurahDownloaded(r, s);

    Widget round(IconData i, VoidCallback f, {double size = 26, String? tip}) => Tooltip(
          message: tr(tip ?? ''),
          child: InkResponse(
            radius: 28,
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: SizedBox(width: 44, height: 56, child: Icon(i, size: size, color: ink)),
          ),
        );

    void skip(int secs) {
      final d = a.player.duration;
      var to = a.player.position + Duration(seconds: secs);
      if (to < Duration.zero) to = Duration.zero;
      if (d != null && to > d) to = d;
      a.player.seek(to);
    }

    Widget cell(IconData i, String label, VoidCallback f, {bool on = false, String? big}) => Expanded(
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  height: 26,
                  child: Center(
                    child: big != null
                        ? Text(big, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: on ? acc : ink))
                        : Icon(i, size: 22, color: on ? acc : ink),
                  ),
                ),
                const SizedBox(height: 5),
                Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: on ? acc : soft, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    final hair = Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 14), color: ink.withValues(alpha: 0.09));
    final vhair = Container(width: 0.6, height: 34, color: ink.withValues(alpha: 0.09));

    return ListView(
      padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.paddingOf(context).bottom + 28),
      children: [
        const SizedBox(height: 10),
        Text(big, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ink, height: 1.35)),
        const SizedBox(height: 4),
        // the reciter's name opens the reciters, as it does wherever it is shown
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: a.customTitle != null ? null : () => showReciterSheet(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(a.customTitle != null ? '' : r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: acc, fontWeight: FontWeight.w700))),
                if (a.customTitle == null) ...[const SizedBox(width: 3), Icon(CupertinoIcons.chevron_down, size: 12, color: acc)],
              ]),
            ),
          ),
        ),
        if (line.isNotEmpty) Text(line, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft)),
        const SizedBox(height: 22),
        const _Scrub(),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          round(CupertinoIcons.goforward_10, () => skip(-10), size: 23, tip: 'ارجع 10 ثوان'),
          round(CupertinoIcons.forward_end_fill, () => _stepSurah(-1), size: 21, tip: 'السورة السابقة'),
          round(CupertinoIcons.forward_fill, a.previous, size: 27, tip: 'الآية السابقة'),
          Pulse(
            low: 0.92,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                a.toggle();
              },
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: acc,
                  boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.30), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 32, color: dark ? const Color(0xFF1B1408) : Colors.white),
              ),
            ),
          ),
          round(CupertinoIcons.backward_fill, a.next, size: 27, tip: 'الآية التالية'),
          round(CupertinoIcons.backward_end_fill, () => _stepSurah(1), size: 21, tip: 'السورة التالية'),
          round(CupertinoIcons.gobackward_10, () => skip(10), size: 23, tip: 'تقدّم 10 ثوان'),
        ]),
        const SizedBox(height: 22),
        // the controls: one pane of glass, not a box for each
        Glass(
          radius: 26,
          lifted: false,
          child: Column(children: [
            Row(children: [
              cell(CupertinoIcons.repeat, 'تكرار', () => showRepeatSheet(context), on: repeating),
              vhair,
              cell(CupertinoIcons.speedometer, 'السرعة', _cycleSpeed, big: _speedLabel(), on: st.speed != 1.0),
              vhair,
              cell(a.sleepAt != null ? CupertinoIcons.moon_zzz_fill : CupertinoIcons.moon_zzz, 'مؤقت النوم', () => _sleepSheet(context), on: a.sleepAt != null),
              vhair,
              cell(have ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.arrow_down_circle, dl != null ? '${(dl * 100).round()}٪' : (have ? 'في جهازك' : 'تنزيل'), () {
                if (s == null || a.customTitle != null) return;
                if (have) {
                  toast(context, tr('هذه السورة محفوظة في جهازك'));
                } else if (dl == null) {
                  a.downloadSurah(r, s);
                }
              }, on: have || dl != null),
            ]),
            hair,
            Row(children: [
              cell(Icons.smart_display_rounded, 'المشاهدة', onWatch),
              vhair,
              cell(Icons.chrome_reader_mode_rounded, 'متابعة الصفحة', () => st.followAudio = !st.followAudio, on: st.followAudio),
              vhair,
              cell(CupertinoIcons.car_detailed, 'وضع السيارة', () => openCarMode(context)),
              vhair,
              cell(Icons.mic_external_on_rounded, 'القارئ', () => showReciterSheet(context)),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        GroupCard(title: tr('خيارات التلاوة'), children: [
          if (a.customTitle == null)
            GroupTile(icon: Sf.record_voice_over_rounded, color: acc, title: tr('القارئ'), subtitle: r.name, onTap: () => showReciterSheet(context)),
          GroupTile(
            icon: Sf.playlist_play_rounded,
            color: acc,
            title: tr('عند الانتهاء أكمل التلاوة'),
            subtitle: tr('ينتقل إلى السورة التالية بالقارئ نفسه'),
            trailing: Switch(value: st.continueNext, onChanged: (v) => st.continueNext = v),
          ),
        ]),
      ],
    );
  }
}

Future<void> _sleepSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.paddingOf(ctx).bottom + 12),
        child: Glass(
          radius: 28,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: ListenableBuilder(
              listenable: AudioCtl.I,
              builder: (c, _) {
                final at = AudioCtl.I.sleepAt;
                final left = at == null ? 0 : at.difference(DateTime.now()).inMinutes + 1;
                return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('مؤقّت النوم'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(at == null ? tr('تتوقف التلاوة وحدها بعد المدة التي تختارها.') : 'تتوقف التلاوة بعد ${ar(left)} دقيقة', style: TextStyle(color: softInk(c), fontSize: 13.5)),
                  const SizedBox(height: 12),
                  Pills<int>(
                    values: const [0, 10, 15, 30, 45, 60],
                    selected: at == null ? 0 : -1,
                    label: (m) => m == 0 ? 'بلا مؤقّت' : '${ar(m)} دقيقة',
                    onChanged: (m) {
                      AudioCtl.I.setSleep(m);
                      Navigator.of(ctx).maybePop();
                    },
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );

class _Watch extends StatelessWidget {
  final GlobalKey stageKey;
  final VoidCallback onSnap;
  const _Watch({super.key, required this.stageKey, required this.onSnap});

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final st = AppSettings.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final r = a.playingReciter ?? Reciters.I.current;
    final s = _nowSurah();
    final g = a.currentG;
    final wide = MediaQuery.sizeOf(context).width > 700;
    final precise = WordTiming.I.has(r);
    final pageMode = st.numOf('wMode') == 1;

    final next = <int>[];
    if (s != null && a.customTitle == null) {
      for (var n = s + 1; n <= 114 && next.isEmpty; n++) {
        if (r.hasSurah(n)) next.add(n);
      }
    }


    // the writing on the tiles of the looks: the ayah now recited (the part of it the stage shows), else
    // ﴿إِنَّ هَٰذَا الْقُرْآنَ يَهْدِي لِلَّتِي هِيَ أَقْوَمُ﴾ — in the stage's own letters, colours and sizes, a small stage
    final cardG = g ?? q.gOf(17, 9);
    final cardChunk = g != null ? watchChunkNow(g) : 0;
    final cardFont = st.numOf('wFont', 0).clamp(0, 2).toInt();

    // a small wide screen in a look: the tiles of the ready looks and of what comes next
    Widget screen(WatchBg bg, Widget child, {double radius = 12}) => ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: AspectRatio(aspectRatio: 16 / 9, child: Stack(fit: StackFit.expand, children: [BgView(bg, still: true), child])),
        );
    Widget surahMark(int n, double size, Color tint) => AppFonts.surahNames
        ? Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
            Text(String.fromCharCode(0xE000), textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: tint, height: 1.1)),
            Text(String.fromCharCode(0xE000 + int.parse(n.toString(), radix: 16)),
                textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: tint, height: 1.1)),
          ])
        : Text('سورة ${surahName(n)}', style: TextStyle(color: tint, fontSize: size * 0.6, fontWeight: FontWeight.w700));

    final stage = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 900 : double.infinity),
        // wide like a video, edge to edge; the page of the mushaf keeps its own tall shape
        // one size always, like a video: changing how the ayahs are shown never makes the page jump
        child: AspectRatio(aspectRatio: 16 / 9, child: _StageBox(stageKey: stageKey)),
      ),
    );

    final rest = <Widget>[
      const SizedBox(height: 2),
      const _Scrub(slim: true),
      const SizedBox(height: 4),
      // what is playing, as a video's title, with its two actions beside it
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.customTitle ?? (s != null ? '${tr('سورة')} ${surahName(s)}' : r.name),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: a.customTitle != null ? null : () => showReciterSheet(context),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text([if (a.customTitle == null) r.name, if (g != null) '${tr('الآية')} ${ar(q.ayahs[g].a)}'].join('  ·  '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: acc, fontWeight: FontWeight.w700)),
                ),
                if (a.customTitle == null) ...[const SizedBox(width: 3), Icon(CupertinoIcons.chevron_down, size: 11, color: acc)],
              ]),
            ),
          ]),
        ),
        GlassCircle(CupertinoIcons.square_arrow_up, size: 40, tip: tr('شارك الآية صورة'), onTap: onSnap),
        const SizedBox(width: 8),
        // a small window that stays showing the ayahs over the rest of the app
        GlassCircle(CupertinoIcons.rectangle_on_rectangle, size: 40, tip: tr('نافذة عائمة'), onTap: () {
          final nav = Navigator.of(context);
          nav.maybePop();
          FloatingWatch.show(nav.context);
        }),
        const SizedBox(width: 8),
        GlassCircle(CupertinoIcons.fullscreen, size: 40, tip: tr('الشاشة الكاملة'), onTap: () => openWatchFull(context, from: stageKey)),
      ]),
      const SizedBox(height: 6),
      // the same row of controls as on «استماع», button for button, so the two faces of the player match
      Builder(builder: (context) {
        void skip(int secs) {
          final d = a.player.duration;
          var to = a.player.position + Duration(seconds: secs);
          if (to < Duration.zero) to = Duration.zero;
          if (d != null && to > d) to = d;
          a.player.seek(to);
        }

        Widget round(IconData i, VoidCallback f, {double size = 26, String? tip}) => Tooltip(
              message: tr(tip ?? ''),
              child: InkResponse(
                radius: 28,
                onTap: () {
                  HapticFeedback.selectionClick();
                  f();
                },
                child: SizedBox(width: 44, height: 56, child: Icon(i, size: size, color: ink)),
              ),
            );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            round(CupertinoIcons.goforward_10, () => skip(-10), size: 23, tip: 'ارجع 10 ثوان'),
            round(CupertinoIcons.forward_end_fill, () => _stepSurah(-1), size: 21, tip: 'السورة السابقة'),
            round(CupertinoIcons.forward_fill, a.previous, size: 27, tip: 'الآية السابقة'),
            Pulse(
              low: 0.92,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  a.toggle();
                },
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: acc,
                    boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.30), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 32, color: dark ? const Color(0xFF1B1408) : Colors.white),
                ),
              ),
            ),
            round(CupertinoIcons.backward_fill, a.next, size: 27, tip: 'الآية التالية'),
            round(CupertinoIcons.backward_end_fill, () => _stepSurah(1), size: 21, tip: 'السورة التالية'),
            round(CupertinoIcons.gobackward_10, () => skip(10), size: 23, tip: 'تقدّم 10 ثوان'),
          ]),
        );
      }),
      const SizedBox(height: 16),
      // «القرآن كروما» in the middle of the page: its own mark and its own two-coloured name; it opens
      // on the surah and ayah being shown, as a thing of its own (the background here is not carried over)
      if (a.customTitle == null && (g != null || s != null))
        Center(
          child: Pulse(
            low: 0.95,
            child: Glass(
              radius: 26,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  openChroma(context, surah: g != null ? q.ayahs[g].s : s, ayah: g != null ? q.ayahs[g].a : null);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 20, 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Stack(alignment: Alignment.center, children: [
                        Image.asset('assets/images/chroma_frame.png', height: 40, filterQuality: FilterQuality.medium),
                        Image.asset('assets/images/chroma_play.png', height: 40, color: acc, filterQuality: FilterQuality.medium),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    const ChromaName(size: 19),
                  ]),
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 18),
      // the backgrounds in one row that slides sideways: the next one shows half at the edge, so it is
      // plain there are more; the three lines open all of them
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(tr('النماذج'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink))),
          Pulse(
            low: 0.9,
            child: GlassCircle(CupertinoIcons.line_horizontal_3, size: 38, tip: 'كل الخلفيات', onTap: () => showWatchSetup(context, only: 2)),
          ),
        ]),
      ),
      ListenableBuilder(
        listenable: WatchBgs.I,
        builder: (context, _) {
          final bgs = WatchBgs.I.all;
          final chosen = WatchBgs.I.current.id;
          return SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsetsDirectional.only(end: 4),
              itemCount: bgs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final b = bgs[i];
                final on = b.id == chosen;
                return Pulse(
                  low: 0.95,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      WatchBgs.I.choose(b);
                    },
                    onLongPress: () {
                      HapticFeedback.mediumImpact();
                      WatchBgs.I.togglePin(b);
                    },
                    child: SizedBox(
                      width: 150,
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: on ? acc : Colors.transparent, width: 2.5)),
                          child: screen(
                              b,
                              // a soft dark veil, so every picture sits quietly behind the writing
                              DecoratedBox(
                                decoration: BoxDecoration(color: Colors.black.withValues(alpha: b.light ? 0.10 : 0.28)),
                                child: Stack(fit: StackFit.expand, children: [
                                  // the ayah being recited, so each look is seen with it; else one fixed ayah on all
                                  LayoutBuilder(builder: (context, c) {
                                    final w = c.maxWidth, h = c.maxHeight;
                                    return Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: SizedBox(
                                          width: w * 0.88,
                                          child: MushafAyah(cardG,
                                              stageU: math.min(w, h * 1.5) * st.numOf('wSize', 100).clamp(70, 140) / 100.0,
                                              ink: b.light ? const Color(0xFF1C1810) : Colors.white,
                                              dark: !b.light,
                                              tajweed: cardFont == 0,
                                              plain: cardFont == 2,
                                              chunk: cardChunk),
                                        ),
                                      ),
                                    );
                                  }),
                                  if (WatchBgs.I.isPinned(b)) PositionedDirectional(top: 5, start: 5, child: _PinMark()),
                                ]),
                              ),
                              radius: 11),
                        ),
                        const SizedBox(height: 4),
                        Text(tr(b.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? acc : soft)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
      const SizedBox(height: 14),
      GroupCard(title: tr('شكل العرض'), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Seg<int>(
            values: const [0, 1],
            selected: st.numOf('wMode').clamp(0, 1).toInt(),
            label: (v) => v == 0 ? 'آية آية' : 'صفحة المصحف',
            onChanged: (v) => st.setNum('wMode', v),
          ),
        ),
        // the page of the mushaf: rising with the voice (the default) or standing and turning
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: !pageMode
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Seg<int>(
                    values: const [1, 0],
                    selected: st.numOf('wFlow', 1) == 1 ? 1 : 0,
                    label: (v) => v == 1 ? 'متحرّكة مع الصوت' : 'ثابتة تتقلّب',
                    onChanged: (v) => st.setNum('wFlow', v),
                  ),
                ),
        ),
        // the three choices side by side, each showing what is chosen now; one touch opens its sheet
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          child: Row(children: [
            for (final t in [
              (CupertinoIcons.photo, accentOf(false), 'الخلفية', tr(WatchBgs.I.current.name), 2),
              (CupertinoIcons.text_quote, const Color(0xFF007AFF), 'تحت الآية', watchSubTitle(st.textOf('wSub')), 0),
              (CupertinoIcons.textformat, const Color(0xFFFF9500), 'الخط', tr(kWatchFontsShort[st.numOf('wFont').clamp(0, 2).toInt()]), 1),
            ]) ...[
              if (t.$5 != 2) const SizedBox(width: 8),
              Expanded(
                child: Pulse(
                  low: 0.95,
                  child: Material(
                    color: ink.withValues(alpha: dark ? 0.08 : 0.04),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => showWatchSetup(context, only: t.$5),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                        child: Column(children: [
                          IconSquare(t.$1, t.$2),
                          const SizedBox(height: 7),
                          Text(tr(t.$3), maxLines: 1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: ink)),
                          const SizedBox(height: 1),
                          Text(t.$4, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
          child: Row(children: [
            const IconSquare(CupertinoIcons.textformat_size, Color(0xFFAF52DE)),
            const SizedBox(width: 14),
            Text(tr('حجم الكتابة'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
            Expanded(
              child: Slider(min: 70, max: 140, divisions: 14, value: st.numOf('wSize', 100).clamp(70, 140).toDouble(), onChanged: (v) => st.setNum('wSize', v.round())),
            ),
          ]),
        ),
        GroupTile(
          icon: CupertinoIcons.waveform,
          color: const Color(0xFFFF2D55),
          title: tr('إضاءة الكلمة مع القارئ'),
          subtitle: tr(precise ? 'بتوقيت «القرآن كروما» الدقيق لهذا القارئ' : 'تقريبية لهذا القارئ؛ الدقيقة لقرّاء «القرآن كروما»'),
          trailing: Switch(value: st.numOf('wGlow', 1) == 1, onChanged: (v) => st.setNum('wGlow', v ? 1 : 0)),
        ),
      ]),
      if (a.customTitle == null && s != null && g == null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(tr('هذه التلاوة متصلة بلا توقيت للآيات، فتُعرض السورة باسمها. اختر قارئًا بتلاوة مرتبة بالآيات لتُعرض الآية مع صوته.'),
              textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 12.5, height: 1.6)),
        ),
      if (next.isNotEmpty || (s != null && a.customTitle == null)) ...[
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
          child: Text(tr('التالي'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
        ),
      ],
    ];

    // the surahs are rows of this one list, not a list inside it: the page scrolls as one, light and
    // smooth. First those after the one playing, then, from the start of the mushaf, those before it.
    final railOn = next.isNotEmpty || (s != null && a.customTitle == null);
    final now = s ?? 0;
    final after = railOn ? [for (var n = now + 1; n <= 114; n++) n] : const <int>[];
    final before = railOn ? [for (var n = 1; n < now; n++) n] : const <int>[];
    final nextN = after.firstWhere((n) => r.hasSurah(n), orElse: () => -1);
    final head = [stage, for (final w in rest) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: w)];
    final fromStart = after.isNotEmpty && before.isNotEmpty;
    final count = head.length + after.length + (fromStart ? 1 : 0) + before.length;
    return ListenableBuilder(
      listenable: Listenable.merge([WatchBgs.I, SurahDur.I]),
      builder: (context, _) {
        final real = WatchBgs.I.library;
        return ListView.builder(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 28),
          itemCount: count,
          itemBuilder: (context, i) {
            if (i < head.length) return head[i];
            var j = i - head.length;
            int n;
            if (j < after.length) {
              n = after[j];
            } else {
              j -= after.length;
              if (fromStart && j == 0) {
                return Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 22, 14, 6),
                  child: Text(tr('من أول المصحف'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
                );
              }
              n = before[j - (fromStart ? 1 : 0)];
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: RepaintBoundary(
                child: _RailRow(
                  n: n,
                  reciter: r,
                  isNext: n == nextN,
                  first: n == after.firstOrNull || n == before.firstOrNull,
                  real: real,
                  screen: screen,
                  surahMark: surahMark,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// One surah of the reciter on the watch page: its own picture or moving scene with the surah's name
/// written on it, its length in the corner as a video's, and the number of its ayahs above that.
/// A surah the reciter has not recorded shows faint; a touch on it says so.
class _RailRow extends StatelessWidget {
  final int n;
  final Reciter reciter;
  final bool isNext, first;
  final List<WatchBg> real;
  final Widget Function(WatchBg bg, Widget child, {double radius}) screen;
  final Widget Function(int n, double size, Color tint) surahMark;
  const _RailRow({required this.n, required this.reciter, required this.isNext, required this.first, required this.real, required this.screen, required this.surahMark});

  /// A real picture or moving scene for each surah, never the same one twice in a row.
  WatchBg _bgFor(int n) {
    if (real.isEmpty) return kScenes[n % kScenes.length];
    return real[(n * 5) % real.length];
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final has = reciter.hasSurah(n);
    final bg = isNext ? WatchBgs.I.current : _bgFor(n);
    final tint = bg.light ? const Color(0xFF1C1810) : Colors.white;
    final secs = has ? SurahDur.I.of(reciter, n) : null;
    Widget chip(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
          decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(7)),
          child: Text(tr(t), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: dark ? const Color(0xFF1B1408) : Colors.white)),
        );
    Widget badge(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: BorderRadius.circular(6)),
          child: Text(t, style: const TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w700, height: 1.35)),
        );
    return SizedBox(
      height: 112,
      child: Opacity(
        opacity: has ? 1 : 0.45,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (!has) {
              showNoSurahNotice(context);
              return;
            }
            HapticFeedback.selectionClick();
            if (!isNext) WatchBgs.I.choose(bg);
            a.playSurah(n, reciter: a.playingReciter);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: ink.withValues(alpha: 0.07)))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 164,
                child: screen(
                    bg,
                    Stack(fit: StackFit.expand, children: [
                      ColoredBox(color: Colors.black.withValues(alpha: bg.light ? 0.06 : 0.22)),
                      Center(child: FittedBox(child: Padding(padding: const EdgeInsets.all(10), child: surahMark(n, 30, tint)))),
                      if (isNext) PositionedDirectional(top: 6, start: 6, child: chip('التالي')),
                      // the length of the recitation, where a video shows its own, and the ayahs above it
                      PositionedDirectional(
                        bottom: 6,
                        end: 6,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                          badge('${ar(q.surahCount[n])} ${tr('آية')}'),
                          if (secs != null) ...[const SizedBox(height: 3), badge(durLabel(secs))],
                        ]),
                      ),
                      if (!has)
                        const Center(child: Icon(Sf.volume_off_rounded, color: Colors.white, size: 26)),
                    ]),
                    radius: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(surahName(n), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink, height: 1.4)),
                  Text(reciter.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: soft, height: 1.5)),
                  const SizedBox(height: 3),
                  Text(!has ? tr('غير متوفرة بصوت هذا القارئ') : isNext ? tr('السورة التالية · القارئ نفسه') : tr(bg.name),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: has ? acc : soft, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The stage on the page: one touch shows the controls over it for a moment, two open the whole screen.
class _StageBox extends StatefulWidget {
  final GlobalKey stageKey;
  const _StageBox({required this.stageKey});
  @override
  State<_StageBox> createState() => _StageBoxState();
}

class _StageBoxState extends State<_StageBox> {
  @override
  Widget build(BuildContext context) {
    // the buttons over the video, as the phone's video players have them
    return StageOverlay(
      full: false,
      locked: stageLocked,
      stage: RepaintBoundary(key: widget.stageKey, child: const WatchStage()),
      onDown: () => Navigator.of(context).maybePop(),
      onExpand: () => openWatchFull(context, from: widget.stageKey),
      onSettings: () => showStageSettings(context, onLock: () => stageLocked.value = true),
      onTafsir: () {
        // the tafsir comes up under the video, which stays above it showing
        final box = context.findRenderObject();
        var top = MediaQuery.sizeOf(context).height * 0.35;
        if (box is RenderBox && box.attached) top = box.localToGlobal(Offset(0, box.size.height)).dy;
        showStageTafsir(context, top: top);
      },
    );
  }
}

/// «المشاهدة» on the whole screen. A phone held upright shows it turned, to be laid on its side.
/// Given the stage it was opened from, the picture grows out of it and turns, still moving all the
/// while, and goes back into it the same way when closed.
Future<void> openWatchFull(BuildContext context, {GlobalKey? from}) {
  HapticFeedback.selectionClick();
  Rect? src() {
    final box = from?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  final start = src();
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: Duration(milliseconds: start == null ? 280 : 520),
    reverseTransitionDuration: Duration(milliseconds: start == null ? 240 : 460),
    pageBuilder: (_, __, ___) => const _WatchFull(),
    transitionsBuilder: (context, anim, __, child) {
      if (start == null) return FadeTransition(opacity: anim, child: child);
      return AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          if (anim.status == AnimationStatus.completed) return child;
          final t = Curves.easeInOutCubic.transform(anim.value);
          final scr = MediaQuery.sizeOf(context);
          final turn = scr.height > scr.width;
          final from = src() ?? start;
          // the size the picture has at the end, before it is turned
          final end = turn ? Size(scr.height, scr.width) : scr;
          final sz = Size.lerp(from.size, end, t)!;
          final ctr = Offset.lerp(from.center, Offset(scr.width / 2, scr.height / 2), t)!;
          return Stack(children: [
            Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: t))),
            Positioned(
              left: ctr.dx - sz.width / 2,
              top: ctr.dy - sz.height / 2,
              width: sz.width,
              height: sz.height,
              child: Transform.rotate(
                angle: turn ? t * math.pi / 2 : 0,
                // inside the app's own text style, as on the page, so the writing looks the same all the way
                child: Material(
                  type: MaterialType.transparency,
                  child: ClipRRect(borderRadius: BorderRadius.circular(14 * (1 - t)), child: const WatchStage(full: true)),
                ),
              ),
            ),
          ]);
        },
      );
    },
  ));
}

class _WatchFull extends StatefulWidget {
  const _WatchFull();
  @override
  State<_WatchFull> createState() => _WatchFullState();
}

class _WatchFullState extends State<_WatchFull> {
  /// The pane at the side of the whole screen: 'tafsir' or 'settings'.
  String? _side;

  /// On a phone the whole screen really turns on its side, as in YouTube, so the phone itself knows
  /// it is sideways: the notices come down from the top of the turned screen and the line at its bottom
  /// leaves the app. The iPad stays upright (it is kept upright for the whole app), and there the
  /// picture alone is turned as before.
  bool _turnsScreen = false;

  /// As the app was before this page: free to follow the phone wherever its settings allow.
  static void _release() => SystemChrome.setPreferredOrientations(const []);

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // this page comes into being when its way in has ended (the picture grows and turns first),
    // so the screen turns only after that, and nothing jumps on the way
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final v = View.of(context);
      final shortest = (v.physicalSize / v.devicePixelRatio).shortestSide;
      if (shortest >= 600) return;
      _turnsScreen = true;
      SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeRight, DeviceOrientation.landscapeLeft]);
      // upright again as soon as the way back begins, so the page returns standing
      ModalRoute.of(context)?.animation?.addStatusListener((st) {
        if (st == AnimationStatus.reverse && _turnsScreen) _release();
      });
    });
  }

  @override
  void dispose() {
    if (_turnsScreen) _release();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    keepBarAway(context);
    final a = AudioCtl.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          // the grip, and under it the way down, the two faces of the player, and the stop
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 250) Navigator.of(context).maybePop();
            },
            child: Column(children: [
              Container(
                width: 38,
                height: 5,
                margin: const EdgeInsets.only(top: 6, bottom: 8),
                decoration: BoxDecoration(color: ink.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(3)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Row(children: [
                  GlassCircle(CupertinoIcons.chevron_down, size: kTopH, tip: tr('إغلاق'), onTap: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: 230,
                        child: LensTabs(
                          items: [(null, tr('استماع')), (null, tr('مشاهدة'))],
                          selected: tab,
                          onChanged: (i) {
                            setState(() => tab = i);
                            _armPip();
                            if (i == 1) _firstTime();
                          },
                        ),
                      ),
                    ),
                  ),
                  GlassCircle(CupertinoIcons.stop_fill, size: kTopH, color: const Color(0xFFFF3B30), tip: tr('إيقاف'), onTap: () {
                    a.stop();
                    Navigator.of(context).maybePop();
                  }),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: tab == 0 ? _Listen(key: const ValueKey('l'), onWatch: () {
                    setState(() => tab = 1);
                    _armPip();
                  }) : _Watch(key: const ValueKey('w'), stageKey: _stageKey, onSnap: _snap),
                ),
              ),
              // what scrolls up fades softly into the buttons above it, with no line between
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 26,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Theme.of(context).scaffoldBackgroundColor,
                          Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Scrub extends StatelessWidget {
  final bool slim;
  const _Scrub({this.slim = false});
  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final acc = brownOf(context);
    final soft = softInk(context);
    return StreamBuilder<Duration>(
      stream: a.player.positionStream,
      builder: (context, snap) {
        final pos = snap.data ?? Duration.zero;
        final dur = a.player.duration ?? Duration.zero;
        final max = dur.inMilliseconds <= 0 ? 1.0 : dur.inMilliseconds.toDouble();
        final v = pos.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
        final bar = SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: slim ? 4 : 6,
            activeTrackColor: acc,
            inactiveTrackColor: acc.withValues(alpha: 0.16),
            thumbColor: Colors.white,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: slim ? 7 : 9, elevation: 2),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(min: 0, max: max, value: v, onChanged: (x) => a.player.seek(Duration(milliseconds: x.round()))),
        );
        final t = TextStyle(fontSize: 12, color: soft, fontFeatures: const [ui.FontFeature.tabularFigures()]);
        if (slim) {
          return Row(children: [
            SizedBox(width: 40, child: Text(_mmss(pos), style: t)),
            Expanded(child: bar),
            SizedBox(width: 48, child: Text(dur == Duration.zero ? '' : '-${_mmss(dur - pos)}', textAlign: TextAlign.end, style: t)),
          ]);
        }
        return Column(children: [
          bar,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Text(_mmss(pos), style: t),
              const Spacer(),
              Text(dur == Duration.zero ? '' : '-${_mmss(dur - pos)}', style: t),
            ]),
          ),
        ]);
      },
    );
  }
}

class _Listen extends StatelessWidget {
  final VoidCallback onWatch;
  const _Listen({super.key, required this.onWatch});

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final st = AppSettings.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final r = a.playingReciter ?? Reciters.I.current;
    final s = _nowSurah();
    final g = a.currentG;
    final big = a.customTitle ?? (s != null ? surahName(s) : r.name);
    final line = a.customTitle != null
        ? (a.customSub ?? '')
        : [if (g != null) '${tr('الآية')} ${ar(q.ayahs[g].a)}', if (g != null) '${tr('الصفحة')} ${ar(q.ayahs[g].page)}'].join('  ·  ');
    final repeating = a.looping || st.repeatAyah > 1 || st.repeatRange > 1;
    final dl = s == null ? null : a.downloads['${r.id}|$s'];
    final have = s != null && a.customTitle == null && a.isSurahDownloaded(r, s);

    Widget round(IconData i, VoidCallback f, {double size = 26, String? tip}) => Tooltip(
          message: tr(tip ?? ''),
          child: InkResponse(
            radius: 28,
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: SizedBox(width: 44, height: 56, child: Icon(i, size: size, color: ink)),
          ),
        );

    void skip(int secs) {
      final d = a.player.duration;
      var to = a.player.position + Duration(seconds: secs);
      if (to < Duration.zero) to = Duration.zero;
      if (d != null && to > d) to = d;
      a.player.seek(to);
    }

    Widget cell(IconData i, String label, VoidCallback f, {bool on = false, String? big}) => Expanded(
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  height: 26,
                  child: Center(
                    child: big != null
                        ? Text(big, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: on ? acc : ink))
                        : Icon(i, size: 22, color: on ? acc : ink),
                  ),
                ),
                const SizedBox(height: 5),
                Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: on ? acc : soft, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    final hair = Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 14), color: ink.withValues(alpha: 0.09));
    final vhair = Container(width: 0.6, height: 34, color: ink.withValues(alpha: 0.09));

    return ListView(
      padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.paddingOf(context).bottom + 28),
      children: [
        const SizedBox(height: 10),
        Text(big, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ink, height: 1.35)),
        const SizedBox(height: 4),
        // the reciter's name opens the reciters, as it does wherever it is shown
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: a.customTitle != null ? null : () => showReciterSheet(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(a.customTitle != null ? '' : r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: acc, fontWeight: FontWeight.w700))),
                if (a.customTitle == null) ...[const SizedBox(width: 3), Icon(CupertinoIcons.chevron_down, size: 12, color: acc)],
              ]),
            ),
          ),
        ),
        if (line.isNotEmpty) Text(line, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft)),
        const SizedBox(height: 22),
        const _Scrub(),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          round(CupertinoIcons.goforward_10, () => skip(-10), size: 23, tip: 'ارجع 10 ثوان'),
          round(CupertinoIcons.forward_end_fill, () => _stepSurah(-1), size: 21, tip: 'السورة السابقة'),
          round(CupertinoIcons.forward_fill, a.previous, size: 27, tip: 'الآية السابقة'),
          Pulse(
            low: 0.92,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                a.toggle();
              },
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: acc,
                  boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.30), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 32, color: dark ? const Color(0xFF1B1408) : Colors.white),
              ),
            ),
          ),
          round(CupertinoIcons.backward_fill, a.next, size: 27, tip: 'الآية التالية'),
          round(CupertinoIcons.backward_end_fill, () => _stepSurah(1), size: 21, tip: 'السورة التالية'),
          round(CupertinoIcons.gobackward_10, () => skip(10), size: 23, tip: 'تقدّم 10 ثوان'),
        ]),
        const SizedBox(height: 22),
        // the controls: one pane of glass, not a box for each
        Glass(
          radius: 26,
          lifted: false,
          child: Column(children: [
            Row(children: [
              cell(CupertinoIcons.repeat, 'تكرار', () => showRepeatSheet(context), on: repeating),
              vhair,
              cell(CupertinoIcons.speedometer, 'السرعة', _cycleSpeed, big: _speedLabel(), on: st.speed != 1.0),
              vhair,
              cell(a.sleepAt != null ? CupertinoIcons.moon_zzz_fill : CupertinoIcons.moon_zzz, 'مؤقت النوم', () => _sleepSheet(context), on: a.sleepAt != null),
              vhair,
              cell(have ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.arrow_down_circle, dl != null ? '${(dl * 100).round()}٪' : (have ? 'في جهازك' : 'تنزيل'), () {
                if (s == null || a.customTitle != null) return;
                if (have) {
                  toast(context, tr('هذه السورة محفوظة في جهازك'));
                } else if (dl == null) {
                  a.downloadSurah(r, s);
                }
              }, on: have || dl != null),
            ]),
            hair,
            Row(children: [
              cell(Icons.smart_display_rounded, 'المشاهدة', onWatch),
              vhair,
              cell(Icons.chrome_reader_mode_rounded, 'متابعة الصفحة', () => st.followAudio = !st.followAudio, on: st.followAudio),
              vhair,
              cell(CupertinoIcons.car_detailed, 'وضع السيارة', () => openCarMode(context)),
              vhair,
              cell(Icons.mic_external_on_rounded, 'القارئ', () => showReciterSheet(context)),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        GroupCard(title: tr('خيارات التلاوة'), children: [
          if (a.customTitle == null)
            GroupTile(icon: Sf.record_voice_over_rounded, color: acc, title: tr('القارئ'), subtitle: r.name, onTap: () => showReciterSheet(context)),
          GroupTile(
            icon: Sf.playlist_play_rounded,
            color: acc,
            title: tr('عند الانتهاء أكمل التلاوة'),
            subtitle: tr('ينتقل إلى السورة التالية بالقارئ نفسه'),
            trailing: Switch(value: st.continueNext, onChanged: (v) => st.continueNext = v),
          ),
        ]),
      ],
    );
  }
}

Future<void> _sleepSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.paddingOf(ctx).bottom + 12),
        child: Glass(
          radius: 28,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: ListenableBuilder(
              listenable: AudioCtl.I,
              builder: (c, _) {
                final at = AudioCtl.I.sleepAt;
                final left = at == null ? 0 : at.difference(DateTime.now()).inMinutes + 1;
                return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('مؤقّت النوم'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(at == null ? tr('تتوقف التلاوة وحدها بعد المدة التي تختارها.') : 'تتوقف التلاوة بعد ${ar(left)} دقيقة', style: TextStyle(color: softInk(c), fontSize: 13.5)),
                  const SizedBox(height: 12),
                  Pills<int>(
                    values: const [0, 10, 15, 30, 45, 60],
                    selected: at == null ? 0 : -1,
                    label: (m) => m == 0 ? 'بلا مؤقّت' : '${ar(m)} دقيقة',
                    onChanged: (m) {
                      AudioCtl.I.setSleep(m);
                      Navigator.of(ctx).maybePop();
                    },
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );

class _Watch extends StatelessWidget {
  final GlobalKey stageKey;
  final VoidCallback onSnap;
  const _Watch({super.key, required this.stageKey, required this.onSnap});

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final st = AppSettings.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final r = a.playingReciter ?? Reciters.I.current;
    final s = _nowSurah();
    final g = a.currentG;
    final wide = MediaQuery.sizeOf(context).width > 700;
    final precise = WordTiming.I.has(r);
    final pageMode = st.numOf('wMode') == 1;

    final next = <int>[];
    if (s != null && a.customTitle == null) {
      for (var n = s + 1; n <= 114 && next.isEmpty; n++) {
        if (r.hasSurah(n)) next.add(n);
      }
    }


    // the writing on the tiles of the looks: the ayah now recited (the part of it the stage shows), else
    // ﴿إِنَّ هَٰذَا الْقُرْآنَ يَهْدِي لِلَّتِي هِيَ أَقْوَمُ﴾ — in the stage's own letters, colours and sizes, a small stage
    final cardG = g ?? q.gOf(17, 9);
    final cardChunk = g != null ? watchChunkNow(g) : 0;
    final cardFont = st.numOf('wFont', 0).clamp(0, 2).toInt();

    // a small wide screen in a look: the tiles of the ready looks and of what comes next
    Widget screen(WatchBg bg, Widget child, {double radius = 12}) => ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: AspectRatio(aspectRatio: 16 / 9, child: Stack(fit: StackFit.expand, children: [BgView(bg, still: true), child])),
        );
    Widget surahMark(int n, double size, Color tint) => AppFonts.surahNames
        ? Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
            Text(String.fromCharCode(0xE000), textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: tint, height: 1.1)),
            Text(String.fromCharCode(0xE000 + int.parse(n.toString(), radix: 16)),
                textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: tint, height: 1.1)),
          ])
        : Text('سورة ${surahName(n)}', style: TextStyle(color: tint, fontSize: size * 0.6, fontWeight: FontWeight.w700));

    final stage = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 900 : double.infinity),
        // wide like a video, edge to edge; the page of the mushaf keeps its own tall shape
        // one size always, like a video: changing how the ayahs are shown never makes the page jump
        child: AspectRatio(aspectRatio: 16 / 9, child: _StageBox(stageKey: stageKey)),
      ),
    );

    final rest = <Widget>[
      const SizedBox(height: 2),
      const _Scrub(slim: true),
      const SizedBox(height: 4),
      // what is playing, as a video's title, with its two actions beside it
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.customTitle ?? (s != null ? '${tr('سورة')} ${surahName(s)}' : r.name),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: a.customTitle != null ? null : () => showReciterSheet(context),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text([if (a.customTitle == null) r.name, if (g != null) '${tr('الآية')} ${ar(q.ayahs[g].a)}'].join('  ·  '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: acc, fontWeight: FontWeight.w700)),
                ),
                if (a.customTitle == null) ...[const SizedBox(width: 3), Icon(CupertinoIcons.chevron_down, size: 11, color: acc)],
              ]),
            ),
          ]),
        ),
        GlassCircle(CupertinoIcons.square_arrow_up, size: 40, tip: tr('شارك الآية صورة'), onTap: onSnap),
        const SizedBox(width: 8),
        // a small window that stays showing the ayahs over the rest of the app
        GlassCircle(CupertinoIcons.rectangle_on_rectangle, size: 40, tip: tr('نافذة عائمة'), onTap: () {
          final nav = Navigator.of(context);
          nav.maybePop();
          FloatingWatch.show(nav.context);
        }),
        const SizedBox(width: 8),
        GlassCircle(CupertinoIcons.fullscreen, size: 40, tip: tr('الشاشة الكاملة'), onTap: () => openWatchFull(context, from: stageKey)),
      ]),
      const SizedBox(height: 6),
      // the same row of controls as on «استماع», button for button, so the two faces of the player match
      Builder(builder: (context) {
        void skip(int secs) {
          final d = a.player.duration;
          var to = a.player.position + Duration(seconds: secs);
          if (to < Duration.zero) to = Duration.zero;
          if (d != null && to > d) to = d;
          a.player.seek(to);
        }

        Widget round(IconData i, VoidCallback f, {double size = 26, String? tip}) => Tooltip(
              message: tr(tip ?? ''),
              child: InkResponse(
                radius: 28,
                onTap: () {
                  HapticFeedback.selectionClick();
                  f();
                },
                child: SizedBox(width: 44, height: 56, child: Icon(i, size: size, color: ink)),
              ),
            );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            round(CupertinoIcons.goforward_10, () => skip(-10), size: 23, tip: 'ارجع 10 ثوان'),
            round(CupertinoIcons.forward_end_fill, () => _stepSurah(-1), size: 21, tip: 'السورة السابقة'),
            round(CupertinoIcons.forward_fill, a.previous, size: 27, tip: 'الآية السابقة'),
            Pulse(
              low: 0.92,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  a.toggle();
                },
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: acc,
                    boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.30), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 32, color: dark ? const Color(0xFF1B1408) : Colors.white),
                ),
              ),
            ),
            round(CupertinoIcons.backward_fill, a.next, size: 27, tip: 'الآية التالية'),
            round(CupertinoIcons.backward_end_fill, () => _stepSurah(1), size: 21, tip: 'السورة التالية'),
            round(CupertinoIcons.gobackward_10, () => skip(10), size: 23, tip: 'تقدّم 10 ثوان'),
          ]),
        );
      }),
      const SizedBox(height: 16),
      // «القرآن كروما» in the middle of the page: its own mark and its own two-coloured name; it opens
      // on the surah and ayah being shown, as a thing of its own (the background here is not carried over)
      if (a.customTitle == null && (g != null || s != null))
        Center(
          child: Pulse(
            low: 0.95,
            child: Glass(
              radius: 26,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  openChroma(context, surah: g != null ? q.ayahs[g].s : s, ayah: g != null ? q.ayahs[g].a : null);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 20, 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Stack(alignment: Alignment.center, children: [
                        Image.asset('assets/images/chroma_frame.png', height: 40, filterQuality: FilterQuality.medium),
                        Image.asset('assets/images/chroma_play.png', height: 40, color: acc, filterQuality: FilterQuality.medium),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    const ChromaName(size: 19),
                  ]),
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 18),
      // the backgrounds in one row that slides sideways: the next one shows half at the edge, so it is
      // plain there are more; the three lines open all of them
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(tr('النماذج'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink))),
          Pulse(
            low: 0.9,
            child: GlassCircle(CupertinoIcons.line_horizontal_3, size: 38, tip: 'كل الخلفيات', onTap: () => showWatchSetup(context, only: 2)),
          ),
        ]),
      ),
      ListenableBuilder(
        listenable: WatchBgs.I,
        builder: (context, _) {
          final bgs = WatchBgs.I.all;
          final chosen = WatchBgs.I.current.id;
          return SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsetsDirectional.only(end: 4),
              itemCount: bgs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final b = bgs[i];
                final on = b.id == chosen;
                return Pulse(
                  low: 0.95,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      WatchBgs.I.choose(b);
                    },
                    onLongPress: () {
                      HapticFeedback.mediumImpact();
                      WatchBgs.I.togglePin(b);
                    },
                    child: SizedBox(
                      width: 150,
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: on ? acc : Colors.transparent, width: 2.5)),
                          child: screen(
                              b,
                              // a soft dark veil, so every picture sits quietly behind the writing
                              DecoratedBox(
                                decoration: BoxDecoration(color: Colors.black.withValues(alpha: b.light ? 0.10 : 0.28)),
                                child: Stack(fit: StackFit.expand, children: [
                                  // the ayah being recited, so each look is seen with it; else one fixed ayah on all
                                  LayoutBuilder(builder: (context, c) {
                                    final w = c.maxWidth, h = c.maxHeight;
                                    return Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: SizedBox(
                                          width: w * 0.88,
                                          child: MushafAyah(cardG,
                                              stageU: math.min(w, h * 1.5) * st.numOf('wSize', 100).clamp(70, 140) / 100.0,
                                              ink: b.light ? const Color(0xFF1C1810) : Colors.white,
                                              dark: !b.light,
                                              tajweed: cardFont == 0,
                                              plain: cardFont == 2,
                                              chunk: cardChunk),
                                        ),
                                      ),
                                    );
                                  }),
                                  if (WatchBgs.I.isPinned(b)) PositionedDirectional(top: 5, start: 5, child: _PinMark()),
                                ]),
                              ),
                              radius: 11),
                        ),
                        const SizedBox(height: 4),
                        Text(tr(b.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? acc : soft)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
      const SizedBox(height: 14),
      GroupCard(title: tr('شكل العرض'), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Seg<int>(
            values: const [0, 1],
            selected: st.numOf('wMode').clamp(0, 1).toInt(),
            label: (v) => v == 0 ? 'آية آية' : 'صفحة المصحف',
            onChanged: (v) => st.setNum('wMode', v),
          ),
        ),
        // the page of the mushaf: rising with the voice (the default) or standing and turning
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: !pageMode
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Seg<int>(
                    values: const [1, 0],
                    selected: st.numOf('wFlow', 1) == 1 ? 1 : 0,
                    label: (v) => v == 1 ? 'متحرّكة مع الصوت' : 'ثابتة تتقلّب',
                    onChanged: (v) => st.setNum('wFlow', v),
                  ),
                ),
        ),
        // the three choices side by side, each showing what is chosen now; one touch opens its sheet
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          child: Row(children: [
            for (final t in [
              (CupertinoIcons.photo, accentOf(false), 'الخلفية', tr(WatchBgs.I.current.name), 2),
              (CupertinoIcons.text_quote, const Color(0xFF007AFF), 'تحت الآية', watchSubTitle(st.textOf('wSub')), 0),
              (CupertinoIcons.textformat, const Color(0xFFFF9500), 'الخط', tr(kWatchFontsShort[st.numOf('wFont').clamp(0, 2).toInt()]), 1),
            ]) ...[
              if (t.$5 != 2) const SizedBox(width: 8),
              Expanded(
                child: Pulse(
                  low: 0.95,
                  child: Material(
                    color: ink.withValues(alpha: dark ? 0.08 : 0.04),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => showWatchSetup(context, only: t.$5),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                        child: Column(children: [
                          IconSquare(t.$1, t.$2),
                          const SizedBox(height: 7),
                          Text(tr(t.$3), maxLines: 1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: ink)),
                          const SizedBox(height: 1),
                          Text(t.$4, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
          child: Row(children: [
            const IconSquare(CupertinoIcons.textformat_size, Color(0xFFAF52DE)),
            const SizedBox(width: 14),
            Text(tr('حجم الكتابة'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
            Expanded(
              child: Slider(min: 70, max: 140, divisions: 14, value: st.numOf('wSize', 100).clamp(70, 140).toDouble(), onChanged: (v) => st.setNum('wSize', v.round())),
            ),
          ]),
        ),
        GroupTile(
          icon: CupertinoIcons.waveform,
          color: const Color(0xFFFF2D55),
          title: tr('إضاءة الكلمة مع القارئ'),
          subtitle: tr(precise ? 'بتوقيت «القرآن كروما» الدقيق لهذا القارئ' : 'تقريبية لهذا القارئ؛ الدقيقة لقرّاء «القرآن كروما»'),
          trailing: Switch(value: st.numOf('wGlow', 1) == 1, onChanged: (v) => st.setNum('wGlow', v ? 1 : 0)),
        ),
      ]),
      if (a.customTitle == null && s != null && g == null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(tr('هذه التلاوة متصلة بلا توقيت للآيات، فتُعرض السورة باسمها. اختر قارئًا بتلاوة مرتبة بالآيات لتُعرض الآية مع صوته.'),
              textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 12.5, height: 1.6)),
        ),
      if (next.isNotEmpty || (s != null && a.customTitle == null)) ...[
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
          child: Text(tr('التالي'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
        ),
      ],
    ];

    // the surahs are rows of this one list, not a list inside it: the page scrolls as one, light and
    // smooth. First those after the one playing, then, from the start of the mushaf, those before it.
    final railOn = next.isNotEmpty || (s != null && a.customTitle == null);
    final now = s ?? 0;
    final after = railOn ? [for (var n = now + 1; n <= 114; n++) n] : const <int>[];
    final before = railOn ? [for (var n = 1; n < now; n++) n] : const <int>[];
    final nextN = after.firstWhere((n) => r.hasSurah(n), orElse: () => -1);
    final head = [stage, for (final w in rest) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: w)];
    final fromStart = after.isNotEmpty && before.isNotEmpty;
    final count = head.length + after.length + (fromStart ? 1 : 0) + before.length;
    return ListenableBuilder(
      listenable: Listenable.merge([WatchBgs.I, SurahDur.I]),
      builder: (context, _) {
        final real = WatchBgs.I.library;
        return ListView.builder(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 28),
          itemCount: count,
          itemBuilder: (context, i) {
            if (i < head.length) return head[i];
            var j = i - head.length;
            int n;
            if (j < after.length) {
              n = after[j];
            } else {
              j -= after.length;
              if (fromStart && j == 0) {
                return Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 22, 14, 6),
                  child: Text(tr('من أول المصحف'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
                );
              }
              n = before[j - (fromStart ? 1 : 0)];
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: RepaintBoundary(
                child: _RailRow(
                  n: n,
                  reciter: r,
                  isNext: n == nextN,
                  first: n == after.firstOrNull || n == before.firstOrNull,
                  real: real,
                  screen: screen,
                  surahMark: surahMark,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// One surah of the reciter on the watch page: its own picture or moving scene with the surah's name
/// written on it, its length in the corner as a video's, and the number of its ayahs above that.
/// A surah the reciter has not recorded shows faint; a touch on it says so.
class _RailRow extends StatelessWidget {
  final int n;
  final Reciter reciter;
  final bool isNext, first;
  final List<WatchBg> real;
  final Widget Function(WatchBg bg, Widget child, {double radius}) screen;
  final Widget Function(int n, double size, Color tint) surahMark;
  const _RailRow({required this.n, required this.reciter, required this.isNext, required this.first, required this.real, required this.screen, required this.surahMark});

  /// A real picture or moving scene for each surah, never the same one twice in a row.
  WatchBg _bgFor(int n) {
    if (real.isEmpty) return kScenes[n % kScenes.length];
    return real[(n * 5) % real.length];
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final acc = brownOf(context);
    final has = reciter.hasSurah(n);
    final bg = isNext ? WatchBgs.I.current : _bgFor(n);
    final tint = bg.light ? const Color(0xFF1C1810) : Colors.white;
    final secs = has ? SurahDur.I.of(reciter, n) : null;
    Widget chip(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
          decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(7)),
          child: Text(tr(t), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: dark ? const Color(0xFF1B1408) : Colors.white)),
        );
    Widget badge(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: BorderRadius.circular(6)),
          child: Text(t, style: const TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w700, height: 1.35)),
        );
    return SizedBox(
      height: 112,
      child: Opacity(
        opacity: has ? 1 : 0.45,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (!has) {
              showNoSurahNotice(context);
              return;
            }
            HapticFeedback.selectionClick();
            if (!isNext) WatchBgs.I.choose(bg);
            a.playSurah(n, reciter: a.playingReciter);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: ink.withValues(alpha: 0.07)))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 164,
                child: screen(
                    bg,
                    Stack(fit: StackFit.expand, children: [
                      ColoredBox(color: Colors.black.withValues(alpha: bg.light ? 0.06 : 0.22)),
                      Center(child: FittedBox(child: Padding(padding: const EdgeInsets.all(10), child: surahMark(n, 30, tint)))),
                      if (isNext) PositionedDirectional(top: 6, start: 6, child: chip('التالي')),
                      // the length of the recitation, where a video shows its own, and the ayahs above it
                      PositionedDirectional(
                        bottom: 6,
                        end: 6,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                          badge('${ar(q.surahCount[n])} ${tr('آية')}'),
                          if (secs != null) ...[const SizedBox(height: 3), badge(durLabel(secs))],
                        ]),
                      ),
                      if (!has)
                        const Center(child: Icon(Sf.volume_off_rounded, color: Colors.white, size: 26)),
                    ]),
                    radius: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(surahName(n), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink, height: 1.4)),
                  Text(reciter.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: soft, height: 1.5)),
                  const SizedBox(height: 3),
                  Text(!has ? tr('غير متوفرة بصوت هذا القارئ') : isNext ? tr('السورة التالية · القارئ نفسه') : tr(bg.name),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: has ? acc : soft, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The stage on the page: one touch shows the controls over it for a moment, two open the whole screen.
class _StageBox extends StatefulWidget {
  final GlobalKey stageKey;
  const _StageBox({required this.stageKey});
  @override
  State<_StageBox> createState() => _StageBoxState();
}

class _StageBoxState extends State<_StageBox> {
  @override
  Widget build(BuildContext context) {
    // the buttons over the video, as the phone's video players have them
    return StageOverlay(
      full: false,
      locked: stageLocked,
      stage: RepaintBoundary(key: widget.stageKey, child: const WatchStage()),
      onDown: () => Navigator.of(context).maybePop(),
      onExpand: () => openWatchFull(context, from: widget.stageKey),
      onSettings: () => showStageSettings(context, onLock: () => stageLocked.value = true),
      onTafsir: () {
        // the tafsir comes up under the video, which stays above it showing
        final box = context.findRenderObject();
        var top = MediaQuery.sizeOf(context).height * 0.35;
        if (box is RenderBox && box.attached) top = box.localToGlobal(Offset(0, box.size.height)).dy;
        showStageTafsir(context, top: top);
      },
    );
  }
}

/// «المشاهدة» on the whole screen. A phone held upright shows it turned, to be laid on its side.
/// Given the stage it was opened from, the picture grows out of it and turns, still moving all the
/// while, and goes back into it the same way when closed.
Future<void> openWatchFull(BuildContext context, {GlobalKey? from}) {
  HapticFeedback.selectionClick();
  Rect? src() {
    final box = from?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  final start = src();
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: Duration(milliseconds: start == null ? 280 : 520),
    reverseTransitionDuration: Duration(milliseconds: start == null ? 240 : 460),
    pageBuilder: (_, __, ___) => const _WatchFull(),
    transitionsBuilder: (context, anim, __, child) {
      if (start == null) return FadeTransition(opacity: anim, child: child);
      return AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          if (anim.status == AnimationStatus.completed) return child;
          final t = Curves.easeInOutCubic.transform(anim.value);
          final scr = MediaQuery.sizeOf(context);
          final turn = scr.height > scr.width;
          final from = src() ?? start;
          // the size the picture has at the end, before it is turned
          final end = turn ? Size(scr.height, scr.width) : scr;
          final sz = Size.lerp(from.size, end, t)!;
          final ctr = Offset.lerp(from.center, Offset(scr.width / 2, scr.height / 2), t)!;
          return Stack(children: [
            Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: t))),
            Positioned(
              left: ctr.dx - sz.width / 2,
              top: ctr.dy - sz.height / 2,
              width: sz.width,
              height: sz.height,
              child: Transform.rotate(
                angle: turn ? t * math.pi / 2 : 0,
                // inside the app's own text style, as on the page, so the writing looks the same all the way
                child: Material(
                  type: MaterialType.transparency,
                  child: ClipRRect(borderRadius: BorderRadius.circular(14 * (1 - t)), child: const WatchStage(full: true)),
                ),
              ),
            ),
          ]);
        },
      );
    },
  ));
}

class _WatchFull extends StatefulWidget {
  const _WatchFull();
  @override
  State<_WatchFull> createState() => _WatchFullState();
}

class _WatchFullState extends State<_WatchFull> {
  /// The pane at the side of the whole screen: 'tafsir' or 'settings'.
  String? _side;

  /// On a phone the whole screen really turns on its side, as in YouTube, so the phone itself knows
  /// it is sideways: the notices come down from the top of the turned screen and the line at its bottom
  /// leaves the app. The iPad stays upright (it is kept upright for the whole app), and there the
  /// picture alone is turned as before.
  bool _turnsScreen = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final v = View.of(context);
      final shortest = (v.physicalSize / v.devicePixelRatio).shortestSide;
      if (shortest >= 600) return;
      _turnsScreen = true;
      SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeRight, DeviceOrientation.landscapeLeft]);
      // upright again as soon as the way back begins, so the page returns standing
      ModalRoute.of(context)?.animation?.addStatusListener((st) {
        if (st == AnimationStatus.reverse) SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
      });
    });
  }

  @override
  void dispose() {
    if (_turnsScreen) SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    keepBarAway(context);
    final size = MediaQuery.sizeOf(context);
    final turn = size.height > size.width;
    final body = LayoutBuilder(builder: (context, c) {
      final paneW = (c.maxWidth * 0.42).clamp(300.0, 460.0);
      return Stack(fit: StackFit.expand, children: [
        StageOverlay(
          full: true,
          locked: stageLocked,
          stage: const WatchStage(full: true),
          onDown: () => Navigator.of(context).maybePop(),
          onExpand: () => Navigator.of(context).maybePop(),
          onSettings: () => setState(() => _side = 'settings'),
          onTafsir: () => setState(() => _side = 'tafsir'),
        ),
        // the settings or the tafsir, in a pane of glass at the side, the video going on beside it
        AnimatedPositionedDirectional(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          top: 10,
          bottom: 2,
          end: _side == null ? -paneW - 20 : 6,
          width: paneW,
          child: _side == null
              ? const SizedBox.shrink()
              : Theme(
                  data: Theme.of(context),
                  child: GlassSheet(
                    child: _side == 'settings'
                        ? SingleChildScrollView(
                            child: StageSettingsList(
                              inPlace: true,
                              onLock: () => stageLocked.value = true,
                              onClose: () => setState(() => _side = null),
                            ),
                          )
                        : StageTafsirPanel(onClose: () => setState(() => _side = null)),
                  ),
                ),
        ),
      ]);
    });
    return Scaffold(
      backgroundColor: Colors.black,
      body: turn ? RotatedBox(quarterTurns: 1, child: body) : body,
    );
  }
}

/// How «المشاهدة» looks: what is under the ayah, the letters, the background.
/// Shown whole the first time; later one part alone when its button is touched.
Future<void> showWatchSetup(BuildContext context, {int? only}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _WatchSetup(only: only),
    ).whenComplete(() {
      if (only == null) AppSettings.I.setNum('wSetup', 1);
    });

class _WatchSetup extends StatefulWidget {
  final int? only;
  const _WatchSetup({this.only});
  @override
  State<_WatchSetup> createState() => _WatchSetupState();
}

class _WatchSetupState extends State<_WatchSetup> {
  late int step = widget.only ?? 0;

  @override
  void initState() {
    super.initState();
    WatchBgs.I.load();
    WatchBgs.I.addListener(_on);
    AppSettings.I.addListener(_on);
  }

  @override
  void dispose() {
    WatchBgs.I.removeListener(_on);
    AppSettings.I.removeListener(_on);
    super.dispose();
  }

  void _on() {
    if (mounted) setState(() {});
  }

  Widget _choice(String label, bool on, VoidCallback f, {String? sub}) {
    final acc = brownOf(context);
    final ink = isDark(context) ? Colors.white : const Color(0xFF1C1810);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        f();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
              if (sub != null) Text(sub, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
          Icon(on ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.circle, size: 22, color: on ? acc : ink.withValues(alpha: 0.25)),
        ]),
      ),
    );
  }

  Widget _list(List<Widget> rows) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1C1810);
    return Glass(
      radius: 22,
      lifted: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Container(height: 0.6, margin: const EdgeInsetsDirectional.only(start: 16), color: ink.withValues(alpha: 0.09)),
          rows[i],
        ],
      ]),
    );
  }

  Widget _subs() {
    final cur = AppSettings.I.textOf('wSub');
    final col = AppSettings.I.numOf('wSubC').toInt();
    final acc = brownOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // the colour of what is written under the ayah: a row of round swatches above the choices
      if (cur.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
          child: Text(tr('لون الكتابة تحت الآية'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: softInk(context))),
        ),
        SizedBox(
          height: 66,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final c in kWatchSubColors)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    AppSettings.I.setNum('wSubC', c.$2);
                    setState(() {});
                  },
                  child: Column(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 38,
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: col == c.$2 ? acc : Colors.transparent, width: 2.2)),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.$2 == 0 ? Colors.white : Color(c.$2),
                          border: Border.all(color: Colors.black.withValues(alpha: 0.12)),
                        ),
                        child: c.$2 == 0 ? Center(child: Text('ع', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.black.withValues(alpha: 0.6)))) : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(tr(c.$1), style: TextStyle(fontSize: 11, color: col == c.$2 ? acc : softInk(context), fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
      ],
      _list([
        for (final id in watchSubIds())
          _choice(watchSubTitle(id), cur == id, () => AppSettings.I.setText('wSub', id),
              sub: id.isEmpty ? tr('الآية وحدها') : (id == 'muyassar' ? tr('معنى الآية بعبارة قريبة') : null)),
      ]),
    ]);
  }

  Widget _fonts() {
    final cur = AppSettings.I.numOf('wFont').clamp(0, 2).toInt();
    const subs = ['الحروف ملوّنة بأحكام التجويد، وتُجلب صفحاتها من الشبكة أول مرة', 'خط المصحف كما في الصفحة', 'نصّ يُقرأ على كل جهاز'];
    return _list([for (var i = 0; i < kWatchFonts.length; i++) _choice(tr(kWatchFonts[i]), cur == i, () => AppSettings.I.setNum('wFont', i), sub: tr(subs[i]))]);
  }

  String _bq = '';
  String _bcat = '';

  Widget _bgs() {
    final cur = WatchBgs.I.current;
    final acc = brownOf(context);
    final ink = isDark(context) ? Colors.white : const Color(0xFF1C1810);
    Widget tile(Widget child, {required VoidCallback onTap, VoidCallback? onLong, bool on = false, bool pinned = false, String? label}) => GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onLong,
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: on ? acc : Colors.transparent, width: 2.5)),
              padding: const EdgeInsets.all(2.5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(fit: StackFit.expand, children: [
                    child,
                    if (pinned) PositionedDirectional(top: 5, start: 5, child: _PinMark()),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(label ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: on ? acc : softInk(context), fontWeight: FontWeight.w600)),
          ]),
        );
    final add = ColoredBox(color: ink.withValues(alpha: 0.06), child: Center(child: Icon(CupertinoIcons.add, color: ink.withValues(alpha: 0.7))));
    // the kinds, in the order they are listed
    final all = WatchBgs.I.all;
    final cats = <(String, String)>[('', 'الكل'), ('scene', 'من التطبيق')];
    for (final b in all) {
      if (b.id.startsWith('n:') && !cats.any((c) => c.$1 == b.cat)) cats.add((b.cat, kBgCatNames[b.cat] ?? b.name));
    }
    if (all.any((b) => b.id.startsWith('c:'))) cats.add(('c', 'مضافة للجميع'));
    if (all.any((b) => b.id.startsWith('m:'))) cats.add(('m', 'خلفياتي'));
    bool inCat(WatchBg b) => _bcat.isEmpty
        ? true
        : _bcat == 'scene'
            ? b.kind == 'scene'
            : (_bcat == 'c' || _bcat == 'm')
                ? b.id.startsWith('$_bcat:')
                : b.cat == _bcat;
    final qn = _bq.trim();
    final list = [for (final b in all) if (inCat(b) && (qn.isEmpty || tr(b.name).contains(qn) || b.name.contains(qn))) b];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(
        onChanged: (v) => setState(() => _bq = v),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: tr('ابحث في الخلفيات: ليل، بحر، جبال…'),
          prefixIcon: const Icon(Sf.search_rounded),
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: cats.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final on = _bcat == cats[i].$1;
            return GestureDetector(
              onTap: () => setState(() => _bcat = cats[i].$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? acc : ink.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(17)),
                child: Text(tr(cats[i].$2),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : ink.withValues(alpha: 0.8))),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 6,
        crossAxisSpacing: 8,
        childAspectRatio: 1.26,
        children: [
          for (final b in list)
            tile(BgView(b, still: true),
                on: b.id == cur.id,
                label: tr(b.name),
                onTap: () => WatchBgs.I.choose(b),
                pinned: WatchBgs.I.isPinned(b),
                onLong: b.id.startsWith('m:')
                    ? () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (x) => AlertDialog(
                            title: Text(tr('حذف هذه الخلفية؟')),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
                              TextButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('حذف'))),
                            ],
                          ),
                        );
                        if (ok == true) WatchBgs.I.removeMine(b);
                      }
                    : () {
                        HapticFeedback.mediumImpact();
                        WatchBgs.I.togglePin(b);
                      }),
          if (qn.isEmpty && (_bcat.isEmpty || _bcat == 'm')) ...[
            tile(add, label: tr('صورة من جهازك'), onTap: () => WatchBgs.I.addMine(video: false)),
            tile(add, label: tr('فيديو من جهازك'), onTap: () => WatchBgs.I.addMine(video: true)),
          ],
        ],
      ),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(tr('لا خلفية بهذا الاسم.'), style: TextStyle(color: softInk(context)))),
      const SizedBox(height: 4),
      Row(children: [
        Text(tr('تعتيم الخلفية'), style: TextStyle(fontSize: 13.5, color: softInk(context), fontWeight: FontWeight.w600)),
        Expanded(
          child: Slider(
            min: 0,
            max: 80,
            divisions: 16,
            value: AppSettings.I.numOf('wDim', cur.kind == 'scene' || cur.id.startsWith('n:') ? 0 : 42).clamp(0, 80).toDouble(),
            onChanged: (v) => AppSettings.I.setNum('wDim', v.round()),
          ),
        ),
      ]),
      Text(tr('صور الطبيعة من «ويكيميديا كومنز» (ملك عام)، معتّمة قليلًا ليظهر الخط. واضغط مطوّلًا على خلفية لتثبّتها في الأول، أو لتحذف خلفية أضفتها.'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.6)),
      if (Cloud.I.isDev)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BgNetSearchScreen())),
              icon: const Icon(CupertinoIcons.globe, size: 18),
              label: Text(tr('ابحث عن صور في الإنترنت (للمطوّر)')),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WatchBgDevScreen())),
              icon: const Icon(CupertinoIcons.person_2_fill, size: 18),
              label: Text(tr('خلفيات للجميع (للمطوّر)')),
            ),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final only = widget.only;
    final ink = isDark(context) ? Colors.white : const Color(0xFF1C1810);
    final acc = brownOf(context);
    const titles = ['ما الذي يظهر تحت الآية؟', 'بأي خط تُعرض الآية؟', 'اختر الخلفية'];
    const notes = ['تفسير أو ترجمة باللغة التي تريدها، أو الآية وحدها.', 'تستطيع تغييره متى شئت.', 'مشاهد من التطبيق، أو صورة أو فيديو من جهازك.'];
    final body = step == 0 ? _subs() : (step == 1 ? _fonts() : _bgs());
    final last = only != null || step == 2;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, MediaQuery.paddingOf(context).bottom + 10),
      child: Glass(
        radius: 32,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.82),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 38, height: 5, decoration: BoxDecoration(color: ink.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 12),
              // what is chosen shows at once, above the choices
              if (AudioCtl.I.active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(borderRadius: BorderRadius.circular(20), child: const SizedBox(height: 164, width: double.infinity, child: WatchStage())),
                ),
              if (only == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == step ? 22 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(color: i == step ? acc : ink.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ),
              Text(tr(titles[step]), textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 4),
              Text(tr(notes[step]), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: softInk(context), height: 1.5)),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey(step), child: body)),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                if (only == null && step > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: GlassCircle(Sf.chevron_right_rounded, size: 50, onTap: () => setState(() => step--)),
                  ),
                Expanded(
                  child: Pulse(
                    low: 0.97,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: acc,
                        foregroundColor: isDark(context) ? const Color(0xFF1B1408) : Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, fontFamily: 'Tajawal'),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        if (last) {
                          Navigator.of(context).maybePop();
                        } else {
                          setState(() => step++);
                        }
                      },
                      child: Text(tr(last ? (only == null ? 'ابدأ المشاهدة' : 'تم') : 'التالي')),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// «خانة المطوّر»: the backgrounds of «المشاهدة» that everyone sees.
class WatchBgDevScreen extends StatefulWidget {
  const WatchBgDevScreen({super.key});
  @override
  State<WatchBgDevScreen> createState() => _WatchBgDevScreenState();
}

class _WatchBgDevScreenState extends State<WatchBgDevScreen> {
  bool busy = false;

  Future<String?> _ask(String title, {String hint = ''}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(tr(title)),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: tr(hint))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
          TextButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: Text(tr('تم'))),
        ],
      ),
    );
  }

  Future<void> _addImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, maxHeight: 1400, imageQuality: 72);
    if (x == null || !mounted) return;
    final name = await _ask('اسم الخلفية', hint: 'مثل: المسجد النبوي ليلًا');
    if (name == null || !mounted) return;
    setState(() => busy = true);
    var bytes = await x.readAsBytes();
    if (bytes.length > 700000) {
      // once more, smaller, so it fits where it is kept
      final y = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, maxHeight: 1000, imageQuality: 55);
      if (y != null) bytes = await y.readAsBytes();
    }
    final err = await Cloud.I.wbgAddImage(bytes, name.isEmpty ? 'خلفية' : name);
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, tr(err ?? 'أُضيفت الخلفية للجميع'));
  }

  Future<void> _addVideo() async {
    final url = await _ask('رابط الفيديو المباشر', hint: 'https://…mp4');
    if (url == null || url.isEmpty || !mounted) return;
    final name = await _ask('اسم الخلفية');
    if (name == null || !mounted) return;
    final err = await Cloud.I.wbgAddVideo(url, name.isEmpty ? 'فيديو' : name);
    if (mounted) toast(context, tr(err ?? 'أُضيف الفيديو للجميع'));
  }

  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return ListenableBuilder(
      listenable: Listenable.merge([c, WatchBgs.I]),
      builder: (context, _) {
        final list = c.wbg;
        final ready = {for (final b in WatchBgs.I.shared) b.id: b};
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('خلفيات المشاهدة للجميع'))),
          body: !c.isDev
              ? Center(child: Text(tr('هذه الخانة لحساب المطوّر وحده.')))
              : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
                  Text(tr('ما تضيفه هنا يظهر لكل من يفتح «المشاهدة». الصورة تُرفع من جهازك، والفيديو يُضاف برابطه المباشر ويعيد نفسه بلا صوت.'),
                      style: TextStyle(color: softInk(context), height: 1.7)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: FilledButton.icon(onPressed: busy ? null : _addImage, icon: const Icon(CupertinoIcons.photo, size: 18), label: Text(tr('أضف صورة')))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton.tonalIcon(onPressed: busy ? null : _addVideo, icon: const Icon(CupertinoIcons.film, size: 18), label: Text(tr('أضف فيديو برابط')))),
                  ]),
                  if (busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
                  const SizedBox(height: 14),
                  if (list.isEmpty) Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: Text(tr('لم تُضف خلفيات بعد.'), style: TextStyle(color: softInk(context))))),
                  if (list.isNotEmpty)
                    GroupCard(children: [
                      for (final e in list)
                        ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 54,
                              height: 54,
                              child: ready['c:${e['id']}'] != null ? BgView(ready['c:${e['id']}']!, still: true) : const ColoredBox(color: Colors.black12),
                            ),
                          ),
                          title: Text('${e['n'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(tr(e['t'] == 'vid' ? 'فيديو' : 'صورة')),
                          trailing: IconButton(
                            icon: const Icon(Sf.delete_outline_rounded, color: Color(0xFFFF3B30)),
                            onPressed: () => c.wbgRemove('${e['id']}'),
                          ),
                        ),
                    ]),
                ]),
        );
      },
    );
  }
}


/// The developer's search for pictures on the net: Wikimedia Commons, only what is public domain or CC0.
/// He looks at what he picks before it reaches anyone: a picture is kept for himself, or added for everyone.
class BgNetSearchScreen extends StatefulWidget {
  const BgNetSearchScreen({super.key});
  @override
  State<BgNetSearchScreen> createState() => _BgNetSearchScreenState();
}

class _BgNetSearchScreenState extends State<BgNetSearchScreen> {
  List<(String, String, String)> res = []; // title, small copy, large copy
  bool busy = false;
  String note = '';

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) return;
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final u = Uri.https('commons.wikimedia.org', '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'origin': '*',
        'generator': 'search',
        'gsrnamespace': '6',
        'gsrlimit': '30',
        'gsrsearch': '${q.trim()} filetype:bitmap filew:>1500 haswbstatement:P275=Q6938433|P6216=Q19652',
        'prop': 'imageinfo',
        'iiprop': 'url|size|mime',
        'iiurlwidth': '400',
      });
      final r = await http.get(u, headers: {'Api-User-Agent': 'TibyanQuran/1.0'}).timeout(const Duration(seconds: 25));
      final pages = ((jsonDecode(utf8.decode(r.bodyBytes))['query'] ?? const {})['pages'] ?? const {}) as Map;
      final out = <(String, String, String)>[];
      for (final p in pages.values) {
        final ii = ((p as Map)['imageinfo'] as List?)?.first as Map?;
        if (ii == null || ii['thumburl'] == null) continue;
        final w = (ii['width'] as num?) ?? 0, h = (ii['height'] as num?) ?? 1;
        if (w / h < 1.2) continue;
        final t = '${ii['thumburl']}';
        out.add(('${p['title']}', t, t.replaceFirst(RegExp(r'/\d+px-'), '/1280px-')));
      }
      if (mounted) setState(() => res = out);
      if (out.isEmpty && mounted) setState(() => note = 'لا نتائج. جرّب كلمة إنجليزية مثل: desert night');
    } catch (_) {
      if (mounted) setState(() => note = 'تعذّر البحث. تأكد من الاتصال بالإنترنت.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _take((String, String, String) e) async {
    final all = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(tr('أضف هذه الخلفية')),
        content: Text(tr('انظر إليها جيدًا قبل إضافتها للجميع.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('لي وحدي'))),
          TextButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('للجميع'))),
        ],
      ),
    );
    if (all == null || !mounted) return;
    setState(() => busy = true);
    String msg;
    try {
      var r = await http.get(Uri.parse(e.$3)).timeout(const Duration(seconds: 40));
      if (r.statusCode != 200 || r.bodyBytes.length > 690000) r = await http.get(Uri.parse(e.$3.replaceFirst('/1280px-', '/960px-'))).timeout(const Duration(seconds: 40));
      if (r.statusCode != 200) throw Exception('http');
      final name = e.$1.replaceFirst('File:', '').replaceAll(RegExp(r'\.[A-Za-z]+$'), '');
      final short = name.length > 24 ? name.substring(0, 24) : name;
      if (all) {
        msg = await Cloud.I.wbgAddImage(r.bodyBytes, short) ?? 'أُضيفت الخلفية للجميع';
      } else {
        msg = await WatchBgs.I.addBytes(r.bodyBytes, short) ? 'أُضيفت إلى خلفياتك' : 'تعذّرت الإضافة';
      }
    } catch (_) {
      msg = 'تعذّر جلب الصورة. تأكد من الاتصال بالإنترنت.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, tr(msg));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('صور من الإنترنت'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: TextField(
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(hintText: tr('اكتب بالإنجليزية غالبًا: mountains fog'), prefixIcon: const Icon(Sf.search_rounded)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(tr('من «ويكيميديا كومنز»، وما يظهر هنا ملك عام فقط. قد تظهر صور فيها ذوات أرواح، فاختر ما يصلح.'),
              style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
        ),
        if (busy) const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 0), child: LinearProgressIndicator()),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr(note), style: TextStyle(color: softInk(context)))),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 120),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 16 / 9,
            children: [
              for (final e in res)
                GestureDetector(
                  onTap: busy ? null : () => _take(e),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(e.$2, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black12)),
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}


/// The small mark on a pinned background.
class _PinMark extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
        child: const Icon(CupertinoIcons.pin_fill, size: 12, color: Colors.white),
      );
}
