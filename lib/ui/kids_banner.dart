import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;

import '../services/kids.dart';
import '../services/lite.dart';
import '../services/tr.dart';
import 'common.dart';
import 'kids.dart' show openKids, paintKidBlocks;
import 'kids_city.dart' show paintBuilding;

/// The face of «وضع الأطفال»: a morning over the child's own town, its sun turning and its clouds passing, the
/// blocks of the first letters in front, and the road of stages going up to the mosque; at night a moon and lit
/// windows. On «تصفح» it stands under the tools, to the measure of «كلمة في صورة»; [strip]: the same as a card of the
/// strip at the head of the page.
class KidsBanner extends StatefulWidget {
  final bool strip;
  final VoidCallback? onTap;
  const KidsBanner({super.key, this.strip = false, this.onTap});
  @override
  State<KidsBanner> createState() => _KidsBannerState();
}

class _KidsBannerState extends State<KidsBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _sky = AnimationController(vsync: this, duration: const Duration(seconds: 60), value: 0.12);
  late final Endless _go = Endless(_sky, this);

  @override
  void initState() {
    super.initState();
    _go;
  }

  @override
  void dispose() {
    _go.dispose();
    _sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strip = widget.strip, dark = isDark(context);
    final h = strip ? 148.0 : 112.0;
    final r = BorderRadius.circular(strip ? 26 : 22);
    const shade = [Shadow(color: Color(0x40062B4A), blurRadius: 6, offset: Offset(0, 1))];
    return Semantics(
      button: true,
      label: tr('وضع الأطفال'),
      child: Material(
        color: const Color(0xFF2E86C8),
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap ?? () => openKids(context),
          child: SizedBox(
            height: h,
            child: LayoutBuilder(builder: (context, c) {
              final art = math.min(c.maxWidth * 0.52, h * 1.75);
              return Stack(children: [
                Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Sky(_sky, dark, Directionality.of(context) == TextDirection.rtl, art)))),
                Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Town(dark, Directionality.of(context) == TextDirection.rtl, art)))),
                PositionedDirectional(
                  start: strip ? 18 : 20,
                  top: strip ? 14 : 12,
                  bottom: strip ? 14 : 12,
                  width: math.max(130, c.maxWidth - art - (strip ? 22 : 24)),
                  child: ListenableBuilder(
                    listenable: KidsStore.I,
                    builder: (context, _) {
                      final st = KidsStore.I;
                      final begun = st.done > 0;
                      return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(tr('وضع الأطفال'), maxLines: 1, style: TextStyle(fontSize: strip ? 25 : 23, height: 1.35, fontWeight: FontWeight.w800, color: Colors.white, shadows: shade)),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(tr('من الحروف إلى حفظ القرآن'), maxLines: 1, style: TextStyle(fontSize: strip ? 14 : 12.5, height: 1.5, fontWeight: FontWeight.w600, color: Colors.white, shadows: shade)),
                        ),
                        SizedBox(height: strip ? 12 : 7),
                        Container(
                          padding: const EdgeInsetsDirectional.fromSTEB(13, 5, 9, 5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFFFC247)]),
                            boxShadow: const [BoxShadow(color: Color(0x33062B4A), blurRadius: 8, offset: Offset(0, 3))],
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(begun ? '${tr('المرحلة')} ${ar(st.current + 1)} • ${ar(st.starsAll)} ${tr('نجمة')}' : tr('ابدأ الطريق'),
                                    maxLines: 1, style: const TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w800, color: Color(0xFF4A3000))),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const FwdIcon(size: 14, color: Color(0xFF4A3000)),
                          ]),
                        ),
                      ]);
                    },
                  ),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

/// The sky with what moves in it: the sun turning on itself, two clouds passing; at night the moon and its small lights.
class _Sky extends CustomPainter {
  final Animation<double> t;
  final bool dark, rtl;
  final double art;
  _Sky(this.t, this.dark, this.rtl, this.art) : super(repaint: t);

  @override
  void paint(Canvas c, Size s) {
    c.save();
    // the picture is made with the town at its left; in a page read from the left it is turned over
    if (!rtl) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    final all = Offset.zero & s, h = s.height;
    c.drawRect(
        all,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: dark ? const [Color(0xFF17345E), Color(0xFF21497A), Color(0xFF3A6A96)] : const [Color(0xFF1F78BE), Color(0xFF3F9FDC), Color(0xFFA9DDF5)],
            stops: const [0, 0.5, 1],
          ).createShader(all));
    final a = t.value * 2 * math.pi;
    final o = Offset(art * 0.79, h * 0.26), r = h * 0.12;
    if (dark) {
      c.drawCircle(o, r * 2.3, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFF3D0).withValues(alpha: 0.34), const Color(0x00FFF3D0)]).createShader(Rect.fromCircle(center: o, radius: r * 2.3)));
      c.drawCircle(o, r * 1.1, Paint()..color = const Color(0xFFF7EFD8));
      c.drawCircle(o + Offset(-r * 0.3, r * 0.1), r * 0.22, Paint()..color = const Color(0xFFE4D9BC));
      c.drawCircle(o + Offset(r * 0.35, -r * 0.3), r * 0.15, Paint()..color = const Color(0xFFE4D9BC));
      for (final (i, x, y) in const [(0, 0.10, 0.16), (1, 0.30, 0.10), (2, 0.52, 0.20), (3, 1.18, 0.12), (4, 1.42, 0.22), (5, 1.66, 0.10)]) {
        c.drawCircle(Offset(art * x, h * y), 1.3, Paint()..color = Colors.white.withValues(alpha: 0.45 + 0.4 * math.sin(a * 9 + i * 1.7)));
      }
    } else {
      c.drawCircle(o, r * 2.6, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFE9A6).withValues(alpha: 0.75), const Color(0x00FFE9A6)]).createShader(Rect.fromCircle(center: o, radius: r * 2.6)));
      final ray = Paint()
        ..color = const Color(0xFFFFD65C)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.24;
      for (var i = 0; i < 12; i++) {
        final b = a * 3 + i * math.pi / 6;
        final d = Offset(math.cos(b), math.sin(b));
        c.drawLine(o + d * r * 1.32, o + d * r * (i.isEven ? 1.78 : 1.58), ray);
      }
      c.drawCircle(o, r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE680), Color(0xFFFFC53A)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }
    // the clouds go from side to side of the whole card and come in again
    void cloud(double at, double y, double k, double alpha) {
      final w = 58 * k, x = (at % 1) * (s.width + w * 2) - w;
      final p = Paint()..color = (dark ? const Color(0xFFB9CFE6) : Colors.white).withValues(alpha: alpha);
      c.drawPath(
          Path()
            ..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - w / 2, y - 5 * k, w, 12 * k), Radius.circular(6 * k)))
            ..addOval(Rect.fromCircle(center: Offset(x - 9 * k, y - 6 * k), radius: 10 * k))
            ..addOval(Rect.fromCircle(center: Offset(x + 8 * k, y - 4 * k), radius: 7.5 * k)),
          p);
    }

    cloud(t.value + 0.10, h * 0.20, h / 118, dark ? 0.16 : 0.50);
    cloud(t.value + 0.62, h * 0.36, h / 160, dark ? 0.12 : 0.36);
    c.restore();
  }

  @override
  bool shouldRepaint(_Sky o) => o.dark != dark || o.rtl != rtl || o.art != art;
}

/// What stands still: the hills, the houses and the mosque, the road with its stages, and the blocks.
class _Town extends CustomPainter {
  final bool dark, rtl;
  final double art;
  const _Town(this.dark, this.rtl, this.art);

  @override
  void paint(Canvas c, Size s) {
    final h = s.height, w = s.width;
    // the letters are never turned over, so the blocks are drawn apart from the rest
    c.save();
    if (!rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    c.drawPath(
        Path()
          ..moveTo(0, h * 0.62)
          ..quadraticBezierTo(art * 0.35, h * 0.44, art * 0.85, h * 0.68)
          ..quadraticBezierTo(art * 1.25, h * 0.88, w, h * 0.86)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = dark ? const Color(0xFF2C6A5A) : const Color(0xFF8FD08A));
    void house(int kind, double x, double base, double size, Color tone) => paintBuilding(c, Rect.fromLTWH(x - size / 2, base - size, size, size), kind, dark: dark, tone: tone);
    house(1, art * 0.10, h * 0.80, h * 0.44, const Color(0xFFC2603F));
    house(0, art * 0.86, h * 0.87, h * 0.40, const Color(0xFF3D7FD9));
    house(10, art * 0.43, h * 0.90, h * 0.80, const Color(0xFF2F7D6B));
    c.drawPath(
        Path()
          ..moveTo(0, h * 0.86)
          ..quadraticBezierTo(art * 0.45, h * 0.76, art * 0.95, h * 0.88)
          ..quadraticBezierTo(art * 1.3, h * 0.97, w, h * 0.92)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = dark ? const Color(0xFF1F5347) : const Color(0xFF5DB368));
    c.restore();
    final k = h * 0.50;
    c.save();
    c.translate(rtl ? art * 0.62 : w - art * 0.62 - k, h * 0.985 - k);
    paintKidBlocks(c, Size.square(k), dark);
    c.restore();
  }

  @override
  bool shouldRepaint(_Town o) => o.dark != dark || o.rtl != rtl || o.art != art;
}
