import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../services/share.dart';

import '../data/book_marks.dart';
import '../data/kutub.dart';
import '../data/quran.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import 'book_pager.dart';
import 'book_saved.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show publishDurra;
import 'hints.dart';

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

  /// A tafsir read as a book: the ayah a page speaks of, so that what is published of it leads to that ayah.
  final int Function(int i)? verseAt;

  /// Another way the same book is shown (the tafsir under the ayahs of the mushaf): its name on the switch, and what
  /// opens it at the page read now.
  final (String, void Function(BuildContext context, int i))? other;

  /// The page of a place typed by the reader («البقرة 255»), or null when it is not understood; and what to type.
  final int? Function(String v)? seek;
  final String seekHint;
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
      required this.onAt,
      this.verseAt,
      this.other,
      this.seek,
      this.seekHint = ''});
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

  /// The way of reading it opens in: 0 like the book, 1 as one running text.
  final int mode;
  const BookReaderScreen({super.key, required this.book, required this.start, this.open = '', this.mode = 0});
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
  late int _mode = widget.mode == 1 ? 1 : 0;
  String _picked = '';

  /// The bars of the page: a touch on the page hides them and brings them back.
  bool _bars = true;

  /// Where the line at the foot stands while the finger moves it.
  double? _drag;

  /// The pages he left by a jump, the newest first: «السجل».
  String get _logKey => 'bkLog_${b.id}';
  List<int> get _log => [for (final e in AppSettings.I.textOf(_logKey).split(',')) if (int.tryParse(e) case final int n when n >= 0 && n < b.count) n];
  void _logPut(int i) {
    final l = [i, ..._log.where((e) => e != i)].take(40);
    AppSettings.I.setText(_logKey, l.join(','));
  }

  void _flip() => setState(() => _bars = !_bars);

  @override
  void initState() {
    super.initState();
    BookSize.reset();
    // the reader has a foot of its own (the index, the search, the ways of reading): the app's bar stands aside
    keepBarAway(context);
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
        default:
          // the first time a book is read: how its words are taken, and how its foot goes and comes (asked 2026-12-31)
          Hints.show(context, 'book_press', tr('اضغط مطوّلًا على أي كلمة ثم اسحب لتحدّد ما تريد، فتظهر لك خيارات النسخ والاقتباس والمشاركة والتظليل.'), over: _footH + 22);
          Hints.show(context, 'book_tap', tr('لمسة خفيفة على الصفحة تُخفي الشريط الذي في الأسفل، ولمسة أخرى تُظهره. ومن الشريط تنتقل في الكتاب وتختار طريقة القراءة.'),
              icon: Sf.swipe_rounded, over: _footH + 22);
      }
    });
  }

  @override
  void dispose() {
    Hints.drop('book_press');
    Hints.drop('book_tap');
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
    if (p != _i) _logPut(_i);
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
      case 'share':
        Share.share('$text\n\n${b.citeOf(page)}');
      case 'durar':
        _publish(text.trim(), page);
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

  void _publish(String text, int page) {
    final g = b.verseAt?.call(page) ?? -1;
    if (g < 0) {
      publishDurra(context, text: text, book: b.id, title: b.title, author: b.author, cite: b.refOf(page), page: page);
      return;
    }
    // of a tafsir: as from the page of the ayah itself, it leads to its ayah in the mushaf
    final ay = QuranData.I.ayahs[g];
    publishDurra(context,
        text: text,
        book: 'tafsir:${b.id.replaceFirst('tf_', '')}',
        title: b.title,
        author: b.author,
        cite: '${b.title}، ${ay.ref}',
        page: ay.page,
        ayah: QuranData.I.clean[g],
        g: g);
  }

  void _toggleMark() {
    final on = BookMarks.I.toggleMark(b.id, b.title, _i, b.refOf(_i), b.chapterOf(_i));
    toast(context, tr(on ? 'وُضعت علامة على الصفحة' : 'رُفعت العلامة'));
  }

  Future<void> _note() async {
    final c = TextEditingController(text: Kutub.I.noteOf(b.id, _i) ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => GlassDialog(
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
      builder: (ctx) => GlassDialog(
        title: Text(tr(b.seek != null ? 'اذهب إلى آية' : 'اذهب إلى صفحة')),
        content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: b.seek != null ? TextInputType.text : TextInputType.number,
            onSubmitted: (v) => Navigator.pop(ctx, v),
            decoration: InputDecoration(hintText: b.seek != null ? b.seekHint : '1 – ${b.count}')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('اذهب'))),
        ],
      ),
    );
    if (v == null || v.trim().isEmpty || !mounted) return;
    if (b.seek != null) {
      final p = b.seek!(v);
      if (p == null) {
        toast(context, tr('لم أجد هذا الموضع. اكتب اسم السورة ثم رقم الآية.'));
      } else {
        _jump(p);
      }
      return;
    }
    final n = int.tryParse(v);
    if (n != null && n >= 1 && n <= b.count) _jump(n - 1);
  }

  Future<void> _sheet(Widget Function(ScrollController sc) body, {double size = 0.82}) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => OneSheet(
          initial: size,
          builder: (ctx, sc) => body(sc),
        ),
      );

  void _index([int tab = 0]) => _sheet((sc) => _BookMap(
        book: b,
        at: _i,
        tab: tab,
        log: _log,
        sc: sc,
        onGo: (p) {
          Navigator.pop(context);
          _jump(p);
        },
        onNumber: () {
          Navigator.pop(context);
          _goTo();
        },
      ), size: 0.94);

  void _share() => _sheet((sc) => _SharePages(book: b, at: _i, sc: sc), size: 0.9);

  void _tools() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => const SafeArea(child: _ReadTools()),
      );

  void _search() => _sheet((sc) => _SearchList(
        book: b,
        sc: sc,
        onGo: (p) {
          Navigator.pop(context);
          _jump(p);
        },
      ));

  void _saved() => _index(1);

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
              row(Sf.pin_outlined, b.seek != null ? 'اذهب إلى آية' : 'اذهب إلى صفحة', '${b.refOf(_i)} • ${ar(_i + 1)} ${tr('من')} ${ar(b.count)}', _goTo),
              row(Sf.bookmarks_outlined, 'محفوظاتي في هذا الكتاب', 'العلامات والتظليلات والاقتباسات', _saved),
            ]),
            const SizedBox(height: 12),
            ListCard([
              row(hasNote ? Sf.sticky_note_2_rounded : Sf.sticky_note_2_outlined, hasNote ? 'عدّل ملاحظة الصفحة' : 'ملاحظة على الصفحة', null, _note),
              row(Sf.copy_rounded, 'نسخ الصفحة مع العزو', null, () => _copy('${b.textOf(_i)}\n\n${b.citeOf(_i)}', 'نُسخت الصفحة مع العزو')),
              row(Sf.ios_share_rounded, 'مشاركة الصفحة', 'صفحة أو صفحات، نصًّا مع مرجعها', _share),
              row(Sf.text_fields_rounded, 'أدوات القراءة', 'حجم الخط والتشكيل والحواشي ولون الورقة', _tools),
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
                    _publish(_picked, _i);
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
    final mq = MediaQuery.of(context);
    final foot = math.max(10.0, mq.padding.bottom - 8);
    return ListenableBuilder(
      listenable: Listenable.merge([Kutub.I, BookMarks.I, BookLook.I]),
      builder: (context, _) {
        final marked = BookMarks.I.marked(b.id, _i);
        final vp = b.volPage(_i);
        final ground = BookLook.I.ground(context);
        // the letters of a page are fitted into the room above the foot, and stay as they are when the foot goes down
        final room = mq.copyWith(padding: mq.padding.copyWith(bottom: foot + BookFoot.height));
        return Scaffold(
          backgroundColor: ground,
          appBar: GlassAppBar(
            backgroundColor: ground,
            titleSpacing: 0,
            title: InkWell(
              onTap: _index,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.4)),
                  Text(b.chapterOf(_i), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: brown, height: 1.4)),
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
              // on the narrowest phones the name of the book needs the room, and the size is among the tools of reading
              if (_mode != 2 && mq.size.width >= 360) const BookSizeButton(),
              BarIcon(tooltip: tr('خيارات الكتاب'), onPressed: _menu, icon: const Icon(Sf.menu_rounded)),
            ],
          ),
          body: Stack(children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _mode == 2 ? null : _flip,
                child: switch (_mode) {
                  2 => Padding(
                      padding: EdgeInsets.only(bottom: foot + BookFoot.height),
                      child: BookPdf(id: b.id, urls: b.pdfs, volume: (vp.$1 - 1).clamp(0, b.pdfs.length - 1), page: vp.$2),
                    ),
                  1 => MediaQuery(
                      data: room,
                      child: BookScroll(
                          bookId: b.id, count: b.count, start: _i, leafAt: b.leafAt, controller: _isc, positions: _ipl, onPick: (t) => _picked = t, onAct: _act, onTap: _flip)),
                  _ => MediaQuery(
                      data: room,
                      child: BookPager(
                          bookId: b.id, count: b.count, leafAt: b.leafAt, controller: _pc, onPage: _at, onPick: (t) => _picked = t, onAct: _act, onTap: _flip)),
                },
              ),
            ),
            // where the page is in the printed book, small under the page while the foot is down
            if (!_bars && _mode != 2)
              Positioned(
                left: 0,
                right: 0,
                bottom: foot,
                child: IgnorePointer(child: Center(child: Text(b.leafAt(_i).badge, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: softInk(context))))),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: foot,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                offset: _bars || _mode == 2 ? Offset.zero : const Offset(0, 1.5),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: BookFoot(
                      at: _drag ?? _i.toDouble(),
                      count: b.count,
                      label: b.refOf((_drag ?? _i.toDouble()).round().clamp(0, b.count - 1)),
                      onMove: (v) => setState(() => _drag = v),
                      onMoved: (v) {
                        setState(() => _drag = null);
                        _jump(v.round());
                      },
                      modes: ['كالكتاب', 'نص متصل', if (b.pdfs.isNotEmpty) 'PDF', if (b.other != null) b.other!.$1],
                      mode: _mode,
                      onMode: (m) {
                        if (b.other != null && m == (b.pdfs.isNotEmpty ? 3 : 2)) {
                          b.other!.$2(context, _i);
                        } else {
                          _setMode(m);
                        }
                      },
                      onIndex: _index,
                      onSearch: _search,
                      onShare: _share,
                      onTools: _tools,
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

const double _footH = 92;

/// The foot of a book, one pane of glass: the line of its pages with the place of the page read now, and under it the
/// index, the search, the ways of reading, sharing and the tools of reading.
class BookFoot extends StatelessWidget {
  static const double height = _footH;
  final double at;
  final int count, mode;
  final String label;
  final ValueChanged<double> onMove, onMoved;
  final List<String> modes;
  final ValueChanged<int> onMode;

  /// A mark with nothing to do on a page is left out, and its place kept empty so the ways of reading stay in the middle.
  final VoidCallback? onIndex, onSearch, onShare, onTools;
  const BookFoot(
      {required this.at,
      required this.count,
      required this.label,
      required this.onMove,
      required this.onMoved,
      required this.modes,
      required this.mode,
      required this.onMode,
      this.onIndex,
      this.onSearch,
      this.onShare,
      this.onTools});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final brown = brownOf(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final narrow = MediaQuery.sizeOf(context).width < 360;
    Widget mark(IconData i, String tip, VoidCallback? f) => f == null
        ? SizedBox(width: narrow ? 36 : 42, height: 42)
        : Tooltip(
          message: tr(tip),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            customBorder: const CircleBorder(),
            child: SizedBox(width: narrow ? 36 : 42, height: 42, child: Center(child: Icon(i, size: 21, color: ink, semanticLabel: tr(tip)))),
          ),
        );
    return Glass(
      radius: 26,
      child: SizedBox(
        height: height,
        child: Column(children: [
          SizedBox(
            height: 40,
            child: Row(children: [
              const SizedBox(width: 6),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3.5,
                    activeTrackColor: brown,
                    inactiveTrackColor: ink.withValues(alpha: 0.12),
                    thumbColor: Colors.white,
                    overlayShape: SliderComponentShape.noOverlay,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9, elevation: 2.5),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    value: at.clamp(0, math.max(1, count - 1).toDouble()).toDouble(),
                    max: math.max(1, count - 1).toDouble(),
                    onChanged: count < 2 ? null : onMove,
                    onChangeEnd: count < 2 ? null : onMoved,
                  ),
                ),
              ),
              SizedBox(
                width: narrow ? 84 : 104,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 14),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(label, maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
                  ),
                ),
              ),
            ]),
          ),
          Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 16), color: ink.withValues(alpha: 0.08)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                mark(Sf.format_list_bulleted_rounded, 'الفهرس', onIndex),
                mark(Sf.search_rounded, 'بحث في الكتاب', onSearch),
                Expanded(child: Center(child: _ModeSwitch(labels: modes, at: mode, onPick: onMode))),
                mark(Sf.ios_share_rounded, 'مشاركة الصفحة', onShare),
                mark(Sf.text_fields_rounded, 'أدوات القراءة', onTools),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// «كالكتاب · نص متصل · PDF»: one soft pill, the chosen way raised in it.
class _ModeSwitch extends StatelessWidget {
  final List<String> labels;
  final int at;
  final ValueChanged<int> onPick;
  const _ModeSwitch({required this.labels, required this.at, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final dark = isDark(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: 0.10) : const Color(0x14787880), borderRadius: BorderRadius.circular(18)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onPick(i);
              },
              borderRadius: BorderRadius.circular(15),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: at == i ? (dark ? Colors.white.withValues(alpha: 0.20) : Colors.white) : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: at == i && !dark ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 1.5))] : null,
                ),
                child: Text(tr(labels[i]), maxLines: 1, softWrap: false, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: at == i ? brown : softInk(context))),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The map of a book: its chapters, what the reader kept of it, and the pages he was at.
class _BookMap extends StatefulWidget {
  final BookSource book;
  final int at, tab;
  final List<int> log;
  final ScrollController sc;
  final ValueChanged<int> onGo;
  final VoidCallback onNumber;
  const _BookMap({required this.book, required this.at, required this.tab, required this.log, required this.sc, required this.onGo, required this.onNumber});
  @override
  State<_BookMap> createState() => _BookMapState();
}

class _BookMapState extends State<_BookMap> {
  late int tab = widget.book.heads.isEmpty && widget.tab == 0 ? 1 : widget.tab;
  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: LensTabs(items: [(null, tr('المحتوى')), (null, tr('المحفوظات')), (null, tr('السجل'))], selected: tab, onChanged: (i) => setState(() => tab = i)),
      ),
      Expanded(
        child: switch (tab) {
          0 => _IndexList(heads: b.heads, at: widget.at, sc: widget.sc, refOf: b.refOf, onGo: widget.onGo, onNumber: widget.onNumber),
          1 => BookSavedList(book: b.id, sc: widget.sc, onOpen: (m) => widget.onGo(m.page)),
          _ => widget.log.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(34),
                    child: Text(tr('هنا الصفحات التي انتقلت منها، لترجع إليها بلمسة.'), textAlign: TextAlign.center, style: TextStyle(color: softInk(context), height: 1.8)),
                  ),
                )
              : ListView.builder(
                  controller: widget.sc,
                  padding: const EdgeInsets.only(bottom: 30),
                  itemCount: widget.log.length,
                  itemBuilder: (context, n) => _PlaceRow(title: b.chapterOf(widget.log[n]), side: b.refOf(widget.log[n]), onTap: () => widget.onGo(widget.log[n])),
                ),
        },
      ),
    ]);
  }
}

/// One line of the map: a title, and its place in the book beside it.
class _PlaceRow extends StatelessWidget {
  final String title, side;
  final bool on;
  final int level;
  final VoidCallback onTap;
  const _PlaceRow({required this.title, required this.side, required this.onTap, this.on = false, this.level = 1});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          color: on ? (isDark(context) ? Colors.white.withValues(alpha: 0.10) : const Color(0x16787880)) : null,
          padding: EdgeInsetsDirectional.fromSTEB(22.0 + (level - 1).clamp(0, 3) * 16, 13, 20, 13),
          child: Row(children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: level <= 1 ? 16 : 15, fontWeight: on ? FontWeight.w800 : (level <= 1 ? FontWeight.w600 : FontWeight.w500), height: 1.55)),
            ),
            const SizedBox(width: 12),
            Text(side, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// «أدوات القراءة»: the size of the letters, the vowel marks and the footnotes, and the ground of the page.
class _ReadTools extends StatelessWidget {
  const _ReadTools();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([BookLook.I, BookSize.size]),
        builder: (context, _) {
          final look = BookLook.I;
          final at = BookSize.steps.indexOf(BookSize.size.value);
          Widget sw(String t, bool v, ValueChanged<bool> f) => Padding(
                padding: const EdgeInsets.fromLTRB(18, 3, 12, 3),
                child: Row(children: [
                  Expanded(child: Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
                  Switch.adaptive(value: v, onChanged: f),
                ]),
              );
          Widget step(IconData i, String tip, int d) => IconButton(
                tooltip: tr(tip),
                onPressed: at + d < 0 || at + d >= BookSize.steps.length ? null : () => BookSize.size.value = BookSize.steps[at + d],
                icon: Icon(i, size: 24),
              );
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('أدوات القراءة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              ListCard([
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
                  child: Row(children: [
                    Expanded(child: Text(tr('حجم الخط'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
                    step(Sf.remove_circle_outline_rounded, 'أصغر', -1),
                    SizedBox(width: 26, child: Text(ar(at + 1), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                    step(Sf.add_circle_outline_rounded, 'أكبر', 1),
                  ]),
                ),
                sw('إخفاء التشكيل', look.noMarks, (v) => look.noMarks = v),
                sw('إخفاء الحواشي', look.noNotes, (v) => look.noNotes = v),
                sw('خلفية ورقية', look.paper, (v) => look.paper = v),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
                child: Text(tr('الآيات تبقى بتشكيلها دائمًا.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ),
            ]),
          );
        },
      );
}

/// «مشاركة الصفحة»: the page, or the pages from one to another, as words with their source, seen before they are sent.
class _SharePages extends StatefulWidget {
  final BookSource book;
  final int at;
  final ScrollController sc;
  const _SharePages({required this.book, required this.at, required this.sc});
  @override
  State<_SharePages> createState() => _SharePagesState();
}

class _SharePagesState extends State<_SharePages> {
  static const _most = 20;
  late int from = widget.at, to = widget.at;
  bool source = true, notes = true, marks = true;
  BookSource get b => widget.book;

  String _text() {
    final out = <String>[];
    for (var i = from; i <= to; i++) {
      final leaf = b.leafAt(i);
      for (final p in leaf.paras) {
        out.add(marks ? p.$1 : bareWords(p.$1).$1);
      }
      if (notes) {
        for (final n in leaf.notes) {
          out.add(marks ? n : bareWords(n).$1);
        }
      }
    }
    if (source) out.add(from == to ? b.citeOf(from) : '${b.citeOf(from)} – ${b.citeOf(to)}');
    return out.join('\n\n');
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final text = _text();
    Widget line(String t, int v, VoidCallback? less, VoidCallback? more) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
          child: Row(children: [
            Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 12),
            Expanded(child: Text(b.refOf(v), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: brown))),
            IconButton(tooltip: tr('السابقة'), onPressed: less, icon: const Icon(Sf.remove_circle_outline_rounded, size: 24)),
            IconButton(tooltip: tr('التالية'), onPressed: more, icon: const Icon(Sf.add_circle_outline_rounded, size: 24)),
          ]),
        );
    Widget sw(String t, bool v, ValueChanged<bool> f) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 3, 12, 3),
          child: Row(children: [
            Expanded(child: Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
            Switch.adaptive(value: v, onChanged: (x) => setState(() => f(x))),
          ]),
        );
    return Column(children: [
      Text(tr('مشاركة الصفحة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Expanded(
        child: ListView(controller: widget.sc, padding: const EdgeInsets.only(bottom: 16), children: [
          ListCard([
            line('من', from, from > 0 && to - from < _most - 1 ? () => setState(() => from--) : null, from < to ? () => setState(() => from++) : null),
            line('إلى', to, to > from ? () => setState(() => to--) : null, to < b.count - 1 && to - from < _most - 1 ? () => setState(() => to++) : null),
          ]),
          const SizedBox(height: 12),
          ListCard([
            sw('إضافة المرجع', source, (v) => source = v),
            sw('الحواشي', notes, (v) => notes = v),
            sw('التشكيل', marks, (v) => marks = v),
          ]),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SoftCard(
              child: Text(text.length > 900 ? '${text.substring(0, 900)}…' : text, style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 17, height: 1.85)),
            ),
          ),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) toast(context, tr('تم النسخ'));
                },
                icon: const Icon(Sf.copy_rounded, size: 19),
                label: Text(tr('نسخ')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: FilledButton.icon(onPressed: () => Share.share(text), icon: const Icon(Sf.ios_share_rounded, size: 19), label: Text(tr('مشاركة')))),
          ]),
        ),
      ),
    ]);
  }
}

/// The book's chapters, the one being read marked, with a line to narrow them.
class _IndexList extends StatefulWidget {
  final List<(String, int, int)> heads;
  final int at;
  final ScrollController sc;
  final String Function(int i) refOf;
  final ValueChanged<int> onGo;
  final VoidCallback onNumber;
  const _IndexList({required this.heads, required this.at, required this.sc, required this.refOf, required this.onGo, required this.onNumber});
  @override
  State<_IndexList> createState() => _IndexListState();
}

class _IndexListState extends State<_IndexList> {
  String q = '';

  int get _cur {
    var cur = -1;
    for (var k = 0; k < widget.heads.length; k++) {
      if (widget.heads[k].$3 <= widget.at) cur = k;
    }
    return cur;
  }

  @override
  void initState() {
    super.initState();
    // it opens where he is reading: the chapter of his page a little above the middle
    final cur = _cur;
    if (cur > 6) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.sc.hasClients) return;
        final p = widget.sc.position;
        // the rows are not all of one height: the measure is taken from the whole list
        final each = (p.maxScrollExtent + p.viewportDimension) / widget.heads.length;
        widget.sc.jumpTo((cur * each - p.viewportDimension * 0.35).clamp(0.0, p.maxScrollExtent));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final cur = _cur;
    final want = normalizeAr(q);
    final rows = [
      for (var k = 0; k < widget.heads.length; k++)
        if (want.isEmpty || normalizeAr(widget.heads[k].$1).contains(want)) k,
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          onChanged: (v) => setState(() => q = v.trim()),
          decoration: InputDecoration(
            hintText: tr('ابحث في العناوين'),
            isDense: true,
            prefixIcon: const Icon(Sf.search_rounded),
            // by its number, when he knows it
            suffixIcon: IconButton(tooltip: tr('اذهب إلى موضع'), onPressed: widget.onNumber, icon: Icon(Sf.pin_outlined, color: brown)),
            filled: true,
            fillColor: isDark(context) ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      Expanded(
        child: ListView.builder(
          controller: widget.sc,
          padding: const EdgeInsets.only(bottom: 30),
          itemCount: rows.length,
          itemBuilder: (context, n) {
            final k = rows[n];
            final h = widget.heads[k];
            return _PlaceRow(title: h.$1, side: widget.refOf(h.$3), level: h.$2, on: k == cur, onTap: () => widget.onGo(h.$3));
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
