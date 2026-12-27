import 'package:flutter/material.dart' hide Icon;

import '../services/settings.dart';
import '../services/tr.dart';
import 'common.dart';

/// A small mushaf page that keeps turning the way the choice reads: sideways for page turning,
/// upward for the vertical strip. Drawn in the ink of the mushaf's own lines, so it is seen at once.
class ReadWayAnim extends StatefulWidget {
  final bool vertical;
  final Color ink;
  final double size;
  const ReadWayAnim({super.key, required this.vertical, required this.ink, this.size = 64});
  @override
  State<ReadWayAnim> createState() => _ReadWayAnimState();
}

class _ReadWayAnimState extends State<ReadWayAnim> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size * 0.78,
        height: widget.size,
        child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _WayPainter(_c.value, widget.vertical, widget.ink))),
      );
}

class _WayPainter extends CustomPainter {
  final double t;
  final bool vertical;
  final Color ink;
  _WayPainter(this.t, this.vertical, this.ink);

  void _page(Canvas c, Rect r) {
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(5));
    c.drawRRect(rr, Paint()..color = ink.withValues(alpha: 0.07));
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = ink.withValues(alpha: 0.55));
    final line = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = ink.withValues(alpha: 0.75);
    const n = 6;
    for (var i = 0; i < n; i++) {
      final y = r.top + r.height * (0.16 + i * 0.68 / (n - 1));
      // the last line of a page is shorter, as an ayah ends
      final short = i == n - 1 ? r.width * 0.28 : 0.0;
      c.drawLine(Offset(r.left + r.width * 0.16 + short, y), Offset(r.right - r.width * 0.16, y), line);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // it moves from the first moment it is seen, then rests a little on the page it came to
    final m = Curves.easeInOut.transform((t / 0.62).clamp(0.0, 1.0));
    final r = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(r.inflate(1), const Radius.circular(6)));
    if (vertical) {
      final gap = size.height + 5;
      _page(canvas, r.shift(Offset(0, -m * gap)));
      _page(canvas, r.shift(Offset(0, gap - m * gap)));
    } else {
      // the next page of the mushaf comes from the left
      final gap = size.width + 5;
      _page(canvas, r.shift(Offset(m * gap, 0)));
      _page(canvas, r.shift(Offset(-gap + m * gap, 0)));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WayPainter old) => old.t != t || old.vertical != vertical || old.ink != ink;
}

/// The two ways of reading side by side, each with its moving page; the chosen one is raised.
class ReadWayCards extends StatelessWidget {
  final bool vertical;
  final ValueChanged<bool> onChanged;

  /// Smaller cards, the same design, for the reading options, so the rows below them stay in sight.
  final bool compact;
  const ReadWayCards({super.key, required this.vertical, required this.onChanged, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final acc = accentOf(dark);
    Widget card(bool v, String name) {
      final on = v == vertical;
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
                ReadWayAnim(vertical: v, ink: on ? acc : ink, size: compact ? 38 : 64),
                SizedBox(height: compact ? 6 : 10),
                Text(tr(name), style: TextStyle(fontSize: compact ? 12.5 : 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? acc : ink)),
              ]),
            ),
          ),
        ),
      );
    }

    return Row(children: [card(false, 'تقليب الصفحات'), const SizedBox(width: 10), card(true, 'تمرير عمودي')]);
  }
}

/// Whether the way of reading is fixed (asked no more when the automatic turning starts).
bool readWayFixed() => AppSettings.I.numOf('autoWayFixed', 0) == 1;

/// Asked when the automatic turning starts: sideways or upward, each shown moving. With the switch
/// on, the choice is kept and not asked again. Returns the choice, or null when closed without one.
Future<bool?> askReadWay(BuildContext context) {
  var v = AppSettings.I.scrollMode;
  var keep = false;
  return showGlassPanel<bool>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('كيف تريد التمرير التلقائي؟'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            ReadWayCards(vertical: v, onChanged: (x) => set(() => v = x)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('اعتمد هذا الخيار كل مرة'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(tr('وتغيّره متى شئت من زر الإعدادات في يسار الشاشة'), style: TextStyle(fontSize: 12, color: Theme.of(ctx).hintColor, height: 1.4)),
                ]),
              ),
              Switch(value: keep, onChanged: (x) => set(() => keep = x)),
            ]),
            const SizedBox(height: 12),
            SoftButton(
                label: tr('ابدأ'),
                icon: Sf.play_arrow_rounded,
                height: 48,
                onTap: () {
                  AppSettings.I.scrollMode = v;
                  if (keep) AppSettings.I.setNum('autoWayFixed', 1);
                  Navigator.of(ctx).pop(v);
                }),
          ]),
        ),
      ),
    ),
  );
}
