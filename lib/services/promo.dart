import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// The developer's own card at the head of «تصفح» (an announcement, such as the Umrah offers): its
/// title, its line, the word on its button and where the button leads. He writes it from his box and
/// shows or hides it; every reader sees it as it changes. Kept in config/promo.
class PromoStore extends ChangeNotifier {
  PromoStore._();
  static final PromoStore I = PromoStore._();

  bool on = false;
  String title = '', text = '', button = '', link = '';
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  /// Whether there is a card to show.
  bool get shown => on && title.trim().isNotEmpty;

  void watch() {
    if (_sub != null) return;
    try {
      _sub = FirebaseFirestore.instance.collection('config').doc('promo').snapshots().listen((d) {
        final m = d.data() ?? const <String, dynamic>{};
        on = m['on'] == true;
        title = '${m['title'] ?? ''}';
        text = '${m['text'] ?? ''}';
        button = '${m['button'] ?? ''}';
        link = '${m['link'] ?? ''}';
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<bool> save({required bool on, required String title, required String text, required String button, required String link}) async {
    try {
      await FirebaseFirestore.instance.collection('config').doc('promo').set(
          {'on': on, 'title': title.trim(), 'text': text.trim(), 'button': button.trim(), 'link': link.trim(), 'at': DateTime.now().millisecondsSinceEpoch});
      return true;
    } catch (_) {
      return false;
    }
  }
}
