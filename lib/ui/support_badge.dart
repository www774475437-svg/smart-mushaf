import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/supporters.dart';
import '../services/tr.dart';

/// The mark of a supporter beside his name; nothing at all when he carries none.
class SupportBadge extends StatelessWidget {
  final String uid;
  final double size;
  const SupportBadge({super.key, required this.uid, this.size = 17});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Supporters.I,
        builder: (context, _) {
          final l = Supporters.I.levelOf(uid);
          if (l == 0) return const SizedBox.shrink();
          return Padding(padding: EdgeInsetsDirectional.only(start: size * 0.3), child: SupportSeal(level: l, size: size));
        },
      );
}

/// The seal itself: silver, gold, diamond, or the legendary one in onyx and gold.
class SupportSeal extends StatelessWidget {
  final int level;
  final double size;
  const SupportSeal({super.key, required this.level, this.size = 17});
  @override
  Widget build(BuildContext context) {
    final l = level.clamp(1, 4);
    return Tooltip(
      message: '${tr('من داعمي المقرأة')} • ${tr('الشارة')} ${tr(kSupportNames[l])}',
      child: CustomPaint(size: Size.square(size), painter: _SealPainter(l)),
    );
  }
}

class _SealPainter extends CustomPainter {
  final int level;
  _SealPainter(this.level);

  static const _body = [
    [Color(0xFFF4F6F8), Color(0xFF97A1AC)],
    [Color(0xFFFAE08A), Color(0xFFBF8E16)],
    [Color(0xFFD2EEFF), Color(0xFF3C95D4)],
    [Color(0xFF4B371A), Color(0xFF17100A)],
  ];
  static const _rim = [Color(0xFF7B8692), Color(0xFF99720F), Color(0xFF2A77B2), Color(0xFFE2B94E)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    // a seal with a scalloped edge, twelve soft lobes round it
    final edge = Path();
    const lobes = 12, steps = lobes * 10;
    for (var i = 0; i <= steps; i++) {
      final a = i * 2 * math.pi / steps;
      final rad = r * (0.9 + 0.07 * math.cos(lobes * a));
      final p = c + Offset(math.cos(a), math.sin(a)) * rad;
      if (i == 0) {
        edge.moveTo(p.dx, p.dy);
      } else {
        edge.lineTo(p.dx, p.dy);
      }
    }
    edge.close();
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawPath(
        edge,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _body[level - 1]).createShader(rect));
    canvas.drawPath(
        edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.11
          ..strokeJoin = StrokeJoin.round
          ..color = _rim[level - 1]);
    final ink = level == 4 ? const Color(0xFFF0CC6A) : Colors.white;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.14
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = ink;
    final fill = Paint()..color = ink;
    switch (level) {
      case 1: // a plain ring
        canvas.drawCircle(c, r * 0.36, line);
      case 2: // a ring with its heart filled
        canvas.drawCircle(c, r * 0.4, line);
        canvas.drawCircle(c, r * 0.15, fill);
      case 3: // a cut gem, six-sided
        final gem = Path();
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * math.pi / 3;
          final p = c + Offset(math.cos(a), math.sin(a)) * r * 0.46;
          if (i == 0) {
            gem.moveTo(p.dx, p.dy);
          } else {
            gem.lineTo(p.dx, p.dy);
          }
        }
        gem.close();
        canvas.drawPath(gem, line);
        canvas.drawCircle(c, r * 0.13, fill);
      default: // a crown of three peaks, in gold on onyx
        final k = Path()
          ..moveTo(c.dx - r * 0.46, c.dy + r * 0.30)
          ..lineTo(c.dx - r * 0.50, c.dy - r * 0.20)
          ..lineTo(c.dx - r * 0.22, c.dy + r * 0.04)
          ..lineTo(c.dx, c.dy - r * 0.36)
          ..lineTo(c.dx + r * 0.22, c.dy + r * 0.04)
          ..lineTo(c.dx + r * 0.50, c.dy - r * 0.20)
          ..lineTo(c.dx + r * 0.46, c.dy + r * 0.30)
          ..close();
        canvas.drawPath(k, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _SealPainter old) => old.level != level;
}
