import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../services/cloud.dart';
import '../services/lesson_cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'majlis.dart' show askText;
import 'majlis_lesson.dart';
import 'mushaf_lines.dart';
import 'page_route.dart';

/// What happens in a sheikh's lesson: who came in and left, the words written under it, and the words
/// for the sheikh alone. One lesson is one [sid].
class RoomEvent {
  final String uid, name, kind, text;
  final bool toSheikh;
  final int at;
  const RoomEvent({required this.uid, required this.name, required this.kind, this.text = '', this.toSheikh = false, this.at = 0});
  factory RoomEvent.of(Map<String, dynamic> m) => RoomEvent(
      uid: '${m['uid']}', name: '${m['name'] ?? ''}', kind: '${m['k']}', text: '${m['x'] ?? ''}', toSheikh: m['to'] == 'sheikh', at: (m['at'] as num? ?? 0).toInt());
}

class RoomCloud {
  static DocumentReference<Map<String, dynamic>> _s(Sheikh s) => FirebaseFirestore.instance.collection('msheikhs').doc(s.id);
  static int get _now => DateTime.now().millisecondsSinceEpoch;

  /// The lesson now running (its sid), or null.
  static Stream<String?> running(Sheikh s) => _s(s).collection('live').doc('room').snapshots().map((d) {
        final m = d.data();
        return m != null && m['on'] == true && _now - ((m['at'] as num?) ?? 0) < 6 * 3600000 ? '${m['sid']}' : null;
      });
  static Future<void> start(Sheikh s) => _s(s).collection('live').doc('room').set({'on': true, 'sid': '$_now', 'at': _now, 'hide': ''});
  static Future<void> end(Sheikh s) async {
    await _s(s).collection('live').doc('room').set({'on': false, 'sid': '', 'at': _now, 'hide': ''});
    await LessonCloud.I.unshow(s);
  }

  static CollectionReference<Map<String, dynamic>> _ev(Sheikh s, String sid) => _s(s).collection('room').doc(sid).collection('ev');

  static Future<bool> say(Sheikh s, String sid, String kind, {String name = '', String text = '', bool toSheikh = false}) async {
    try {
      await _ev(s, sid).add({'uid': Cloud.I.uid, 'name': name, 'k': kind, if (text.isNotEmpty) 'x': text, 'to': toSheikh ? 'sheikh' : 'all', 'at': _now});
      return true;
    } catch (_) {
      return false;
    }
  }

  static Stream<List<RoomEvent>> _of(Query<Map<String, dynamic>> q) => q.limit(500).snapshots().map((r) => [for (final x in r.docs) RoomEvent.of(x.data())]);
  static Stream<List<RoomEvent>> forAll(Sheikh s, String sid) => _of(_ev(s, sid).where('to', isEqualTo: 'all'));

  /// The words for the sheikh alone: all of them for him, and a student's own for the student.
  static Stream<List<RoomEvent>> forSheikh(Sheikh s, String sid, bool sheikh) {
    final q = _ev(s, sid).where('to', isEqualTo: 'sheikh');
    return _of(sheikh ? q : q.where('uid', isEqualTo: Cloud.I.uid));
  }
}

/// The lesson: the page above, its buttons under it, and what is written and who came in below, as people
/// know it from the video apps.
class RoomScreen extends StatefulWidget {
  final Sheikh s;
  final String sid, name;
  final bool sheikh;
  const RoomScreen({super.key, required this.s, required this.sid, required this.name, required this.sheikh});
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  late final _live = LessonCloud.I.live(widget.s).handleError((_) {});
  late final _all = RoomCloud.forAll(widget.s, widget.sid);
  late final _mine = RoomCloud.forSheikh(widget.s, widget.sid, widget.sheikh);
  late final _run = RoomCloud.running(widget.s);
  final _msg = TextEditingController();
  bool _toSheikh = false;

  @override
  void initState() {
    super.initState();
    _say('in');
  }

  @override
  void dispose() {
    _say('out');
    _msg.dispose();
    super.dispose();
  }

  Future<bool> _say(String k, {String text = '', bool sheikh = false}) => RoomCloud.say(widget.s, widget.sid, k, name: widget.name, text: text, toSheikh: sheikh);

  Future<void> _send() async {
    final t = _msg.text.trim();
    if (t.isEmpty) return;
    _msg.clear();
    if (!await _say('msg', text: t, sheikh: _toSheikh) && mounted) toast(context, tr('تعذّر الإرسال، تأكد من الإنترنت'));
  }

  Future<void> _leave() async {
    final why = await askText(context, 'أستأذن الشيخ', hint: tr('اكتب سببًا إن شئت'), ok: 'أرسل');
    if (why == null || !mounted) return;
    final ok = await _say('leave', text: why.trim(), sheikh: true);
    if (mounted) toast(context, tr(ok ? 'وصل استئذانك إلى الشيخ' : 'تعذّر الإرسال، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
        stream: _run,
        builder: (context, r) => Scaffold(
          appBar: GlassAppBar(title: Text(widget.s.name)),
          body: r.hasData || !r.hasError && r.connectionState == ConnectionState.waiting
              ? _body(context)
              : Center(child: Text(tr('انتهى الدرس'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        ),
      );

  Widget _body(BuildContext context) => SafeArea(
        child: Column(children: [
          Expanded(
            flex: 5,
            child: StreamBuilder<Map<String, dynamic>?>(
              stream: _live,
              builder: (context, v) {
                final m = v.data;
                if (m == null) return Center(child: Text(tr(widget.sheikh ? 'اختر من يُسمِّع من «ينتظرون التسميع»' : 'بانتظار من يُسمِّع'), style: TextStyle(color: softInk(context))));
                final page = ((m['page'] as num?)?.toInt() ?? 1).clamp(1, 604);
                final marks = [for (final x in (m['marks'] as List? ?? const [])) LessonMark.of(x as Map)];
                return Column(children: [
                  Text('${tr('يُسمِّع الآن')}: ${m['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Expanded(child: MushafLinesPage(key: ValueKey('r$page'), page: page, showInfo: false, marks: markKeys(page, marks), onLongPress: (_) {})),
                ]);
              },
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 6), child: widget.sheikh ? _sheikhBar() : _studentBar()),
          Expanded(flex: 4, child: RoomFeed(all: _all, mine: _mine)),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              if (!widget.sheikh)
                TextButton(onPressed: () => setState(() => _toSheikh = !_toSheikh), child: Text(tr(_toSheikh ? 'للشيخ وحده' : 'للجميع'), style: const TextStyle(fontWeight: FontWeight.w800))),
              Expanded(child: TextField(controller: _msg, minLines: 1, maxLines: 3, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: tr(_toSheikh ? 'رسالة لا يراها إلا الشيخ' : 'اكتب تعليقًا')))),
              IconButton(tooltip: tr('أرسل'), onPressed: _send, icon: Icon(Sf.send_rounded, color: brownOf(context))),
            ]),
          ),
        ]),
      );

  Widget _studentBar() => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _studentButtons(),
        StreamBuilder<bool>(stream: _asking, builder: (context, v) => v.data == true ? MyTurn(widget.s) : const SizedBox.shrink()),
      ]);
  late final _asking = LessonCloud.I.asking(widget.s);

  Widget _studentButtons() => Row(children: [
        Expanded(
          child: StreamBuilder<bool>(
            stream: _asking,
            builder: (context, v) => SoftButton(
                label: tr(v.data == true ? 'يدك مرفوعة' : 'ارفع يدك'),
                icon: Sf.back_hand_rounded,
                soft: v.data == true,
                height: 46,
                onTap: () => v.data == true ? LessonCloud.I.unask(widget.s, Cloud.I.uid) : LessonCloud.I.ask(widget.s, widget.name)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: SoftButton(label: tr('أستأذن'), icon: Sf.schedule_rounded, soft: true, height: 46, onTap: _leave)),
      ]);

  Widget _sheikhBar() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        QueueCard(widget.s, sid: widget.sid),
        const SizedBox(height: 6),
        SoftButton(
            label: tr('أنهِ الدرس'),
            icon: Sf.close_rounded,
            soft: true,
            height: 46,
            onTap: () async {
              await RoomCloud.end(widget.s);
              if (mounted) Navigator.of(context).pop();
            }),
      ]);
}

/// The words under the lesson, the newest first; who came in and left in a smaller, quieter line.
class RoomFeed extends StatelessWidget {
  final Stream<List<RoomEvent>> all, mine;
  const RoomFeed({super.key, required this.all, required this.mine});

  static String _hour(int at) {
    final d = DateTime.fromMillisecondsSinceEpoch(at);
    return '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<RoomEvent>>(
        stream: all,
        builder: (context, a) => StreamBuilder<List<RoomEvent>>(
          stream: mine,
          builder: (context, b) {
            final l = [...?a.data, ...?b.data]..sort((x, y) => y.at.compareTo(x.at));
            final last = <String, String>{};
            for (final e in l.reversed) {
              if (e.kind == 'in' || e.kind == 'out') last[e.uid] = e.kind;
            }
            final soft = softInk(context), brown = brownOf(context);
            return ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [
              Text('${tr('الحاضرون الآن')}: ${ar(last.values.where((k) => k == 'in').length)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
              for (final e in l)
                if (e.kind == 'msg' || e.kind == 'leave')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${e.name}${e.kind == 'leave' ? ' • ${tr('يستأذن')}' : (e.toSheikh ? ' • ${tr('للشيخ وحده')}' : '')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: e.toSheikh ? brown : soft)),
                      if (e.text.isNotEmpty) Text(e.text, style: const TextStyle(fontSize: 15, height: 1.6)),
                    ]),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                        '${tr(switch (e.kind) { 'in' => 'دخل', 'out' => 'خرج', _ => 'سمّع' })} ${e.name}${e.text.isEmpty ? '' : ' • ${tr(e.text)}'} • ${_hour(e.at)}',
                        style: TextStyle(fontSize: 11.5, color: soft)),
                  ),
            ]);
          },
        ),
      );
}

/// On the sheikh's page: he starts his lesson, and his students enter it while it runs.
class RoomDoor extends StatefulWidget {
  final Sheikh s;
  final String name;
  final bool sheikh;
  const RoomDoor({super.key, required this.s, required this.name, required this.sheikh});
  @override
  State<RoomDoor> createState() => _RoomDoorState();
}

class _RoomDoorState extends State<RoomDoor> {
  late final _run = RoomCloud.running(widget.s);
  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
        stream: _run,
        builder: (context, v) {
          final sid = v.hasError ? null : v.data;
          if (sid == null && !widget.sheikh) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SoftButton(
              label: tr(sid == null ? 'ابدأ الدرس الآن' : (widget.sheikh ? 'عُد إلى الدرس' : 'الدرس بدأ، ادخل')),
              icon: Sf.groups_rounded,
              height: 50,
              onTap: () async {
                if (sid == null) {
                  try {
                    await RoomCloud.start(widget.s);
                  } catch (_) {
                    if (context.mounted) toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
                  }
                  return;
                }
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => RoomScreen(s: widget.s, sid: sid, name: widget.name, sheikh: widget.sheikh)));
              },
            ),
          );
        },
      );
}
