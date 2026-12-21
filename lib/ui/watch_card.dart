// «المشاهدة» opened from the mushaf as a card in the middle of the screen, over the page frosted like
// glass; and the small floating window that keeps the ayahs showing while the reader moves about.
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/pip.dart';
import '../services/tr.dart';
import 'browse_kit.dart' show brownOf;
import 'common.dart';
import 'player.dart' show openNowPlaying, openWatchFull;
import 'reciter_sheet.dart';
import 'sf.dart';
import 'watch_kit.dart';

/// The mark of the button that opens it: a small screen with a triangle under it.
class WatchMark extends StatelessWidget {
  final Color color;
  final double size;
  const WatchMark({super.key, required this.color, this.size = 22});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _WatchMarkPainter(color));
}

class _WatchMarkPainter extends CustomPainter {
  final Color c;
  _WatchMarkPainter(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final line = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // the screen, its lower edge open in the middle where the triangle stands
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.12, w * 0.84, h * 0.58), Radius.circular(w * 0.12));
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & s)
      ..addRect(Rect.fromLTWH(w * 0.30, h * 0.62, w * 0.40, h * 0.12)));
    canvas.drawRRect(r, line);
    canvas.restore();
    // the triangle beneath, filled
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.60)
          ..lineTo(w * 0.73, h * 0.90)
          ..lineTo(w * 0.27, h * 0.90)
          ..close(),
        Paint()
          ..color = c
          ..style = PaintingStyle.fill
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant _WatchMarkPainter old) => old.c != c;
}

/// Opens «المشاهدة» as a card over the mushaf. If nothing is playing, [onPlay] starts the recitation of the
/// page first. Closing it leaves the reader on the very page and ayah he was on.
Future<void> openWatchCard(BuildContext context, {VoidCallback? onPlay}) async {
  HapticFeedback.selectionClick();
  FloatingWatch.hide();
  if (!AudioCtl.I.active) onPlay?.call();
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'watch',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, __, ___) => const _WatchCard(),
    transitionBuilder: (ctx, anim, _, child) {
      final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      final dark = isDark(ctx);
      return Stack(fit: StackFit.expand, children: [
        // the page behind turns to frosted glass, light, in its own colour
        AnimatedBuilder(
          animation: c,
          builder: (_, __) => BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22 * c.value, sigmaY: 22 * c.value),
            child: ColoredBox(color: (dark ? Colors.black : Colors.white).withValues(alpha: (dark ? 0.28 : 0.30) * c.value)),
          ),
        ),
        FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(c), child: child),
        ),
      ]);
    },
  );
}

class _WatchCard extends StatefulWidget {
  const _WatchCard();
  @override
  State<_WatchCard> createState() => _WatchCardState();
}

class _WatchCardState extends State<_WatchCard> {
  final GlobalKey _stageKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    AudioCtl.I.addListener(_on);
    // leaving the app with the card open carries it on in the phone's floating window
    NativePip.onRestore = () {
      final c = BarRoutes.navKey.currentContext;
      if (c != null) openNowPlaying(c, watch: true);
    };
    NativePip.arm(true);
  }

  @override
  void dispose() {
    AudioCtl.I.removeListener(_on);
    if (!NativePip.active) NativePip.arm(false);
    super.dispose();
  }

  void _on() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final acc = brownOf(context);
    final mq = MediaQuery.of(context);
    final r = a.playingReciter ?? Reciters.I.current;
    final g = a.currentG;
    final title = a.customTitle ?? (g != null ? 'سورة ${surahName(q.ayahs[g].s)}' : (a.surahPlaying != null ? 'سورة ${surahName(a.surahPlaying!)}' : r.name));
    final w = (mq.size.width - 28).clamp(260.0, 560.0);

    Widget pill(Widget icon, String label, VoidCallback onTap) => Expanded(
          child: Pulse(
            low: 0.94,
            child: Material(
              color: ink.withValues(alpha: dark ? 0.08 : 0.05),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(height: 24, child: Center(child: icon)),
                    const SizedBox(height: 4),
                    Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.8))),
                  ]),
                ),
              ),
            ),
          ),
        );

    return SafeArea(
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: w,
            child: Glass(
              radius: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // the top line: the surah and the reciter (touch to change him), and ✕ to close the card
                  Row(children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: a.customTitle != null ? null : () => showReciterSheet(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
                            if (a.customTitle == null)
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Flexible(child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: acc))),
                                const SizedBox(width: 3),
                                Icon(CupertinoIcons.chevron_down, size: 11, color: acc),
                              ]),
                          ]),
                        ),
                      ),
                    ),
                    GlassCircle(Sf.close_rounded, size: kTopH, tip: 'إغلاق', onTap: () => Navigator.of(context).maybePop()),
                  ]),
                  const SizedBox(height: 10),
                  // the ayahs on their background; a sideways swipe moves to the next or the previous ayah
                  GestureDetector(
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v.abs() < 200) return;
                      HapticFeedback.selectionClick();
                      // right to left reading: a swipe to the left goes on, to the right goes back
                      if (v < 0) {
                        a.next();
                      } else {
                        a.previous();
                      }
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(aspectRatio: 16 / 9, child: RepaintBoundary(key: _stageKey, child: const WatchStage())),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Progress(color: acc),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    IconButton(tooltip: tr('الآية السابقة'), onPressed: a.previous, icon: Icon(CupertinoIcons.forward_fill, color: ink, size: 24)),
                    const SizedBox(width: 14),
                    Pulse(
                      low: 0.92,
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          a.toggle();
                        },
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: acc,
                            boxShadow: [BoxShadow(color: acc.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 5))],
                          ),
                          child: Icon(a.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 25, color: dark ? const Color(0xFF1B1408) : Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    IconButton(tooltip: tr('الآية التالية'), onPressed: a.next, icon: Icon(CupertinoIcons.backward_fill, color: ink, size: 24)),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    pill(Icon(CupertinoIcons.rectangle_on_rectangle, size: 21, color: ink), 'نافذة عائمة', () {
                      final nav = Navigator.of(context);
                      nav.maybePop();
                      FloatingWatch.show(nav.context);
                    }),
                    const SizedBox(width: 8),
                    pill(Icon(CupertinoIcons.fullscreen, size: 21, color: ink), 'الشاشة الكاملة', () => openWatchFull(context, from: _stageKey)),
                    const SizedBox(width: 8),
                    pill(Icon(CupertinoIcons.music_albums, size: 21, color: ink), 'المشغّل الكامل', () {
                      final nav = Navigator.of(context);
                      nav.maybePop();
                      openNowPlaying(nav.context, watch: true);
                    }),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A slim line of how far the recitation has gone.
class _Progress extends StatelessWidget {
  final Color color;
  const _Progress({required this.color});
  @override
  Widget build(BuildContext context) {
    final p = AudioCtl.I.player;
    return StreamBuilder<Duration>(
      stream: p.positionStream,
      builder: (_, s) {
        final d = p.duration ?? Duration.zero;
        final v = d.inMilliseconds == 0 ? 0.0 : ((s.data ?? Duration.zero).inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: v, minHeight: 4, color: color, backgroundColor: color.withValues(alpha: 0.15)),
          ),
        );
      },
    );
  }
}

/// The small floating window of «المشاهدة»: it stays over every page of the app until it is closed or the
/// recitation stops; it can be dragged to any corner, and a touch opens the card again.
class FloatingWatch {
  FloatingWatch._();
  static OverlayEntry? _e;
  static Offset _at = const Offset(16, 120);

  /// On the iPhone this is the phone's own floating window, like a video's: it plays inside the app and over
  /// other apps, with its own close button and a button that comes back to «المشاهدة». Elsewhere it is a
  /// small window over the app's pages.
  static Future<void> show(BuildContext context) async {
    hide();
    final nav = Navigator.of(context, rootNavigator: true);
    final ov = nav.overlay;
    NativePip.onRestore = () {
      final c = BarRoutes.navKey.currentContext;
      if (c != null) openNowPlaying(c, watch: true);
    };
    if (await NativePip.start()) return;
    if (ov == null || !ov.mounted) return;
    _e = OverlayEntry(builder: (_) => const _Floating());
    ov.insert(_e!);
  }

  static void hide() {
    _e?.remove();
    _e = null;
  }
}

class _Floating extends StatefulWidget {
  const _Floating();
  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating> {
  @override
  void initState() {
    super.initState();
    AudioCtl.I.addListener(_on);
  }

  @override
  void dispose() {
    AudioCtl.I.removeListener(_on);
    super.dispose();
  }

  void _on() {
    if (!AudioCtl.I.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) => FloatingWatch.hide());
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    const w = 208.0, h = 117.0;
    final x = FloatingWatch._at.dx.clamp(8.0, mq.size.width - w - 8);
    final y = FloatingWatch._at.dy.clamp(mq.padding.top + 8, mq.size.height - h - mq.padding.bottom - 90);
    return Positioned(
      left: x,
      top: y,
      child: GestureDetector(
        onPanUpdate: (d) => setState(() => FloatingWatch._at = Offset(x + d.delta.dx, y + d.delta.dy)),
        onPanEnd: (_) {
          // it settles at the nearer side
          setState(() => FloatingWatch._at = Offset(x + w / 2 < mq.size.width / 2 ? 12 : mq.size.width - w - 12, y));
        },
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(fit: StackFit.expand, children: [
                const IgnorePointer(child: WatchStage()),
                PositionedDirectional(
                  top: 5,
                  end: 5,
                  child: GestureDetector(
                    onTap: FloatingWatch.hide,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                      child: const Icon(CupertinoIcons.xmark, size: 12, color: Colors.white),
                    ),
                  ),
                ),
                // back into «المشاهدة», on the page it was
                PositionedDirectional(
                  top: 5,
                  start: 5,
                  child: GestureDetector(
                    onTap: () {
                      final c = BarRoutes.navKey.currentContext ?? context;
                      FloatingWatch.hide();
                      openNowPlaying(c, watch: true);
                    },
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                      child: const Icon(CupertinoIcons.arrow_up_left_arrow_down_right, size: 12, color: Colors.white),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: 5,
                  start: 5,
                  child: GestureDetector(
                    onTap: AudioCtl.I.toggle,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                      child: Icon(AudioCtl.I.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 13, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
