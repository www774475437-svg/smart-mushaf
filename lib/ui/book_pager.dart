import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' hide Icon;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../data/book_marks.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';

/// One printed page of a book: its paragraphs (and which are headings), its footnotes, and the
/// words of its number («الجزء 1 • صفحة 159»).
class BookLeaf {
  final List<(String, bool)> paras;
  final List<String> notes;
  final String badge;
  final String? myNote;
  const BookLeaf(this.paras, this.notes, this.badge, {this.myNote});
}

/// The size of a book's letters: small each time a book is opened. Made larger, it stays larger
/// only for this reading; the next time the book opens small again.
class BookSize {
  static const steps = [19.0, 21.0, 23.0, 26.0, 29.0, 32.0];
  static final size = _LetterSize(steps.first);
  static void reset() => size.back(steps.first);
  static bool get small => size.value <= steps.first;
}

/// The size in use. A book that opens puts it back to the small one while its own page is being built, so the page
/// that is still open under it hears of it only when that is done.
class _LetterSize extends ChangeNotifier implements ValueListenable<double> {
  double _v;
  _LetterSize(this._v);
  @override
  double get value => _v;
  set value(double v) {
    if (v == _v) return;
    _v = v;
    notifyListeners();
  }

  void back(double v) {
    if (v == _v) return;
    _v = v;
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }
}

/// «ع ع»: each touch makes the book's letters one step larger; after the largest, small again.
class BookSizeButton extends StatelessWidget {
  const BookSizeButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr('حجم الخط'),
        onPressed: () {
          final i = BookSize.steps.indexOf(BookSize.size.value);
          BookSize.size.value = BookSize.steps[(i + 1) % BookSize.steps.length];
        },
        icon: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(tr('ع'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: brownOf(context))),
          const SizedBox(width: 2),
          Text(tr('ع'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: brownOf(context))),
        ]),
      );
}

/// The switch at the top between the book's text and its printed copy: a small framed label,
/// «PDF» while the text is shown and «نص» while the printed copy is shown.
class PdfSwitch extends StatelessWidget {
  final bool onPdf;
  final VoidCallback onTap;
  const PdfSwitch({super.key, required this.onPdf, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Tooltip(
        message: onPdf ? tr('اقرأ النص') : tr('اقرأ النسخة المصورة'),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: onPdf ? brown : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: brown, width: 1.4),
            ),
            child: Text(onPdf ? 'نص' : 'PDF',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: onPdf ? 0 : 0.6,
                    color: onPdf ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : brown)),
          ),
        ),
      ),
    );
  }
}

/// What the reader chose to do with the words he selected on a page.
/// [act] is 'copy', 'cite', 'c0'/'c1'/'c2' (a marker colour), 'clear' or 'quote'.
typedef LeafAct = void Function(int page, int para, int start, int end, String text, String act);

/// The pages of a book turned right and left like a paper book, one printed page at a time.
/// At the small size a page never scrolls: its letters are set just small enough for the whole
/// page to show. Made larger, the page can be read up and down. After the last page the book ends.
class BookPager extends StatelessWidget {
  final String bookId;
  final int count;
  final BookLeaf Function(int i) leafAt;
  final PageController controller;
  final ValueChanged<int> onPage;
  final ValueChanged<String>? onPick;
  final LeafAct? onAct;
  const BookPager(
      {super.key, this.bookId = '', required this.count, required this.leafAt, required this.controller, required this.onPage, this.onPick, this.onAct});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BookSize.size, BookMarks.I]),
      builder: (context, _) => PageView.builder(
        controller: controller,
        itemCount: count,
        onPageChanged: onPage,
        itemBuilder: (context, i) => _LeafView(
          bookId: bookId,
          page: i,
          leaf: leafAt(i),
          size: BookSize.size.value,
          fit: BookSize.small,
          last: i == count - 1,
          onPick: onPick,
          onAct: onAct,
        ),
      ),
    );
  }
}

/// The same pages one under another, read by moving down, each closed by its number.
class BookScroll extends StatelessWidget {
  final String bookId;
  final int count, start;
  final BookLeaf Function(int i) leafAt;
  final ItemScrollController controller;
  final ItemPositionsListener positions;
  final ValueChanged<String>? onPick;
  final LeafAct? onAct;
  const BookScroll(
      {super.key,
      this.bookId = '',
      required this.count,
      required this.start,
      required this.leafAt,
      required this.controller,
      required this.positions,
      this.onPick,
      this.onAct});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListenableBuilder(
      listenable: Listenable.merge([BookSize.size, BookMarks.I]),
      builder: (context, _) => ScrollablePositionedList.builder(
        itemCount: count,
        initialScrollIndex: start.clamp(0, math.max(0, count - 1)),
        itemScrollController: controller,
        itemPositionsListener: positions,
        padding: EdgeInsets.only(bottom: bottom + 60),
        itemBuilder: (context, i) {
          final leaf = leafAt(i);
          final brown = brownOf(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _leafKids(context, bookId: bookId, page: i, leaf: leaf, f: BookSize.size.value, last: i == count - 1, onPick: onPick, onAct: onAct),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
              child: Row(children: [
                Expanded(child: Divider(color: brown.withValues(alpha: 0.22), height: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(leaf.badge, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown.withValues(alpha: 0.8))),
                ),
                Expanded(child: Divider(color: brown.withValues(alpha: 0.22), height: 1)),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

const double _gap = 12, _headGap = 20, _noteGap = 4, _rule = 22, _endH = 46;

TextStyle _body(double f) => TextStyle(fontFamily: 'Scheherazade', fontSize: f, height: 1.95);
TextStyle _head(double f, Color c) => TextStyle(fontSize: f + 1, fontWeight: FontWeight.w800, color: c, height: 1.7);
TextStyle _note(double f, Color c) => TextStyle(fontFamily: 'Scheherazade', fontSize: f - 5, height: 1.8, color: c);

/// A paragraph cut into plain and coloured stretches.
List<TextSpan> _spans(BuildContext context, String t, List<BookMark> marks) {
  if (marks.isEmpty) return [TextSpan(text: t)];
  final ms = [...marks]..sort((a, b) => a.start.compareTo(b.start));
  final out = <TextSpan>[];
  var at = 0;
  final dark = isDark(context);
  for (final m in ms) {
    final s = m.start.clamp(at, t.length), e = m.end.clamp(s, t.length);
    if (e <= s) continue;
    if (s > at) out.add(TextSpan(text: t.substring(at, s)));
    final c = Color(kMarkColors[m.color.clamp(0, kMarkColors.length - 1)]);
    out.add(TextSpan(
        text: t.substring(s, e),
        style: TextStyle(backgroundColor: c.withValues(alpha: dark ? 0.42 : 0.62), color: dark ? Colors.white : const Color(0xFF1B1408))));
    at = e;
  }
  if (at < t.length) out.add(TextSpan(text: t.substring(at)));
  return out;
}

/// The choices shown over the words he selected.
Widget _toolbar(BuildContext context, EditableTextState state, String bookId, int page, int para, LeafAct onAct) {
  final v = state.textEditingValue;
  final sel = v.selection;
  if (!sel.isValid || sel.isCollapsed) return AdaptiveTextSelectionToolbar.editableText(editableTextState: state);
  final s = sel.start.clamp(0, v.text.length), e = sel.end.clamp(0, v.text.length);
  final t = v.text.substring(s, e);
  void go(String act) {
    onAct(page, para, s, e, t, act);
    state.userUpdateTextEditingValue(v.copyWith(selection: TextSelection.collapsed(offset: e)), SelectionChangedCause.toolbar);
    state.hideToolbar();
  }

  final has = BookMarks.I.coloured(bookId, page).any((m) => m.para == para && m.start < e && m.end > s);
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: state.contextMenuAnchors,
    buttonItems: [
      ContextMenuButtonItem(label: tr('نسخ'), onPressed: () => go('copy')),
      ContextMenuButtonItem(label: tr('نسخ مع العزو'), onPressed: () => go('cite')),
      for (var c = 0; c < kMarkNames.length; c++) ContextMenuButtonItem(label: '${tr('تظليل')} ${tr(kMarkNames[c])}', onPressed: () => go('c$c')),
      if (has) ContextMenuButtonItem(label: tr('إزالة التظليل'), onPressed: () => go('clear')),
      ContextMenuButtonItem(label: tr('اقتباس'), onPressed: () => go('quote')),
      ContextMenuButtonItem(label: tr('تحديد الكل'), onPressed: () => state.selectAll(SelectionChangedCause.toolbar)),
    ],
  );
}

/// What a page holds, top to bottom: its paragraphs and headings, its footnotes, the reader's own note.
List<Widget> _leafKids(BuildContext context,
    {required String bookId, required int page, required BookLeaf leaf, required double f, required bool last, ValueChanged<String>? onPick, LeafAct? onAct}) {
  final brown = brownOf(context);
  final soft = softInk(context);
  final marks = bookId.isEmpty ? const <BookMark>[] : BookMarks.I.colouredOn(bookId, page, [for (final p in leaf.paras) p.$1]);
  return [
    for (var k = 0; k < leaf.paras.length; k++)
      if (leaf.paras[k].$2)
        Padding(
          padding: const EdgeInsets.only(bottom: _headGap),
          child: Text(leaf.paras[k].$1, textAlign: TextAlign.center, style: _head(f, brown)),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: _gap),
          child: SelectableText.rich(
            TextSpan(children: _spans(context, leaf.paras[k].$1, [for (final m in marks) if (m.para == k) m])),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: _body(f),
            contextMenuBuilder: onAct == null || bookId.isEmpty ? null : (ctx, st) => _toolbar(ctx, st, bookId, page, k, onAct),
            onSelectionChanged: onPick == null
                ? null
                : (sel, _) {
                    final t = leaf.paras[k].$1;
                    if (sel.isValid && !sel.isCollapsed && sel.end <= t.length) onPick(t.substring(sel.start, sel.end));
                  },
          ),
        ),
    if (leaf.notes.isNotEmpty) ...[
      SizedBox(
        height: _rule,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(width: 90, height: 1, color: soft.withValues(alpha: 0.5)),
        ),
      ),
      for (final n in leaf.notes)
        Padding(
          padding: const EdgeInsets.only(bottom: _noteGap),
          child: SelectableText(n, textDirection: TextDirection.rtl, style: _note(f, soft)),
        ),
    ],
    if (leaf.myNote != null)
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kGold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Sf.sticky_note_2_rounded, size: 18, color: kGoldDeep),
          const SizedBox(width: 8),
          Expanded(child: Text(leaf.myNote!, style: TextStyle(fontSize: math.max(13, f - 4), height: 1.7))),
        ]),
      ),
    if (last)
      SizedBox(
        height: _endH,
        child: Center(
          child: Text('— ${tr('تمّ الكتاب')} —', style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      ),
  ];
}

class _LeafView extends StatelessWidget {
  final String bookId;
  final int page;
  final BookLeaf leaf;
  final double size;
  final bool fit, last;
  final ValueChanged<String>? onPick;
  final LeafAct? onAct;
  const _LeafView(
      {required this.bookId, required this.page, required this.leaf, required this.size, required this.fit, required this.last, this.onPick, this.onAct});

  static const _pad = EdgeInsets.fromLTRB(20, 12, 20, 8);

  double _measure(double f, double w, TextScaler sc) {
    double h(String t, TextStyle s, TextAlign a) {
      final tp = TextPainter(text: TextSpan(text: t, style: s), textDirection: TextDirection.rtl, textAlign: a, textScaler: sc)..layout(maxWidth: w);
      final v = tp.height;
      tp.dispose();
      return v;
    }

    var total = 0.0;
    for (final p in leaf.paras) {
      total += p.$2 ? h(p.$1, _head(f, Colors.black), TextAlign.center) + _headGap : h(p.$1, _body(f), TextAlign.justify) + _gap;
    }
    if (leaf.notes.isNotEmpty) {
      total += _rule;
      for (final n in leaf.notes) {
        total += h(n, _note(f, Colors.black), TextAlign.start) + _noteGap;
      }
    }
    if (leaf.myNote != null) total += h(leaf.myNote!, TextStyle(fontSize: math.max(13, f - 4), height: 1.7), TextAlign.start) + 40;
    if (last) total += _endH;
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom + 8),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth - _pad.horizontal;
        final room = box.maxHeight - _pad.vertical - 12;
        var f = size;
        var scroll = !fit;
        if (fit) {
          // the largest letters, up to the small size, with which the whole page shows
          final sc = MediaQuery.textScalerOf(context);
          if (_measure(f, w, sc) > room) {
            var lo = 13.0, hi = f;
            if (_measure(lo, w, sc) > room) {
              f = lo;
              scroll = true; // a very full page: read it up and down rather than lose a line
            } else {
              for (var k = 0; k < 7; k++) {
                final mid = (lo + hi) / 2;
                if (_measure(mid, w, sc) <= room) {
                  lo = mid;
                } else {
                  hi = mid;
                }
              }
              f = lo;
            }
          }
        }
        final kids = _leafKids(context, bookId: bookId, page: page, leaf: leaf, f: f, last: last, onPick: onPick, onAct: onAct);
        return scroll
            ? ListView(padding: _pad.copyWith(bottom: _pad.bottom + 40), children: kids)
            // it fits, and does not move; should a line fall a hair below, it can still be reached
            : SingleChildScrollView(
                padding: _pad,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: kids),
              );
      }),
    );
  }
}

/// The printed copy of a book (its PDF on the publisher's own server): fetched once, then kept on
/// the phone, and turned page by page like the text. Two fingers make it larger.
class BookPdf extends StatefulWidget {
  final String id;
  final List<String> urls;
  final int volume, page;
  const BookPdf({super.key, required this.id, required this.urls, this.volume = 0, this.page = 1});
  @override
  State<BookPdf> createState() => _BookPdfState();
}

class _BookPdfState extends State<BookPdf> {
  late int _vol = widget.volume.clamp(0, widget.urls.length - 1);
  String? _path;
  double? _prog;
  bool _failed = false;
  bool _zoomed = false;
  PageController? _pc;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _get();
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  Future<File> _file(int v) async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/pdf');
    if (!d.existsSync()) d.createSync(recursive: true);
    return File('${d.path}/${widget.id}_$v.pdf');
  }

  Future<void> _get() async {
    setState(() {
      _path = null;
      _failed = false;
      _prog = 0;
    });
    try {
      final f = await _file(_vol);
      if (!f.existsSync() || f.lengthSync() < 1000) {
        final res = await http.Client().send(http.Request('GET', Uri.parse(widget.urls[_vol]))).timeout(const Duration(seconds: 40));
        if (res.statusCode != 200) throw 'status ${res.statusCode}';
        final total = res.contentLength ?? 0;
        final tmp = File('${f.path}.part');
        final sink = tmp.openWrite();
        var got = 0;
        await for (final c in res.stream) {
          sink.add(c);
          got += c.length;
          if (total > 0 && mounted) setState(() => _prog = got / total);
        }
        await sink.close();
        await tmp.rename(f.path);
      }
      if (!mounted) return;
      _pc?.dispose();
      _pc = null;
      setState(() {
        _path = f.path;
        _prog = null;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('تعذّر تحميل النسخة المصورة. تأكد من الاتصال ثم أعد المحاولة.'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _get, child: Text(tr('أعد المحاولة'))),
          ]),
        ),
      );
    }
    if (_path == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 46, height: 46, child: CircularProgressIndicator(value: (_prog ?? 0) > 0 ? _prog : null, strokeWidth: 3)),
          const SizedBox(height: 14),
          Text(tr('جارٍ تحميل النسخة المصورة…'), style: TextStyle(color: softInk(context))),
          if (widget.urls.length > 1) Text('${tr('الجزء')} ${_vol + 1}', style: TextStyle(color: brown, fontWeight: FontWeight.w700)),
        ]),
      );
    }
    final bottom = MediaQuery.paddingOf(context).bottom;
    return PdfDocumentViewBuilder.file(
      _path!,
      key: ValueKey(_path),
      builder: (context, doc) {
        if (doc == null) return const Center(child: CircularProgressIndicator());
        final n = doc.pages.length;
        _pc ??= PageController(initialPage: (widget.page - 1).clamp(0, math.max(0, n - 1)));
        return Stack(children: [
          Positioned.fill(
            bottom: bottom + 8,
            child: PageView.builder(
              controller: _pc,
              itemCount: n,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (i) => setState(() => _at = i),
              itemBuilder: (context, i) => _PdfLeaf(
                doc: doc,
                no: i + 1,
                onZoom: (z) {
                  if (z != _zoomed) setState(() => _zoomed = z);
                },
              ),
            ),
          ),
          // the volume and the page number, at the top: the foot of the page holds the reader's switch
          Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.urls.length > 1)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Builder(
                      builder: (bc) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // the parts of the book in the app's own glass list
                      onTap: () async {
                        final box = bc.findRenderObject() as RenderBox;
                        final v = await showGlassPick<int>(bc, box.localToGlobal(Offset.zero) & box.size, [for (var v = 0; v < widget.urls.length; v++) (v, '${tr('الجزء')} ${v + 1}')], _vol);
                        if (v == null || v == _vol) return;
                        _vol = v;
                        _get();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(16)),
                        child: Text('${tr('الجزء')} ${_vol + 1}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: isDark(context) ? const Color(0xFF1B1408) : Colors.white)),
                      ),
                    )),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(16)),
                  child: Text('${_at + 1} / $n', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
                ),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}

class _PdfLeaf extends StatefulWidget {
  final PdfDocument doc;
  final int no;
  final ValueChanged<bool> onZoom;
  const _PdfLeaf({required this.doc, required this.no, required this.onZoom});
  @override
  State<_PdfLeaf> createState() => _PdfLeafState();
}

class _PdfLeafState extends State<_PdfLeaf> {
  final _t = TransformationController();
  bool _z = false;

  @override
  void initState() {
    super.initState();
    _t.addListener(() {
      final z = _t.value.getMaxScaleOnAxis() > 1.02;
      if (z != _z) {
        setState(() => _z = z);
        widget.onZoom(z);
      }
    });
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
        transformationController: _t,
        minScale: 1,
        maxScale: 5,
        panEnabled: _z,
        child: Center(child: PdfPageView(document: widget.doc, pageNumber: widget.no)),
      );
}
