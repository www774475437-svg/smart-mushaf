import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// The developer's own card at the head of «تصفح» (an announcement, such as the Umrah offers): its
/// title, its line, the word on its button and where the button leads. He writes it from his box and
/// shows or hides it; every reader sees it as it changes. Kept in config/promo.
/// The contest's days as they stand until the developer writes his own in his box: 64 days from its
/// first day, and the names two days after the last one, at nine in the evening by the clock of Makkah.
const String kUmrahEnds = '2027-02-27';
const String kUmrahDrawAt = '2027-03-01 21:00';

/// The line that once stood where the conditions are: a card saved with it has no conditions of its own.
const String _kOldTerms = 'تُعلن هنا الجائزة وآخر يوم وطريقة اختيار الفائز قبل بدء المسابقة.';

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
  int gate = 25;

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
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  /// Whether there is a card to show.
  bool get shown => on && title.trim().isNotEmpty;

  void watch() {
    if (_sub != null) return;
    try {
      _sub = FirebaseFirestore.instance.collection('config').doc('promo').snapshots().listen((d) {
        // nothing written yet: the card stays as it stands above
        if (!d.exists) return;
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
        gate = ((m['gate'] as num?)?.toInt() ?? 25).clamp(1, 1000);
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<bool> save({required bool on, required String title, required String text, required String button, required String link, bool umrah = false, String terms = '', String ends = '', String winners = '', String drawAt = '', int gate = 25}) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set(
          {'on': on, 'title': title.trim(), 'text': text.trim(), 'button': button.trim(), 'link': link.trim(), 'umrah': umrah, 'terms': terms.trim(), 'ends': ends.trim(), 'winners': winners.trim(), 'drawAt': drawAt.trim(), 'gate': gate.clamp(1, 1000), 'at': DateTime.now().millisecondsSinceEpoch});
      return true;
    } catch (_) {
      return false;
    }
  }
}
