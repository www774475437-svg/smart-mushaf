import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import '../services/word_timing.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
import 'common.dart';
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
                  btn(CupertinoIcons.tv, () => openNowPlaying(context, watch: true), size: 20, tip: 'المشاهدة'),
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
  }

  @override
  void dispose() {
    AudioCtl.I.removeListener(_on);
    Reciters.I.removeListener(_on);
    AppSettings.I.removeListener(_on);
    super.dispose();
  }

  void _on() {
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
                  GlassCircle(CupertinoIcons.chevron_down, size: 42, tip: tr('إغلاق'), onTap: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: 230,
                        child: LensTabs(
                          items: [(null, tr('استماع')), (null, tr('مشاهدة'))],
                          selected: tab,
                          onChanged: (i) {
                            setState(() => tab = i);
                            if (i == 1) _firstTime();
                          },
                        ),
                      ),
                    ),
                  ),
                  GlassCircle(CupertinoIcons.stop_fill, size: 42, color: const Color(0xFFFF3B30), tip: tr('إيقاف'), onTap: () {
                    a.stop();
                    Navigator.of(context).maybePop();
                  }),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: tab == 0 ? _Listen(key: const ValueKey('l'), onWatch: () => setState(() => tab = 1)) : _Watch(key: const ValueKey('w'), stageKey: _stageKey, onSnap: _snap),
            ),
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
              cell(CupertinoIcons.tv, 'المشاهدة', onWatch),
              vhair,
              cell(st.followAudio ? CupertinoIcons.book_fill : CupertinoIcons.book, 'متابعة الصفحة', () => st.followAudio = !st.followAudio, on: st.followAudio),
              vhair,
              cell(CupertinoIcons.car_detailed, 'وضع السيارة', () => openCarMode(context)),
              vhair,
              cell(CupertinoIcons.waveform_circle, 'القارئ', () => showReciterSheet(context)),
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

    final next = <int>[];
    if (s != null && a.customTitle == null) {
      for (var n = s + 1; n <= 114 && next.length < 8; n++) {
        if (r.hasSurah(n)) next.add(n);
      }
    }

    Widget row(IconData icon, Color tone, String title, String value, VoidCallback onTap) => GroupTile(
          icon: icon,
          color: tone,
          title: tr(title),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 14.5)),
            ),
            const SizedBox(width: 6),
            const FwdIcon(),
          ]),
          onTap: onTap,
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(14, 4, 14, MediaQuery.paddingOf(context).bottom + 28),
      children: [
        // the stage: wide like a video, so laid on its side it fills the screen
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 760 : double.infinity),
            child: AspectRatio(
              aspectRatio: st.numOf('wMode') == 1 && !wide ? 0.8 : 16 / 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: GestureDetector(
                    onDoubleTap: () => openWatchFull(context),
                    child: RepaintBoundary(key: stageKey, child: const WatchStage()),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // what is playing, as the phone's own player names it, with its two actions beside it
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.customTitle ?? (s != null ? '${tr('سورة')} ${surahName(s)}' : r.name),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: a.customTitle != null ? null : () => showReciterSheet(context),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(
                        [if (a.customTitle == null) r.name, if (g != null) '${tr('الآية')} ${ar(q.ayahs[g].a)}'].join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, color: acc, fontWeight: FontWeight.w600)),
                  ),
                  if (a.customTitle == null) ...[const SizedBox(width: 3), Icon(CupertinoIcons.chevron_down, size: 11, color: acc)],
                ]),
              ),
            ]),
          ),
          GlassCircle(CupertinoIcons.square_arrow_up, size: 40, tip: tr('شارك الآية صورة'), onTap: onSnap),
          const SizedBox(width: 8),
          GlassCircle(CupertinoIcons.fullscreen, size: 40, tip: tr('الشاشة الكاملة'), onTap: () => openWatchFull(context)),
        ]),
        const SizedBox(height: 6),
        const _Scrub(),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: tr('السورة السابقة'), onPressed: () => _stepSurah(-1), icon: Icon(CupertinoIcons.forward_end_fill, color: ink, size: 21)),
          const SizedBox(width: 6),
          IconButton(tooltip: tr('الآية السابقة'), onPressed: a.previous, icon: Icon(CupertinoIcons.forward_fill, color: ink, size: 26)),
          const SizedBox(width: 16),
          Pulse(
            low: 0.92,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                a.toggle();
              },
              child: Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: acc,
                  boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 27, color: dark ? const Color(0xFF1B1408) : Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 16),
          IconButton(tooltip: tr('الآية التالية'), onPressed: a.next, icon: Icon(CupertinoIcons.backward_fill, color: ink, size: 26)),
          const SizedBox(width: 6),
          IconButton(tooltip: tr('السورة التالية'), onPressed: () => _stepSurah(1), icon: Icon(CupertinoIcons.backward_end_fill, color: ink, size: 21)),
        ]),
        const SizedBox(height: 14),
        // how it is shown: one tidy group, as the phone's own settings
        GroupCard(title: tr('شكل العرض'), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Seg<int>(
              values: const [0, 1],
              selected: st.numOf('wMode').clamp(0, 1).toInt(),
              label: (v) => v == 0 ? 'الآية وحدها' : 'صفحة المصحف',
              onChanged: (v) => st.setNum('wMode', v),
            ),
          ),
          row(CupertinoIcons.photo, const Color(0xFF34C759), 'الخلفية', tr(WatchBgs.I.current.name), () => showWatchSetup(context, only: 2)),
          row(CupertinoIcons.text_quote, const Color(0xFF007AFF), 'تحت الآية', watchSubTitle(st.textOf('wSub')), () => showWatchSetup(context, only: 0)),
          row(CupertinoIcons.textformat, const Color(0xFFFF9500), 'الخط', tr(kWatchFontsShort[st.numOf('wFont').clamp(0, 2).toInt()]), () => showWatchSetup(context, only: 1)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
            child: Row(children: [
              IconSquare(CupertinoIcons.textformat_size, const Color(0xFFAF52DE)),
              const SizedBox(width: 14),
              Text(tr('حجم الكتابة'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
              Expanded(
                child: Slider(
                  min: 70,
                  max: 140,
                  divisions: 14,
                  value: st.numOf('wSize', 100).clamp(70, 140).toDouble(),
                  onChanged: (v) => st.setNum('wSize', v.round()),
                ),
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
        if (next.isNotEmpty) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, bottom: 10),
            child: Text(tr('التالي'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          ),
          // the next surahs as small screens, each in the look chosen, like the clips of «القرآن كروما»
          SizedBox(
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: next.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final n = next[i];
                final bg = WatchBgs.I.current;
                final tint = bg.light ? const Color(0xFF1C1810) : Colors.white;
                return Pulse(
                  low: 0.96,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      a.playSurah(n, reciter: a.playingReciter);
                    },
                    child: SizedBox(
                      width: 132,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            width: 132,
                            height: 150,
                            child: Stack(fit: StackFit.expand, children: [
                              BgView(bg, still: true),
                              Center(
                                child: AppFonts.surahNames
                                    ? Text(String.fromCharCode(0xE000 + int.parse(n.toString(), radix: 16)),
                                        textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: 40, color: tint, height: 1.1))
                                    : Text(surahName(n), style: TextStyle(color: tint, fontSize: 20, fontWeight: FontWeight.w700)),
                              ),
                              if (i == 0)
                                PositionedDirectional(
                                  top: 8,
                                  start: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(8)),
                                    child: Text(tr('التالي'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: dark ? const Color(0xFF1B1408) : Colors.white)),
                                  ),
                                ),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('${tr('سورة')} ${surahName(n)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: ink)),
                        Text('${ar(q.surahCount[n])} ${tr('آية')}', style: TextStyle(fontSize: 11.5, color: soft)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// «المشاهدة» on the whole screen. A phone held upright shows it turned, to be laid on its side.
Future<void> openWatchFull(BuildContext context) {
  HapticFeedback.selectionClick();
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => const _WatchFull(),
    transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
  ));
}

class _WatchFull extends StatefulWidget {
  const _WatchFull();
  @override
  State<_WatchFull> createState() => _WatchFullState();
}

class _WatchFullState extends State<_WatchFull> {
  bool _bars = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    AudioCtl.I.addListener(_on);
    _arm();
  }

  @override
  void dispose() {
    _hide?.cancel();
    AudioCtl.I.removeListener(_on);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _on() {
    if (mounted) setState(() {});
  }

  void _arm() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _bars = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    keepBarAway(context);
    final a = AudioCtl.I;
    final size = MediaQuery.sizeOf(context);
    final turn = size.height > size.width;
    Widget ctl(IconData i, VoidCallback f, {double s = 22}) => InkResponse(
          radius: 26,
          onTap: () {
            f();
            _arm();
          },
          child: SizedBox(width: 48, height: 44, child: Icon(i, color: Colors.white, size: s)),
        );
    final body = Stack(fit: StackFit.expand, children: [
      const WatchStage(full: true),
      Positioned(
        left: 0,
        right: 0,
        bottom: 14,
        child: IgnorePointer(
          ignoring: !_bars,
          child: AnimatedOpacity(
            opacity: _bars ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: Center(
              child: Glass(
                dark: true,
                radius: 26,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                    ctl(CupertinoIcons.forward_fill, a.previous),
                    ctl(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, a.toggle, s: 26),
                    ctl(CupertinoIcons.backward_fill, a.next),
                    Container(width: 0.6, height: 22, color: Colors.white24, margin: const EdgeInsets.symmetric(horizontal: 4)),
                    ctl(CupertinoIcons.fullscreen_exit, () => Navigator.of(context).maybePop(), s: 20),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _bars = !_bars);
          if (_bars) _arm();
        },
        child: turn ? RotatedBox(quarterTurns: 1, child: body) : body,
      ),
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
    return _list([
      for (final id in watchSubIds())
        _choice(watchSubTitle(id), cur == id, () => AppSettings.I.setText('wSub', id),
            sub: id.isEmpty ? tr('الآية وحدها') : (id == 'muyassar' ? tr('معنى الآية بعبارة قريبة') : null)),
    ]);
  }

  Widget _fonts() {
    final cur = AppSettings.I.numOf('wFont').clamp(0, 2).toInt();
    const subs = ['الحروف ملوّنة بأحكام التجويد، وتُجلب صفحاتها من الشبكة أول مرة', 'خط المصحف كما في الصفحة', 'نصّ يُقرأ على كل جهاز'];
    return _list([for (var i = 0; i < kWatchFonts.length; i++) _choice(tr(kWatchFonts[i]), cur == i, () => AppSettings.I.setNum('wFont', i), sub: tr(subs[i]))]);
  }

  Widget _bgs() {
    final cur = WatchBgs.I.current;
    final acc = brownOf(context);
    final ink = isDark(context) ? Colors.white : const Color(0xFF1C1810);
    Widget tile(Widget child, {required VoidCallback onTap, VoidCallback? onLong, bool on = false, String? label}) => GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onLong,
          child: Column(children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: on ? acc : Colors.transparent, width: 2.5)),
                padding: const EdgeInsets.all(2.5),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox.expand(child: child)),
              ),
            ),
            const SizedBox(height: 4),
            Text(label ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: on ? acc : softInk(context), fontWeight: FontWeight.w600)),
          ]),
        );
    final add = ColoredBox(color: ink.withValues(alpha: 0.06), child: Center(child: Icon(CupertinoIcons.add, color: ink.withValues(alpha: 0.7))));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.98,
        children: [
          for (final b in WatchBgs.I.all)
            tile(BgView(b, still: true),
                on: b.id == cur.id,
                label: tr(b.name),
                onTap: () => WatchBgs.I.choose(b),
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
                    : null),
          tile(add, label: tr('صورة من جهازك'), onTap: () => WatchBgs.I.addMine(video: false)),
          tile(add, label: tr('فيديو من جهازك'), onTap: () => WatchBgs.I.addMine(video: true)),
        ],
      ),
      const SizedBox(height: 6),
      Row(children: [
        Text(tr('تعتيم الخلفية'), style: TextStyle(fontSize: 13.5, color: softInk(context), fontWeight: FontWeight.w600)),
        Expanded(
          child: Slider(
            min: 0,
            max: 80,
            divisions: 16,
            value: AppSettings.I.numOf('wDim', cur.kind == 'scene' ? 0 : 38).clamp(0, 80).toDouble(),
            onChanged: (v) => AppSettings.I.setNum('wDim', v.round()),
          ),
        ),
      ]),
      Text(tr('لحذف خلفية أضفتها اضغط عليها مطوّلًا.'), style: TextStyle(fontSize: 12, color: softInk(context))),
      if (Cloud.I.isDev)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WatchBgDevScreen())),
            icon: const Icon(CupertinoIcons.person_2_fill, size: 18),
            label: Text(tr('خلفيات للجميع (للمطوّر)')),
          ),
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
          appBar: AppBar(title: Text(tr('خلفيات المشاهدة للجميع'))),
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
