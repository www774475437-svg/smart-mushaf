import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/durar_seed.dart';

/// One quote taken from a page of a book.
class Durra {
  final String id, text, book, title, author, cite;
  String by;

  /// The ayah a quote explains, when it was taken from a tafsir; [g] is its place in the mushaf.
  final String ayah;
  final int g;

  /// The question of the week this quote answers (empty: an ordinary quote).
  final String qw;
  final int page;
  int at;
  final bool mine;

  /// Its place with everyone (empty while it is on this phone only), and who published it.
  String cid, uid;
  int likes, reposts;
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
    this.qw = '',
    this.mine = true,
    this.liked = false,
    this.saved = false,
    this.reposted = false,
    this.views = 0,
    this.cid = '',
    this.uid = '',
    this.likes = 0,
    this.reposts = 0,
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
        qw: '${m['qw'] ?? ''}',
        mine: m['me'] != false,
        liked: m['l'] == true,
        saved: m['s'] == true,
        reposted: m['r'] == true,
        views: (m['v'] as num?)?.toInt() ?? 0,
        cid: '${m['ci'] ?? ''}',
        uid: '${m['u'] ?? ''}',
        likes: (m['lk'] as num?)?.toInt() ?? 0,
        reposts: (m['rp'] as num?)?.toInt() ?? 0,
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
        if (qw.isNotEmpty) 'qw': qw,
        'me': mine,
        'l': liked,
        's': saved,
        'r': reposted,
        'v': views,
        if (cid.isNotEmpty) 'ci': cid,
        if (uid.isNotEmpty) 'u': uid,
        if (likes > 0) 'lk': likes,
        if (reposts > 0) 'rp': reposts,
      };

  /// The quote with its source, as it is copied.
  /// One of the examples put there while the page is tried.
  bool get sample => id.startsWith('ex');

  String get copyText => '${ayah.isEmpty ? '' : '﴿$ayah﴾\n\n'}«$text»\n\n[$title${cite.isEmpty ? '' : ' ($cite)'}]';
}

/// «درر»: what the readers quote from the books. Kept on the phone until the accounts are linked;
/// then the same quotes go to everyone.
/// When the [i]th example was sent: set days in December 2026, a few hours apart, the same on every phone.
int kDurarExampleAt(int i) => DateTime(2026, 12, 20, 21, 10).subtract(Duration(hours: i * 7 + (i * 13) % 5, minutes: (i * 23) % 50)).millisecondsSinceEpoch;

class DurarStore extends ChangeNotifier {
  DurarStore._();
  static final DurarStore I = DurarStore._();

  static const int maxLen = 600, minLen = 12, perDay = 10, maxFav = 4;

  List<Durra> all = [];
  List<String> fav = [];

  /// Set while he goes to the books to answer the question of the week: the next quote answers it.
  String answering = '';

  /// His collections: a name, and the quotes he gathered under it (by their ids).
  Map<String, List<String>> cols = {};

  void _saveCols() => _p?.setString('durarCols', jsonEncode(cols));

  void colAdd(String name, Durra d) {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = cols.putIfAbsent(n, () => []);
    if (!l.contains(d.id)) l.insert(0, d.id);
    // a gathered quote is kept on the phone like a saved one
    if (!d.saved) d.saved = true;
    _saveCols();
    _save();
    notifyListeners();
  }

  void colRemove(String name, Durra d) {
    cols[name]?.remove(d.id);
    _saveCols();
    notifyListeners();
  }

  void colDelete(String name) {
    cols.remove(name);
    _saveCols();
    notifyListeners();
  }

  List<Durra> colOf(String name) {
    final ids = cols[name] ?? const [];
    final by = {for (final d in all) d.id: d};
    return [for (final i in ids) if (by[i] != null) by[i]!];
  }

  /// Readers he blocked (by account id, or by name when the id is unknown) and quotes he hid
  /// after reporting them: none of these is shown to him again.
  Map<String, String> blocked = {};
  Set<String> hidden = {};

  bool isBlocked(String uid, String by) => (uid.isNotEmpty && blocked.containsKey(uid)) || blocked.containsKey('n:$by');

  void _saveBlocks() {
    _p?.setString('durarBlocked', jsonEncode(blocked));
    _p?.setStringList('durarHidden', hidden.toList());
  }

  void block(String uid, String by) {
    blocked[uid.isNotEmpty ? uid : 'n:$by'] = by;
    follows.remove(by);
    _p?.setStringList('durarFollows', follows);
    all.removeWhere((d) => !d.mine && isBlocked(d.uid, d.by));
    _saveBlocks();
    _save();
  }

  void unblock(String key) {
    blocked.remove(key);
    _saveBlocks();
    notifyListeners();
  }

  /// Takes one quote off his pages for good (after he reported it).
  void hide(Durra d) {
    hidden.add(d.cid.isNotEmpty ? d.cid : d.id);
    if (hidden.length > 600) hidden = hidden.skip(hidden.length - 600).toSet();
    all.remove(d);
    _saveBlocks();
    _save();
  }

  /// After his account is deleted: nothing of his stays marked as published.
  void forgetAccount() {
    all.removeWhere((d) => d.mine);
    name = '';
    _p?.remove('durarName');
    _save();
  }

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
    try {
      blocked = {for (final e in (jsonDecode(p.getString('durarBlocked') ?? '{}') as Map).entries) '${e.key}': '${e.value}'};
    } catch (_) {}
    hidden = (p.getStringList('durarHidden') ?? []).toSet();
    try {
      final m = jsonDecode(p.getString('durarCols') ?? '{}') as Map;
      cols = {for (final e in m.entries) '${e.key}': [for (final x in (e.value as List)) '$x']};
    } catch (_) {}
    // the examples carry a set day of sending, as a person's post would, not a time counted from now
    for (final d in all) {
      final i = d.sample ? int.tryParse(d.id.substring(2)) : null;
      if (i != null) d.at = kDurarExampleAt(i);
    }
    if (p.getBool('durarSeed1') != true) {
      // examples, so the page can be seen and tried before anyone else is there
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
            at: kDurarExampleAt(i),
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

  /// Set by the account so his changes reach everyone.
  static void Function(String name)? onName;
  static void Function(String name, bool on)? onFollow;
  static void Function(Durra d)? onAdd, onRemove, onSeen;
  static void Function(Durra d, String kind, bool on)? onMark;

  void setName(String v, {bool fromCloud = false}) {
    final old = shownName;
    name = v.trim();
    // what he published keeps carrying his name
    for (final d in all) {
      if (d.mine && d.by == old) d.by = shownName;
    }
    _p?.setString('durarName', name);
    _save();
    if (!fromCloud) onName?.call(shownName);
  }

  void mergeFollows(List<String> names) {
    var ch = false;
    for (final n in names) {
      if (n.isNotEmpty && !follows.contains(n)) {
        follows.add(n);
        ch = true;
      }
    }
    if (!ch) return;
    _p?.setStringList('durarFollows', follows);
    notifyListeners();
  }

  /// One of his quotes reached everyone.
  void sent(Durra d, String cid, String uid) {
    d.cid = cid;
    d.uid = uid;
    _save();
  }

  /// What everyone published, laid over what is on the phone: his marks stay, the counts follow.
  void merge(List<(String, Map<String, dynamic>)> docs, String me, {bool prune = true, Set<String> gone = const {}}) {
    final byCid = {for (final d in all) if (d.cid.isNotEmpty) d.cid: d};
    final seen = <String>{};
    for (final (id, m) in docs) {
      seen.add(id);
      final old = byCid[id];
      final likes = (m['likes'] as num?)?.toInt() ?? 0, reps = (m['reposts'] as num?)?.toInt() ?? 0, views = (m['views'] as num?)?.toInt() ?? 0;
      if (old != null) {
        old.likes = likes < 0 ? 0 : likes;
        old.reposts = reps < 0 ? 0 : reps;
        if (views > old.views) old.views = views;
        continue;
      }
      final text = '${m['text'] ?? ''}';
      if (text.length < minLen) continue;
      if (hidden.contains(id) || (m['uid'] != me && isBlocked('${m['uid'] ?? ''}', '${m['by'] ?? ''}'))) continue;
      all.add(Durra(
          id: id,
          cid: id,
          uid: '${m['uid'] ?? ''}',
          text: text,
          book: '${m['book'] ?? ''}',
          title: '${m['title'] ?? ''}',
          author: '${m['author'] ?? ''}',
          cite: '${m['cite'] ?? ''}',
          by: '${m['by'] ?? 'قارئ'}',
          page: (m['page'] as num?)?.toInt() ?? 0,
          at: (m['at'] as num?)?.toInt() ?? 0,
          ayah: '${m['ayah'] ?? ''}',
          g: (m['g'] as num?)?.toInt() ?? -1,
          qw: '${m['qw'] ?? ''}',
          mine: m['uid'] == me,
          likes: likes,
          reposts: reps,
          views: views));
    }
    // what its owner removed leaves the phones too (only among the newest, which were all read)
    if (prune && docs.length < 300) all.removeWhere((d) => d.cid.isNotEmpty && !seen.contains(d.cid) && !d.saved);
    if (gone.isNotEmpty) all.removeWhere((d) => gone.contains(d.cid) && !d.saved);
    all.sort((a, b) => b.at.compareTo(a.at));
    _save();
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

  void add({required String text, required String book, required String title, required String author, required String cite, required int page, String ayah = '', int g = -1, String qw = ''}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    // a quote taken while answering the question of the week belongs to that question
    final q = qw.isNotEmpty ? qw : answering;
    answering = '';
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
            g: g,
            qw: q));
    _save();
    onAdd?.call(all.first);
  }

  void remove(Durra d) {
    all.removeWhere((x) => x.id == d.id);
    _save();
    onRemove?.call(d);
  }

  void like(Durra d) {
    d.liked = !d.liked;
    d.likes = (d.likes + (d.liked ? 1 : -1)).clamp(0, 1 << 30);
    _save();
    onMark?.call(d, 'likes', d.liked);
  }

  void save(Durra d) {
    d.saved = !d.saved;
    _save();
  }

  void repost(Durra d) {
    d.reposted = !d.reposted;
    d.reposts = (d.reposts + (d.reposted ? 1 : -1)).clamp(0, 1 << 30);
    _save();
    onMark?.call(d, 'reposts', d.reposted);
  }

  /// Counted once each time the app is opened.
  void seen(Durra d) {
    if (!_seen.add(d.id)) return;
    d.views++;
    onSeen?.call(d);
    _p?.setString('durar', jsonEncode([for (final x in all) x.toJson()]));
  }

  /// His own page holds what he published, and what carries his name.
  bool isMe(String by) => by == shownName;
  bool owns(Durra d) => d.mine || isMe(d.by);

  bool follows_(String by) => follows.contains(by);

  void toggleFollow(String by) {
    follows.contains(by) ? follows.remove(by) : follows.add(by);
    onFollow?.call(by, follows.contains(by));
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
