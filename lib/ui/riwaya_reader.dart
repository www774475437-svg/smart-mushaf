import 'package:flutter/material.dart' hide Icon;

import '../data/quran.dart';
import '../data/riwaya.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import 'common.dart';
import 'mushaf_lines.dart' show SurahFrame;

/// A reading other than حفص as a mushaf: its pages as مجمع الملك فهد printed them, fifteen lines each,
/// in its own font, turned one by one as the pages of مصحف المدينة are.
class RiwayaReader extends StatefulWidget {
  final String riwayaId;
  final int surah;

  /// The ayah to open at (in the counting of حفص; the nearest one of the reading is found).
  final int ayah;
  const RiwayaReader({super.key, required this.riwayaId, required this.surah, this.ayah = 1});
  @override
  State<RiwayaReader> createState() => _RiwayaReaderState();
}

class _RiwayaReaderState extends State<RiwayaReader> {
  RiwayaBook? _b;
  Object? _err;
  PageController? _pc;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    RiwayaService.I.book(widget.riwayaId).then((b) {
      if (!mounted) return;
      final p = b.pageAt(widget.surah, widget.ayah).clamp(1, 604);
      setState(() {
        _b = b;
        _page = p;
        _pc = PageController(initialPage: p - 1);
      });
    }, onError: (Object e) {
      if (mounted) setState(() => _err = e);
    });
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = pageColors(AppSettings.I.theme);
    final rw = riwayaById(widget.riwayaId);
    final top = MediaQuery.paddingOf(context).top;
    final b = _b;
    Widget body;
    if (_err != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Text(tr('لم تُحمَّل هذه الرواية بعد، حمّلها من «الرواية والطبعة».'),
              textAlign: TextAlign.center, style: TextStyle(color: col.text, fontSize: 15, height: 1.7)),
        ),
      );
    } else if (b == null || _pc == null) {
      body = Center(child: CircularProgressIndicator(color: col.accent));
    } else {
      body = PageView.builder(
        controller: _pc,
        itemCount: 604,
        onPageChanged: (i) => setState(() => _page = i + 1),
        itemBuilder: (_, i) => RepaintBoundary(child: _RiwayaPage(book: b, page: i + 1, col: col)),
      );
    }
    return Scaffold(
      backgroundColor: col.bg,
      body: Stack(children: [
        Positioned.fill(child: Padding(padding: EdgeInsets.only(top: top + 58), child: body)),
        // the bar, in the page's own colour, fading into it as everywhere in the app
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: IgnorePointer(
            child: Container(
              height: top + 70,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [col.bg, col.bg, col.bg.withValues(alpha: 0)],
                  stops: const [0, 0.8, 1],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: top + 6,
          left: 14,
          right: 14,
          child: Row(children: [
            GlassCircle(Sf.chevron_left_rounded, tip: tr('رجوع'), onTap: () => Navigator.of(context).maybePop()),
            Expanded(
              child: Column(children: [
                Text('رواية ${rw.name}', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: col.text)),
                if (b != null)
                  Text('${tr('صفحة')} ${ar(_page)} • ${tr('طبعة مجمع الملك فهد')}', style: TextStyle(fontSize: 12, color: col.accent, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: kTopH),
          ]),
        ),
      ]),
    );
  }
}

class _RiwayaPage extends StatelessWidget {
  final RiwayaBook book;
  final int page;
  final PageColors col;
  const _RiwayaPage({required this.book, required this.page, required this.col});

  static final Map<String, List<double>> _natural = {};

  /// Each word line's width at size 100, in the reading's font.
  List<double> _widths(List<RLine> lines) => _natural.putIfAbsent('${book.id}:$page', () {
        return [
          for (final l in lines)
            if (l.kind != 'w')
              0
            else
              (() {
                final tp = TextPainter(
                  text: TextSpan(text: _join(l), style: TextStyle(fontFamily: book.family, fontSize: 100)),
                  textDirection: TextDirection.rtl,
                  maxLines: 1,
                )..layout();
                final w = tp.width;
                tp.dispose();
                return w;
              })(),
        ];
      });

  /// The words of a line as one text: each ayah's number stays fast to its last word.
  static String _join(RLine l) {
    final b = StringBuffer();
    for (final w in l.words) {
      if (b.isNotEmpty && !w.$3) b.write(' ');
      b.write(w.$2);
    }
    return b.toString();
  }

  static int _gaps(RLine l) => l.words.where((w) => !w.$3).length - 1;

  @override
  Widget build(BuildContext context) {
    final lines = book.pages[page - 1];
    final first = lines.expand((l) => l.words).firstOrNull;
    final info = first == null ? null : book.ayahs[first.$1];
    final surah = info?[0] ?? lines.firstWhere((l) => l.kind == 's', orElse: () => const RLine('s', surah: 1)).surah;
    final opening = page <= 2;
    final small = TextStyle(fontSize: 13, color: col.text.withValues(alpha: 0.55), fontWeight: FontWeight.w600);
    return LayoutBuilder(builder: (context, c) {
      final padX = c.maxWidth * 0.045;
      final w = c.maxWidth - padX * 2;
      final head = 26.0, foot = 30.0 + MediaQuery.paddingOf(context).bottom;
      final lineH = (c.maxHeight - head - foot) / 15;
      final nat = _widths(lines);
      final widest = nat.fold<double>(0, (a, b) => a > b ? a : b);
      // one size for the whole page: its longest line just fits, the others are spread to the same width
      final lineW = opening ? w * 0.72 : w;
      var fs = lineH * 0.6;
      if (widest > 0) fs = (lineW * 100 / widest).clamp(8, lineH * 0.66).toDouble();
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: padX),
        child: Column(children: [
          SizedBox(
            height: head,
            child: Row(children: [
              Text('سورة ${surahName(surah)}', style: small),
              const Spacer(),
              if (info != null) Text('${tr('الجزء')} ${ar(info[2])}', style: small),
            ]),
          ),
          for (var i = 0; i < 15; i++)
            SizedBox(
              height: lineH,
              child: switch (lines[i].kind) {
                's' => Center(child: SurahFrame(s: lines[i].surah, col: col, height: (lineH * 0.94).clamp(0, w / SurahFrame.ratio).toDouble())),
                'b' => Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(book.basmala, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: book.family, fontSize: fs * 0.95, color: col.text, height: 1.2)),
                    ),
                  ),
                'w' => () {
                    final l = lines[i];
                    final gaps = _gaps(l);
                    final natural = nat[i] * fs / 100;
                    final spread = opening || gaps <= 0 ? 0.0 : ((lineW - natural) / gaps).clamp(0, fs * 1.6).toDouble();
                    return Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_join(l),
                            textDirection: TextDirection.rtl,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(fontFamily: book.family, fontSize: fs, color: col.text, height: 1.25, wordSpacing: spread)),
                      ),
                    );
                  }(),
                _ => const SizedBox(),
              },
            ),
          SizedBox(
            height: foot,
            child: Align(
              alignment: Alignment.topCenter,
              child: Text(ar(page), style: small),
            ),
          ),
        ]),
      );
    });
  }
}
