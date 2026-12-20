import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/settings.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import 'common.dart';
import 'mushaf_lines.dart';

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

  // the first is the app's own page; the rest are for whoever wants another colour
  static const List<List<Color>> _bgs = [
    [Color(0xFFFBF8F1), Color(0xFFFBF8F1)],
    [Color(0xFFF7F1E1), Color(0xFFEADDBA)],
    [Color(0xFF062A22), Color(0xFF0F5C4A)],
    [Color(0xFF3B2A12), Color(0xFF7A5A26)],
    [Color(0xFF0E0E10), Color(0xFF2A2A30)],
  ];

  bool get light => bg < 2;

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
                  colors: _bgs[bg],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: kGold.withValues(alpha: 0.7), width: 1.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (withName) ...[
                      SurahFrame(s: ay.s, col: pageColors(ReadTheme.day), height: 44, forceNight: false),
                      const SizedBox(height: 12),
                    ],
                    Text('﴿${ay.text}﴾',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: quranFont(), fontSize: 24, height: 2.1, color: fg)),
                    const SizedBox(height: 10),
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
          Text(tr('الخلفية'), style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < _bgs.length; i++)
                GestureDetector(
                  onTap: () => setState(() => bg = i),
                  child: Container(
                    width: 46,
                    height: 46,
                    margin: const EdgeInsetsDirectional.only(end: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: _bgs[i]),
                      shape: BoxShape.circle,
                      border: Border.all(color: i == bg ? kGoldDeep : Colors.black12, width: i == bg ? 3 : 1),
                    ),
                  ),
                ),
            ],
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
