import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The gold of the covers' tooling, and its deeper shade.
const Color kCoverGold = Color(0xFFD9BC70);
const Color kCoverGoldDeep = Color(0xFFA9883E);

/// The cloth colours of the old printed books: each book keeps one of them.
const List<Color> kClothColors = [
  Color(0xFF1F4A3A), // green
  Color(0xFF5E1F24), // maroon
  Color(0xFF1F2D4A), // navy
  Color(0xFF4E3420), // brown
  Color(0xFF3E4A2A), // olive
  Color(0xFF1E4A4E), // teal
  Color(0xFF4A1F33), // burgundy
  Color(0xFF26231F), // black
  Color(0xFF2E2A4F), // indigo
  Color(0xFF6A3A1E), // rust
];

/// The colours some books are known by; any other takes one of the cloths by its name.
const Map<String, Color> _known = {
  'bukhari': Color(0xFF1F4A3A),
  'muslim': Color(0xFF5E1F24),
  'muslim2': Color(0xFF5E1F24),
  'riyad': Color(0xFF1F2D4A),
  'riyad2': Color(0xFF1F2D4A),
  'fadail_abuubayd': Color(0xFF4E3420),
  'akhlaq': Color(0xFF3E4A2A),
  'tibyan': Color(0xFF1E4A4E),
  'tuhfa': Color(0xFF4A1F33),
  'jazariyya': Color(0xFF2E2A4F),
  'fiqh': Color(0xFF6A3A1E),
  'hisn': Color(0xFF1F4A3A),
  'dua': Color(0xFF1E4A4E),
  'asma': Color(0xFF4E3420),
  'muyassar': Color(0xFF1F4A3A),
};

/// The books shown by their own old printed title page (editions too old to belong to anyone today):
/// صحيح البخاري from the Sultaniyya print (Bulaq 1311 AH), صحيح مسلم from the Istanbul print (1329 AH).
const Map<String, String> kOldTitlePages = {
  'bukhari': 'assets/images/covers/bukhari.jpg',
  'muslim2': 'assets/images/covers/muslim2.jpg',
};

Color clothOf(String id) {
  final k = _known[id];
  if (k != null) return k;
  var h = 0;
  for (final c in id.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return kClothColors[h % kClothColors.length];
}

/// A book as it stands on a shelf: a cloth-bound cover tooled in gold, its spine with the raised bands
/// on the right (an Arabic book opens from the right), a double frame, corner pieces, and its name in a
/// gold cartouche with the edition and the author under it. Drawn, so it costs nothing and is sharp at
/// every size; below a small size only the tooling is drawn.
class ClassicCover extends StatelessWidget {
  final String title;
  final String? edition, author;
  final Color color;
  final double width;

  /// The book's old printed title page: shown as the cover, bound in the book's cloth.
  final String? image;
  const ClassicCover({super.key, required this.title, this.edition, this.author, required this.color, this.width = 96, this.image});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: width * 1.42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(width * 0.05), right: Radius.circular(width * 0.02)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: width * 0.1, offset: Offset(0, width * 0.05)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 2, offset: const Offset(0, 1)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          // the printed title page (the book's own old one, or one set in type as the old presses
          // set theirs), then the cloth spine on the right with its raised bands
          Expanded(
            child: image == null
                ? _TitlePage(title, edition, author, width)
                : Image.asset(image!,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    cacheWidth: (width * 3).round(),
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => _TitlePage(title, edition, author, width)),
          ),
          Container(
            width: width * 0.075,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Color.lerp(color, Colors.black, 0.35)!, color, Color.lerp(color, Colors.black, 0.25)!]),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (var i = 0; i < 4; i++) Container(height: 1.4, color: kCoverGold.withValues(alpha: 0.75)),
            ]),
          ),
        ]),
      );
}

/// A title page as the old presses set theirs: cream paper, a double-ruled frame, the name of the
/// book in a penned hand, in red ink or black, a small rule, the author, and the print at the foot.
class _TitlePage extends StatelessWidget {
  final String title;
  final String? edition, author;
  final double width;
  const _TitlePage(this.title, this.edition, this.author, this.width);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2A2017), red = Color(0xFF8A2A1C);
    final mini = width < 64;
    final u = width / 100;
    // the pages differ a little, as real ones do: the ink of the title, and the tone of the paper
    final k = title.runes.fold<int>(0, (a, b) => a + b) % 3;
    final hair = math.max(0.5, 0.55 * u);
    Widget orn() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 13 * u, height: hair, color: ink.withValues(alpha: 0.6)),
          Container(
            width: 3.2 * u,
            height: 3.2 * u,
            margin: EdgeInsets.symmetric(horizontal: 2 * u),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink.withValues(alpha: 0.7), width: hair)),
          ),
          Container(width: 13 * u, height: hair, color: ink.withValues(alpha: 0.6)),
        ]);
    final n = title.length;
    final ts = (n <= 12 ? 15.5 : (n <= 24 ? 12.6 : 10.4)) * u * (mini ? 1.12 : 1);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: k == 0 ? const [Color(0xFFF7EFDC), Color(0xFFE8DBBB)] : (k == 1 ? const [Color(0xFFF4EEE0), Color(0xFFE3D9C3)] : const [Color(0xFFF8F0D9), Color(0xFFEBDDB6)]),
        ),
      ),
      padding: EdgeInsets.all(5.2 * u),
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: ink.withValues(alpha: 0.82), width: math.max(0.8, 1.05 * u))),
        padding: EdgeInsets.all(1.7 * u),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: ink.withValues(alpha: 0.5), width: hair)),
          padding: EdgeInsets.fromLTRB(3.5 * u, 5 * u, 3.5 * u, 4 * u),
          child: Column(children: [
            if (!mini) orn(),
            Expanded(
              flex: 6,
              child: Center(
                child: Text(title,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    maxLines: mini ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontFamily: 'Ruqaa', fontWeight: FontWeight.w700, fontSize: ts, height: 1.4, color: k == 1 ? ink : red)),
              ),
            ),
            if (!mini && author != null && author!.isNotEmpty) ...[
              orn(),
              SizedBox(height: 3 * u),
              Text('تأليف',
                  textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'NotoNaskh', fontSize: 6 * u, height: 1.3, color: ink.withValues(alpha: 0.65))),
              Text(author!,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontFamily: 'NotoNaskh', fontWeight: FontWeight.w700, fontSize: 7.3 * u, height: 1.5, color: ink)),
            ],
            if (!mini) const Spacer(flex: 2),
            if (!mini && edition != null && edition!.isNotEmpty) ...[
              Container(height: hair, color: ink.withValues(alpha: 0.45)),
              SizedBox(height: 2 * u),
              Text(edition!,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontFamily: 'NotoNaskh', fontSize: 5.6 * u, height: 1.3, color: ink.withValues(alpha: 0.75))),
            ],
          ]),
        ),
      ),
    );
  }
}

class _ClothPainter extends CustomPainter {
  final String title;
  final String? edition, author;
  final Color color;
  _ClothPainter(this.title, this.edition, this.author, this.color);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final mini = w < 64;
    final body = RRect.fromRectAndCorners(Offset.zero & s,
        topLeft: Radius.circular(w * 0.05), bottomLeft: Radius.circular(w * 0.05), topRight: Radius.circular(w * 0.02), bottomRight: Radius.circular(w * 0.02));
    c.save();
    c.clipRRect(body);
    // the cloth, lit from the top left
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, 0.12)!, color, Color.lerp(color, Colors.black, 0.32)!],
            stops: const [0, 0.45, 1],
          ).createShader(Offset.zero & s));
    // the grain of the cloth: fine diagonal threads
    final grain = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 0.6;
    for (var x = -h; x < w; x += mini ? 3.0 : 2.4) {
      c.drawLine(Offset(x, h), Offset(x + h, 0), grain);
    }
    // the spine on the right, darker, with its hinge and raised bands
    final sw = w * 0.13;
    final spine = Rect.fromLTWH(w - sw, 0, sw, h);
    c.drawRect(
        spine,
        Paint()
          ..shader = LinearGradient(colors: [Color.lerp(color, Colors.black, 0.45)!, Color.lerp(color, Colors.black, 0.25)!, Color.lerp(color, Colors.black, 0.5)!])
              .createShader(spine));
    c.drawLine(Offset(w - sw, 0), Offset(w - sw, h), Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = math.max(0.8, w * 0.012));
    c.drawLine(Offset(w - sw + w * 0.014, 0), Offset(w - sw + w * 0.014, h), Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = math.max(0.5, w * 0.006));
    final gold = Paint()
      ..color = kCoverGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, w * 0.012);
    for (final y in [0.12, 0.34, 0.66, 0.88]) {
      c.drawLine(Offset(w - sw + w * 0.02, h * y - w * 0.012), Offset(w - w * 0.015, h * y - w * 0.012), gold);
      c.drawLine(Offset(w - sw + w * 0.02, h * y + w * 0.012), Offset(w - w * 0.015, h * y + w * 0.012), gold);
    }
    // the double frame
    final fr = Rect.fromLTRB(w * 0.08, w * 0.08, w - sw - w * 0.05, h - w * 0.08);
    c.drawRect(fr, gold..strokeWidth = math.max(0.8, w * 0.016));
    final fr2 = fr.deflate(w * 0.035);
    c.drawRect(fr2, gold..strokeWidth = math.max(0.5, w * 0.008));
    // the corner pieces: a gold quarter-flower in each corner of the inner frame
    final fill = Paint()..color = kCoverGold;
    for (final (cx, cy, sx, sy) in [
      (fr2.left, fr2.top, 1.0, 1.0),
      (fr2.right, fr2.top, -1.0, 1.0),
      (fr2.left, fr2.bottom, 1.0, -1.0),
      (fr2.right, fr2.bottom, -1.0, -1.0),
    ]) {
      final r = w * 0.09;
      final p = Path()
        ..moveTo(cx, cy)
        ..lineTo(cx + sx * r, cy)
        ..quadraticBezierTo(cx + sx * r * 0.55, cy + sy * r * 0.2, cx + sx * r * 0.45, cy + sy * r * 0.45)
        ..quadraticBezierTo(cx + sx * r * 0.2, cy + sy * r * 0.55, cx, cy + sy * r)
        ..close();
      c.drawPath(p, fill);
      c.drawCircle(Offset(cx + sx * r * 0.62, cy + sy * r * 0.62), w * 0.012, fill);
    }
    final midX = (fr2.left + fr2.right) / 2;
    // the cartouche that carries the name
    final cart = Rect.fromCenter(center: Offset(midX, h * 0.42), width: fr2.width * 0.84, height: h * (mini ? 0.26 : 0.34));
    final lobe = cart.height * 0.18;
    final cp = Path()
      ..moveTo(cart.left + lobe, cart.top)
      ..lineTo(cart.right - lobe, cart.top)
      ..arcToPoint(Offset(cart.right, cart.top + lobe), radius: Radius.circular(lobe), clockwise: false)
      ..lineTo(cart.right, cart.bottom - lobe)
      ..arcToPoint(Offset(cart.right - lobe, cart.bottom), radius: Radius.circular(lobe), clockwise: false)
      ..lineTo(cart.left + lobe, cart.bottom)
      ..arcToPoint(Offset(cart.left, cart.bottom - lobe), radius: Radius.circular(lobe), clockwise: false)
      ..lineTo(cart.left, cart.top + lobe)
      ..arcToPoint(Offset(cart.left + lobe, cart.top), radius: Radius.circular(lobe), clockwise: false)
      ..close();
    c.drawPath(cp, Paint()..color = Color.lerp(color, Colors.black, 0.28)!);
    c.drawPath(cp, gold..strokeWidth = math.max(0.6, w * 0.012));
    // small diamonds above and under the cartouche
    for (final y in [cart.top - w * 0.07, cart.bottom + w * 0.07]) {
      final d = w * 0.03;
      c.drawPath(
          Path()
            ..moveTo(midX, y - d)
            ..lineTo(midX + d, y)
            ..lineTo(midX, y + d)
            ..lineTo(midX - d, y)
            ..close(),
          fill);
      c.drawLine(Offset(midX - w * 0.14, y), Offset(midX - d * 1.6, y), gold..strokeWidth = math.max(0.5, w * 0.006));
      c.drawLine(Offset(midX + d * 1.6, y), Offset(midX + w * 0.14, y), gold);
    }
    if (mini) {
      // too small for letters: two gold lines stand for the name
      final l = Paint()
        ..color = kCoverGold
        ..strokeWidth = math.max(1, w * 0.035)
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(cart.left + cart.width * 0.18, cart.center.dy - cart.height * 0.16), Offset(cart.right - cart.width * 0.18, cart.center.dy - cart.height * 0.16), l);
      c.drawLine(Offset(cart.left + cart.width * 0.3, cart.center.dy + cart.height * 0.18), Offset(cart.right - cart.width * 0.3, cart.center.dy + cart.height * 0.18), l);
    } else {
      // the name, as large as fits in three lines
      var fs = w * 0.14;
      late TextPainter tp;
      while (true) {
        tp = TextPainter(
          text: TextSpan(text: title, style: TextStyle(fontFamily: 'NotoNaskh', fontWeight: FontWeight.w700, fontSize: fs, height: 1.25, color: kCoverGold)),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          maxLines: 3,
        )..layout(maxWidth: cart.width * 0.86);
        if ((!tp.didExceedMaxLines && tp.height <= cart.height * 0.9) || fs < w * 0.07) break;
        fs *= 0.92;
      }
      tp.paint(c, Offset(cart.center.dx - tp.width / 2, cart.center.dy - tp.height / 2));
      void small(String? t, double y, double size) {
        if (t == null || t.isEmpty) return;
        final p = TextPainter(
          text: TextSpan(text: t, style: TextStyle(fontFamily: 'NotoNaskh', fontWeight: FontWeight.w600, fontSize: size, height: 1.2, color: kCoverGold.withValues(alpha: 0.88))),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: fr2.width * 0.9);
        p.paint(c, Offset(midX - p.width / 2, y - p.height / 2));
      }

      small(edition, cart.bottom + w * 0.16, w * 0.068);
      small(author, fr2.bottom - w * 0.1, w * 0.072);
    }
    // a soft light across the top of the cover
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-0.6, -0.9), radius: 1.1, colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)])
              .createShader(Offset.zero & s));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _ClothPainter o) => o.title != title || o.color != color || o.edition != edition || o.author != author;
}

/// The mushaf as it lies on the table: a black board, a wide gold border of knotwork between two lines,
/// a thin inner frame, gold corner pieces, and in the middle the gold medallion — an almond with a
/// scalloped edge, its pendants above and below, and the round seal with «القرآن الكريم» in it.
class MushafCover extends StatelessWidget {
  final double size;

  /// A riwaya other than حفص: its own printed mushaf, from the photos he chose.
  final String? riwaya;
  const MushafCover({super.key, this.size = 40, this.riwaya});
  @override
  Widget build(BuildContext context) => Container(
        width: size * 0.72,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.035),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.38), blurRadius: size * 0.09, offset: Offset(0, size * 0.04)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        // the photo of the printed mushaf; the drawn one stays beneath if the photo cannot be read.
        child: Image.asset(riwaya == null || riwaya == 'hafs' ? 'assets/images/mushaf_cover.jpg' : 'assets/images/riwaya/$riwaya.jpg',
            fit: BoxFit.cover,
            cacheWidth: (size * 0.72 * 3).round(),
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => CustomPaint(painter: _MushafPainter())),
      );
}

class _MushafPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final small = h < 60;
    final board = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(h * 0.035));
    c.save();
    c.clipRRect(board);
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF26262B), Color(0xFF111114), Color(0xFF070708)])
              .createShader(Offset.zero & s));
    // the spine edge on the right
    final sw = w * 0.05;
    c.drawRect(Rect.fromLTWH(w - sw, 0, sw, h), Paint()..color = const Color(0xFF050506));
    c.drawLine(Offset(w - sw, 0), Offset(w - sw, h), Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = math.max(0.5, w * 0.008));
    final goldShader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF0D88E), kCoverGold, Color(0xFFB8933F), Color(0xFFE6CB7C)])
        .createShader(Offset.zero & s);
    final line = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, w * 0.012);
    final fill = Paint()..shader = goldShader;
    // the wide border: two lines and the knotwork between them
    final outer = Rect.fromLTRB(w * 0.06, w * 0.06, w - sw - w * 0.05, h - w * 0.06);
    final band = w * 0.085;
    final inner = outer.deflate(band);
    c.drawRect(outer, line);
    c.drawRect(inner, line);
    // knots: a small gold ring at every step around the band, a dot between rings
    final step = band * 0.9;
    final mid = outer.deflate(band / 2);
    final ring = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5, band * 0.13);
    void knotsAlong(Offset a, Offset b) {
      final len = (b - a).distance;
      final n = math.max(1, (len / step).floor());
      for (var i = 0; i <= n; i++) {
        final p = Offset.lerp(a, b, i / n)!;
        c.drawCircle(p, band * 0.27, ring);
        if (i < n) c.drawCircle(Offset.lerp(a, b, (i + 0.5) / n)!, band * 0.1, fill);
      }
    }

    knotsAlong(mid.topLeft, mid.topRight);
    knotsAlong(mid.bottomLeft, mid.bottomRight);
    knotsAlong(mid.topLeft, mid.bottomLeft);
    knotsAlong(mid.topRight, mid.bottomRight);
    // the thin inner frame and the corner pieces of the field
    final field = inner.deflate(w * 0.03);
    c.drawRect(field, line..strokeWidth = math.max(0.5, w * 0.007));
    // the corner pieces of the field: a gold quarter-rosette, two arcs and a leaf
    final thin = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5, w * 0.008);
    for (final (cx, cy, sx, sy) in [
      (field.left, field.top, 1.0, 1.0),
      (field.right, field.top, -1.0, 1.0),
      (field.left, field.bottom, 1.0, -1.0),
      (field.right, field.bottom, -1.0, -1.0),
    ]) {
      final r = w * 0.11;
      final o = Offset(cx, cy);
      final start = sx > 0 ? (sy > 0 ? 0.0 : -math.pi / 2) : (sy > 0 ? math.pi / 2 : math.pi);
      c.drawArc(Rect.fromCircle(center: o, radius: r), start, math.pi / 2, false, thin);
      c.drawArc(Rect.fromCircle(center: o, radius: r * 0.7), start, math.pi / 2, true, fill);
      final m = Offset(cx + sx * r * 0.82, cy + sy * r * 0.82);
      c.drawCircle(m, w * 0.014, fill);
    }
    // the medallion: an almond with a scalloped edge
    final cx = field.center.dx, cy = field.center.dy;
    final ax = field.width * 0.30, ay = field.height * 0.30;
    // a pointed almond: wide in the middle, coming to a point at the top and the bottom
    Path almond(double rx, double ry, {double scallop = 0, int lobes = 26}) {
      final p = Path();
      const n = 220;
      for (var i = 0; i <= n; i++) {
        final t = i / n * 2 * math.pi;
        final sn = math.sin(t);
        var x = rx * sn.sign * math.pow(sn.abs(), 1.7).toDouble();
        var y = -ry * math.cos(t);
        if (scallop > 0) {
          final k = 1 + scallop * math.cos(t * lobes).abs();
          x *= k;
          y *= 1 + scallop * 0.35 * math.cos(t * lobes).abs();
        }
        if (i == 0) {
          p.moveTo(cx + x, cy + y);
        } else {
          p.lineTo(cx + x, cy + y);
        }
      }
      return p..close();
    }

    c.drawPath(almond(ax, ay, scallop: small ? 0.04 : 0.06), fill);
    c.drawPath(almond(ax * 0.84, ay * 0.86), Paint()..color = const Color(0xFF121215));
    if (!small) {
      // a ring of gold dots inside the almond
      for (var i = 0; i < 30; i++) {
        final t = (i + 0.5) / 30 * 2 * math.pi;
        final sn = math.sin(t);
        c.drawCircle(Offset(cx + ax * 0.72 * sn.sign * math.pow(sn.abs(), 1.7).toDouble(), cy - ay * 0.74 * math.cos(t)), w * 0.0105, fill);
      }
    }
    // the pendants above and below the medallion
    for (final d in [-1.0, 1.0]) {
      final py = cy + d * ay * 1.06;
      final tip = cy + d * ay * 1.40;
      final pw = w * 0.055;
      c.drawCircle(Offset(cx, tip + d * pw * 0.55), pw * 0.42, fill);
      c.drawPath(
          Path()
            ..moveTo(cx, py)
            ..quadraticBezierTo(cx + pw * 1.6, (py + tip) / 2, cx, tip)
            ..quadraticBezierTo(cx - pw * 1.6, (py + tip) / 2, cx, py)
            ..close(),
          fill);
    }
    // the round seal with the name, in a ring of small gold petals
    final rr = ax * 0.58;
    if (!small) {
      for (var i = 0; i < 16; i++) {
        final t = i / 16 * 2 * math.pi;
        final o = Offset(cx + math.cos(t) * rr * 1.13, cy + math.sin(t) * rr * 1.13);
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(t);
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: rr * 0.2, height: rr * 0.1), fill);
        c.restore();
      }
    }
    c.drawCircle(Offset(cx, cy), rr, Paint()..color = const Color(0xFF0C0C0E));
    c.drawCircle(Offset(cx, cy), rr, line..strokeWidth = math.max(0.5, w * 0.012));
    c.drawCircle(Offset(cx, cy), rr * 0.86, line..strokeWidth = math.max(0.4, w * 0.006));
    if (small) {
      c.drawCircle(Offset(cx, cy), rr * 0.4, fill);
    } else {
      final tp = TextPainter(
        text: TextSpan(
            text: 'القرآن\nالكريم',
            style: TextStyle(fontFamily: 'Ruqaa', fontWeight: FontWeight.w700, fontSize: rr * 0.56, height: 1.05, foreground: Paint()..shader = goldShader)),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: rr * 1.8);
      tp.paint(c, Offset(cx - tp.width / 2, cy - tp.height / 2));
    }
    // the gloss of the board
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-0.7, -0.85), radius: 1.0, colors: [Colors.white.withValues(alpha: 0.12), Colors.white.withValues(alpha: 0)])
              .createShader(Offset.zero & s));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
