import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:share_plus/share_plus.dart';

import '../data/book_marks.dart';
import '../data/kutub.dart';
import '../services/tr.dart';
import 'book_pager.dart';
import 'book_saved.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show publishDurra;

/// A book as the reader sees it, whichever file it comes from.
class BookSource {
  final String id, title, author;
  final int count;
  final BookLeaf Function(int i) leafAt;
  final String Function(int i) chapterOf;

  /// The plain words of a page, for copying and searching.
  final String Function(int i) textOf;

  /// Where a page is in the printed book, short («ج2 ص159»).
  final String Function(int i) refOf;

  /// The line put under copied words («[الكتاب (2/159)]»).
  final String Function(int i) citeOf;

  /// title, level, page
  final List<(String, int, int)> heads;
  final List<String> pdfs;

  /// The printed volume and page number of a page, to open the printed copy at the same place.
  final (int, int) Function(int i) volPage;
  final void Function(int i) onAt;
  const BookSource(
      {required this.id,
      required this.title,
      required this.author,
      required this.count,
      required this.leafAt,
      required this.chapterOf,
      required this.textOf,
      required this.refOf,
      required this.citeOf,
      required this.heads,
      this.pdfs = const [],
      required this.volPage,
      required this.onAt});
}

/// The reading page of every book of the library. Three ways to read, chosen at the foot of the
/// page: like the printed book (one fixed page, turned right and left), as one running text, or
/// the printed copy itself. The words can be copied, coloured, quoted; a page can be marked.
class BookReaderScreen extends StatefulWidget {
  final BookSource book;
  final int start;

  /// What opens at once over the page, when the reader was entered for it from the book's own page:
  /// 'search' the search in the book, 'saved' what he kept of it, 'goto' the page asked by its number.
  final String open;
  const BookReaderScreen({super.key, required this.book, required this.start, this.open = ''});
  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  BookSource get b => widget.book;
  late int _i = widget.start.clamp(0, math.max(0, b.count - 1));
  late PageController _pc = PageController(initialPage: _i);
  var _isc = ItemScrollController();
  final _ipl = ItemPositionsListener.create();

  /// 0 like the book, 1 running text, 2 the printed copy.
  int _mode = 0;
  String _picked = '';

  @override
  void initState() {
    super.initState();
    BookSize.reset();
    keepBarSmall(context);
    BookMarks.I.load();
    Kutub.I.ensure();
    _ipl.itemPositions.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      b.onAt(_i);
      if (!mounted) return;
      switch (widget.open) {
        case 'search':
          _search();
        case 'saved':
          _saved();
        case 'goto':
          _goTo();
      }
    });
  }

  @override
  void dispose() {
    _ipl.itemPositions.removeListener(_onScroll);
    _pc.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_mode != 1) return;
    final ps = _ipl.itemPositions.value.where((p) => p.itemTrailingEdge > 0.12).toList();
    if (ps.isEmpty) return;
    final top = ps.reduce((a, c) => a.index < c.index ? a : c).index;
    if (top != _i && top >= 0 && top < b.count) _at(top);
  }

  void _at(int i) {
    setState(() => _i = i);
    _picked = '';
    b.onAt(i);
  }

  void _setMode(int m) {
    if (m == _mode) return;
    setState(() {
      // each way of reading opens at the page he is on
      if (m == 0) {
        _pc.dispose();
        _pc = PageController(initialPage: _i);
      } else if (m == 1) {
        _isc = ItemScrollController();
      }
      _mode = m;
    });
  }

  void _jump(int i) {
    final p = i.clamp(0, b.count - 1);
    if (_mode == 2) {
      _at(p);
      _setMode(0);
    } else if (_mode == 0) {
      if (_pc.hasClients) _pc.jumpToPage(p);
      _at(p);
    } else {
      if (_isc.isAttached) _isc.jumpTo(index: p);
      _at(p);
    }
  }

  Future<void> _copy(String t, [String done = 'تم النسخ']) async {
    await Clipboard.setData(ClipboardData(text: t));
    if (mounted) toast(context, tr(done));
  }

  void _act(int page, int para, int s, int e, String text, String act) {
    final m = BookMarks.I;
    switch (act) {
      case 'copy':
        _copy(text);
      case 'cite':
        _copy('$text\n\n${b.citeOf(page)}', 'نُسخ مع العزو');
      case 'clear':
        m.uncolour(b.id, page, para, s, e);
      case 'quote':
        m.quote(b.id, b.title, page, b.refOf(page), text.trim());
        toast(context, tr('حُفظ الاقتباس في المحفوظات'));
      default:
        if (act.startsWith('c')) {
          m.colour(b.id, b.title, page, b.refOf(page), para, s, e, text.trim(), int.tryParse(act.substring(1)) ?? 0);
          toast(context, tr('ظُلِّل وحُفظ في المحفوظات'));
        }
    }
  }

  void _toggleMark() {
    final on = BookMarks.I.toggleMark(b.id, b.title, _i, b.refOf(_i), b.chapterOf(_i));
    toast(context, tr(on ? 'وُضعت علامة على الصفحة' : 'رُفعت العلامة'));
  }

  Future<void> _note() async {
    final c = TextEditingController(text: Kutub.I.noteOf(b.id, _i) ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('ملاحظة على')} ${b.refOf(_i)}'),
        content: TextField(controller: c, autofocus: true, maxLines: 6, minLines: 3, decoration: InputDecoration(hintText: tr('فائدة أو تعليق'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('حفظ'))),
        ],
      ),
    );
    if (v != null) {
      Kutub.I.setNote(b.id, _i, v);
      if (mounted) setState(() {});
    }
  }

  Future<void> _goTo() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('اذهب إلى صفحة')),
        content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(hintText: '1 – ${b.count}')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('اذهب'))),
        ],
      ),
    );
    final n = int.tryParse(v ?? '');
    if (n != null && n >= 1 && n <= b.count) _jump(n - 1);
  }

  Future<void> _sheet(Widget Function(ScrollController sc) body, {double size = 0.82}) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => DraggableScrollableSheet(
          controller: SheetGrip.of(ctx),
          expand: false,
          initialChildSize: size,
          maxChildSize: 1.0,
          minChildSize: 0.2,
          snap: true,
          snapSizes: const [0.5],
          snapAnimationDuration: const Duration(milliseconds: 260),
          builder: (ctx, sc) => body(sc),
        ),
      );

  void _index() => _sheet((sc) => _IndexList(
        heads: b.heads,
        at: _i,
        sc: sc,
        onGo: (p) {
          Navigator.pop(context);
          _jump(p);
        },
      ));

  void _search() => _sheet((sc) => _SearchList(
        book: b,
        sc: sc,
        onGo: (p) {
          Navigator.pop(context);
          _jump(p);
        },
      ));

  void _saved() => _sheet((sc) => BookSavedList(
        book: b.id,
        sc: sc,
        onOpen: (m) {
          Navigator.pop(context);
          _jump(m.page);
        },
      ));

  /// The three lines: everything else the reader can do with the book.
  void _menu() {
    final brown = brownOf(context);
    final hasNote = Kutub.I.noteOf(b.id, _i) != null;
    Widget row(IconData ic, String t, String? sub, VoidCallback f) => RowTile(
          leading: TintSquare(ic, brown, size: 38),
          title: t,
          sub: sub,
          onTap: () {
            Navigator.pop(context);
            f();
          },
        );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Column(children: [
                Text(b.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                if (b.author.isNotEmpty)
                  Text(b.author.split('(').first.trim(), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ]),
            ),
            ListCard([
              if (b.heads.isNotEmpty) row(Sf.format_list_bulleted_rounded, 'الفهرس', b.chapterOf(_i), _index),
              row(Sf.search_rounded, 'بحث في الكتاب', null, _search),
              row(Sf.pin_outlined, 'اذهب إلى صفحة', '${b.refOf(_i)} • ${ar(_i + 1)} ${tr('من')} ${ar(b.count)}', _goTo),
              row(Sf.bookmarks_outlined, 'محفوظاتي في هذا الكتاب', 'العلامات والتظليلات والاقتباسات', _saved),
            ]),
            const SizedBox(height: 12),
            ListCard([
              row(hasNote ? Sf.sticky_note_2_rounded : Sf.sticky_note_2_outlined, hasNote ? 'عدّل ملاحظة الصفحة' : 'ملاحظة على الصفحة', null, _note),
              row(Sf.copy_rounded, 'نسخ الصفحة مع العزو', null, () => _copy('${b.textOf(_i)}\n\n${b.citeOf(_i)}', 'نُسخت الصفحة مع العزو')),
              row(Sf.ios_share_rounded, 'مشاركة الصفحة', null, () => Share.share('${b.textOf(_i)}\n\n${b.citeOf(_i)}')),
              if (kDurarOn)
                RowTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(38 * 0.28)),
                    child: const Center(child: DurarIcon(size: 21, color: Colors.white)),
                  ),
                  title: 'انشر ما حدّدته في «درر»',
                  onTap: () {
                    Navigator.pop(context);
                    publishDurra(context, text: _picked, book: b.id, title: b.title, author: b.author, cite: b.refOf(_i), page: _i);
                  },
                ),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListenableBuilder(
      listenable: Listenable.merge([Kutub.I, BookMarks.I]),
      builder: (context, _) {
        final marked = BookMarks.I.marked(b.id, _i);
        final vp = b.volPage(_i);
        return Scaffold(
          appBar: GlassAppBar(
            titleSpacing: 0,
            title: InkWell(
              onTap: _goTo,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(b.chapterOf(_i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.4)),
                  Text(b.leafAt(_i).badge, maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: brown, height: 1.4)),
                ]),
              ),
            ),
            actions: [
              BarIcon(
                visualDensity: VisualDensity.compact,
                tooltip: tr(marked ? 'ارفع العلامة' : 'ضع علامة على الصفحة'),
                onPressed: _toggleMark,
                icon: Icon(marked ? Sf.bookmark_rounded : Sf.bookmark_border_rounded, color: marked ? kGoldDeep : null),
              ),
              if (_mode != 2) const BookSizeButton(),
              BarIcon(tooltip: tr('خيارات الكتاب'), onPressed: _menu, icon: const Icon(Sf.menu_rounded)),
            ],
          ),
          body: Stack(children: [
            Positioned.fill(
              child: switch (_mode) {
                2 => Padding(
                    padding: EdgeInsets.only(bottom: bottom > 58 ? 0 : 52),
                    child: BookPdf(id: b.id, urls: b.pdfs, volume: (vp.$1 - 1).clamp(0, b.pdfs.length - 1), page: vp.$2),
                  ),
                1 => BookScroll(bookId: b.id, count: b.count, start: _i, leafAt: b.leafAt, controller: _isc, positions: _ipl, onPick: (t) => _picked = t, onAct: _act),
                _ => BookPager(bookId: b.id, count: b.count, leafAt: b.leafAt, controller: _pc, onPage: _at, onPick: (t) => _picked = t, onAct: _act),
              },
            ),
            // how far he is in the book: a thin line under the bar
            if (b.count > 1)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: LinearProgressIndicator(
                    value: ((_i + 1) / b.count).clamp(0.0, 1.0).toDouble(),
                    minHeight: 2.5,
                    color: brown,
                    backgroundColor: brown.withValues(alpha: 0.10),
                  ),
                ),
              ),
            // the way of reading, between the bar's small buttons
            Positioned(
              left: 0,
              right: 0,
              bottom: math.max(10, bottom - 58),
              child: Center(
                child: _ModeSwitch(
                  labels: ['كالكتاب', 'نص متصل', if (b.pdfs.isNotEmpty) 'مصوّر PDF'],
                  at: _mode,
                  onPick: _setMode,
                  maxWidth: MediaQuery.sizeOf(context).width - 150,
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// «كالكتاب · نص متصل · مصوّر PDF»: one soft pill, the chosen way filled in the book's colour.
class _ModeSwitch extends StatelessWidget {
  final List<String> labels;
  final int at;
  final ValueChanged<int> onPick;
  final double maxWidth;
  const _ModeSwitch({required this.labels, required this.at, required this.onPick, required this.maxWidth});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final dark = isDark(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(200, maxWidth)),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: brown.withValues(alpha: 0.22)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.3 : 0.08), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            Flexible(
              child: InkWell(
                onTap: () => onPick(i),
                borderRadius: BorderRadius.circular(15),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(color: at == i ? brown : Colors.transparent, borderRadius: BorderRadius.circular(15)),
                  child: Text(tr(labels[i]),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: at == i ? (dark ? const Color(0xFF1B1408) : Colors.white) : brown)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The book's chapters, the one being read marked, with a line to narrow them.
class _IndexList extends StatefulWidget {
  final List<(String, int, int)> heads;
  final int at;
  final ScrollController sc;
  final ValueChanged<int> onGo;
  const _IndexList({required this.heads, required this.at, required this.sc, required this.onGo});
  @override
  State<_IndexList> createState() => _IndexListState();
}

class _IndexListState extends State<_IndexList> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    var cur = -1;
    for (var k = 0; k < widget.heads.length; k++) {
      if (widget.heads[k].$3 <= widget.at) cur = k;
    }
    final rows = [
      for (var k = 0; k < widget.heads.length; k++)
        if (q.isEmpty || widget.heads[k].$1.contains(q)) k,
    ];
    return Column(children: [
      _SheetHead('الفهرس', field: (v) => setState(() => q = v.trim()), hint: 'ابحث في أبواب الكتاب'),
      Expanded(
        child: ListView.builder(
          controller: widget.sc,
          padding: const EdgeInsets.only(bottom: 30),
          itemCount: rows.length,
          itemBuilder: (context, n) {
            final k = rows[n];
            final h = widget.heads[k];
            final on = k == cur;
            return InkWell(
              onTap: () => widget.onGo(h.$3),
              child: Container(
                color: on ? brown.withValues(alpha: 0.10) : null,
                padding: EdgeInsetsDirectional.fromSTEB(22.0 + (h.$2 - 1).clamp(0, 3) * 16, 11, 20, 11),
                child: Row(children: [
                  Expanded(
                    child: Text(h.$1,
                        style: TextStyle(
                            fontSize: h.$2 <= 1 ? 15.5 : 14.5, fontWeight: h.$2 <= 1 || on ? FontWeight.w800 : FontWeight.w500, height: 1.6, color: on ? brown : null)),
                  ),
                  Text(ar(h.$3 + 1), style: TextStyle(fontSize: 12, color: brown, fontWeight: FontWeight.w700)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Looks for words through the whole book and lists the pages that hold them.
class _SearchList extends StatefulWidget {
  final BookSource book;
  final ScrollController sc;
  final ValueChanged<int> onGo;
  const _SearchList({required this.book, required this.sc, required this.onGo});
  @override
  State<_SearchList> createState() => _SearchListState();
}

class _SearchListState extends State<_SearchList> {
  static final _marks = RegExp('[ً-ْٰـ]');
  String _plain(String s) => s.replaceAll(_marks, '').replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

  List<(int, String)> hits = [];
  String q = '';
  bool busy = false;
  int _run = 0;

  Future<void> _find(String v) async {
    final want = _plain(v.trim());
    final run = ++_run;
    if (want.length < 2) {
      setState(() {
        q = v.trim();
        hits = [];
        busy = false;
      });
      return;
    }
    setState(() {
      q = v.trim();
      busy = true;
    });
    final out = <(int, String)>[];
    for (var i = 0; i < widget.book.count && out.length < 300; i++) {
      if (i % 120 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (run != _run || !mounted) return;
      }
      final t = _plain(widget.book.textOf(i)).replaceAll(RegExp(r'\s+'), ' ');
      final at = t.indexOf(want);
      if (at >= 0) {
        final a = math.max(0, at - 40), e = math.min(t.length, at + want.length + 70);
        out.add((i, '${a > 0 ? '…' : ''}${t.substring(a, e)}${e < t.length ? '…' : ''}'));
      }
    }
    if (run != _run || !mounted) return;
    setState(() {
      hits = out;
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Column(children: [
      _SheetHead('بحث في الكتاب', field: _find, hint: 'اكتب كلمة أو جملة', autofocus: true),
      if (busy) const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
      if (!busy && q.length >= 2)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(hits.isEmpty ? tr('لا نتائج') : '${ar(hits.length)}${hits.length >= 300 ? '+' : ''} ${tr('نتيجة')}',
                style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w700)),
          ),
        ),
      Expanded(
        child: ListView.separated(
          controller: widget.sc,
          padding: const EdgeInsets.only(bottom: 30),
          itemCount: busy ? 0 : hits.length,
          separatorBuilder: (_, __) => Divider(height: 1, indent: 22, endIndent: 22, color: isDark(context) ? Colors.white10 : Colors.black12),
          itemBuilder: (context, n) {
            final h = hits[n];
            return InkWell(
              onTap: () => widget.onGo(h.$1),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 11, 22, 11),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.$2, style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 17, height: 1.8)),
                  Text('${widget.book.refOf(h.$1)} • ${widget.book.chapterOf(h.$1)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: brown, fontWeight: FontWeight.w700)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _SheetHead extends StatelessWidget {
  final String title;
  final ValueChanged<String> field;
  final String hint;
  final bool autofocus;
  const _SheetHead(this.title, {required this.field, required this.hint, this.autofocus = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
        child: Column(children: [
          Text(tr(title), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(
            autofocus: autofocus,
            onChanged: field,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr(hint),
              prefixIcon: const Icon(Sf.search_rounded),
              isDense: true,
              filled: true,
              fillColor: isDark(context) ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
        ]),
      );
}
