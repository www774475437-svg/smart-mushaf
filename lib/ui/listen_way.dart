import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'package:flutter/services.dart' show HapticFeedback;

import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';

/// The marks of the two ways of listening, the same wherever they are shown.
const IconData kNetIcon = Sf.wifi_rounded;
const IconData kKeepIcon = Sf.download_for_offline_outlined;

/// The colour of what is already on the phone: the mark of a surah that has been brought leans to green
/// (the green of the «return to the reciter» button), so it is told at a glance from one heard over the network.
Color keptGreen(bool dark) => dark ? const Color(0xFF34C759) : const Color(0xFF28A94B);

/// The two ways of listening to a reciter, side by side: from the network, or kept on the phone.
Future<void> showListenWays(BuildContext context,
    {required String title, required String sub, required String keepNote, required VoidCallback onNet, required VoidCallback onKeep, VoidCallback? onSample}) {
  final green = Theme.of(context).colorScheme.primary;
  Widget way(IconData icon, String title, String note, VoidCallback f) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: Container(
            constraints: const BoxConstraints(minHeight: 132),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(border: Border.all(color: green.withValues(alpha: 0.35)), borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: green, size: 28),
              const SizedBox(height: 8),
              Text(tr(title), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.4)),
              const SizedBox(height: 4),
              Text(tr(note), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, height: 1.4, color: Theme.of(context).hintColor)),
            ]),
          ),
        ),
      );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(sub, style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor)),
          const SizedBox(height: 14),
          // the two stand at one height, whichever has the longer words
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            way(kNetIcon, 'استماع بالإنترنت', 'الاستماع عند توفر الإنترنت فقط', () {
              Navigator.pop(ctx);
              onNet();
            }),
            const SizedBox(width: 10),
            way(kKeepIcon, 'تنزيل واستماع بدون إنترنت', keepNote, () {
              Navigator.pop(ctx);
              onKeep();
            }),
          ])),
          const SizedBox(height: 6),
          if (onSample != null)
            Center(
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  onSample();
                },
                icon: const Icon(Sf.play_circle_outline_rounded),
                label: Text(tr('استمع إلى عيّنة قبل أن تختار')),
              ),
            ),
        ]),
      ),
    ),
  );
}

/// The two ways of listening side by side, as the two ways of reading are shown: the chosen one is raised.
/// 0: from the network, 1: brought to the phone first.
class ListenWayCards extends StatelessWidget {
  final int way;
  final ValueChanged<int> onChanged;

  /// Smaller cards, the same design, for the reading options.
  final bool compact;
  const ListenWayCards({super.key, required this.way, required this.onChanged, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final acc = accentOf(dark);
    Widget card(int v, IconData icon, String name, String note) {
      final on = v == way;
      return Expanded(
        child: Pulse(
          child: GestureDetector(
            onTap: () => onChanged(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: compact ? const EdgeInsets.fromLTRB(8, 9, 8, 7) : const EdgeInsets.fromLTRB(8, 14, 8, 10),
              decoration: BoxDecoration(
                color: on ? (dark ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.92)) : (dark ? Colors.white.withValues(alpha: 0.06) : const Color(0x12787880)),
                borderRadius: BorderRadius.circular(compact ? 16 : 20),
                border: Border.all(color: on ? acc.withValues(alpha: 0.55) : Colors.transparent, width: 1.4),
                boxShadow: on && !dark ? const [BoxShadow(color: Color(0x16000000), blurRadius: 10, offset: Offset(0, 3))] : null,
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: compact ? 26 : 40, color: on ? acc : ink),
                SizedBox(height: compact ? 6 : 10),
                Text(tr(name), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: compact ? 12.5 : 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? acc : ink)),
                if (!compact) ...[
                  const SizedBox(height: 2),
                  Text(tr(note), textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11, height: 1.4, color: ink.withValues(alpha: 0.55))),
                ],
              ]),
            ),
          ),
        ),
      );
    }

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      card(0, kNetIcon, 'بالإنترنت', 'يبدأ دون تنزيل'),
      const SizedBox(width: 10),
      card(1, kKeepIcon, 'تنزيل ثم استماع', 'ثم يعمل بلا إنترنت'),
    ]);
  }
}

/// A window of the app's glass that rises from the foot of the screen, over the player.
Future<T?> _footGlass<T>(BuildContext context, {required WidgetBuilder builder}) {
  HapticFeedback.selectionClick();
  final dir = Directionality.of(context);
  return showGeneralDialog<T>(
    context: context,
    // its glass comes in by itself (GlassComing): the window's own fading would take the frost away on the way
    transitionBuilder: (_, __, ___, child) => child,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black.withValues(alpha: 0.10),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, a, _) {
      final mq = MediaQuery.of(ctx);
      final w = math.min(344.0, mq.size.width - 24);
      return FirstDrawn(child: Stack(children: [
        Positioned(
          left: (mq.size.width - w) / 2,
          width: w,
          bottom: mq.padding.bottom + 96,
          child: GlassComing(a: a, child: AnimatedBuilder(
            animation: a,
            builder: (_, child) {
              final v = Curves.easeOutBack.transform(a.value.clamp(0.0, 1.0));
              return Transform.scale(scale: 0.25 + 0.75 * v, alignment: Alignment.bottomCenter, child: child);
            },
            child: Glass(radius: 30, tint: 1.12, child: Directionality(textDirection: dir, child: Builder(builder: builder))),
          )),
        ),
      ]));
    },
  );
}

bool _wayOpen = false;

/// The two ways for what is recited now, asked each time a recitation that is not on the phone begins, and
/// when the mark of the way is pressed long. With the switch on, the choice is kept and asked no more.
/// Choosing the phone brings the surah, then recites it from there, from the same ayah.
Future<void> askListenWay(BuildContext context) async {
  final a = AudioCtl.I;
  final r = a.playingReciter, s = a.nowSurah;
  if (r == null || s == null || _wayOpen) return;
  if (a.isSurahDownloaded(r, s)) {
    toast(context, tr('هذه السورة محفوظة في جهازك'));
    return;
  }
  _wayOpen = true;
  final got = await pickListenWay(context, '${Reciters.I.label(r)} • ${tr('سورة')} ${surahName(s)}', way: a.way.clamp(0, 1), keep: a.wayFixed);
  _wayOpen = false;
  if (got == null) return;
  AppSettings.I.setNum('listenWay', got.$1);
  AppSettings.I.setNum('listenWayFixed', got.$2 ? 1 : 0);
  if (got.$1 == 1 && a.active && a.nowSurah == s && !a.isSurahDownloaded(r, s)) a.bringThenPlay();
}

/// The window itself: the two ways, the switch that keeps the choice, and the button. Returns the way and
/// whether it is kept, or null when closed without a choice.
Future<(int, bool)?> pickListenWay(BuildContext context, String sub, {int way = 0, bool keep = false}) {
  var v = way;
  var k = keep;
  // a second press while the window is closing must not close the page under it
  var gone = false;
  return _footGlass<(int, bool)>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('كيف تريد الاستماع؟'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor)),
          const SizedBox(height: 12),
          ListenWayCards(way: v, onChanged: (x) => set(() => v = x)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('اعتمد هذا الخيار كل مرة'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(tr('وتغيّره متى شئت بضغطة مطوّلة على علامة الاستماع، أو من زر الإعدادات في يسار المصحف'), style: TextStyle(fontSize: 12, color: Theme.of(ctx).hintColor, height: 1.4)),
              ]),
            ),
            Switch(value: k, onChanged: (x) => set(() => k = x)),
          ]),
          const SizedBox(height: 12),
          SoftButton(label: tr('ابدأ'), icon: Sf.play_arrow_rounded, height: 48, onTap: () {
                if (gone) return;
                gone = true;
                Navigator.of(ctx).pop((v, k));
              }),
        ]),
      ),
    ),
  );
}

/// The thin line along the foot of the player while the sound is waited for: it fills as the surah comes to
/// the phone; from the network, where how much has come is not known, a short light runs along it.
class LoadLine extends StatefulWidget {
  final Color ink;
  final bool dark;
  final double height;

  /// For the pictures taken of the app's pages: how far it has come, laid in by hand.
  final double? peek;
  const LoadLine({super.key, required this.ink, required this.dark, this.height = 2.5, this.peek});
  @override
  State<LoadLine> createState() => _LoadLineState();
}

class _LoadLineState extends State<LoadLine> with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = widget.dark ? const Color(0xFFF0D08A) : const Color(0xFFB98835);
    final got = widget.peek ?? AudioCtl.I.bringing;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height),
      child: SizedBox(
        height: widget.height,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: widget.ink.withValues(alpha: 0.10))),
          if (got != null)
            AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 260),
              widthFactor: got.clamp(0.02, 1.0),
              heightFactor: 1,
              alignment: AlignmentDirectional.centerStart,
              child: ColoredBox(color: tone),
            )
          else
            AnimatedBuilder(
              animation: _run,
              builder: (_, __) => Align(
                alignment: AlignmentDirectional(-1.5 + 3.0 * Curves.easeInOut.transform(_run.value), 0),
                child: FractionallySizedBox(
                  widthFactor: 0.26,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(colors: [tone.withValues(alpha: 0), tone, tone.withValues(alpha: 0)])),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The words of the waiting: what is being done, how far it has come when that is known, and that the
/// network is weak when it takes long; [idle] is written when nothing is waited for.
class WaitText extends StatefulWidget {
  final String idle;
  final TextStyle style;
  final TextAlign? align;

  /// How far the bringing has come is written beside the words.
  final bool pct;
  const WaitText({super.key, this.idle = '', required this.style, this.align, this.pct = false});
  @override
  State<WaitText> createState() => _WaitTextState();
}

class _WaitTextState extends State<WaitText> {
  Timer? _t;
  DateTime? _from;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    var words = widget.idle;
    if (a.waiting) {
      _from ??= DateTime.now();
      _t ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      final n = DateTime.now().difference(_from!).inMilliseconds;
      final got = a.bringing;
      if (got != null) {
        words = '${tr('جارٍ التنزيل')}…${widget.pct ? ' ${(got * 100).round()}%' : ''}';
      } else if (n > 600 && a.fromNet) {
        words = tr(n > 9000 ? 'الإنترنت ضعيف، ما زال يُحمَّل…' : 'جارٍ التحميل من الإنترنت…');
      }
    } else {
      _t?.cancel();
      _t = null;
      _from = null;
    }
    if (words.isEmpty) return const SizedBox.shrink();
    return Text(words, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: widget.align, style: widget.style);
  }
}

/// While the sound is waited for, a fine line of crystal runs round the edge of what it holds; when the
/// sound comes the line settles along the foot, sinks a little and is gone. When how far it has come is
/// known, that much of the edge stays lit.
class WaitRim extends StatefulWidget {
  final bool on;
  final double? got;
  final double radius;
  final bool dark;
  final Widget child;

  /// The sound is on the phone already: nothing is waited for, so the light does not go round; one gleam
  /// passes along the foot, once, and that is all. From the network, or while it is brought, it goes round.
  final bool foot;
  const WaitRim({super.key, required this.on, this.got, required this.radius, required this.dark, required this.child, this.foot = false});
  @override
  State<WaitRim> createState() => _WaitRimState();
}

class _WaitRimState extends State<WaitRim> with TickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  late final AnimationController _sink = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);
  late final AnimationController _once = AnimationController(vsync: this, duration: const Duration(milliseconds: 850), value: 1);

  /// How this wait began: with the sound on the phone, or not. It keeps to that until it ends.
  bool _here = false;

  void _begin() {
    _here = widget.foot;
    _sink.value = 1;
    if (_here) {
      if (!_once.isAnimating) _once.forward(from: 0);
    } else {
      _run.repeat();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.on) _begin();
  }

  @override
  void didUpdateWidget(WaitRim o) {
    super.didUpdateWidget(o);
    if (widget.on == o.on) return;
    if (widget.on) {
      _begin();
    } else if (!_here) {
      _run.stop();
      _sink.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _sink.dispose();
    _once.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _RimPaint(run: _run, sink: _sink, once: _once, on: widget.on, got: widget.got, radius: widget.radius, dark: widget.dark, foot: _here),
        child: widget.child,
      );
}

class _RimPaint extends CustomPainter {
  final Animation<double> run, sink, once;
  final bool on, dark, foot;
  final double? got;
  final double radius;
  _RimPaint({required this.run, required this.sink, required this.once, required this.on, required this.got, required this.radius, required this.dark, this.foot = false}) : super(repaint: Listenable.merge([run, sink, once]));

  @override
  void paint(Canvas canvas, Size s) {
    final tone = dark ? const Color(0xFFF0D08A) : const Color(0xFFB98835);
    Paint pen(double w, Color c, [double blur = 0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = c
      ..maskFilter = blur == 0 ? null : MaskFilter.blur(BlurStyle.normal, blur);
    if (foot) {
      // one gleam along the foot, from one end to the other, once
      if (once.value >= 1) return;
      final x0 = (radius * 0.8).clamp(6.0, s.width / 2), x1 = s.width - x0, y = s.height - 1;
      final span = x1 - x0;
      if (span <= 0) return;
      double inX(double x) => x < x0 ? x0 : (x > x1 ? x1 : x);
      const n = 16;
      final long = span * 0.34;
      final hx = x1 + long * 0.1 - (span + long * 1.1) * once.value;
      final ga = inX(hx), gb = inX(hx + long * 0.5);
      if (gb - ga > 0.5) canvas.drawLine(Offset(ga, y), Offset(gb, y), pen(5.5, tone.withValues(alpha: 0.26), 3.5));
      for (var i = 0; i < n; i++) {
        final v = (i + 1) / n;
        final a = inX(hx + long * (1 - i / n)), b = inX(hx + long * (1 - (i + 1) / n) - 0.6);
        if (a - b > 0.2) canvas.drawLine(Offset(a, y), Offset(b, y), pen(1.0 + 1.2 * v, tone.withValues(alpha: v * v)));
      }
      if (hx > x0 && hx < x1) {
        canvas.drawCircle(Offset(hx, y), 3.2, Paint()..color = tone.withValues(alpha: 0.5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
        canvas.drawCircle(Offset(hx, y), 1.5, Paint()..color = Colors.white);
      }
      return;
    }
    if (!on) {
      if (sink.value >= 1) return;
      final t = Curves.easeOutCubic.transform(sink.value), f = 1 - sink.value;
      final half = (s.width / 2 - radius * 0.8).clamp(6.0, s.width / 2) * (0.35 + 0.65 * t);
      final y = s.height - 1 + 9 * t;
      final l = Offset(s.width / 2 - half, y), r = Offset(s.width / 2 + half, y);
      canvas.drawLine(l, r, pen(5, tone.withValues(alpha: 0.30 * f), 3));
      canvas.drawLine(l, r, pen(1.6, tone.withValues(alpha: 0.95 * f)));
      return;
    }
    final m = (Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(0.9), Radius.circular(radius)))).computeMetrics().first;
    final len = m.length;
    Path piece(double from, double to) {
      from %= len;
      to = from + (to - from).clamp(0.0, len);
      return to <= len ? m.extractPath(from, to) : (m.extractPath(from, len)..addPath(m.extractPath(0, to - len), Offset.zero));
    }

    final g = got;
    if (g != null && g > 0) canvas.drawPath(m.extractPath(0, len * g), pen(1.8, tone.withValues(alpha: 0.75)));
    // the running line: thin at its tail, bright at its head, with a point of light there
    const n = 16;
    final long = len * 0.26, head = run.value * len + len;
    canvas.drawPath(m.extractPath((head - long * 0.5) % len, math.min((head - long * 0.5) % len + long * 0.5, len)), pen(5.5, tone.withValues(alpha: 0.26), 3.5));
    for (var i = 0; i < n; i++) {
      final a = head - long + long * i / n;
      final v = (i + 1) / n;
      final st = a % len;
      canvas.drawPath(piece(st, st + long / n + 0.6), pen(1.0 + 1.2 * v, tone.withValues(alpha: v * v)));
    }
    final p = m.getTangentForOffset(head % len)?.position;
    if (p != null) {
      canvas.drawCircle(p, 3.2, Paint()..color = tone.withValues(alpha: 0.5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
      canvas.drawCircle(p, 1.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_RimPaint o) => o.on != on || o.foot != foot || o.got != got || o.dark != dark || o.radius != radius;
}

/// The mark of the way the recitation comes by (the network, or the phone); a long press opens the two ways.
class WayMark extends StatelessWidget {
  final Color color;
  final double size;

  /// In the large player one press opens the two ways; in the small bar a press says which it is, and a long one opens them.
  final bool press;
  const WayMark({super.key, required this.color, this.size = 14, this.press = false});
  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    if (a.customTitle != null || a.nowSurah == null) return const SizedBox.shrink();
    final net = a.fromNet;
    return Semantics(
      button: true,
      label: tr(net ? 'استماع بالإنترنت' : 'هذه السورة محفوظة في جهازك'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: press
            ? () {
                HapticFeedback.selectionClick();
                askListenWay(context);
              }
            : () => toast(context, tr(net ? 'استماع بالإنترنت • اضغط مطوّلًا لتغيّر الطريقة' : 'هذه السورة محفوظة في جهازك')),
        onLongPress: () {
          HapticFeedback.mediumImpact();
          askListenWay(context);
        },
        child: Padding(padding: press ? const EdgeInsets.symmetric(horizontal: 18, vertical: 8) : const EdgeInsetsDirectional.fromSTEB(0, 3, 6, 3), child: Icon(net ? kNetIcon : kKeepIcon, size: size, color: net ? color : keptGreen(color.computeLuminance() > 0.5))),
      ),
    );
  }
}
