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

/// One book: its card and its table of contents, opening at the page where he stopped.
class KitabScreen extends StatefulWidget {
  final String id;
  const KitabScreen({super.key, required this.id});
  @override
  State<KitabScreen> createState() => _KitabScreenState();
}

class _KitabScreenState extends State<KitabScreen> {
  Kitab? b;
  bool failed = false;
  String q = '';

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

  void _read(int p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: widget.id, book: b!, start: p))).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    if (b == null) {
      return Scaffold(
          appBar: GlassAppBar(),
          body: Center(child: failed ? Text(tr('الكتاب غير محمَّل. ارجع وحمّله من المكتبة.')) : const CircularProgressIndicator()));
    }
    final k = b!;
    final last = Kutub.I.lastPage(widget.id);
    final brown = brownOf(context);
    final heads = q.isEmpty ? k.heads : k.heads.where((h) => h.$1.contains(q)).toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(k.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFF2F5D4E), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.5)),
            Text(k.author, style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.7)),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
              onPressed: () => _read(last),
              icon: const Icon(Sf.chrome_reader_mode_outlined),
              label: Text(last > 0 ? '${tr('أكمل من صفحة')} ${ar(last + 1)}' : tr('ابدأ القراءة')),
            ),
          ]),
        ),
        if (k.heads.length > 12)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              onChanged: (v) => setState(() => q = v.trim()),
              decoration: InputDecoration(
                hintText: tr('ابحث في أبواب الكتاب'),
                prefixIcon: const Icon(Sf.search_rounded),
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
          ),
        const SectionTitle('الفهرس'),
        ListCard([
          for (final h in heads.take(600))
            InkWell(
              onTap: () => _read(h.$3),
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(16.0 + (h.$2 - 1).clamp(0, 3) * 16, 11, 14, 11),
                child: Row(children: [
                  Expanded(
                    child: Text(h.$1,
                        style: TextStyle(fontSize: h.$2 <= 1 ? 15.5 : 14.5, fontWeight: h.$2 <= 1 ? FontWeight.w800 : FontWeight.w500, height: 1.6)),
                  ),
                  Text(ar(h.$3 + 1), style: TextStyle(fontSize: 12, color: brown, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// The pages of a downloaded book, shown by the library's reader.
class KitabPageScreen extends StatelessWidget {
  final String id;
  final Kitab book;
  final int start;
  const KitabPageScreen({super.key, required this.id, required this.book, required this.start});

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
