import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The city that rises by the road of «وضع الأطفال»: with every stage finished something is built beside it, a
/// house, a well, a garden, a wall, a market, and with every gift a mosque. All of it is drawn here, stroke by
/// stroke, so it adds nothing to the app's size and is sharp at any size. There is no living creature in it.
const int kCityKinds = 11;

/// What is built for stage [i] of the road ([gift] ends a group).
int cityKind(int i, bool gift) => gift ? 10 : const [0, 3, 1, 5, 7, 2, 4, 8, 0, 6, 9, 1, 3, 5, 2, 7][i % 16];

class _Ink {
  final bool dark;
  final Color tone;
  const _Ink(this.dark, this.tone);
  Color shade(Color c) => dark ? Color.lerp(c, const Color(0xFF0E1420), 0.42)! : c;
  Color get wall => shade(const Color(0xFFF1DEC0));
  Color get wallB => shade(const Color(0xFFDDC29B));
  Color get wood => shade(const Color(0xFF8A5A33));
  Color get leaf => shade(const Color(0xFF4FAE74));
  Color get leafB => shade(const Color(0xFF2F8A58));
  Color get stone => shade(const Color(0xFFC9C3B8));
  Color get stoneB => shade(const Color(0xFFA9A294));
  Color get water => shade(const Color(0xFF6FB7DE));
  Color get roof => shade(Color.lerp(tone, const Color(0xFFB5583C), 0.35)!);
  Color get roofB => Color.lerp(roof, Colors.black, 0.18)!;

  /// A window: lit at night.
  Color get pane => dark ? const Color(0xFFFFD27A) : const Color(0xFF7C9FB8);
}

/// Draws one building standing on the middle of the lower edge of [box].
void paintBuilding(Canvas c, Rect box, int kind, {required bool dark, required Color tone, bool built = true}) {
  final w = box.width, h = box.height;
  c.save();
  c.translate(box.left, box.top);
  final k = _Ink(dark, tone);
  final p = Paint()..isAntiAlias = true;
  void rect(double x, double y, double ww, double hh, Color col, [double r = 0]) =>
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * w, y * h, ww * w, hh * h), Radius.circular(r * w)), p..color = col);
  void poly(List<(double, double)> pts, Color col) {
    final path = Path()..moveTo(pts.first.$1 * w, pts.first.$2 * h);
    for (final q in pts.skip(1)) {
      path.lineTo(q.$1 * w, q.$2 * h);
    }
    c.drawPath(path..close(), p..color = col);
  }

  void round(double x, double y, double r, Color col) => c.drawCircle(Offset(x * w, y * h), r * w, p..color = col);
  // an arched opening: a door or a window
  void arch(double x, double y, double ww, double hh, Color col) {
    final r = Rect.fromLTWH(x * w, y * h, ww * w, hh * h);
    c.drawRRect(RRect.fromRectAndCorners(r, topLeft: Radius.circular(r.width / 2), topRight: Radius.circular(r.width / 2)), p..color = col);
  }

  if (!built) {
    // a plot marked out, waiting
    final line = Paint()
      ..color = tone.withValues(alpha: dark ? 0.34 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final plot = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.76, w * 0.64, h * 0.18), Radius.circular(w * 0.08));
    c.drawRRect(plot, Paint()..color = tone.withValues(alpha: dark ? 0.10 : 0.07));
    for (final m in (Path()..addRRect(plot)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        c.drawPath(m.extractPath(d, math.min(d + 4.5, m.length)), line);
      }
    }
    c.restore();
    return;
  }

  // the ground it stands on
  c.drawOval(Rect.fromLTWH(w * 0.04, h * 0.86, w * 0.92, h * 0.13), p..color = k.leafB.withValues(alpha: dark ? 0.42 : 0.26));

  void tree(double x, double base, double s) {
    rect(x - 0.018 * s, base - 0.16 * s, 0.036 * s, 0.16 * s, k.wood, 0.01);
    round(x - 0.05 * s, base - 0.18 * s, 0.075 * s, k.leafB);
    round(x + 0.055 * s, base - 0.19 * s, 0.07 * s, k.leafB);
    round(x, base - 0.26 * s, 0.095 * s, k.leaf);
  }

  void palm(double x, double base, double tall) {
    final trunk = Path()
      ..moveTo((x - 0.02) * w, base * h)
      ..quadraticBezierTo((x + 0.02) * w, (base - tall * 0.5) * h, (x + 0.035) * w, (base - tall) * h)
      ..lineTo((x + 0.075) * w, (base - tall) * h)
      ..quadraticBezierTo((x + 0.07) * w, (base - tall * 0.5) * h, (x + 0.05) * w, base * h)
      ..close();
    c.drawPath(trunk, p..color = k.wood);
    final o = Offset((x + 0.055) * w, (base - tall) * h);
    for (final (a, col) in [(-2.9, k.leafB), (-0.25, k.leafB), (-2.3, k.leaf), (-0.85, k.leaf), (-1.57, k.leafB)]) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(a);
      final f = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(w * 0.14, -h * 0.09, w * 0.27, h * 0.035)
        ..quadraticBezierTo(w * 0.13, -h * 0.01, 0, 0)
        ..close();
      c.drawPath(f, p..color = col);
      c.restore();
    }
    round(x + 0.035, base - tall + 0.03, 0.02, const Color(0xFFB8702E));
    round(x + 0.075, base - tall + 0.035, 0.02, const Color(0xFFB8702E));
  }

  switch (kind) {
    case 0: // a house with a pitched roof
      rect(0.20, 0.50, 0.56, 0.42, k.wall, 0.02);
      rect(0.60, 0.50, 0.16, 0.42, k.wallB, 0.02);
      poly([(0.13, 0.52), (0.48, 0.24), (0.83, 0.52)], k.roof);
      poly([(0.48, 0.24), (0.83, 0.52), (0.66, 0.52)], k.roofB);
      arch(0.40, 0.68, 0.15, 0.24, k.wood);
      rect(0.25, 0.60, 0.10, 0.11, k.pane, 0.02);
      rect(0.63, 0.60, 0.09, 0.11, k.pane, 0.02);
      tree(0.90, 0.93, 0.85);
    case 1: // a flat-roofed house of the old towns, with its parapet
      rect(0.14, 0.42, 0.44, 0.50, k.wall, 0.015);
      rect(0.56, 0.56, 0.30, 0.36, k.wallB, 0.015);
      for (var i = 0; i < 4; i++) {
        rect(0.14 + i * 0.12, 0.37, 0.07, 0.07, k.wall, 0.01);
      }
      rect(0.54, 0.53, 0.34, 0.045, k.roof, 0.01);
      arch(0.29, 0.68, 0.14, 0.24, k.wood);
      arch(0.19, 0.49, 0.08, 0.12, k.pane);
      arch(0.44, 0.49, 0.08, 0.12, k.pane);
      arch(0.66, 0.65, 0.10, 0.14, k.pane);
    case 2: // a tall house of cut stone with white bands
      rect(0.27, 0.16, 0.42, 0.76, k.shade(const Color(0xFFC8895A)), 0.015);
      rect(0.57, 0.16, 0.12, 0.76, k.shade(const Color(0xFFAF7246)), 0.015);
      for (final y in const [0.16, 0.36, 0.56]) {
        rect(0.25, y, 0.46, 0.03, k.shade(const Color(0xFFF6EEDF)), 0.008);
      }
      for (final y in const [0.23, 0.43]) {
        arch(0.33, y, 0.09, 0.10, k.pane);
        arch(0.52, y, 0.09, 0.10, k.pane);
      }
      arch(0.41, 0.70, 0.14, 0.22, k.wood);
      rect(0.31, 0.63, 0.08, 0.08, k.pane, 0.01);
      rect(0.57, 0.63, 0.08, 0.08, k.pane, 0.01);
    case 3: // a well
      rect(0.27, 0.40, 0.045, 0.40, k.wood, 0.01);
      rect(0.685, 0.40, 0.045, 0.40, k.wood, 0.01);
      poly([(0.18, 0.44), (0.50, 0.26), (0.82, 0.44)], k.roof);
      rect(0.27, 0.49, 0.46, 0.035, k.wood, 0.01);
      rect(0.492, 0.50, 0.016, 0.16, k.wood);
      rect(0.45, 0.62, 0.10, 0.09, k.roofB, 0.015);
      rect(0.22, 0.70, 0.56, 0.22, k.stone, 0.05);
      for (final (x, y) in const [(0.25, 0.75), (0.42, 0.75), (0.60, 0.75), (0.33, 0.83), (0.52, 0.83)]) {
        rect(x, y, 0.13, 0.055, k.stoneB, 0.015);
      }
    case 4: // palms by the water
      c.drawOval(Rect.fromLTWH(w * 0.36, h * 0.82, w * 0.52, h * 0.12), p..color = k.water);
      palm(0.24, 0.90, 0.56);
      palm(0.50, 0.86, 0.38);
    case 5: // a garden behind a low fence
      tree(0.26, 0.88, 1.5);
      tree(0.70, 0.86, 1.8);
      for (final (x, col) in const [(0.40, Color(0xFFE0709A)), (0.48, Color(0xFFF0B429)), (0.55, Color(0xFFE06A5A))]) {
        rect(x - 0.006, 0.80, 0.012, 0.09, k.leafB);
        round(x, 0.79, 0.028, k.shade(col));
      }
      for (var i = 0; i < 7; i++) {
        rect(0.12 + i * 0.12, 0.80, 0.035, 0.13, k.shade(const Color(0xFFF8F2E6)), 0.012);
      }
      rect(0.10, 0.84, 0.80, 0.025, k.shade(const Color(0xFFF8F2E6)), 0.01);
    case 6: // a market stall
      rect(0.18, 0.44, 0.035, 0.48, k.wood);
      rect(0.79, 0.44, 0.035, 0.48, k.wood);
      rect(0.16, 0.70, 0.68, 0.22, k.wallB, 0.02);
      for (var i = 0; i < 6; i++) {
        final x = 0.12 + i * 0.127;
        c.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x * w, 0.36 * h, 0.127 * w, 0.17 * h), bottomLeft: Radius.circular(w * 0.06), bottomRight: Radius.circular(w * 0.06)),
            p..color = i.isEven ? k.roof : k.shade(const Color(0xFFFBF6EC)));
      }
      for (final (x, col) in const [(0.25, Color(0xFFE98A2B)), (0.33, Color(0xFFE98A2B)), (0.47, Color(0xFF6BAF4B)), (0.55, Color(0xFF6BAF4B)), (0.68, Color(0xFFC2453B)), (0.76, Color(0xFFC2453B))]) {
        round(x, 0.68, 0.036, k.shade(col));
      }
    case 7: // a street lamp and a bench
      rect(0.30, 0.34, 0.03, 0.58, k.stoneB, 0.01);
      if (dark) round(0.315, 0.29, 0.17, const Color(0xFFFFD27A).withValues(alpha: 0.18));
      poly([(0.255, 0.22), (0.375, 0.22), (0.35, 0.35), (0.28, 0.35)], dark ? const Color(0xFFFFE3A3) : k.shade(const Color(0xFFF6E3B0)));
      rect(0.24, 0.195, 0.15, 0.03, k.stoneB, 0.01);
      rect(0.46, 0.70, 0.40, 0.035, k.wood, 0.01);
      rect(0.46, 0.77, 0.40, 0.045, k.wood, 0.01);
      rect(0.49, 0.80, 0.03, 0.12, k.stoneB);
      rect(0.80, 0.80, 0.03, 0.12, k.stoneB);
    case 8: // a bridge over a stream
      c.drawOval(Rect.fromLTWH(w * 0.06, h * 0.80, w * 0.88, h * 0.16), p..color = k.water);
      final b = Path()
        ..moveTo(0.06 * w, 0.88 * h)
        ..quadraticBezierTo(0.5 * w, 0.44 * h, 0.94 * w, 0.88 * h)
        ..lineTo(0.80 * w, 0.88 * h)
        ..quadraticBezierTo(0.5 * w, 0.62 * h, 0.20 * w, 0.88 * h)
        ..close();
      c.drawPath(b, p..color = k.stone);
      for (final (x, y) in const [(0.18, 0.72), (0.34, 0.61), (0.50, 0.57), (0.66, 0.61), (0.82, 0.72)]) {
        rect(x - 0.016, y, 0.032, 0.11, k.stoneB, 0.01);
      }
    case 9: // a school with its long row of windows
      rect(0.08, 0.48, 0.84, 0.44, k.wall, 0.02);
      rect(0.06, 0.44, 0.88, 0.055, k.roof, 0.015);
      poly([(0.34, 0.46), (0.50, 0.28), (0.66, 0.46)], k.roofB);
      for (final x in const [0.13, 0.25, 0.66, 0.78]) {
        rect(x, 0.57, 0.09, 0.13, k.pane, 0.012);
      }
      arch(0.42, 0.64, 0.16, 0.28, k.wood);
    default: // a mosque: its dome, its minaret and its arched door
      final white = k.shade(const Color(0xFFFAF4E8)), white2 = k.shade(const Color(0xFFE4DAC6)), green = k.shade(const Color(0xFF2F8F6B)), green2 = k.shade(const Color(0xFF23714F));
      rect(0.79, 0.20, 0.10, 0.72, white2, 0.01);
      rect(0.765, 0.34, 0.15, 0.03, white, 0.008);
      rect(0.765, 0.52, 0.15, 0.03, white, 0.008);
      poly([(0.78, 0.20), (0.84, 0.05), (0.90, 0.20)], green);
      rect(0.835, 0.015, 0.010, 0.05, k.shade(const Color(0xFFD9A94A)));
      rect(0.10, 0.52, 0.66, 0.40, white, 0.015);
      rect(0.08, 0.495, 0.70, 0.045, white2, 0.012);
      final d = Path()
        ..moveTo(0.23 * w, 0.50 * h)
        ..cubicTo(0.17 * w, 0.32 * h, 0.36 * w, 0.27 * h, 0.43 * w, 0.17 * h)
        ..cubicTo(0.50 * w, 0.27 * h, 0.69 * w, 0.32 * h, 0.63 * w, 0.50 * h)
        ..close();
      c.drawPath(d, p..color = green);
      final d2 = Path()
        ..moveTo(0.50 * w, 0.50 * h)
        ..cubicTo(0.56 * w, 0.36 * h, 0.48 * w, 0.26 * h, 0.43 * w, 0.17 * h)
        ..cubicTo(0.50 * w, 0.27 * h, 0.69 * w, 0.32 * h, 0.63 * w, 0.50 * h)
        ..close();
      c.drawPath(d2, p..color = green2);
      rect(0.424, 0.115, 0.012, 0.06, k.shade(const Color(0xFFD9A94A)));
      arch(0.34, 0.62, 0.18, 0.30, k.wood);
      arch(0.17, 0.62, 0.09, 0.15, k.pane);
      arch(0.60, 0.62, 0.09, 0.15, k.pane);
  }
  c.restore();
}

/// One building, beside its stage.
class CityPiece extends StatelessWidget {
  final int kind;
  final bool built;
  final Color tone;
  final double size;
  const CityPiece({super.key, required this.kind, required this.built, required this.tone, this.size = 84});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _PiecePaint(kind, built, tone, Theme.of(context).brightness == Brightness.dark));
}

class _PiecePaint extends CustomPainter {
  final int kind;
  final bool built, dark;
  final Color tone;
  const _PiecePaint(this.kind, this.built, this.tone, this.dark);
  @override
  void paint(Canvas canvas, Size size) => paintBuilding(canvas, Offset.zero & size, kind, dark: dark, tone: tone, built: built);
  @override
  bool shouldRepaint(_PiecePaint o) => o.kind != kind || o.built != built || o.dark != dark || o.tone != tone;
}

/// The child's own tree: a seed in the ground, then a shoot, then a trunk whose crown fills with leaves as the
/// stages go by, with a fruit for each gift. Rounds and soft lines only.
void paintTree(Canvas canvas, Size s, {required int done, required int gifts, required bool dark}) {
  final w = s.width, h = s.height;
  const leaf = Color(0xFF3FA66B), leafDeep = Color(0xFF2B8554), bark = Color(0xFF8A5A33), fruit = Color(0xFFE0A21F);
  final ground = Paint()..color = (dark ? const Color(0xFF6B4A2C) : const Color(0xFFC9A77A)).withValues(alpha: 0.85);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.86, w * 0.72, h * 0.09), Radius.circular(h * 0.05)), ground);
  if (done <= 0) {
    // a seed resting on the ground
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.82), width: w * 0.16, height: h * 0.11), Paint()..color = bark);
    return;
  }
  // how tall it stands: quickly at first, then slowly, never quite to the top
  final g = 1 - math.exp(-done / 22);
  final top = h * (0.80 - 0.56 * g);
  final trunk = Paint()
    ..color = bark
    ..strokeWidth = w * (0.05 + 0.07 * g)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  canvas.drawLine(Offset(w / 2, h * 0.87), Offset(w / 2, top + h * 0.10), trunk);
  if (done < 7) {
    // a shoot: a stem with a pair of leaves, and one more pair for each stage
    for (var k = 0; k < math.min(done, 3); k++) {
      final y = h * 0.74 - k * h * 0.10;
      for (final side in const [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(w / 2 + side * w * 0.11, y);
        canvas.rotate(side * -0.6);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.22, height: h * 0.11), Paint()..color = k.isEven ? leaf : leafDeep);
        canvas.restore();
      }
    }
    return;
  }
  // the crown: rounds laid in rings, more of them as the tree grows
  final n = (5 + done ~/ 6).clamp(5, 16);
  final cx = w / 2, cy = top + h * 0.06;
  final rad = w * (0.15 + 0.12 * g);
  final spots = <Offset>[Offset(cx, cy)];
  for (var k = 1; k < n; k++) {
    final ring = k <= 6 ? 1 : 2;
    final a = k * 2.399963;
    spots.add(Offset(cx + math.cos(a) * rad * 0.62 * ring, cy + math.sin(a) * rad * 0.46 * ring));
  }
  for (var k = spots.length - 1; k >= 0; k--) {
    canvas.drawCircle(spots[k], rad * (k == 0 ? 0.95 : 0.62), Paint()..color = k.isEven ? leaf : leafDeep);
  }
  final fr = math.min(gifts, 8);
  for (var k = 0; k < fr; k++) {
    final a = 0.9 + k * 2.399963;
    final o = Offset(cx + math.cos(a) * rad * 0.9, cy + math.sin(a) * rad * 0.62);
    canvas.drawCircle(o, w * 0.045, Paint()..color = Colors.white.withValues(alpha: 0.9));
    canvas.drawCircle(o, w * 0.034, Paint()..color = fruit);
  }
}

/// The city seen from afar, for the card over the road: the last things built, near one another, under a morning
/// or an evening sky, with the child's own tree among them.
class CityView extends StatelessWidget {
  /// The kinds built, oldest first, and their colours.
  final List<(int, Color)> built;
  final int done, gifts;
  const CityView({super.key, required this.built, required this.done, this.gifts = 0});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _CityPaint(built, done, gifts, Theme.of(context).brightness == Brightness.dark));
}

class _CityPaint extends CustomPainter {
  final List<(int, Color)> built;
  final int done, gifts;
  final bool dark;
  const _CityPaint(this.built, this.done, this.gifts, this.dark);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(18)));
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? const [Color(0xFF16233C), Color(0xFF36506E)] : const [Color(0xFFBFE3F4), Color(0xFFFBF1DC)]).createShader(r));
    // the sun of the day, the moon of the night
    c.drawCircle(Offset(s.width * 0.86, s.height * 0.24), s.height * 0.12, Paint()..color = dark ? const Color(0xFFF2EBD5) : const Color(0xFFFFD98A));
    // hills
    final hill = Paint()..color = dark ? const Color(0xFF27435A) : const Color(0xFFCFE3C2);
    c.drawPath(
        Path()
          ..moveTo(0, s.height * 0.70)
          ..quadraticBezierTo(s.width * 0.25, s.height * 0.40, s.width * 0.52, s.height * 0.68)
          ..quadraticBezierTo(s.width * 0.78, s.height * 0.44, s.width, s.height * 0.66)
          ..lineTo(s.width, s.height)
          ..lineTo(0, s.height)
          ..close(),
        hill);
    c.drawRect(Rect.fromLTRB(0, s.height * 0.86, s.width, s.height), Paint()..color = dark ? const Color(0xFF2B5641) : const Color(0xFFA9D39A));
    // as many as there is room for, the newest in front
    final size = s.height * 0.74;
    // the first place on the left is the tree's
    final wide = s.width - size * 0.72;
    final n = math.max(1, (wide / (size * 0.58)).floor());
    final show = built.length > n * 2 ? built.sublist(built.length - n * 2) : built;
    final back = show.length > n ? show.sublist(0, show.length - n) : const <(int, Color)>[];
    final front = show.length > n ? show.sublist(show.length - n) : show;
    void row(List<(int, Color)> l, double base, double sz, double shift) {
      final step = wide / n;
      for (var i = 0; i < l.length; i++) {
        final x = s.width - (i + 0.5) * step + shift;
        paintBuilding(c, Rect.fromLTWH(x - sz / 2, base - sz, sz, sz), l[i].$1, dark: dark, tone: l[i].$2);
      }
    }

    row(back, s.height * 0.90, size * 0.80, -wide / n * 0.5);
    row(front, s.height * 0.99, size, 0);
    if (built.isEmpty) {
      for (var i = 0; i < n; i++) {
        final x = s.width - (i + 0.5) * wide / n;
        paintBuilding(c, Rect.fromLTWH(x - size / 2, s.height * 0.99 - size, size, size), 0, dark: dark, tone: const Color(0xFF2F7D6B), built: false);
      }
    }
    c.save();
    c.translate(size * 0.02, s.height * 0.99 - size * 0.98);
    paintTree(c, Size.square(size), done: done, gifts: gifts, dark: dark);
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_CityPaint o) => o.done != done || o.gifts != gifts || o.dark != dark || o.built.length != built.length;
}
