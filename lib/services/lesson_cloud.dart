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
  /// The ayah, and the last one when the mark covers several ([to] equal to [g] otherwise).
  final int g, to;
  final String key, word, type, note;
  const LessonMark({required this.g, int? to, required this.key, required this.word, required this.type, this.note = ''}) : to = to ?? g;
  factory LessonMark.of(Map m) =>
      LessonMark(g: (m['g'] as num? ?? 0).toInt(), to: (m['e'] as num?)?.toInt(), key: '${m['k'] ?? ''}', word: '${m['w'] ?? ''}', type: '${m['t'] ?? ''}', note: '${m['n'] ?? ''}');
  /// A word of praise is not a mistake.
  bool get bad => type != 'متقن' && type != 'متوسط' && type != 'ملاحظة';
  Map<String, dynamic> get map => {'g': g, if (to != g) 'e': to, 'k': key, 'w': word, 't': type, if (note.isNotEmpty) 'n': note};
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
  int get mistakes => pages.values.fold(0, (a, l) => a + l.where((m) => m.bad).length);
}

Map<int, List<LessonMark>> pagesOf(Object? v) => {
      for (final e in (v is Map ? v : const {}).entries)
        int.tryParse('${e.key}') ?? 1: [for (final m in (e.value as List? ?? const [])) LessonMark.of(m as Map)]
    };

Map<String, dynamic> pagesMap(Map<int, List<LessonMark>> p) => {for (final e in p.entries) '${e.key}': [for (final m in e.value) m.map]};

/// Where a student stands, set at his first meeting: what he came for, what he takes each time, and his
/// place. Counted in halves of a page (0 is the first half of page 1), forward from the Fatihah or back
/// from the end of the mushaf.
class Track {
  final int kind, pos, amt, dir;

  /// The reciter the sheikh chose for the student to imitate in the new portion ('' the app's first).
  final String reciter;
  const Track({this.kind = 0, this.pos = 0, this.amt = 1, this.dir = 1, this.reciter = ''});
  Track copy({int? kind, int? pos, int? amt, int? dir, String? reciter}) =>
      Track(kind: kind ?? this.kind, pos: pos ?? this.pos, amt: amt ?? this.amt, dir: dir ?? this.dir, reciter: reciter ?? this.reciter);
  static const kinds = ['مبتدئ في الحفظ', 'حافظ بعضه ويُكمل', 'حافظ ويراجع', 'يقرأ للإجازة'];
  static Track? of(Object? v) => v is! Map
      ? null
      : Track(
          kind: (v['k'] as num? ?? 0).toInt().clamp(0, 3),
          pos: (v['p'] as num? ?? 0).toInt().clamp(0, 1207),
          amt: (v['a'] as num? ?? 1).toInt().clamp(1, 40),
          dir: v['d'] == -1 ? -1 : 1,
          reciter: '${v['r'] ?? ''}');
  Map<String, dynamic> get map => {'k': kind, 'p': pos, 'a': amt, 'd': dir, if (reciter.isNotEmpty) 'r': reciter};

  /// What follows this portion, or null when the mushaf is done.
  Track? get next {
    final p = pos + amt * dir;
    return p < 0 || p > 1207 ? null : copy(pos: p);
  }

  /// Back from the end, the portion is still read forward: it starts at its lowest half.
  int get _lo => dir == 1 ? pos : (pos - amt + 1).clamp(0, 1207);
  int get _hi => dir == 1 ? (pos + amt - 1).clamp(0, 1207) : pos;
  int get page => _lo ~/ 2 + 1;
  int get lastPage => _hi ~/ 2 + 1;

  /// 0 whole pages, 1 the first half of its page, 2 the second.
  int get half => _lo == _hi ? _lo % 2 + 1 : 0;
}

class LessonCloud {
  LessonCloud._();
  static final LessonCloud I = LessonCloud._();
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> _s(Sheikh s) => _db.collection('msheikhs').doc(s.id);
  CollectionReference<Map<String, dynamic>> _l(Sheikh s, String uid) => _s(s).collection('bookings').doc(uid).collection('lessons');
  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// [sheikh]: he reads all of them; the student and his guardian only those sent.
  Stream<List<Lesson>> lessons(Sheikh s, String uid, {required bool sheikh}) {
    final own = !sheikh;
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

  /// The sheikh's own words about a student, which the student never sees (never in the state 'done').
  Future<bool> setPrivate(Sheikh s, String uid, String t) => _try(() => _l(s, uid).doc('private').set({'kind': 'private', 'note': t, 'at': _now, 'state': 'private'}));

  Future<bool> setPlan(Sheikh s, String uid, String plan) => _try(() => _s(s).collection('bookings').doc(uid).update({'plan': plan}));

  Future<bool> setTrack(Sheikh s, String uid, Track t) => _try(() => _s(s).collection('bookings').doc(uid).update({'track': t.map}));
  Future<Track?> track(Sheikh s, String uid) async {
    try {
      return Track.of((await _s(s).collection('bookings').doc(uid).get()).data()?['track']);
    } catch (_) {
      return null;
    }
  }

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
  /// The order of those who wait, told by the sheikh's phone so each sees his turn (they cannot read
  /// one another's names in the queue).
  Future<void> tellTurns(Sheikh s, List<String> uids) => _try(() => _s(s).collection('live').doc('turns').set({'hide': '', 'u': uids, 'at': _now}));

  /// His turn: 1 is next, 0 when it is not known.
  Stream<int> turn(Sheikh s) => _s(s).collection('live').doc('turns').snapshots().map((d) {
        final m = d.data();
        if (m == null || _now - ((m['at'] as num?) ?? 0) > 3 * 3600000) return 0;
        return (m['u'] as List? ?? const []).indexOf(Cloud.I.uid) + 1;
      });
  Stream<List<(String, String)>> queue(Sheikh s) =>
      _s(s).collection('queue').orderBy('at').limit(100).snapshots().map((q) => [for (final x in q.docs) (x.id, '${x.data()['name'] ?? ''}')]);
}
