import 'package:flutter/material.dart';

import '../data/kutub.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show publishDurra;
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
      if (!ok && mounted) toast(context, 'تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة');
      if (!ok || !mounted) return;
    }
    if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabScreen(id: b.id)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('كتب أهل العلم'))),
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
            for (final sec in kKutubSections.entries)
              if (k.list.any((b) => b.sec == sec.key)) ...[
                SectionTitle(sec.value),
                ListCard([
                  for (final b in k.list.where((b) => b.sec == sec.key))
                    RowTile(
                      leading: BookCover(brown, icon: Icons.menu_book_rounded),
                      title: b.title,
                      sub: '${b.author.split('(').first.trim()}\n${ar(b.pages)} ${tr('صفحة')}${k.have.contains(b.id) ? '' : ' • ${b.kb >= 1024 ? '${(b.kb / 1024).toStringAsFixed(1)} م.ب' : '${ar(b.kb)} ك.ب'}'}',
                      trailing: k.busy.containsKey(b.id)
                          ? SizedBox(width: 28, height: 28, child: CircularProgressIndicator(value: k.busy[b.id], strokeWidth: 2.6))
                          : k.have.contains(b.id)
                              ? PopupMenuButton<String>(
                                  icon: Icon(Icons.more_vert_rounded, color: softInk(context)),
                                  onSelected: (_) => k.remove(b),
                                  itemBuilder: (_) => [PopupMenuItem(value: 'del', child: Text(tr('احذفه من الجوال')))],
                                )
                              : Icon(Icons.cloud_download_outlined, color: brown),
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
          appBar: AppBar(),
          body: Center(child: failed ? Text(tr('الكتاب غير محمَّل. ارجع وحمّله من المكتبة.')) : const CircularProgressIndicator()));
    }
    final k = b!;
    final last = Kutub.I.lastPage(widget.id);
    final brown = brownOf(context);
    final heads = q.isEmpty ? k.heads : k.heads.where((h) => h.$1.contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(k.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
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
              icon: const Icon(Icons.chrome_reader_mode_outlined),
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
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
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

/// The pages of a book, turned like a printed book. The text can be selected and copied, made
/// larger or smaller, and a note can be written on any page.
class KitabPageScreen extends StatefulWidget {
  final String id;
  final Kitab book;
  final int start;
  const KitabPageScreen({super.key, required this.id, required this.book, required this.start});
  @override
  State<KitabPageScreen> createState() => _KitabPageScreenState();
}

class _KitabPageScreenState extends State<KitabPageScreen> {
  late final PageController _pc = PageController(initialPage: widget.start.clamp(0, widget.book.pages.length - 1));
  late int _i = widget.start.clamp(0, widget.book.pages.length - 1);

  /// The words he marked on the page, kept for «درر».
  String _picked = '';

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  String _cite(int i) {
    final v = i < widget.book.vols.length ? widget.book.vols[i] : '';
    return '[${widget.book.title}${v.isEmpty ? '' : ' (${v.startsWith('/') ? v.substring(1) : v})'}]';
  }

  Future<void> _note() async {
    final c = TextEditingController(text: Kutub.I.noteOf(widget.id, _i) ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('ملاحظة على صفحة')} ${ar(_i + 1)}'),
        content: TextField(controller: c, autofocus: true, maxLines: 6, minLines: 3, decoration: InputDecoration(hintText: tr('فائدة أو تعليق'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('حفظ'))),
        ],
      ),
    );
    if (v != null) {
      Kutub.I.setNote(widget.id, _i, v);
      if (mounted) setState(() {});
    }
  }

  Future<void> _goTo() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('اذهب إلى صفحة')),
        content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(hintText: '1 – ${widget.book.pages.length}')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('اذهب'))),
        ],
      ),
    );
    final n = int.tryParse(v ?? '');
    if (n != null && n >= 1 && n <= widget.book.pages.length) _pc.jumpToPage(n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    return ListenableBuilder(
      listenable: Listenable.merge([AppSettings.I, Kutub.I]),
      builder: (context, _) {
        final size = readSize();
        final hasNote = Kutub.I.noteOf(widget.id, _i) != null;
        return Scaffold(
          appBar: AppBar(
            title: Text(b.chapterOf(_i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
            actions: [
              IconButton(
                  tooltip: tr('ملاحظة على الصفحة'),
                  onPressed: _note,
                  icon: Icon(hasNote ? Icons.sticky_note_2_rounded : Icons.sticky_note_2_outlined, color: hasNote ? kGoldDeep : null)),
              if (kDurarOn)
                IconButton(
                  tooltip: tr('انشر ما ظلّلته في «درر»'),
                  onPressed: () {
                    final v = _i < b.vols.length ? b.vols[_i] : '';
                    publishDurra(context,
                        text: _picked,
                        book: widget.id,
                        title: b.title,
                        author: b.author,
                        cite: v.isEmpty ? 'صـ ${_i + 1}' : (v.startsWith('/') ? v.substring(1) : v),
                        page: _i);
                  },
                  icon: DurarIcon(size: 23, color: IconTheme.of(context).color ?? brownOf(context)),
                ),
              CopyShare('${b.pages[_i]}\n\n${_cite(_i)}'),
              const TextSizeButton(),
            ],
          ),
          body: PageView.builder(
            controller: _pc,
            itemCount: b.pages.length,
            onPageChanged: (i) {
              setState(() => _i = i);
              _picked = '';
              Kutub.I.setLast(widget.id, i);
            },
            itemBuilder: (context, i) => _Page(id: widget.id, text: b.pages[i], no: i, vol: i < b.vols.length ? b.vols[i] : '', size: size, onNumber: _goTo, onPick: (t) => _picked = t),
          ),
        );
      },
    );
  }
}

class _Page extends StatelessWidget {
  final String id, text, vol;
  final int no;
  final double size;
  final VoidCallback onNumber;
  final ValueChanged<String> onPick;
  const _Page({required this.id, required this.text, required this.no, required this.vol, required this.size, required this.onNumber, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    // the footnotes come after a line of underscores
    final cut = text.indexOf(RegExp(r'\n_{5,}'));
    final body = cut < 0 ? text : text.substring(0, cut).trim();
    final foot = cut < 0 ? '' : text.substring(cut).replaceFirst(RegExp(r'^\s*_+\s*'), '').trim();
    final note = Kutub.I.noteOf(id, no);
    final pv = vol.split('/');
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        // selectable: a long press picks the words, then copy
        SelectableText(body,
            onSelectionChanged: (sel, _) {
              if (sel.isValid && !sel.isCollapsed && sel.end <= body.length) onPick(body.substring(sel.start, sel.end));
            },
            textAlign: TextAlign.justify, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Scheherazade', fontSize: size, height: 1.95)),
        if (foot.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
            child: Align(alignment: AlignmentDirectional.centerStart, child: Container(width: 90, height: 1, color: softInk(context).withValues(alpha: 0.5))),
          ),
          SelectableText(foot, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Scheherazade', fontSize: size - 5, height: 1.8, color: softInk(context))),
        ],
        if (note != null)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kGold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.sticky_note_2_rounded, size: 18, color: kGoldDeep),
              const SizedBox(width: 8),
              Expanded(child: Text(note, style: const TextStyle(height: 1.7))),
            ]),
          ),
        const SizedBox(height: 16),
        Center(
          child: InkWell(
            onTap: onNumber,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(pv.length == 2 && pv[1].isNotEmpty ? 'الجزء ${ar(int.tryParse(pv[0]) ?? 1)} • صفحة ${pv[1]}' : 'صفحة ${ar(no + 1)}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: brown)),
            ),
          ),
        ),
      ],
    );
  }
}
