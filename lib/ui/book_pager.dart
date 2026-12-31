import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show Drag, HorizontalDragGestureRecognizer, PointerDeviceKind;
import 'package:flutter/material.dart' hide Icon;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../data/book_marks.dart';
import '../services/settings.dart';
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

  /// Which of the paragraphs are ayahs, written in the mushaf's own hand (a tafsir read as a book).
  final Set<int> ayahs;

  /// A book in a tongue written from the left (a translation read as a book): its words run from the left, and the
  /// ayahs among them stay as the mushaf writes them.
  final bool ltr;
  const BookLeaf(this.paras, this.notes, this.badge, {this.myNote, this.ayahs = const {}, this.ltr = false});
}

/// How the books' pages are shown, chosen by the reader in «أدوات القراءة» and kept: the vowel marks and the footnotes
/// hidden or not, and the ground of the page white or of paper.
class BookLook extends ChangeNotifier {
  BookLook._();
  static final BookLook I = BookLook._();
  bool get noMarks => AppSettings.I.numOf('bkNoMarks') == 1;
  bool get noNotes => AppSettings.I.numOf('bkNoNotes') == 1;
  bool get paper => AppSettings.I.numOf('bkPaper') == 1;
  void _put(String k, bool v) {
    AppSettings.I.setNum(k, v ? 1 : 0);
    notifyListeners();
  }

  set noMarks(bool v) => _put('bkNoMarks', v);
  set noNotes(bool v) => _put('bkNoNotes', v);
  set paper(bool v) => _put('bkPaper', v);

  /// The ground of a book's page: clean white, or the soft colour of paper; by night black.
  Color ground(BuildContext context) => isDark(context) ? (paper ? const Color(0xFF14110C) : Colors.black) : (paper ? const Color(0xFFFBF4E4) : Colors.white);
}

/// [t] without its vowel marks, and for every letter left where it stood in [t]. An ayah between its flowered
/// brackets keeps its marks: the Quran is never shown without them.
(String, List<int>) bareWords(String t) {
  final b = StringBuffer();
  final at = <int>[];
  var ayah = false;
  for (var i = 0; i < t.length; i++) {
    final c = t.codeUnitAt(i);
    if (c == 0xFD3F) ayah = true;
    if (c == 0xFD3E) ayah = false;
    if (!ayah && ((c >= 0x064B && c <= 0x0652) || c == 0x0670)) continue;
    b.writeCharCode(c);
    at.add(i);
  }
  return (b.toString(), at);
}

/// The number of an ayah between its flowered brackets is written from the left, alone in a line written from the
/// right, and it cut the line into pieces: a selection that began or ended beside it had its handle at the wrong end
/// of the line (seen 2026-12-31). Shown with its digits turned round and told to run from the right, the number looks
/// the same and the line is one stretch. Returns what is shown, and for every letter of it where it stands in [t];
/// null when [t] has no such number.
final RegExp _ayahNum = RegExp('\uFD3F([0-9\u0660-\u0669]{1,3})\uFD3E');
(String, List<int>)? rtlNums(String t) {
  if (!t.contains('\uFD3F')) return null;
  final b = StringBuffer();
  final at = <int>[];
  var from = 0;
  for (final m in _ayahNum.allMatches(t)) {
    for (var i = from; i <= m.start; i++) {
      b.writeCharCode(t.codeUnitAt(i));
      at.add(i);
    }
    final d = m[1]!, i0 = m.start + 1;
    b.writeCharCode(0x202E);
    at.add(i0);
    for (var k = 0; k < d.length; k++) {
      b.write(d[d.length - 1 - k]);
      at.add(i0 + k);
    }
    b.writeCharCode(0x202C);
    at.add(i0 + d.length - 1);
    from = i0 + d.length;
  }
  if (from == 0) return null;
  for (var i = from; i < t.length; i++) {
    b.writeCharCode(t.codeUnitAt(i));
    at.add(i);
  }
  return (b.toString(), at);
}

/// Words taken from what [rtlNums] shows, as the book writes them.
String plainNums(String s) => s.contains('\u202E') || s.contains('\u202C')
    ? s.replaceAllMapped(RegExp('\u202E([0-9\u0660-\u0669]*)\u202C?'), (m) => m[1]!.split('').reversed.join()).replaceAll('\u202C', '')
    : s;

/// A line of poetry: two halves of like length with «…» between them. Only its colour tells it, nothing of it changes.
bool isVerse(String t) {
  if (t.length > 150 || t.length < 24) return false;
  final m = RegExp(r'\s(?:…|\.{3}|\*{1,3})\s').allMatches(t).toList();
  if (m.length != 1) return false;
  final a = m.first.start, b = t.length - m.first.end;
  return a >= 10 && b >= 10 && a / b > 0.5 && a / b < 2.0 && !t.substring(0, a).contains(':') && !t.contains('﴿');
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
/// [act] is 'copy', 'cite', 'c0'/'c1'/'c2' (a marker colour), 'clear', 'quote', 'share' or 'durar' (published in «درر»).
typedef LeafAct = void Function(int page, int para, int start, int end, String text, String act);

/// On Android the words of a page took a sideways pull for themselves, so a page did not turn when the finger was on
/// its words (2026-12-30). A clear sheet over the page hears the pull first and hands it to the pages. A long press
/// still selects, a touch and an up and down pull go through it.
class _TurnFirst extends StatelessWidget {
  final PageController controller;
  final Widget child;
  const _TurnFirst({required this.controller, required this.child});

  static Drag? _drag;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.iOS) return child;
    void done() => _drag = null;
    return Stack(children: [
      Positioned.fill(child: child),
      Positioned.fill(
        child: RawGestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          gestures: {
            HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer(supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus}),
              (r) => r
                ..onStart = (d) {
                  _drag = controller.hasClients ? controller.position.drag(d, done) : null;
                }
                ..onUpdate = ((d) => _drag?.update(d))
                ..onEnd = ((d) => _drag?.end(d))
                ..onCancel = (() => _drag?.cancel()),
            ),
          },
        ),
      ),
    ]);
  }
}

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

  /// A touch on the page, not a selection: the reader's own bars come and go.
  final VoidCallback? onTap;
  const BookPager(
      {super.key, this.bookId = '', required this.count, required this.leafAt, required this.controller, required this.onPage, this.onPick, this.onAct, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BookSize.size, BookMarks.I, BookLook.I]),
      builder: (context, _) => PageView.builder(
        controller: controller,
        itemCount: count,
        onPageChanged: onPage,
        itemBuilder: (context, i) => _TurnFirst(
          controller: controller,
          child: _LeafView(
          bookId: bookId,
          page: i,
          leaf: leafAt(i),
          size: BookSize.size.value,
          fit: BookSize.small,
          last: i == count - 1,
          onPick: onPick,
          onAct: onAct,
          onTap: onTap,
        )),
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
  final VoidCallback? onTap;
  const BookScroll(
      {super.key,
      this.bookId = '',
      required this.count,
      required this.start,
      required this.leafAt,
      required this.controller,
      required this.positions,
      this.onPick,
      this.onAct,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListenableBuilder(
      listenable: Listenable.merge([BookSize.size, BookMarks.I, BookLook.I]),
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
                children: _leafKids(context, bookId: bookId, page: i, leaf: leaf, f: BookSize.size.value, last: i == count - 1, onPick: onPick, onAct: onAct, onTap: onTap),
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
TextStyle _ayah(double f, Color c) => TextStyle(fontFamily: 'UthmanicHafs', fontFamilyFallback: const ['Scheherazade'], fontSize: f + 2, height: 1.95, color: c);
TextStyle _note(double f, Color c) => TextStyle(fontFamily: 'Scheherazade', fontSize: f - 5, height: 1.8, color: c);

/// A paragraph cut into plain and coloured stretches.
List<TextSpan> _spans(BuildContext context, String t, List<BookMark> marks, {TextStyle? style, List<int>? map}) {
  if (marks.isEmpty) return [TextSpan(text: t, style: style)];
  int here(int x) {
    if (map == null) return x;
    var a = 0, b = map.length;
    while (a < b) {
      final m = (a + b) >> 1;
      if (map[m] < x) {
        a = m + 1;
      } else {
        b = m;
      }
    }
    return a;
  }

  final ms = [...marks]..sort((a, b) => a.start.compareTo(b.start));
  final out = <TextSpan>[];
  var at = 0;
  final dark = isDark(context);
  for (final m in ms) {
    final s = here(m.start).clamp(at, t.length), e = here(m.end).clamp(s, t.length);
    if (e <= s) continue;
    if (s > at) out.add(TextSpan(text: t.substring(at, s), style: style));
    final c = Color(kMarkColors[m.color.clamp(0, kMarkColors.length - 1)]);
    out.add(TextSpan(
        text: t.substring(s, e),
        style: (style ?? const TextStyle()).copyWith(backgroundColor: c.withValues(alpha: dark ? 0.42 : 0.62), color: dark ? Colors.white : const Color(0xFF1B1408))));
    at = e;
  }
  if (at < t.length) out.add(TextSpan(text: t.substring(at), style: style));
  return out;
}

/// A stretch of a page's paragraphs shown as one text, so that a selection can pass from one paragraph into the
/// next: where each paragraph begins in that text, and its words.
class _Run {
  final int first;
  final List<String> texts;
  final List<int> starts;

  /// The paragraphs as the book has them, and where each letter shown stands in them (null: shown whole).
  final List<String> whole;
  final List<List<int>?> maps;
  const _Run(this.first, this.texts, this.starts, this.whole, this.maps);

  /// A stretch of a paragraph as it is shown, in the paragraph as the book has it.
  (int, int) inBook(int i, int s, int e) {
    final m = maps[i];
    if (m == null || e <= s) return (s, e);
    var b = m[e - 1] + 1;
    while (b < whole[i].length && (e >= m.length || b < m[e])) {
      b++;
    }
    return (m[s], b);
  }

  /// The parts of a selection, paragraph by paragraph: (paragraph of the page, from, to) within that paragraph.
  List<(int, int, int)> parts(int s, int e) => [
        for (var i = 0; i < texts.length; i++)
          if (math.min(e, starts[i] + texts[i].length) > math.max(s, starts[i]))
            (first + i, math.max(s, starts[i]) - starts[i], math.min(e, starts[i] + texts[i].length) - starts[i]),
      ];

  /// The words of a selection, each paragraph on its own line.
  String words(int s, int e) => [for (final p in parts(s, e)) plainNums(texts[p.$1 - first].substring(p.$2, p.$3))].join('\n');
}

/// The choices shown over the words he selected: what is done with the words above, the colours under them.
Widget _toolbar(BuildContext context, EditableTextState state, String bookId, int page, _Run run, LeafAct onAct) {
  final v = state.textEditingValue;
  final sel = v.selection;
  if (!sel.isValid || sel.isCollapsed) return AdaptiveTextSelectionToolbar.editableText(editableTextState: state);
  final s = sel.start.clamp(0, v.text.length), e = sel.end.clamp(0, v.text.length);
  final parts = run.parts(s, e);
  if (parts.isEmpty) return const SizedBox.shrink();
  final t = run.words(s, e);
  void go(String act) {
    if (act == 'clear' || RegExp(r'^c\d$').hasMatch(act)) {
      // a colour, or its removal, is kept paragraph by paragraph
      for (final p in parts) {
        final (a, b) = run.inBook(p.$1 - run.first, p.$2, p.$3);
        onAct(page, p.$1, a, b, run.whole[p.$1 - run.first].substring(a, b), act);
      }
    } else {
      onAct(page, parts.first.$1, parts.first.$2, parts.first.$3, t, act);
    }
    state.userUpdateTextEditingValue(v.copyWith(selection: TextSelection.collapsed(offset: e)), SelectionChangedCause.toolbar);
    state.hideToolbar();
  }

  final marks = BookMarks.I.coloured(bookId, page);
  final has = parts.any((p) {
    final (a, b) = run.inBook(p.$1 - run.first, p.$2, p.$3);
    return marks.any((m) => m.para == p.$1 && m.start < b && m.end > a);
  });
  return _PickBar(
    anchors: state.contextMenuAnchors,
    has: has,
    whole: s == 0 && e >= v.text.length,
    onGo: go,
    onAll: () => state.selectAll(SelectionChangedCause.toolbar),
  );
}

/// The small board over selected words. Above: copy, copy with the source, quote, share, publish. Under them the
/// three colours, the removal of a colour, and «الكل».
class _PickBar extends StatelessWidget {
  final TextSelectionToolbarAnchors anchors;
  final bool has, whole;
  final ValueChanged<String> onGo;
  final VoidCallback onAll;
  const _PickBar({required this.anchors, required this.has, required this.whole, required this.onGo, required this.onAll});

  static const double _h = 112, _edge = 8, _away = 10;

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final brown = brownOf(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    final top = MediaQuery.paddingOf(context).top + _edge;
    final above = anchors.primaryAnchor, below = anchors.secondaryAnchor ?? anchors.primaryAnchor;
    final fits = above.dy - _away - top >= _h;
    final shift = Offset(_edge, top);

    Widget act(IconData i, String label, String a) => InkWell(
          onTap: () => onGo(a),
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 62,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(i, size: 20, color: ink),
                const SizedBox(height: 4),
                Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: soft, height: 1.3)),
              ]),
            ),
          ),
        );
    Widget dot(int c) => Semantics(
          button: true,
          label: '${tr('تظليل')} ${tr(kMarkNames[c])}',
          child: InkWell(
            onTap: () => onGo('c$c'),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: Color(kMarkColors[c]), shape: BoxShape.circle, border: Border.all(color: ink.withValues(alpha: 0.14))),
              ),
            ),
          ),
        );
    Widget word(String label, VoidCallback f) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Text(tr(label), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
          ),
        );
    final bar = Material(
      color: dark ? const Color(0xFF2A2622) : Colors.white,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: dark ? 0.6 : 0.28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: ink.withValues(alpha: 0.08))),
      clipBehavior: Clip.antiAlias,
      child: Directionality(
        textDirection: Directionality.of(context),
        child: IntrinsicWidth(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                act(CupertinoIcons.doc_on_doc, 'نسخ', 'copy'),
                act(CupertinoIcons.doc_text, 'مع العزو', 'cite'),
                act(CupertinoIcons.bookmark, 'اقتباس', 'quote'),
                act(CupertinoIcons.share, 'مشاركة', 'share'),
                if (kDurarOn) act(CupertinoIcons.paperplane, 'نشر', 'durar'),
              ]),
            ),
            Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 12), color: ink.withValues(alpha: 0.10)),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: Row(children: [
                for (var c = 0; c < kMarkNames.length; c++) dot(c),
                if (has) word('إزالة التظليل', () => onGo('clear')),
                const Spacer(),
                if (!whole) word('تحديد الكل', onAll),
              ]),
            ),
          ]),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(_edge, top, _edge, _edge),
      child: CustomSingleChildLayout(
        delegate: TextSelectionToolbarLayoutDelegate(anchorAbove: above - shift - const Offset(0, _away), anchorBelow: below - shift + const Offset(0, 24), fitsAbove: fits),
        child: bar,
      ),
    );
  }
}

/// What a page holds, top to bottom: its paragraphs and headings, its footnotes, the reader's own note.
List<Widget> _leafKids(BuildContext context,
    {required String bookId, required int page, required BookLeaf leaf, required double f, required bool last, ValueChanged<String>? onPick, LeafAct? onAct, VoidCallback? onTap}) {
  final brown = brownOf(context);
  final dark = isDark(context);
  final ink = dark ? const Color(0xFFEDE9E0) : const Color(0xFF201C16);
  final verse = dark ? const Color(0xFFE0B98A) : const Color(0xFF7A4A24);
  final bare = BookLook.I.noMarks;
  final soft = softInk(context);
  final marks = bookId.isEmpty ? const <BookMark>[] : BookMarks.I.colouredOn(bookId, page, [for (final p in leaf.paras) p.$1]);
  // A stretch of paragraphs between two headings is one text, so a selection passes from a paragraph into the next
  // (each paragraph used to be a text of its own, and the selection stopped at its end, 2026-12-30). Between two
  // paragraphs stands an empty line as tall as the space that was between them, whatever the size of the letters.
  final sc = MediaQuery.textScalerOf(context);
  final unit = sc.scale(20) / 20;
  final space = TextStyle(fontSize: _gap / 2 / (unit > 0 ? unit : 1), height: 2);
  final body = <Widget>[];
  for (var k = 0; k < leaf.paras.length;) {
    if (leaf.paras[k].$2) {
      body.add(Padding(
        padding: const EdgeInsets.only(bottom: _headGap),
        child: Text(leaf.paras[k].$1, textAlign: TextAlign.center, style: _head(f, brown)),
      ));
      k++;
      continue;
    }
    final first = k;
    final texts = <String>[], starts = <int>[], whole = <String>[];
    final maps = <List<int>?>[];
    final spans = <InlineSpan>[];
    var at = 0;
    for (; k < leaf.paras.length && !leaf.paras[k].$2; k++) {
      // in a book written from the left an ayah stands apart, in its own direction
      if (leaf.ltr && k > first && leaf.ayahs.contains(k) != leaf.ayahs.contains(first)) break;
      if (k > first) {
        spans
          ..add(const TextSpan(text: '\n'))
          ..add(TextSpan(text: '\n', style: space));
        at += 2;
      }
      final own = leaf.paras[k].$1;
      final ayah = leaf.ayahs.contains(k);
      var (t, map) = bare && !ayah ? bareWords(own) : (own, null);
      final nums = rtlNums(t);
      if (nums != null) {
        final was = map;
        map = was == null ? nums.$2 : [for (final i in nums.$2) was[i]];
        t = nums.$1;
      }
      starts.add(at);
      texts.add(t);
      whole.add(own);
      maps.add(map);
      spans.addAll(_spans(context, t, [for (final m in marks) if (m.para == k) m],
          map: map, style: ayah ? _ayah(f, dark ? kGold : const Color(0xFF6B4413)) : (isVerse(own) ? TextStyle(color: verse) : null)));
      at += t.length;
    }
    final run = _Run(first, texts, starts, whole, maps);
    body.add(Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: SelectableText.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.justify,
        textDirection: leaf.ltr && !leaf.ayahs.contains(first) ? TextDirection.ltr : TextDirection.rtl,
        style: _body(f).copyWith(color: ink),
        onTap: onTap,
        // each line as tall as its own letters, and no taller: the empty line between two paragraphs is then just the
        // space between them (the usual least height of a line would make it a whole line)
        strutStyle: const StrutStyle(fontSize: 1, height: 1, leading: 0),
        contextMenuBuilder: onAct == null || bookId.isEmpty ? null : (ctx, st) => _toolbar(ctx, st, bookId, page, run, onAct),
        onSelectionChanged: onPick == null
            ? null
            : (sel, _) {
                if (sel.isValid && !sel.isCollapsed) onPick(run.words(sel.start, sel.end));
              },
      ),
    ));
  }
  return [
    ...body,
    if (leaf.notes.isNotEmpty && !BookLook.I.noNotes) ...[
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
          child: SelectableText(bare ? bareWords(n).$1 : n, onTap: onTap, textDirection: TextDirection.rtl, style: _note(f, soft)),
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
  final VoidCallback? onTap;
  const _LeafView(
      {required this.bookId, required this.page, required this.leaf, required this.size, required this.fit, required this.last, this.onPick, this.onAct, this.onTap});

  static const _pad = EdgeInsets.fromLTRB(20, 12, 20, 8);

  double _measure(double f, double w, TextScaler sc) {
    double h(String t, TextStyle s, TextAlign a) {
      final tp = TextPainter(text: TextSpan(text: t, style: s), textDirection: TextDirection.rtl, textAlign: a, textScaler: sc)..layout(maxWidth: w);
      final v = tp.height;
      tp.dispose();
      return v;
    }

    var total = 0.0;
    final bare = BookLook.I.noMarks;
    var k = -1;
    for (final p in leaf.paras) {
      k++;
      total += p.$2
          ? h(p.$1, _head(f, Colors.black), TextAlign.center) + _headGap
          : leaf.ayahs.contains(k)
              ? h(p.$1, _ayah(f, Colors.black), TextAlign.justify) + _gap
              : h(bare ? bareWords(p.$1).$1 : p.$1, _body(f), TextAlign.justify) + _gap;
    }
    if (leaf.notes.isNotEmpty && !BookLook.I.noNotes) {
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
        final kids = _leafKids(context, bookId: bookId, page: page, leaf: leaf, f: f, last: last, onPick: onPick, onAct: onAct, onTap: onTap);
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
