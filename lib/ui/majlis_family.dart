import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../data/quran.dart';
import '../services/cloud.dart';
import '../services/lesson_cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'majlis.dart' show askText;
import 'majlis_lesson.dart';
import 'page_route.dart';

/// The guardian of a student, and the words between them and the sheikh.
///
/// bookings/{u}.wali       the guardian's email: he reads that booking, its sent lessons and its words
/// mwali/{email}/kids/{u}  the way his own phone finds his children
/// bookings/{u}/msgs       between the sheikh, the student and the guardian alone
class Family {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> _b(Sheikh s, String uid) => _db.collection('msheikhs').doc(s.id).collection('bookings').doc(uid);

  static Future<bool> setWali(Sheikh s, Booking b, String email) async {
    final e = email.trim().toLowerCase(), old = '${b.d['wali'] ?? ''}';
    try {
      final w = _db.batch()..update(_b(s, b.uid), {'wali': e});
      if (old.isNotEmpty && old != e) w.delete(_db.collection('mwali').doc(old).collection('kids').doc(b.uid));
      if (e.isNotEmpty) w.set(_db.collection('mwali').doc(e).collection('kids').doc(b.uid), {'s': s.id, 'name': b.name});
      await w.commit();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// (sheikh's id, child's uid, child's name).
  static Stream<List<(String, String, String)>> kids() => _db
      .collection('mwali')
      .doc(Cloud.I.email.toLowerCase())
      .collection('kids')
      .snapshots()
      .map((q) => [for (final x in q.docs) ('${x.data()['s']}', x.id, '${x.data()['name'] ?? ''}')]);

  static Future<Booking?> child(Sheikh s, String uid) async {
    try {
      final d = await _b(s, uid).get();
      return d.exists ? Booking(d.id, d.data() ?? const {}) : null;
    } catch (_) {
      return null;
    }
  }

  static Stream<List<Map<String, dynamic>>> words(Sheikh s, String uid) =>
      _b(s, uid).collection('msgs').orderBy('at', descending: true).limit(200).snapshots().map((q) => [for (final x in q.docs) x.data()]);

  static Future<bool> say(Sheikh s, String uid, String name, String text) async {
    try {
      await _b(s, uid).collection('msgs').add({'uid': Cloud.I.uid, 'name': name, 'x': text, 'at': DateTime.now().millisecondsSinceEpoch});
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// «أبنائي» on the first page of «المقرأة», for a guardian: each child opens his file.
class KidsCard extends StatefulWidget {
  const KidsCard({super.key});
  @override
  State<KidsCard> createState() => _KidsCardState();
}

class _KidsCardState extends State<KidsCard> {
  late final _kids = Family.kids();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<(String, String, String)>>(
        stream: _kids,
        builder: (context, v) {
          final l = v.hasError ? const <(String, String, String)>[] : v.data ?? const <(String, String, String)>[];
          if (l.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: SoftCard(
              radius: 22,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('أبنائي في المقرأة'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                for (final (sid, uid, name) in l)
                  Builder(builder: (context) {
                    final s = MajlisCloud.I.sheikhs.where((x) => x.id == sid).firstOrNull;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Sf.person_rounded, color: brownOf(context)),
                      title: Text(name.isEmpty ? tr('طالب') : name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: s == null ? null : Text(s.name, style: const TextStyle(fontSize: 12.5)),
                      trailing: const FwdIcon(),
                      onTap: s == null
                          ? null
                          : () async {
                              final b = await Family.child(s, uid);
                              if (!context.mounted) return;
                              if (b == null) {
                                toast(context, tr('تعذّر فتح السجل، تأكد من الإنترنت.'));
                                return;
                              }
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentFileScreen(s: s, b: b, sheikh: false)));
                            },
                    );
                  }),
              ]),
            ),
          );
        },
      );
}

/// On the student's file: the words with the sheikh, and the guardian.
class FamilyDoors extends StatefulWidget {
  final Sheikh s;
  final Booking b;
  final bool sheikh;
  const FamilyDoors({super.key, required this.s, required this.b, required this.sheikh});
  @override
  State<FamilyDoors> createState() => _FamilyDoorsState();
}

class _FamilyDoorsState extends State<FamilyDoors> {
  late String _wali = '${widget.b.d['wali'] ?? ''}';

  @override
  Widget build(BuildContext context) {
    final own = widget.sheikh || widget.b.uid == Cloud.I.uid;
    final name = widget.sheikh ? widget.s.name : (own ? widget.b.name : '${tr('وليّ أمر')} ${widget.b.name}');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SoftButton(
          label: tr(widget.sheikh ? 'الرسائل معه ومع وليّه' : 'الرسائل مع الشيخ'),
          icon: Sf.send_rounded,
          soft: true,
          height: 46,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WordsScreen(s: widget.s, uid: widget.b.uid, title: widget.sheikh ? widget.b.name : widget.s.name, name: name)))),
      if (own) ...[
        const SizedBox(height: 8),
        SoftButton(
            label: _wali.isEmpty ? tr('أضف وليّ الأمر') : '${tr('وليّ الأمر')}: $_wali',
            icon: Sf.person_rounded,
            soft: true,
            height: 46,
            onTap: () async {
              final v = await askText(context, 'بريد وليّ الأمر في جوجل أو آبل', initial: _wali, hint: tr('يرى الدروس والملاحظات، ويراسل الشيخ'), type: TextInputType.emailAddress);
              if (v == null || !context.mounted) return;
              final e = v.trim().toLowerCase();
              if (e.isNotEmpty && !RegExp(r'^[^\s@/]+@[^\s@/]+\.[^\s@/]+$').hasMatch(e)) {
                toast(context, tr('اكتب البريد كاملًا'));
                return;
              }
              final ok = await Family.setWali(widget.s, Booking(widget.b.uid, {...widget.b.d, 'wali': _wali}), e);
              if (!context.mounted) return;
              if (ok) setState(() => _wali = e);
              toast(context, tr(ok ? 'حُفظ' : 'تعذّر الحفظ، تأكد من الإنترنت'));
            }),
      ],
    ]);
  }
}

class WordsScreen extends StatefulWidget {
  final Sheikh s;
  final String uid, title, name;
  const WordsScreen({super.key, required this.s, required this.uid, required this.title, required this.name});
  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  late final _words = Family.words(widget.s, widget.uid);
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    _c.clear();
    if (await Family.say(widget.s, widget.uid, widget.name, t) || !mounted) return;
    _c.text = t;
    toast(context, tr('تعذّر الإرسال، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(widget.title)),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _words,
                builder: (context, v) => WordsList(v.data ?? const [], failed: v.hasError),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 8, 8),
              child: Row(children: [
                Expanded(child: TextField(controller: _c, minLines: 1, maxLines: 4, maxLength: 900, decoration: InputDecoration(hintText: tr('اكتب رسالة'), counterText: ''))),
                IconButton(tooltip: tr('أرسل'), onPressed: _send, icon: Icon(Sf.send_rounded, color: brownOf(context))),
              ]),
            ),
          ]),
        ),
      );
}

class WordsList extends StatelessWidget {
  final List<Map<String, dynamic>> l;
  final bool failed;
  const WordsList(this.l, {super.key, this.failed = false});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), brown = brownOf(context), dark = isDark(context);
    if (l.isEmpty) return Center(child: Text(tr(failed ? 'تعذّر فتح السجل، تأكد من الإنترنت.' : 'لا رسائل بعد'), style: TextStyle(color: soft)));
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(14),
      itemCount: l.length,
      itemBuilder: (context, i) {
        final m = l[i], me = m['uid'] == Cloud.I.uid;
        final d = DateTime.fromMillisecondsSinceEpoch((m['at'] as num? ?? 0).toInt());
        return Align(
          alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
            decoration: BoxDecoration(color: me ? brown.withValues(alpha: dark ? 0.28 : 0.13) : Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!me) Text('${m['name'] ?? ''}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
              Text('${m['x'] ?? ''}', style: const TextStyle(fontSize: 15, height: 1.6)),
              Text('${d.day}/${d.month} ${d.hour}:${d.minute.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 11, color: soft)),
            ]),
          ),
        );
      },
    );
  }
}

/// The juz he has passed on this road, by the place the sheikh's track has reached.
int juzDone(Track t) {
  final q = QuranData.I;
  if (t.next == null) return 30;
  return [for (var j = 1; j <= 30; j++) j].where((j) {
    final a = q.juzPage(j), b = j == 30 ? 604 : q.juzPage(j + 1) - 1;
    return t.dir == 1 ? b < t.page : a > t.lastPage;
  }).length;
}

/// «طريق الإجازة»: thirty parts in one circle, filled as he passes them.
class IjazaRoad extends StatelessWidget {
  final Track t;
  const IjazaRoad(this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final n = juzDone(t), soft = softInk(context), brown = brownOf(context);
    final stage = n >= 30 ? 'أتمّ الختمة: بقي إذن الشيخ بالشهادة' : (n >= 20 ? 'الثلث الأخير' : (n >= 10 ? 'الثلث الثاني' : 'الثلث الأول'));
    return SoftCard(
      radius: 22,
      child: Row(children: [
        RoadRing(n: n, of: 30, size: 112, on: brown, off: soft.withValues(alpha: 0.18)),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(t.kind == 3 ? 'طريق الإجازة' : 'طريق الختمة'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(tr(stage), style: TextStyle(fontSize: 13.5, height: 1.6, color: soft)),
          ]),
        ),
      ]),
    );
  }
}

/// [n] of [of] as a circle of pieces, the reached ones filled.
class RoadRing extends StatelessWidget {
  final int n, of;
  final double size;
  final Color on, off;
  const RoadRing({super.key, required this.n, required this.of, required this.size, required this.on, required this.off});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _Road(n, of, on, off),
          child: Center(child: Text('${ar(n)}/${ar(of)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        ),
      );
}

class _Road extends CustomPainter {
  final int n, of;
  final Color on, off;
  const _Road(this.n, this.of, this.on, this.off);
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 8);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13;
    // past sixty the pieces would be thinner than the space between them
    final k = of > 60 ? 60 : of, done = of > 60 ? n * 60 ~/ of : n;
    final w = math.pi * 2 / k, gap = k == 1 ? 0.0 : 0.04;
    for (var i = 0; i < k; i++) {
      canvas.drawArc(r, -math.pi / 2 + i * w + gap / 2, w - gap, false, p..color = i < done ? on : off);
    }
  }

  @override
  bool shouldRepaint(_Road o) => o.n != n || o.of != of || o.on != on || o.off != off;
}
