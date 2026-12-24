import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/kutub.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import 'book_pager.dart';
import 'book_reader.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'covers.dart' show clothOf, ClassicCover;
import 'fiqh_book.dart' show FiqhBookScreen;
import 'library.dart' show BookCover, BookTile, shortAuthor;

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

  void _read(int p, {String open = ''}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: widget.id, book: b!, start: p, open: open))).then((_) {
        if (mounted) setState(() {});
      });

  /// One of the three doors under the head: a quiet round mark in the app's colour over its name.
  Widget _door(IconData icon, String label, VoidCallback onTap) {
    final brown = brownOf(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: SoftCard(
          radius: 20,
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.22 : 0.10), shape: BoxShape.circle),
              child: Icon(icon, color: brown, size: 19),
            ),
            const SizedBox(height: 7),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
          ]),
        ),
      ),
    );
  }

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
    final total = k.pages.length;
    final chapters = k.heads.where((h) => h.$2 <= 1).length;
    // the chapter he stopped in, marked in the index
    (String, int, int)? here;
    if (last > 0) {
      for (final h in k.heads) {
        if (h.$3 <= last) here = h;
      }
    }
    return Scaffold(
      appBar: GlassAppBar(title: Text(k.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        // the head of the book: its cover, its name and author, how far he has read, and the way in.
        // The app's own warm dark pane with pale gold, as at the head of every page of doing
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: DarkHead(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClassicCover(title: k.title, author: k.author.isEmpty ? null : shortAuthor(k.author), color: clothOf(widget.id), width: 84),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(k.title, style: TextStyle(color: paneInk(context), fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                    if (k.author.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(k.author,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: paneTone(context), fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.7)),
                      ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      _fact('${ar(total)} ${tr('صفحة')}'),
                      if (chapters > 0) _fact('${ar(chapters)} ${tr('بابًا')}'),
                    ]),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              if (last > 0 && total > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ((last + 1) / total).clamp(0.0, 1.0).toDouble(),
                    minHeight: 5,
                    color: paneTone(context),
                    backgroundColor: paneInk(context).withValues(alpha: 0.14),
                  ),
                ),
                const SizedBox(height: 6),
                Text('${tr('قرأت')} ${ar(((last + 1) * 100 / total).round().clamp(1, 100))}% • ${tr('صفحة')} ${ar(last + 1)} ${tr('من')} ${ar(total)}',
                    style: TextStyle(color: paneInk(context).withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
              ],
              GoldButton(
                label: last > 0 ? '${tr('أكمل من صفحة')} ${ar(last + 1)}' : tr('ابدأ القراءة'),
                icon: Sf.chrome_reader_mode_outlined,
                onTap: () => _read(last),
              ),
              if (last > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: paneInk(context).withValues(alpha: 0.78)),
                    onPressed: () => _read(0),
                    child: Text(tr('من أول الكتاب')),
                  ),
                ),
            ]),
          ),
        ),
        // what the reader can do with the book, without entering it first
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
          child: Row(children: [
            _door(Sf.search_rounded, tr('بحث في الكتاب'), () => _read(last, open: 'search')),
            _door(Sf.bookmarks_outlined, tr('محفوظاتي'), () => _read(last, open: 'saved')),
            _door(Sf.pin_outlined, tr('اذهب إلى صفحة'), () => _read(last, open: 'goto')),
          ]),
        ),
        if (k.heads.length > 12)
          GlassSearch(hint: tr('ابحث في أبواب الكتاب'), padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), onChanged: (v) => setState(() => q = v.trim())),
        const SectionTitle('الفهرس'),
        ListCard([
          for (final h in heads.take(600))
            InkWell(
              onTap: () => _read(h == here ? last : h.$3),
              child: Container(
                // the chapter he stopped in: a soft wash of the app's colour, and a word that says so
                color: h == here ? brown.withValues(alpha: isDark(context) ? 0.16 : 0.07) : null,
                padding: EdgeInsetsDirectional.fromSTEB(16.0 + (h.$2 - 1).clamp(0, 3) * 16, 11, 14, 11),
                child: Row(children: [
                  Expanded(
                    child: Text(h.$1,
                        style: TextStyle(
                            fontSize: h.$2 <= 1 ? 15.5 : 14.5,
                            fontWeight: h.$2 <= 1 || h == here ? FontWeight.w800 : FontWeight.w500,
                            color: h == here ? brown : null,
                            height: 1.6)),
                  ),
                  if (h == here)
                    Container(
                      margin: const EdgeInsetsDirectional.only(start: 6, end: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(10)),
                      child: Text(tr('وصلتَ هنا'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isDark(context) ? const Color(0xFF1B1408) : Colors.white)),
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

/// A fact about the book (how many pages, how many chapters), small on the dark head.
Widget _fact(String t) => Builder(
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: paneTone(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(color: paneTone(context), fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    );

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
