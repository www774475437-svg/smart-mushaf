import 'package:cloud_firestore/cloud_firestore.dart';

import 'cloud.dart';
import 'majlis_cloud.dart';

/// What the sheikh writes while a student recites to him, and all that follows him between lessons:
/// his plan, his presence, and the days given back for a lesson the sheikh missed.
///
/// msheikhs/{s}/bookings/{u}/lessons/{id}  a lesson: seen by the student only once it is sent (state 'done')
/// msheikhs/{s}/live/now                   the page being corrected now, for the circle to follow
/// msheikhs/{s}/queue/{u}                  «أريد أن أُسمِّع»: who waits to recite
class LessonMark {
  final int g;
  final String key, word, type, note;
  const LessonMark({required this.g, required this.key, required this.word, required this.type, this.note = ''});
  factory LessonMark.of(Map m) =>
      LessonMark(g: (m['g'] as num? ?? 0).toInt(), key: '${m['k'] ?? ''}', word: '${m['w'] ?? ''}', type: '${m['t'] ?? ''}', note: '${m['n'] ?? ''}');
  Map<String, dynamic> get map => {'g': g, 'k': key, 'w': word, 't': type, if (note.isNotEmpty) 'n': note};
}

class Lesson {
  final String id;
  final Map<String, dynamic> d;
  const Lesson(this.id, this.d);
  int _i(String k) => (d[k] as num? ?? 0).toInt();
  int get at => _i('at');

  /// 'here' he recited, 'away' he was absent, 'sheikh' the sheikh was absent.
  String get kind => '${d['kind'] ?? 'here'}';
  int get level => _i('level');
  int get rep => _i('rep');
  int get days => _i('days');
  String get note => '${d['note'] ?? ''}';
  String get next => '${d['next'] ?? ''}';

  /// page → its marks.
  Map<int, List<LessonMark>> get pages => pagesOf(d['pages']);
  int get mistakes => pages.values.fold(0, (a, l) => a + l.length);
}

Map<int, List<LessonMark>> pagesOf(Object? v) => {
      for (final e in (v is Map ? v : const {}).entries)
        int.tryParse('${e.key}') ?? 1: [for (final m in (e.value as List? ?? const [])) LessonMark.of(m as Map)]
    };

Map<String, dynamic> pagesMap(Map<int, List<LessonMark>> p) => {for (final e in p.entries) '${e.key}': [for (final m in e.value) m.map]};

class LessonCloud {
  LessonCloud._();
  static final LessonCloud I = LessonCloud._();
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> _s(Sheikh s) => _db.collection('msheikhs').doc(s.id);
  CollectionReference<Map<String, dynamic>> _l(Sheikh s, String uid) => _s(s).collection('bookings').doc(uid).collection('lessons');
  int get _now => DateTime.now().millisecondsSinceEpoch;

  Stream<List<Lesson>> lessons(Sheikh s, String uid) {
    final own = uid == Cloud.I.uid && !Cloud.I.isDev;
    final q = own ? _l(s, uid).where('state', isEqualTo: 'done') : _l(s, uid);
    return q.limit(200).snapshots().map((r) => [for (final x in r.docs) Lesson(x.id, x.data())]..sort((a, b) => b.at.compareTo(a.at)));
  }

  Future<bool> add(Sheikh s, String uid, Map<String, dynamic> m) async {
    try {
      await _l(s, uid).add({...m, 'at': _now, 'state': 'done'});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setPlan(Sheikh s, String uid, String plan) => _try(() => _s(s).collection('bookings').doc(uid).update({'plan': plan}));

  /// One plan for all his students.
  Future<bool> setPlanAll(Sheikh s, String plan) => _try(() => _s(s).update({'plan': plan}));

  /// Days added for a lesson the sheikh missed (for one who does not pay by card: his own phone adds them).
  Future<bool> giveDays(Sheikh s, String uid, int days) =>
      _try(() => _s(s).collection('bookings').doc(uid).update({'extra': FieldValue.increment(days)}));

  Future<bool> _try(Future<void> Function() f) async {
    try {
      await f();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---- the page shown to the circle ----

  /// [hide]: the uid that must not see it (the student himself), or empty.
  Future<void> show(Sheikh s, {required String name, required String uid, required int page, required List<LessonMark> marks, required bool hide}) =>
      _try(() => _s(s).collection('live').doc('now').set({'on': true, 'name': name, 'uid': uid, 'hide': hide ? uid : '', 'page': page, 'marks': [for (final m in marks) m.map], 'at': _now}));

  Future<void> unshow(Sheikh s) => _try(() => _s(s).collection('live').doc('now').set({'on': false, 'hide': '', 'at': _now}));

  Stream<Map<String, dynamic>?> live(Sheikh s) => _s(s).collection('live').doc('now').snapshots().map((d) {
        final m = d.data();
        // a page left open by mistake is not shown for ever
        return m != null && m['on'] == true && _now - ((m['at'] as num?) ?? 0) < 3 * 3600000 ? m : null;
      });

  // ---- who wants to recite ----

  Future<bool> ask(Sheikh s, String name) => _try(() => _s(s).collection('queue').doc(Cloud.I.uid).set({'uid': Cloud.I.uid, 'name': name, 'at': _now}));
  Future<bool> unask(Sheikh s, String uid) => _try(() => _s(s).collection('queue').doc(uid).delete());
  Stream<bool> asking(Sheikh s) => _s(s).collection('queue').doc(Cloud.I.uid).snapshots().map((d) => d.exists);
  Stream<List<(String, String)>> queue(Sheikh s) =>
      _s(s).collection('queue').orderBy('at').limit(100).snapshots().map((q) => [for (final x in q.docs) (x.id, '${x.data()['name'] ?? ''}')]);
}
