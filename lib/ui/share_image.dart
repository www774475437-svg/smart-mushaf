import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/settings.dart';
import 'package:flutter/rendering.dart';
import '../services/share.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'mushaf_lines.dart';

/// The shapes of a picture's frame.
const List<String> kCardShapes = ['إطار', 'إطاران', 'زوايا', 'بلا إطار'];

/// The grounds of a picture.
// the first is the app's own page; the rest are for whoever wants another colour
const List<List<Color>> kCardGrounds = [
    [Color(0xFFFBF8F1), Color(0xFFFBF8F1)],
    [Color(0xFFF7F1E1), Color(0xFFEADDBA)],
    [Color(0xFF062A22), Color(0xFF0F5C4A)],
    [Color(0xFF3B2A12), Color(0xFF7A5A26)],
    [Color(0xFF0E0E10), Color(0xFF2A2A30)],
    // light ones
    [Color(0xFFF3F6EC), Color(0xFFDDE7CB)],
    [Color(0xFFF9F0EB), Color(0xFFECD8CC)],
    [Color(0xFFF0F4F8), Color(0xFFD8E3EC)],
    [Color(0xFFF4F2F7), Color(0xFFE0DBEA)],
    // dark ones
    [Color(0xFF0B1B33), Color(0xFF1F3F6E)],
    [Color(0xFF3A0F16), Color(0xFF7A2A33)],
    [Color(0xFF0C2F36), Color(0xFF1C6570)],
    [Color(0xFF26312A), Color(0xFF55685A)],
    [Color(0xFF2B1B3A), Color(0xFF5A3F78)],
  ];

class ShareImageScreen extends StatefulWidget {
  final int g;
  final String? tafsir, tafsirName;
  const ShareImageScreen({super.key, required this.g, this.tafsir, this.tafsirName});
  @override
  State<ShareImageScreen> createState() => _ShareImageScreenState();
}

class _ShareImageScreenState extends State<ShareImageScreen> {
  final GlobalKey _key = GlobalKey();
  int bg = 0;
  bool withTafsir = true;
  bool withName = true;
  bool busy = false;

  /// The ayah's letters coloured by the rules of tajweed, as the mushaf colours them, or all in one ink.
  bool coloured = true;

  /// The shape of the card: one frame, two frames, corners only, or no frame at all.
  int shape = 0;
  /// A light ground takes dark letters, and a dark one light letters.
  bool get light => kCardGrounds[bg].first.computeLuminance() > 0.5;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final ay = QuranData.I.ayahs[widget.g];
      final file = XFile.fromData(data!.buffer.asUint8List(),
          mimeType: 'image/png', name: 'ayah_${ay.s}_${ay.a}.png');
      await Share.shareXFiles([file], text: 'سورة ${surahName(ay.s)}: ${ay.a}');
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ay = QuranData.I.ayahs[widget.g];
    final fg = light ? const Color(0xFF2A2116) : Colors.white;
    final tafsir = widget.tafsir;
    var shortTafsir = tafsir ?? '';
    if (shortTafsir.length > 1100) shortTafsir = '${shortTafsir.substring(0, 1100)}…';
    // a long tafsir is set smaller so the picture stays one neat card
    final n = shortTafsir.length;
    final tfs = n > 800 ? 11.5 : (n > 500 ? 12.5 : (n > 280 ? 13.5 : 14.5));
    final gold = light ? kGoldDeep : kGold;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مشاركة كصورة'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.all(16)),
        children: [
          RepaintBoundary(
            key: _key,
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: kCardGrounds[bg],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: CardFrame(
                shape: shape,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (withName) ...[
                      SurahFrame(s: ay.s, col: pageColors(ReadTheme.day), height: 44, forceNight: false),
                      const SizedBox(height: 12),
                    ],
                    // the ayah as the mushaf writes it, the very letters of «آية اليوم»
                    MushafAyah(ay.g, size: 25, ink: fg, dark: !light, tajweed: coloured),
                    const SizedBox(height: 12),
                    Text('سورة ${surahName(ay.s)} • الآية ${ar(ay.a)}', style: TextStyle(color: gold, fontWeight: FontWeight.w700)),
                    if (tafsir != null && withTafsir) ...[
                      const SizedBox(height: 14),
                      Container(height: 1, color: kGold.withValues(alpha: 0.4)),
                      const SizedBox(height: 12),
                      Text(shortTafsir,
                          textAlign: TextAlign.justify,
                          style: TextStyle(color: fg.withValues(alpha: 0.9), fontSize: tfs, height: 1.8)),
                      if ((widget.tafsirName ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(widget.tafsirName!, style: TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset('assets/images/logo.png', width: 20, height: 20),
                        ),
                        const SizedBox(width: 6),
                        Text(tr('تبيان القرآن'), style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(tr('شكل البطاقة'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < kCardShapes.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: i == kCardShapes.length - 1 ? 0 : 8),
                    child: ShapeChoice(shape: i, label: tr(kCardShapes[i]), on: i == shape, onTap: () => setState(() => shape = i)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(tr('الخلفية'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < kCardGrounds.length; i++)
                GestureDetector(
                  onTap: () => setState(() => bg = i),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: kCardGrounds[i]),
                      shape: BoxShape.circle,
                      border: Border.all(color: i == bg ? kGoldDeep : Colors.black12, width: i == bg ? 3 : 1),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('تلوين أحكام التجويد')),
            value: coloured,
            onChanged: (v) => setState(() => coloured = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('اسم السورة في أعلى الصورة')),
            value: withName,
            onChanged: (v) => setState(() => withName = v),
          ),
          if (tafsir != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('إظهار التفسير في الصورة')),
              value: withTafsir,
              onChanged: (v) => setState(() => withTafsir = v),
            ),
          const SizedBox(height: 12),
          SoftButton(label: tr('مشاركة الصورة'), icon: Sf.share_rounded, onTap: busy ? null : _share),
        ],
      ),
    );
  }
}

/// The card's frame in its four shapes, drawn in the gold of the app.
class CardFrame extends StatelessWidget {
  final int shape;
  final Widget child;
  const CardFrame({super.key, required this.shape, required this.child});
  @override
  Widget build(BuildContext context) {
    final line = kGold.withValues(alpha: 0.7);
    switch (shape) {
      case 1:
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(border: Border.all(color: line, width: 1.6), borderRadius: BorderRadius.circular(18)),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: kGold.withValues(alpha: 0.45), width: 0.8), borderRadius: BorderRadius.circular(14)),
            child: child,
          ),
        );
      case 2:
        return CustomPaint(painter: _CornersPaint(line), child: Padding(padding: const EdgeInsets.all(18), child: child));
      case 3:
        return Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: child);
      default:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(border: Border.all(color: line, width: 1.2), borderRadius: BorderRadius.circular(16)),
          child: child,
        );
    }
  }
}

/// Four corners only, each a short rounded turn of the line.
class _CornersPaint extends CustomPainter {
  final Color c;
  _CornersPaint(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = c;
    const len = 26.0, rad = 12.0;
    for (final (fx, fy) in const [(false, false), (true, false), (false, true), (true, true)]) {
      canvas.save();
      canvas.translate(fx ? s.width : 0, fy ? s.height : 0);
      canvas.scale(fx ? -1 : 1, fy ? -1 : 1);
      canvas.drawPath(
          Path()
            ..moveTo(0, len)
            ..lineTo(0, rad)
            ..arcToPoint(const Offset(rad, 0), radius: const Radius.circular(rad))
            ..lineTo(len, 0),
          p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CornersPaint old) => old.c != c;
}

/// One of the shapes to choose: a small drawing of it and its name.
class ShapeChoice extends StatelessWidget {
  final int shape;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const ShapeChoice({super.key, required this.shape, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final brown = accentOf(isDark(context));
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: on ? brown.withValues(alpha: isDark(context) ? 0.26 : 0.12) : cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? brown : cs.onSurface.withValues(alpha: 0.10), width: on ? 1.6 : 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 34,
            height: 26,
            child: IgnorePointer(
              child: FittedBox(
                child: SizedBox(
                  width: 68,
                  height: 52,
                  child: CardFrame(shape: shape, child: Center(child: Container(width: 26, height: 2.4, decoration: BoxDecoration(color: brown.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(2))))),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? brown : cs.onSurface)),
        ]),
      ),
    );
  }
}
