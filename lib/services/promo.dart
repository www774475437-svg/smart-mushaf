import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'notices.dart';

/// The developer's own card at the head of «تصفح» (an announcement, such as the Umrah offers): its
/// title, its line, the word on its button and where the button leads. He writes it from his box and
/// shows or hides it; every reader sees it as it changes. Kept in config/promo.
/// The contest's days as they stand until the developer writes his own in his box: 64 days from its
/// first day, and the names two days after the last one, at nine in the evening by the clock of Makkah.
const String kUmrahEnds = '2027-02-27';
const String kUmrahDrawAt = '2027-03-01 21:00';

/// The line that once stood where the conditions are: a card saved with it has no conditions of its own.
const String _kOldTerms = 'تُعلن هنا الجائزة وآخر يوم وطريقة اختيار الفائز قبل بدء المسابقة.';

/// The app's own cards in the strip: the developer's main card (the Umrah contest), the quote of the
/// day, the arena, «كلمة في صورة» and «المقرأة».
const List<String> kStripBuilt = ['main', 'harvest', 'samme', 'features', 'rate', 'durra', 'kids', 'support', 'arena', 'kalima', 'majlis'];

/// An announcement the developer wrote for the strip: its words, the mark drawn on it, where its
/// button leads (a page of the app by its name, or a link), and its last day if he gave one.
class StripAd {
  final String id, title, text, button, note, art, to, ends;
  final bool on;
  const StripAd({required this.id, this.title = '', this.text = '', this.button = '', this.note = '', this.art = 'bell', this.to = '', this.ends = '', this.on = true});

  factory StripAd.from(Map m) => StripAd(
      id: '${m['id'] ?? ''}',
      title: '${m['title'] ?? ''}',
      text: '${m['text'] ?? ''}',
      button: '${m['button'] ?? ''}',
      note: '${m['note'] ?? ''}',
      art: '${m['art'] ?? 'bell'}',
      to: '${m['to'] ?? ''}',
      ends: '${m['ends'] ?? ''}',
      on: m['on'] != false);

  Map<String, dynamic> get map => {'id': id, 'title': title.trim(), 'text': text.trim(), 'button': button.trim(), 'note': note.trim(), 'art': art, 'to': to.trim(), 'ends': ends.trim(), 'on': on};

  StripAd copy({bool? on}) => StripAd(id: id, title: title, text: text, button: button, note: note, art: art, to: to, ends: ends, on: on ?? this.on);

  /// Its last day has gone by.
  bool get past {
    final d = DateTime.tryParse(ends.trim());
    if (d == null) return false;
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).isAfter(DateTime(d.year, d.month, d.day));
  }

  bool get live => on && !past && title.trim().isNotEmpty;
}

class PromoStore extends ChangeNotifier {
  PromoStore._();
  static final PromoStore I = PromoStore._();

  // Until the developer writes his own card from his box, the Umrah contest stands in its place (he
  // asked that it show): its prize, its last day and how the winner is chosen are his to write.
  bool on = true;
  String title = 'مسابقة العمرة', text = 'انشر «تبيان القرآن» برابطك وسجّل اسمك، لعلك تكون من ضيوف الرحمن.', button = 'شارك الآن', link = '';

  /// The card is the Umrah contest: its button opens the contest's page inside the app (how to take
  /// part, the reader's own link and what came of it, and his registration) rather than a link.
  bool umrah = true;

  /// The contest's conditions as the developer wrote them: the prize, its last day, how the winner
  /// is chosen.
  /// Empty means the ready conditions the contest's page writes by itself.
  String terms = '';

  /// The contest's last day as the developer wrote it (2027-01-31), or empty.
  String ends = kUmrahEnds;

  /// The winners as the developer approved them after his draw, a line for each; and the time they are
  /// shown to everyone, by the clock of Makkah (2027-01-31 21:00). Before that time no reader sees them.
  String winners = '', drawAt = kUmrahDrawAt;

  /// How many must join by a reader's link for him to enter the draw; each such number again is one more chance.
  int gate = 15;

  DateTime? get drawTime {
    final s = drawAt.trim();
    if (s.isEmpty) return null;
    return DateTime.tryParse('${s.replaceFirst(' ', 'T')}:00+03:00');
  }

  bool get winnersShown => winners.trim().isNotEmpty && (drawTime == null || !DateTime.now().isBefore(drawTime!));

  /// Whole days left to the last day, that day counted; null when no day is set or it cannot be read.
  int? get daysLeft {
    final d = DateTime.tryParse(ends.trim());
    if (d == null) return null;
    final now = DateTime.now();
    return DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays + 1;
  }
  // ------------------------------------------------ the strip of cards at the head of «تصفح»
  /// The developer's own announcements, the cards of the app he hid, and the order he gave them all.
  List<StripAd> ads = [];
  List<String> hidden = [], order = [];

  /// The words the developer gave a card of the app's own in the strip, in place of its own (asked 2027-01-02: «أستطيع
  /// تغيير كلام أي أيقونة بالشريط المتحرك»): by the card's name, its title («t»), its line («x»), its button («b») and
  /// its small mark («n»). What he left empty keeps the app's own word. They are Arabic words: the other tongues keep
  /// the app's own.
  Map<String, Map<String, String>> words = {};

  Future<bool> saveWords(String id, Map<String, String> w) {
    final all = {...words};
    final clean = {for (final e in w.entries) if (e.value.trim().isNotEmpty) e.key: e.value.trim()};
    clean.isEmpty ? all.remove(id) : all[id] = clean;
    return saveStrip(words: all).timeout(const Duration(seconds: 12), onTimeout: () => false);
  }

  /// What the developer told everyone, the newest first: it stands behind the bell of every section.
  List<Notice> notes = [];

  Future<bool> saveNotes(List<Notice> l) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set({
        ...await _words(),
        'notes': [for (final n in l.take(30)) n.map],
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Every card of the strip in its order: the order he saved, then what he has not placed yet (a new
  /// announcement goes right after the first card, the app's own cards after the rest).
  List<String> stripIds() {
    final all = [...kStripBuilt, for (final a in ads) a.id];
    final out = [for (final id in order) if (all.contains(id)) id];
    for (final a in ads.reversed) {
      if (!out.contains(a.id)) out.insert(out.isEmpty ? 0 : 1, a.id);
    }
    for (final id in kStripBuilt) {
      if (out.contains(id)) continue;
      // «حصادك مع القرآن» stands for two weeks only: right after the first card, whatever order was saved
      // «سمّع» is new (2027-01-01): until the developer places it, it stands right after the first card
      if (id == 'samme') {
        final h = out.indexOf('harvest');
        out.insert(h >= 0 ? h + 1 : (out.isEmpty ? 0 : 1), id);
        continue;
      }
      // «مميزات التطبيق» is new as well (2027-01-01): right after «سمّع» until he places it
      if (id == 'features') {
        final h = out.indexOf('samme');
        out.insert(h >= 0 ? h + 1 : (out.isEmpty ? 0 : 1), id);
        continue;
      }
      id == 'main' ? out.insert(0, id) : (id == 'harvest' ? out.insert(out.isEmpty ? 0 : 1, id) : out.add(id));
    }
    return out;
  }

  StripAd? adOf(String id) {
    for (final a in ads) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Whether the card [id] is shown to the readers, as the developer left it.
  bool cardOn(String id) => adOf(id)?.on ?? (id == 'main' ? on : !hidden.contains(id));

  /// Shows a card to the readers or hides it.
  Future<bool> showCard(String id, bool v) {
    final f = id == 'main'
        ? saveStrip(main: v)
        : (adOf(id) != null
            ? saveStrip(ads: [for (final x in ads) x.id == id ? x.copy(on: v) : x])
            : saveStrip(hidden: [for (final x in hidden) if (x != id) x, if (!v) id]));
    // without the internet the writing waits: he is told rather than left with a switch that does not answer
    return f.timeout(const Duration(seconds: 12), onTimeout: () => false);
  }

  /// The record of the strip was read, and it is there.
  bool _there = false;

  /// The first card's own words, to be written with the first thing saved here when nothing was ever saved: a
  /// record without them would take the card away from everyone.
  Future<Map<String, dynamic>> _words() async {
    if (_there) return const {};
    final d = await FirebaseFirestore.instance.collection('config').doc('promo').get(const GetOptions(source: Source.server));
    return d.exists ? const {} : {'on': on, 'title': title, 'text': text, 'button': button, 'link': link, 'umrah': umrah, 'gate': gate};
  }

  Future<bool> saveStrip({List<StripAd>? ads, List<String>? hidden, List<String>? order, bool? main, Map<String, Map<String, String>>? words}) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set({
        ...await _words(),
        if (main != null) 'on': main,
        if (ads != null) 'cards': [for (final a in ads) a.map],
        if (hidden != null) 'hide': hidden,
        if (order != null) 'order': order,
      }, SetOptions(merge: true));
      // the whole of the words goes as one thing, so a card given back its own words leaves nothing behind
      if (words != null) await FirebaseFirestore.instance.collection('config').doc('promo').update({'sw': words});
      return true;
    } catch (_) {
      return false;
    }
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  /// Whether there is a card to show.
  bool get shown => on && title.trim().isNotEmpty;

  void watch() {
    if (_sub != null) return;
    try {
      _sub = FirebaseFirestore.instance.collection('config').doc('promo').snapshots().listen((d) {
        // nothing written yet: the card stays as it stands above
        if (!d.exists) return;
        _there = true;
        final m = d.data() ?? const <String, dynamic>{};
        on = m['on'] == true;
        title = '${m['title'] ?? ''}';
        text = '${m['text'] ?? ''}';
        button = '${m['button'] ?? ''}';
        link = '${m['link'] ?? ''}';
        umrah = m['umrah'] == true;
        // what he left empty keeps the contest's own days and conditions, so its page is never without them
        final t = '${m['terms'] ?? ''}'.trim();
        terms = t == _kOldTerms ? '' : t;
        final e = '${m['ends'] ?? ''}'.trim();
        ends = e.isEmpty ? kUmrahEnds : e;
        winners = '${m['winners'] ?? ''}';
        final a = '${m['drawAt'] ?? ''}'.trim();
        drawAt = a.isEmpty ? kUmrahDrawAt : a;
        gate = ((m['gate'] as num?)?.toInt() ?? 15).clamp(1, 1000);
        ads = [for (final e in (m['cards'] as List? ?? const [])) if (e is Map) StripAd.from(e)];
        hidden = [for (final e in (m['hide'] as List? ?? const [])) '$e'];
        order = [for (final e in (m['order'] as List? ?? const [])) '$e'];
        words = {
          for (final e in (m['sw'] as Map? ?? const {}).entries)
            if (e.value is Map) '${e.key}': {for (final x in (e.value as Map).entries) '${x.key}': '${x.value}'}
        };
        notes = [for (final e in (m['notes'] as List? ?? const [])) if (e is Map) Notice.from(e)];
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<bool> save({required bool on, required String title, required String text, required String button, required String link, bool umrah = false, String terms = '', String ends = '', String winners = '', String drawAt = '', int gate = 15}) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set(
          {'on': on, 'title': title.trim(), 'text': text.trim(), 'button': button.trim(), 'link': link.trim(), 'umrah': umrah, 'terms': terms.trim(), 'ends': ends.trim(), 'winners': winners.trim(), 'drawAt': drawAt.trim(), 'gate': gate.clamp(1, 1000), 'at': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }
}
