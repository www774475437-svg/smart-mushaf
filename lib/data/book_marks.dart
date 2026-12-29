import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'kutub.dart' show bookPlain;

/// What the reader kept from a book: a page mark, coloured words, or a quotation.
class BookMark {
  /// 'b' a page mark, 'h' coloured words, 'q' a quotation.
  final String kind;
  final String book, title, cite, text;
  final int page, para, start, end, color, time;
  const BookMark(
      {required this.kind,
      required this.book,
      required this.title,
      required this.page,
      required this.cite,
      this.text = '',
      this.para = -1,
      this.start = 0,
      this.end = 0,
      this.color = 0,
      required this.time});

  Map<String, dynamic> toJson() => {'k': kind, 'b': book, 't': title, 'p': page, 'c': cite, 'x': text, 'r': para, 's': start, 'e': end, 'o': color, 'm': time};

  static BookMark of(Map m) => BookMark(
        kind: '${m['k']}',
        book: '${m['b']}',
        title: '${m['t']}',
        page: (m['p'] as num).toInt(),
        cite: '${m['c'] ?? ''}',
        text: '${m['x'] ?? ''}',
        para: (m['r'] as num?)?.toInt() ?? -1,
        start: (m['s'] as num?)?.toInt() ?? 0,
        end: (m['e'] as num?)?.toInt() ?? 0,
        color: (m['o'] as num?)?.toInt() ?? 0,
        time: (m['m'] as num?)?.toInt() ?? 0,
      );
}

/// The page marks, coloured words and quotations of all the library's books, kept on the phone.
class BookMarks extends ChangeNotifier {
  BookMarks._();
  static final BookMarks I = BookMarks._();

  List<BookMark> all = [];
  SharedPreferences? _p;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = _p = await SharedPreferences.getInstance();
    try {
      all = [for (final m in jsonDecode(p.getString('bookMarks') ?? '[]') as List) BookMark.of(m as Map)];
    } catch (_) {}
    notifyListeners();
  }

  void _save() {
    _p?.setString('bookMarks', jsonEncode([for (final m in all) m.toJson()]));
    notifyListeners();
  }

  Iterable<BookMark> of(String kind) => all.where((m) => m.kind == kind);

  /// The coloured words of one page.
  List<BookMark> coloured(String book, int page) => [
        for (final m in all)
          if (m.kind == 'h' && m.book == book && m.page == page) m,
      ];

  /// The coloured words of one page, each where its words stand now. When a book's text was tidied after
  /// he coloured it, a colouring whose words moved is found again by its words and set there, and kept so.
  List<BookMark> colouredOn(String book, int page, List<String> paras) {
    var moved = false;
    final out = <BookMark>[];
    for (var i = 0; i < all.length; i++) {
      final m = all[i];
      if (m.kind != 'h' || m.book != book || m.page != page) continue;
      var x = m;
      final t = m.text.trim();
      if (t.isNotEmpty) {
        final inside = m.para >= 0 && m.para < paras.length && m.start >= 0 && m.start < m.end && m.end <= paras[m.para].length;
        if (!inside || paras[m.para].substring(m.start, m.end).trim() != t) {
          final w = bookPlain(t).trim();
          if (w.isNotEmpty) {
            for (final k in [if (m.para >= 0 && m.para < paras.length) m.para, for (var j = 0; j < paras.length; j++) j]) {
              final at = paras[k].indexOf(w);
              if (at < 0) continue;
              x = BookMark(kind: m.kind, book: m.book, title: m.title, page: m.page, cite: m.cite, text: w, para: k, start: at, end: at + w.length, color: m.color, time: m.time);
              all[i] = x;
              moved = true;
              break;
            }
          }
        }
      }
      out.add(x);
    }
    // kept without a call to the listeners: this runs while the page is being drawn
    if (moved) _p?.setString('bookMarks', jsonEncode([for (final m in all) m.toJson()]));
    return out;
  }

  bool marked(String book, int page) => all.any((m) => m.kind == 'b' && m.book == book && m.page == page);

  /// Puts a mark on the page, or lifts it. True when the page is now marked.
  bool toggleMark(String book, String title, int page, String cite, String chapter) {
    final had = marked(book, page);
    if (had) {
      all.removeWhere((m) => m.kind == 'b' && m.book == book && m.page == page);
    } else {
      all.insert(0, BookMark(kind: 'b', book: book, title: title, page: page, cite: cite, text: chapter, time: DateTime.now().millisecondsSinceEpoch));
    }
    _save();
    return !had;
  }

  /// Colours the words [start]..[end] of a paragraph. Words coloured before inside this stretch take the new colour.
  void colour(String book, String title, int page, String cite, int para, int start, int end, String text, int color) {
    all.removeWhere((m) => m.kind == 'h' && m.book == book && m.page == page && m.para == para && m.start < end && m.end > start);
    all.insert(
        0,
        BookMark(
            kind: 'h', book: book, title: title, page: page, cite: cite, text: text, para: para, start: start, end: end, color: color, time: DateTime.now().millisecondsSinceEpoch));
    _save();
  }

  /// Takes the colour off whatever touches [start]..[end]. True when something was cleared.
  bool uncolour(String book, int page, int para, int start, int end) {
    final n = all.length;
    all.removeWhere((m) => m.kind == 'h' && m.book == book && m.page == page && m.para == para && m.start < end && m.end > start);
    if (all.length == n) return false;
    _save();
    return true;
  }

  void quote(String book, String title, int page, String cite, String text) {
    all.insert(0, BookMark(kind: 'q', book: book, title: title, page: page, cite: cite, text: text, time: DateTime.now().millisecondsSinceEpoch));
    _save();
  }

  void remove(BookMark m) {
    all.remove(m);
    _save();
  }
}

/// The three colours of the marker: yellow, red, green.
const kMarkColors = [0xFFFFD84D, 0xFFFF8A80, 0xFF8BD99A];
const kMarkNames = ['أصفر', 'أحمر', 'أخضر'];
