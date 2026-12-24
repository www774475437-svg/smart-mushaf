import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;

import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';

/// The marks of the two ways of listening, the same wherever they are shown.
const IconData kNetIcon = Sf.wifi_rounded;
const IconData kKeepIcon = Sf.download_for_offline_outlined;

/// The two ways of listening to a reciter, side by side: from the network, or kept on the phone.
Future<void> showListenWays(BuildContext context,
    {required String title, required String sub, required String keepNote, required VoidCallback onNet, required VoidCallback onKeep, VoidCallback? onSample}) {
  final green = Theme.of(context).colorScheme.primary;
  Widget way(IconData icon, String title, String note, VoidCallback f) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: Container(
            height: 132,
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
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(sub, style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor)),
          const SizedBox(height: 14),
          Row(children: [
            way(kNetIcon, 'استماع بالإنترنت', 'الاستماع عند توفر الإنترنت فقط', () {
              Navigator.pop(ctx);
              onNet();
            }),
            const SizedBox(width: 10),
            way(kKeepIcon, 'تنزيل واستماع بدون إنترنت', keepNote, () {
              Navigator.pop(ctx);
              onKeep();
            }),
          ]),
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

/// The same two ways for what is recited now: it goes on from the network, or is brought to the phone
/// and then recited from there, from the same ayah.
Future<void> askListenWay(BuildContext context) async {
  final a = AudioCtl.I;
  final r = a.playingReciter, s = a.nowSurah;
  if (r == null || s == null) return;
  if (a.isSurahDownloaded(r, s)) {
    toast(context, tr('هذه السورة محفوظة في جهازك'));
    return;
  }
  a.wayAsked(r);
  await showListenWays(
    context,
    title: Reciters.I.label(r),
    sub: 'سورة ${surahName(s)}',
    keepNote: 'تُنزَّل السورة ثم تبدأ وحدها',
    onNet: () {},
    onKeep: () {
      if (a.active && a.nowSurah == s) a.bringThenPlay();
    },
  );
}

/// The words of the waiting: what is being done, how far it has come when that is known, and that the
/// network is weak when it takes long; [idle] is written when nothing is waited for.
class WaitText extends StatefulWidget {
  final String idle;
  final TextStyle style;
  final TextAlign? align;
  const WaitText({super.key, this.idle = '', required this.style, this.align});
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
        words = '${tr('جارٍ التنزيل')} ${ar((got * 100).round())}%';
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
  const WaitRim({super.key, required this.on, this.got, required this.radius, required this.dark, required this.child});
  @override
  State<WaitRim> createState() => _WaitRimState();
}

class _WaitRimState extends State<WaitRim> with TickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  late final AnimationController _sink = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);

  @override
  void initState() {
    super.initState();
    if (widget.on) _run.repeat();
  }

  @override
  void didUpdateWidget(WaitRim o) {
    super.didUpdateWidget(o);
    if (widget.on == o.on) return;
    if (widget.on) {
      _sink.value = 1;
      _run.repeat();
    } else {
      _run.stop();
      _sink.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _sink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _RimPaint(run: _run, sink: _sink, on: widget.on, got: widget.got, radius: widget.radius, dark: widget.dark),
        child: widget.child,
      );
}

class _RimPaint extends CustomPainter {
  final Animation<double> run, sink;
  final bool on, dark;
  final double? got;
  final double radius;
  _RimPaint({required this.run, required this.sink, required this.on, required this.got, required this.radius, required this.dark}) : super(repaint: Listenable.merge([run, sink]));

  @override
  void paint(Canvas canvas, Size s) {
    final tone = dark ? const Color(0xFFF0D08A) : const Color(0xFFB07D2B);
    Paint pen(double w, Color c, [double blur = 0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = c
      ..maskFilter = blur == 0 ? null : MaskFilter.blur(BlurStyle.normal, blur);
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
  bool shouldRepaint(_RimPaint o) => o.on != on || o.got != got || o.dark != dark || o.radius != radius;
}

/// The mark of the way the recitation comes by (the network, or the phone); a press opens the two ways.
class WayMark extends StatelessWidget {
  final Color color;
  final double size;
  const WayMark({super.key, required this.color, this.size = 14});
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
        onTap: () => askListenWay(context),
        child: Padding(padding: const EdgeInsetsDirectional.fromSTEB(0, 3, 6, 3), child: Icon(net ? kNetIcon : kKeepIcon, size: size, color: color)),
      ),
    );
  }
}
