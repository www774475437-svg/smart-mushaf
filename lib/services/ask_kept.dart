import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart' show normalizeAr;

/// Answers the assistant gave, kept on the phone (asked 2027-01-01, 19:40: «الأسئلة التي تتكرر… يجيب سريعًا، وتكون
/// مضغوطة حتى لا تكبر المساحة»): the same question asked again is answered from here at once, with no internet and
/// out of no count. They are kept pressed in one small store, the newest [most] of them, for [days] days.
class AskKept {
  AskKept._();
  static final AskKept I = AskKept._();
  static const int most = 150, days = 30;

  Map<String, List<dynamic>> _m = {};
  SharedPreferences? _p;

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      final raw = p.getString('askKept');
      if (raw != null) {
        final j = jsonDecode(utf8.decode(GZipDecoder().decodeBytes(base64Decode(raw)))) as Map;
        _m = {for (final e in j.entries) '${e.key}': List<dynamic>.from(e.value as List)};
      }
    } catch (_) {
      _m = {};
    }
  }

  static final _points = RegExp(r'(^| )(هذا|هذه|ذلك|تلك|السابق|السابقه|نفسه|نفسها|قبل قليل|اعلاه|وماذا|وما|وهل|ثم|طيب|لماذا قلت|اكمل|زدني|اختصر|وضح اكثر)( |$)');

  /// The name a question is kept under: its words alone, with the ayah it is about. Null for one that leans on what
  /// was said before it in the talk («وما معناها؟», «اختصر»), whose answer is not the same in another talk.
  static String? keyOf(String q, int? at) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~:؛«»"()]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.split(' ').length < 3 || n.length > 160 || _points.hasMatch(n)) return null;
    return '$n|${at ?? -1}';
  }

  String? get(String key) {
    final e = _m[key];
    if (e == null) return null;
    final at = (e[1] as num).toInt();
    if (DateTime.now().millisecondsSinceEpoch - at > days * 86400000) {
      _m.remove(key);
      return null;
    }
    return '${e[0]}';
  }

  void put(String key, String answer) {
    if (answer.length > 6000) return;
    _m.remove(key);
    _m[key] = [answer, DateTime.now().millisecondsSinceEpoch];
    while (_m.length > most) {
      _m.remove(_m.keys.first);
    }
    _save();
  }

  /// An answer he marked as no good is not given again.
  void drop(String key) {
    if (_m.remove(key) != null) _save();
  }

  void _save() {
    try {
      _p?.setString('askKept', base64Encode(GZipEncoder().encode(utf8.encode(jsonEncode(_m)))));
    } catch (_) {}
  }

  int get count => _m.length;
}
