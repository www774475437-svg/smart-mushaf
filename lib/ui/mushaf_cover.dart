import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A closed mushaf, as it lies on the shelf: a black cover with a gold frame around its edge and the gold
/// medallion in its middle, its spine a little darker on the side it opens from. Drawn, so it is sharp at
/// every size and adds nothing to the app.
class MushafCover extends StatelessWidget {
  final double size;
  const MushafCover({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => SizedBox(width: size * 0.74, height: size, child: CustomPaint(painter: _CoverPainter()));
}

class _CoverPainter extends CustomPainter {
  static const _gold = Color(0xFFD4B467);
  static const _goldDeep = Color(0xFFA9883E);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.1));
    // the cover, with a soft shadow under it
    c.drawRRect(r.shift(Offset(0, h * 0.03)), Paint()..color = const Color(0x33000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.06));
    c.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF26262A), Color(0xFF0E0E10)])
              .createShader(Offset.zero & s));
    // the spine on the right (an Arabic book opens from the right)
    c.drawRect(Rect.fromLTWH(w * 0.9, 0, w * 0.1, h), Paint()..color = const Color(0xFF060607));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = _gold
      ..strokeWidth = math.max(0.7, w * 0.035);
    // the double frame
    final f1 = Rect.fromLTRB(w * 0.08, h * 0.06, w * 0.84, h * 0.94);
    c.drawRect(f1, line);
    final f2 = f1.deflate(w * 0.07);
    c.drawRect(f2, line..strokeWidth = math.max(0.5, w * 0.018));
    // the medallion: a gold almond with its points up and down, and the round seal in it
    final cx = (f1.left + f1.right) / 2, cy = h / 2;
    final mw = w * 0.30, mh = h * 0.30;
    final m = Path()
      ..moveTo(cx, cy - mh)
      ..quadraticBezierTo(cx + mw * 1.15, cy - mh * 0.35, cx + mw * 0.9, cy)
      ..quadraticBezierTo(cx + mw * 1.15, cy + mh * 0.35, cx, cy + mh)
      ..quadraticBezierTo(cx - mw * 1.15, cy + mh * 0.35, cx - mw * 0.9, cy)
      ..quadraticBezierTo(cx - mw * 1.15, cy - mh * 0.35, cx, cy - mh)
      ..close();
    c.drawPath(m, Paint()..shader = const LinearGradient(colors: [_gold, _goldDeep]).createShader(m.getBounds()));
    c.drawCircle(Offset(cx, cy), mw * 0.48, Paint()..color = const Color(0xFF141416));
    c.drawCircle(Offset(cx, cy), mw * 0.48, Paint()..style = PaintingStyle.stroke..color = _gold..strokeWidth = math.max(0.5, w * 0.02));
    // the small finials above and below the medallion
    for (final d in [-1.0, 1.0]) {
      c.drawCircle(Offset(cx, cy + d * (mh + h * 0.045)), w * 0.035, Paint()..color = _gold);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
