import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/durar_seed.dart';

/// One quote taken from a page of a book.
class Durra {
  final String id, text, book, title, author, cite, by;

  /// The ayah a quote explains, when it was taken from a tafsir; [g] is its place in the mushaf.
  final String ayah;
  final int g;
  final int page, at;
  final bool mine;
  bool liked, saved, reposted;
  int views;

  Durra({
    required this.id,
    required this.text,
    required this.book,
    required this.title,
    required this.author,
    required this.cite,
    required this.by,
    required this.page,
    required this.at,
    this.ayah = '',
    this.g = -1,
    this.mine = true,
    this.liked = false,
    this.saved = false,
    this.reposted = false,
    this.views = 0,
  });

  factory Durra.of(Map m) => Durra(
        id: '${m['id']}',
        text: '${m['x']}',
        book: '${m['b']}',
        title: '${m['t']}',
        author: '${m['a']}',
        cite: '${m['c'] ?? ''}',
        by: '${m['by'] ?? ''}',
        page: (m['p'] as num).toInt(),
        at: (m['at'] as num).toInt(),
        ayah: '${m['ay'] ?? ''}',
        g: (m['g'] as num?)?.toInt() ?? -1,
        mine: m['me'] != false,
        liked: m['l'] == true,
        saved: m['s'] == true,
        reposted: m['r'] == true,
        views: (m['v'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': text,
        'b': book,
        't': title,
        'a': author,
        'c': cite,
        'by': by,
        'p': page,
        'at': at,
        if (ayah.isNotEmpty) 'ay': ayah,
        if (g >= 0) 'g': g,
        'me': mine,
        'l': liked,
        's': saved,
        'r': reposted,
        'v': views,
      };

  /// The quote with its source, as it is copied.
  /// One of the examples put there while the page is tried.
  bool get sample => id.startsWith('ex');

  String get copyText => '${ayah.isEmpty ? '' : '﴿$ayah﴾\n\n'}«$text»\n\n[$title${cite.isEmpty ? '' : ' ($cite)'}]';
}

/// «درر»: what the readers quote from the books. Kept on the phone until the accounts are linked;
/// then the same quotes go to everyone.
class DurarStore extends ChangeNotifier {
  DurarStore._();
  static final DurarStore I = DurarStore._();

  static const int maxLen = 600, minLen = 12, perDay = 10, maxFav = 4;

  List<Durra> all = [];
  List<String> fav = [];

  /// The readers he follows, by name, until the accounts are linked.
  List<String> follows = [];
  String name = '';
  bool loaded = false;
  SharedPreferences? _p;
  final Set<String> _seen = {};

  Future<void> load() async {
    if (loaded) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      all = [for (final m in jsonDecode(p.getString('durar') ?? '[]') as List) Durra.of(m as Map)];
    } catch (_) {}
    fav = p.getStringList('durarFav') ?? [];
    follows = p.getStringList('durarFollows') ?? [];
    if (p.getBool('durarSeed1') != true) {
      // examples, so the page can be seen and tried before anyone else is there
      final now = DateTime.now().millisecondsSinceEpoch;
      var i = 0;
      for (final m in kDurarExamples) {
        all.add(Durra(
            id: 'ex$i',
            text: '${m['x']}',
            book: '${m['b']}',
            title: '${m['t']}',
            author: '${m['a']}',
            cite: '${m['c']}',
            by: '${m['by']}',
            page: m['p'] as int,
            at: now - (i * 7 + 2) * 3600000,
            mine: false));
        i++;
      }
      p.setBool('durarSeed1', true);
      p.setString('durar', jsonEncode([for (final d in all) d.toJson()]));
    }
    name = p.getString('durarName') ?? p.getString('majlisName') ?? '';
    loaded = true;
    notifyListeners();
  }

  void _save() {
    _p?.setString('durar', jsonEncode([for (final d in all) d.toJson()]));
    notifyListeners();
  }

  String get shownName => name.trim().isEmpty ? 'قارئ' : name.trim();

  void setName(String v) {
    name = v.trim();
    _p?.setString('durarName', name);
    notifyListeners();
  }

  int get todayCount {
    final n = DateTime.now();
    final start = DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;
    return all.where((d) => d.mine && d.at >= start).length;
  }

  /// Why a text cannot be published, or null when it can.
  String? check(String text) {
    final t = text.trim();
    if (t.length < minLen) return 'النص قصير جدًا. ظلّل جملة تامة.';
    if (t.length > maxLen) return 'الدرّة تكون قصيرة. اختر مقطعًا أقصر.';
    if (todayCount >= perDay) return 'بلغت عشر درر اليوم. أكمل غدًا إن شاء الله.';
    if (all.any((d) => d.mine && d.text == t)) return 'هذه الدرّة منشورة عندك من قبل.';
    return null;
  }

  void add({required String text, required String book, required String title, required String author, required String cite, required int page, String ayah = '', int g = -1}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    all.insert(
        0,
        Durra(
            id: '$now',
            text: text.trim().replaceAll(RegExp(r'\s*\n\s*'), ' '),
            book: book,
            title: title,
            author: author,
            cite: cite,
            by: shownName,
            page: page,
            at: now,
            ayah: ayah,
            g: g));
    _save();
  }

  void remove(Durra d) {
    all.removeWhere((x) => x.id == d.id);
    _save();
  }

  void like(Durra d) {
    d.liked = !d.liked;
    _save();
  }

  void save(Durra d) {
    d.saved = !d.saved;
    _save();
  }

  void repost(Durra d) {
    d.reposted = !d.reposted;
    _save();
  }

  /// Counted once each time the app is opened.
  void seen(Durra d) {
    if (!_seen.add(d.id)) return;
    d.views++;
    _p?.setString('durar', jsonEncode([for (final x in all) x.toJson()]));
  }

  /// His own page holds what he published, and what carries his name.
  bool isMe(String by) => by == shownName;
  bool owns(Durra d) => d.mine || isMe(d.by);

  bool follows_(String by) => follows.contains(by);

  void toggleFollow(String by) {
    follows.contains(by) ? follows.remove(by) : follows.add(by);
    _p?.setStringList('durarFollows', follows);
    notifyListeners();
  }

  bool isFav(String author) => fav.contains(author);

  /// False when the four places are taken.
  bool toggleFav(String author) {
    if (fav.contains(author)) {
      fav.remove(author);
    } else {
      if (fav.length >= maxFav) return false;
      fav.add(author);
    }
    _p?.setStringList('durarFav', fav);
    notifyListeners();
    return true;
  }
}
