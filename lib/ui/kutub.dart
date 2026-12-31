import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/kutub.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import 'book_pager.dart';
import 'book_reader.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'covers.dart' show clothOf;
import 'fiqh_book.dart' show FiqhBookScreen;
import 'library.dart' show BookCover, BookTile;

/// The library's books, by section, each with its download cloud.
class KutubScreen extends StatefulWidget {
  const KutubScreen({super.key});
  @override
  State<KutubScreen> createState() => _KutubScreenState();
}

class _KutubScreenState extends State<KutubScreen> {
  Kutub get k => Kutub.I;

  @override
  void initState() {
    super.initState();
    k.load();
  }

  Future<void> _tap(KitabInfo b) async {
    if (!k.have.contains(b.id)) {
      final ok = await k.download(b);
      if (!ok && mounted) toast(context, tr('تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة'));
      if (!ok || !mounted) return;
    }
    if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabScreen(id: b.id)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('كتب أهل العلم'))),
      body: ListenableBuilder(
        listenable: k,
        builder: (context, _) {
          final brown = brownOf(context);
          final svc = TafsirService.I;
          // the tafsirs are the very ones of the app: one copy, also reached from here
          final tafsirs = [...kTafsirs, ...svc.library.where((t) => t.group == 'tafsir')];
          final lugha = svc.library.where((t) => t.group == 'lugha').toList();
          return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
              child: Text(tr('الكتب لا تُثقل التطبيق: يُحمَّل الكتاب حين تفتحه أول مرة، ثم يبقى في جوالك بلا إنترنت.'),
                  style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
            ),
            if (tafsirs.isNotEmpty) ...[
              const SectionTitle('التفسير'),
              ListCard([for (final t in tafsirs) BookTile(t, key: ValueKey('t${t.id}'))]),
            ],
            if (lugha.isNotEmpty) ...[
              const SectionTitle('غريب القرآن والإعراب'),
              ListCard([for (final t in lugha) BookTile(t, key: ValueKey('l${t.id}'))]),
            ],
            if (k.list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: k.loading
                      ? const CircularProgressIndicator()
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(tr(k.error ?? 'لا كتب بعد.'), textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          OutlinedButton(onPressed: k.load, child: Text(tr('أعد المحاولة'))),
                        ]),
                ),
              ),
            // the book of the remembrances is in the app itself
            const SectionTitle('الأذكار والأدعية'),
            ListCard([
              RowTile(
                leading: BookCover(clothOf('fiqh')),
                title: tr('فقه الأدعية والأذكار'),
                sub: tr('عبد الرزاق بن عبد المحسن البدر • ثلاثة أجزاء'),
                trailing: const SizedBox(width: 48, height: 48, child: Icon(Sf.check_circle_rounded, color: Color(0xFF2E7D5B), size: 24)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FiqhBookScreen())),
              ),
            ]),
            for (final sec in kKutubSections.entries)
              if (k.list.any((b) => b.sec == sec.key)) ...[
                SectionTitle(sec.value),
                ListCard([
                  for (final b in k.list.where((b) => b.sec == sec.key))
                    RowTile(
                      leading: BookCover(clothOf(b.id)),
                      title: b.title,
                      sub: '${b.author.split('(').first.trim()}\n${ar(b.pages)} ${tr('صفحة')}${k.have.contains(b.id) ? '' : ' • ${b.kb >= 1024 ? '${(b.kb / 1024).toStringAsFixed(1)} م.ب' : '${ar(b.kb)} ك.ب'}'}',
                      trailing: k.busy.containsKey(b.id)
                          ? SizedBox(width: 28, height: 28, child: CircularProgressIndicator(value: k.busy[b.id], strokeWidth: 2.6))
                          : k.have.contains(b.id)
                              ? GlassMenuButton<String>(
                                  icon: Icon(Sf.more_horiz_rounded, color: softInk(context)),
                                  onSelected: (_) => k.remove(b),
                                  items: [('del', tr('احذفه من الجوال'), Sf.delete_outline_rounded)],
                                )
                              : Icon(Sf.cloud_download_outlined, color: brown),
                      onTap: () => _tap(b),
                    ),
                ]),
              ],
          ]);
        },
      ),
    );
  }
}

/// One book of the library: it opens straight in the reader, at the page where he stopped. Its index, its search, the
/// page asked by its number and what he kept of it are in the reader's own foot and list (the page of its cover that
/// stood before the reader was taken away, asked 2026-12-31).
class KitabScreen extends StatefulWidget {
  final String id;
  const KitabScreen({super.key, required this.id});
  @override
  State<KitabScreen> createState() => _KitabScreenState();
}

class _KitabScreenState extends State<KitabScreen> {
  Kitab? b;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    Kutub.I.open(widget.id).then((x) {
      if (!mounted) return;
      setState(() {
        b = x;
        failed = x == null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = b;
    if (k == null) {
      return Scaffold(
          appBar: GlassAppBar(),
          body: Center(child: failed ? Text(tr('الكتاب غير محمَّل. ارجع وحمّله من المكتبة.')) : const CircularProgressIndicator()));
    }
    return KitabPageScreen(id: widget.id, book: k, start: Kutub.I.lastPage(widget.id).clamp(0, k.pages.length - 1));
  }
}

/// The pages of a downloaded book, shown by the library's reader.
class KitabPageScreen extends StatelessWidget {
  final String id;
  final Kitab book;
  final int start;
  final String open;
  const KitabPageScreen({super.key, required this.id, required this.book, required this.start, this.open = ''});

  String _v(int i) {
    final v = i < book.vols.length ? book.vols[i] : '';
    return v.startsWith('/') ? v.substring(1) : v;
  }

  /// The volume and the printed page number of page [i] («2/159»), as numbers.
  (int, int) _volPage(int i) {
    final v = (i < book.vols.length ? book.vols[i] : '').split('/');
    final vol = v.length == 2 ? (int.tryParse(v[0]) ?? 1) : 1;
    final pg = int.tryParse(v.length == 2 ? v[1] : '') ?? (i + 1);
    return (vol, pg);
  }

  String _badge(int i) {
    final pv = (i < book.vols.length ? book.vols[i] : '').split('/');
    return pv.length == 2 && pv[1].isNotEmpty ? 'الجزء ${ar(int.tryParse(pv[0]) ?? 1)} • صفحة ${pv[1]}' : 'صفحة ${ar(i + 1)}';
  }

  @override
  Widget build(BuildContext context) {
    return BookReaderScreen(
      start: start,
      open: open,
      book: BookSource(
        id: id,
        title: book.title,
        author: book.author,
        count: book.pages.length,
        leafAt: (i) => BookLeaf([
          for (final p in book.pages[i].split(RegExp(r'\n+')))
            if (p.trim().isNotEmpty) (p.trim(), false),
        ], const [], _badge(i), myNote: Kutub.I.noteOf(id, i)),
        chapterOf: book.chapterOf,
        textOf: (i) => book.pages[i],
        refOf: (i) {
          final pv = (i < book.vols.length ? book.vols[i] : '').split('/');
          return pv.length == 2 && pv[1].isNotEmpty ? 'ج${ar(int.tryParse(pv[0]) ?? 1)} ص${pv[1]}' : 'ص${ar(i + 1)}';
        },
        citeOf: (i) => '[${book.title}${_v(i).isEmpty ? '' : ' (${_v(i)})'}]',
        heads: book.heads,
        pdfs: Kutub.I.info(id)?.pdf ?? const [],
        volPage: _volPage,
        onAt: (i) => Kutub.I.setLast(id, i),
      ),
    );
  }
}
