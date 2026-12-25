import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart';
import '../data/quran.dart' show normalizeAr;
import '../services/settings.dart';
import '../data/kutub.dart';
import 'book_pager.dart';
import 'book_reader.dart';
import 'browse_kit.dart';
import 'common.dart';

/// Opens the book at the first chapter whose title holds [part].
Future<void> openFiqhChapter(BuildContext context, String part) async {
  await FiqhBook.I.load();
  if (!context.mounted) return;
  final p = FiqhBook.I.pageOfChapter(part);
  if (p < 0) {
    toast(context, tr('تعذّر فتح هذا الموضع من الكتاب'));
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: p)));
}

/// Opens the book at a page of it.
Future<void> openFiqhPage(BuildContext context, int page) async {
  await FiqhBook.I.load();
  if (!context.mounted || page < 0 || page >= FiqhBook.I.pages.length) return;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: page)));
}

/// What the book says of a dhikr, in the book's own words, from the paragraph that names it on.
class FiqhHere extends StatelessWidget {
  final int page;
  final String text;
  final double size;
  const FiqhHere({super.key, required this.page, required this.text, required this.size});

  static List<String> _words(String t) => normalizeAr(t.replaceAll(RegExp(r'[^\u0600-\u06FF ]'), ' ')).split(RegExp(r'\s+')).where((w) => w.length > 1).toList();

  List<String> _paras() {
    final b = FiqhBook.I;
    final all = <String>[for (var p = page; p < b.pages.length && p < page + 2; p++) ...b.pages[p].paras];
    final w = _words(text);
    var at = 0;
    if (w.length >= 3) {
      find:
      for (var i = 0; i < all.length; i++) {
        final t = _words(all[i]).join(' ');
        for (var k = 0; k + 3 <= w.length; k++) {
          if (t.contains(w.sublist(k, k + 3).join(' '))) {
            at = i;
            break find;
          }
        }
      }
    }
    final out = <String>[];
    var n = 0;
    for (final p in all.skip(at)) {
      // the next chapter of the book is not part of this one
      if (p.startsWith('\u0001')) {
        if (out.isNotEmpty) break;
        continue;
      }
      out.add(p);
      n += p.length;
      if (n > 1500) break;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: FiqhBook.I.load(),
        builder: (context, _) {
          if (FiqhBook.I.pages.length <= page) return const SizedBox.shrink();
          final l = _paras();
          if (l.isEmpty) return const SizedBox.shrink();
          final pg = FiqhBook.I.pages[page];
          return SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('الشرح'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text('فقه الأدعية والأذكار، عبد الرزاق البدر (${pg.vol}/${pg.no})', style: TextStyle(fontSize: 12.5, height: 1.8, color: softInk(context))),
              const SizedBox(height: 6),
              for (final p in l) Padding(padding: const EdgeInsets.only(top: 6), child: Text(p, textAlign: TextAlign.justify, style: TextStyle(fontSize: size, height: 1.95))),
              const SizedBox(height: 12),
              SoftButton(label: tr('أكمل القراءة في الكتاب'), soft: true, height: 42, onTap: () => openFiqhPage(context, page)),
            ]),
          );
        },
      );
}

/// The book's front: its card, where the reader stopped, and its chapters under the three volumes.
class FiqhBookScreen extends StatefulWidget {
  const FiqhBookScreen({super.key});
  @override
  State<FiqhBookScreen> createState() => _FiqhBookScreenState();
}

class _FiqhBookScreenState extends State<FiqhBookScreen> {
  String _q = '';
  int _vol = 0;

  @override
  void initState() {
    super.initState();
    FiqhBook.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(int p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: p))).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    final b = FiqhBook.I;
    if (b.pages.isEmpty) {
      return Scaffold(appBar: GlassAppBar(title: Text(tr('فقه الأدعية والأذكار'))), body: const LoadingBody());
    }
    final last = AppSettings.I.numOf('fiqhPage', -1);
    final q = _q.trim();
    // the chapters of each volume
    final vols = <List<FiqhChapter>>[];
    for (final c in b.toc) {
      if (c.volume) {
        vols.add([]);
      } else if (vols.isNotEmpty) {
        vols.last.add(c);
      }
    }
    const volNames = ['الجزء الأول', 'الجزء الثاني', 'الجزء الثالث'];
    const volAbout = ['فضل الذكر، والقرآن، والأسماء الحسنى، والكلمات الأربع', 'الدعاء: فضله وآدابه وشروطه وأوقاته', 'أذكار اليوم والليلة والأحوال'];
    final v = _vol.clamp(0, vols.isEmpty ? 0 : vols.length - 1);
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('فقه الأدعية والأذكار'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.only(bottom: 40)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF3C362D), Color(0xFF2A251E), Color(0xFF1C1914)],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('فقه الأدعية والأذكار'),
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.5)),
                Text(b.author, style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.7)),
                const SizedBox(height: 8),
                Text(b.info, style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.7)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF6E3B8),
                        foregroundColor: const Color(0xFF3F3220),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => _open(last >= 0 && last < b.pages.length ? last : 0),
                      icon: const Icon(Sf.menu_book_rounded, size: 20),
                      label: Text(
                        last > 0 && last < b.pages.length
                            ? 'متابعة القراءة • ج${ar(b.pages[last].vol)} ص${ar(b.pages[last].no)}'
                            : 'ابدأ القراءة',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
          // the same crystal search as on the pages of the other books
          GlassSearch(hint: tr('بحث في أبواب الكتاب'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), onChanged: (x) => setState(() => _q = x)),
          if (q.isNotEmpty) ...[
            const SizedBox(height: 12),
            Builder(builder: (context) {
              final hits = [
                for (final c in b.toc)
                  if (!c.volume && c.title.contains(q)) c,
              ];
              if (hits.isEmpty) return Padding(padding: EdgeInsets.all(30), child: Center(child: Text(tr('لا نتائج'))));
              return RowsCard([
                for (final c in hits) (c.title, 'ج${ar(b.pages[c.page].vol)} • ص${ar(b.pages[c.page].no)}', () => _open(c.page)),
              ]);
            }),
          ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                for (var i = 0; i < vols.length && i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _vol = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: v == i ? brown : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(volNames[i],
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: v == i ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : null)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            if (vols.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 12, 26, 10),
                child: Text(v < volAbout.length ? volAbout[v] : '',
                    style: TextStyle(fontSize: 13, color: softInk(context), fontWeight: FontWeight.w600, height: 1.6)),
              ),
              RowsCard([
                for (final c in vols[v]) (c.title, 'ص${ar(b.pages[c.page].no)}', () => _open(c.page)),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}

/// The pages of the book as printed (text, footnotes, page number), shown by the library's reader.
class FiqhPageScreen extends StatelessWidget {
  final int start;
  const FiqhPageScreen({super.key, required this.start});

  @override
  Widget build(BuildContext context) {
    final b = FiqhBook.I;
    String plain(int i) => b.pages[i].paras.map((p) => p.startsWith('\u0001') ? p.substring(1) : p).join('\n\n');
    return BookReaderScreen(
      start: start,
      book: BookSource(
        id: 'fiqh',
        title: 'فقه الأدعية والأذكار',
        author: 'عبد الرزاق البدر',
        count: b.pages.length,
        leafAt: (i) {
          final pg = b.pages[i];
          return BookLeaf(
            [for (final p in pg.paras) p.startsWith('\u0001') ? (p.substring(1), true) : (p, false)],
            pg.notes,
            'الجزء ${ar(pg.vol)} • صفحة ${ar(pg.no)}',
            myNote: Kutub.I.noteOf('fiqh', i),
          );
        },
        chapterOf: b.chapterOf,
        textOf: plain,
        refOf: (i) => 'ج${ar(b.pages[i].vol)} ص${ar(b.pages[i].no)}',
        citeOf: (i) => '[فقه الأدعية والأذكار، عبد الرزاق البدر (${b.pages[i].vol}/${b.pages[i].no})]',
        heads: [for (final c in b.toc) (c.title, c.volume ? 1 : 2, c.page)],
        volPage: (i) => (b.pages[i].vol, b.pages[i].no),
        onAt: (i) => AppSettings.I.setNum('fiqhPage', i),
      ),
    );
  }
}
