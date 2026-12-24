import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// The developer's own card at the head of «تصفح» (an announcement, such as the Umrah offers): its
/// title, its line, the word on its button and where the button leads. He writes it from his box and
/// shows or hides it; every reader sees it as it changes. Kept in config/promo.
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
  String terms = 'تُعلن هنا الجائزة وآخر يوم وطريقة اختيار الفائز قبل بدء المسابقة.';

  /// The contest's last day as the developer wrote it (2027-01-31), or empty.
  String ends = '';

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
        terms = '${m['terms'] ?? ''}';
        ends = '${m['ends'] ?? ''}';
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<bool> save({required bool on, required String title, required String text, required String button, required String link, bool umrah = false, String terms = '', String ends = ''}) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set(
          {'on': on, 'title': title.trim(), 'text': text.trim(), 'button': button.trim(), 'link': link.trim(), 'umrah': umrah, 'terms': terms.trim(), 'ends': ends.trim(), 'at': DateTime.now().millisecondsSinceEpoch});
      return true;
    } catch (_) {
      return false;
    }
  }
}
