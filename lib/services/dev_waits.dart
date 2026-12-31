import 'package:cloud_firestore/cloud_firestore.dart';

import 'support.dart';

/// One line of what waits for the developer: whose it is, what it says, and when it came.
class WaitLine {
  final String id, name, text;
  final int at;
  const WaitLine(this.id, this.name, this.text, this.at);
}

/// What waits for the developer, seen from outside its pages: who wrote and what he said last, the pictures
/// waiting for his word, the reports and who made them, the requests, the receipts, and who supported the app.
/// A part that could not be brought is null and is said so; it hides none of the others.
class DevWaits {
  final List<WaitLine>? msgs, faces, reports, asks, receipts, gifts;
  final int faceN, flags;
  const DevWaits({this.msgs, this.faces, this.reports, this.asks, this.receipts, this.gifts, this.faceN = 0, this.flags = -1});

  /// For the pictures only.
  static DevWaits? peek;

  static const heads = ['تسجيل في مسابقة العمرة', 'فائز في مسابقة العمرة'];
  static Future<List<WaitLine>?>? _msgs;
  static int _msgsAt = 0;

  /// The talks whose last word is the reader's, the newest first. (They were counted from another collection,
  /// the challenges' own, so their number was always a nought.) A registration sent as a message in the first
  /// days is no talk: it has its own part in the inbox.
  static Future<List<WaitLine>?> talks() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_msgs != null && now - _msgsAt < 15000) return _msgs!;
    _msgsAt = now;
    return _msgs = () async {
      try {
        final q = await FirebaseFirestore.instance.collection('dm').orderBy('at', descending: true).limit(60).get().timeout(const Duration(seconds: 15));
        return pick([for (final d in q.docs) (d.id, d.data())]);
      } catch (_) {
        return null;
      }
    }();
  }

  static List<WaitLine> pick(List<(String, Map<String, dynamic>)> l) => [
        for (final (id, m) in l)
          if (m['wait'] == true && !heads.any('${m['last'] ?? ''}'.startsWith)) WaitLine(id, '${m['name'] ?? 'قارئ'}', '${m['last'] ?? ''}'.replaceAll('\n', ' '), (m['at'] as num?)?.toInt() ?? 0)
      ];

  static Future<DevWaits> read() async {
    if (peek != null) return peek!;
    final FirebaseFirestore db;
    try {
      db = FirebaseFirestore.instance;
    } catch (_) {
      // the accounts have not started: nothing is known, and it is said so
      return const DevWaits();
    }
    Future<T?> t<T>(Future<T> Function() f) async {
      try {
        return await f().timeout(const Duration(seconds: 15));
      } catch (_) {
        return null;
      }
    }

    int at(Map m) => (m['at'] as num?)?.toInt() ?? 0;
    final faces = db.collection('faceReq');
    final r = await Future.wait<Object?>([
      talks(),
      t(() async => [for (final d in (await faces.orderBy('at', descending: true).limit(3).get()).docs) WaitLine(d.id, '${d.data()['n'] ?? 'قارئ'}', '', at(d.data()))]),
      t(() async => (await faces.count().get()).count ?? 0),
      t(() async => [
            for (final d in (await db.collection('reports').orderBy('at', descending: true).limit(40).get()).docs)
              (d.data()['type'] == 'chreq', WaitLine(d.id, '${d.data()['fromName'] ?? ''}', '${d.data()['text'] ?? ''}'.replaceAll('\n', ' '), at(d.data())))
          ]),
      t(() async => [
            for (final d in (await db.collection('receipts').where('state', isEqualTo: 'new').limit(20).get()).docs) WaitLine(d.id, '${d.data()['name'] ?? ''}', '${d.data()['sheikhName'] ?? ''}', at(d.data()))
          ]),
      t(() async => [
            for (final d in (await db.collection('support').orderBy('at', descending: true).limit(30).get()).docs)
              () {
                final g = Gift.from(d.id, d.data());
                return WaitLine(g.trial ? '' : g.id, g.name, '\$${g.dollars}${g.note.isEmpty ? '' : ' • ${g.note.replaceAll('\n', ' ')}'}', g.at);
              }()
          ]),
      t(() async => (await db.collection('umrahFlag').count().get()).count ?? 0),
    ]);
    final rep = r[3] as List<(bool, WaitLine)>?;
    final week = DateTime.now().millisecondsSinceEpoch - 7 * 86400000;
    return DevWaits(
      msgs: r[0] as List<WaitLine>?,
      faces: r[1] as List<WaitLine>?,
      faceN: r[2] as int? ?? -1,
      reports: rep == null ? null : [for (final (ask, l) in rep) if (!ask) l],
      asks: rep == null ? null : [for (final (ask, l) in rep) if (ask) l],
      receipts: r[4] as List<WaitLine>?,
      gifts: (r[5] as List<WaitLine>?)?.where((g) => g.id.isNotEmpty && g.at > week).toList(),
      flags: r[6] as int? ?? -1,
    );
  }
}
