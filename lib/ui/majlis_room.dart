import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/majlis_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'common.dart';
import 'majlis.dart';
import 'majlis_more.dart';
import 'majlis_plus.dart';
import 'mushaf_lines.dart';
import 'support_badge.dart';

const _red = Color(0xFFC62828);
const _blue = Color(0xFF1565C0);
int _now() => DateTime.now().millisecondsSinceEpoch;

const _levels = ['لم يُقيَّم', 'ضعيف', 'متوسط', 'جيد', 'متقن'];

String gapText(int s) => s <= 0
    ? 'بلا فاصل'
    : s < 60
        ? '${ar(s)} ثانية'
        : s < 3600
            ? '${ar(s ~/ 60)} دقيقة'
            : '${ar(s ~/ 3600)} ساعة';

/// One circle: its session, its own forum, its members and its appointments.
class HalaqaScreen extends StatefulWidget {
  final Halaqa h;
  const HalaqaScreen({super.key, required this.h});
  @override
  State<HalaqaScreen> createState() => _HalaqaScreenState();
}

class _HalaqaScreenState extends State<HalaqaScreen> {
  @override
  void initState() {
    super.initState();
    keepBarAway(context);
  }

  final _msg = TextEditingController();
  final _scroll = ScrollController();
  final _rec = AudioRecorder();
  bool _recording = false;

  /// A student's next message goes to the sheikh alone (his recorded wird, a question).
  bool _toSheikh = false;
  int _recT = 0;
  Timer? _tick;

  Halaqa get h => widget.h;
  MajlisStore get st => MajlisStore.I;
  bool get staff => st.isStaff(h);
  bool get teacher => st.isTeacher(h);
  Role get role => st.roleIn(h);

  @override
  void dispose() {
    _tick?.cancel();
    _msg.dispose();
    _scroll.dispose();
    _rec.dispose();
    super.dispose();
  }

  void _save() => st.save();
  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: GlassAppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text('${tr('أنت هنا')}: ${tr(roleName(role, woman: h.women))}', style: const TextStyle(fontSize: 11.5)),
            ]),
            actions: [
              if (staff)
                BarIcon(
                  tooltip: tr('البلاغات'),
                  onPressed: _flags,
                  icon: Badge(isLabelVisible: h.openFlags > 0, label: Text(ar(h.openFlags)), child: const Icon(Sf.flag_outlined)),
                ),
              if (teacher) BarIcon(tooltip: tr('إعدادات المحفظة'), icon: const Icon(Sf.tune_rounded), onPressed: _settings),
            ],
            bottom: GlassTabs([tr('الحلقة'), tr('المنتدى'), tr('الأعضاء'), tr('المواعيد')]),
          ),
          body: TabBarView(children: [_session(), _chat(), _members(), _times()]),
        ),
      ),
    );
  }

  // ───────────────────────── الحلقة ─────────────────────────

  Widget _session() {
    final mins = ((_now() - h.liveSince) / 60000).floor();
    final mine = h.reports.where((r) => r['to'] == null || r['to'] == st.myNumber).toList();
    final shown = teacher ? h.reports : mine;
    return ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: h.live ? const [Color(0xFF7B1F1F), Color(0xFFB23A2E)] : const [Color(0xFF3C362D), Color(0xFF1C1914)]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(h.live ? Sf.podcasts_rounded : Sf.headset_mic_rounded, color: kGold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(h.live ? '${tr('قد بدأ')} • ${tr('منذ')} ${ar(mins)} ${tr('د')}' : tr('الحلقة الصوتية'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
              ),
              if (h.live) Text('${ar(h.present.length)} ${tr('متصل')}', style: const TextStyle(color: Colors.white70)),
            ]),
            const SizedBox(height: 6),
            Text(
                h.live
                    ? '${tr('صفحة')} ${ar(h.livePage)} ${tr('مفتوحة أمام الجميع')}'
                    : (h.times.isEmpty ? tr('لم يُحدَّد موعد') : '${tr('الموعد القادم')}: ${h.times.first}'),
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: kGold, foregroundColor: Colors.black),
              onPressed: () {
                if (!h.live && !teacher) {
                  toast(context, 'لم تبدأ الحلقة بعد');
                  return;
                }
                _go(LiveScreen(h: h));
              },
              icon: Icon(h.live ? Sf.login_rounded : Sf.play_arrow_rounded),
              label: Text(h.live ? tr('ادخل الحلقة') : (teacher ? tr('ابدأ الحلقة') : tr('بانتظار الشيخ'))),
            ),
          ]),
        ),
      ),
      GroupCard(children: [
        GroupTile(icon: Sf.person_rounded, color: kEmeraldDark, title: h.sheikh, subtitle: h.women ? tr('فرع النساء') : tr('فرع الرجال')),
        if (h.mod.isNotEmpty) GroupTile(icon: Sf.shield_outlined, color: _blue, title: h.mod, subtitle: tr(roleName(Role.mod, woman: h.women))),
        GroupTile(icon: Sf.groups_rounded, color: _blue, title: tr('الأعضاء'), subtitle: '${ar(h.members.length)} ${tr('من')} ${ar(h.capacity)}'),
      ]),
      if (role == Role.student && st.meIn(h) != null) MyWirdCard(h: h, m: st.meIn(h)!),
      if (role == Role.student && st.meIn(h) != null) ReviewDueCard(h: h, number: st.myNumber),
      if (teacher) AbsentCard(h: h),
      HalaqaTools(h: h),
      if (staff && h.openRequests > 0)
        GroupCard(title: 'طلبات القبول', children: [
          for (final r in h.requests.where((r) => r['state'] == null))
            ListTile(
              leading: const Icon(Sf.how_to_reg_rounded, color: kGoldDeep),
              title: Text('${r['m']}'),
              subtitle: Text('${r['paid'] == true ? tr('دفعت الاشتراك') : tr('لم تدفع')} • ${agoText((r['t'] as num).toInt())}', style: const TextStyle(fontSize: 12.5)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: tr('تواصل'),
                    icon: const Icon(Sf.call_outlined),
                    onPressed: () => showSoon(context, title: tr('التواصل للتحقق'))),
                IconButton(
                    tooltip: tr('رفض'),
                    icon: const Icon(Sf.close_rounded, color: _red),
                    onPressed: () {
                      r['state'] = 'no';
                      _save();
                    }),
                IconButton(
                    tooltip: tr('قبول'),
                    icon: const Icon(Sf.check_circle_rounded, color: kEmerald),
                    onPressed: () {
                      r['state'] = 'ok';
                      final n = st.newNumber();
                      h.members.add(Member.make(n, '${r['m']}', paid: r['paid'] == true));
                      _save();
                      toast(context, '${tr('قُبلت، ورقمها')} $n');
                    }),
              ]),
            ),
        ]),
      if (h.anns.isNotEmpty)
        GroupCard(title: 'إعلانات', children: [
          for (final a in h.anns.reversed.take(3))
            ListTile(
              leading: const Icon(Sf.campaign_rounded, color: kGoldDeep),
              title: Text('${a['x']}', style: const TextStyle(height: 1.6)),
              subtitle: Text(agoText((a['t'] as num).toInt()), style: const TextStyle(fontSize: 12)),
            ),
        ]),
      if (shown.isNotEmpty)
        GroupCard(title: teacher ? 'ملاحظات أُرسلت للطلاب' : 'ملاحظات الشيخ على تسميعي', children: [
          for (final r in shown.reversed.take(10))
            ListTile(
              leading: const Icon(Sf.assignment_turned_in_rounded, color: kEmerald),
              title: Text(
                  '${tr('صفحة')} ${ar((r['page'] as num).toInt())} • ${ar((r['items'] as List).length)} ${tr('ملاحظة')}${r['toName'] != null && teacher ? ' • ${r['toName']}' : ''}'),
              subtitle: Text((r['items'] as List).map((e) => (e as Map)['w']).join(' ، '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: quranFont(), fontSize: 16, color: Colors.red.shade700)),
              onTap: () => showReport(context, r),
            ),
        ]),
    ]);
  }

  // ───────────────────────── المنتدى ─────────────────────────

  bool _sees(Map<String, dynamic> c) {
    final to = c['to'];
    if (to != null && !teacher && to != st.myNumber && c['n'] != st.myNumber) return false;
    if (c['r'] == 'student' && st.isBlocked('${c['n']}')) return false;
    return true;
  }

  bool _isMine(Map<String, dynamic> c) => switch (role) {
        Role.sheikh => c['n'] == 'sheikh',
        Role.mod => c['n'] == 'mod',
        _ => c['n'] == st.myNumber,
      };

  void _sendText() {
    final t = _msg.text.trim();
    if (t.isEmpty) return;
    final me = st.meIn(h);
    if (role == Role.student && me != null && me.muted) {
      toast(context, 'لا يمكنك الإرسال: أوقف المشرف رسائلك');
      return;
    }
    final w = st.waitFor(h);
    if (w > 0) {
      toast(context, 'لا يمكنك الإرسال الآن، انتظر ${gapText(w)}');
      return;
    }
    st.send(h, 't', t, to: _toSheikh ? 'sheikh' : null);
    _msg.clear();
    _toEnd();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  bool _mayVoice() {
    if (staff) return true;
    final me = st.meIn(h);
    if (!h.allowVoice || (me != null && (me.noVoice || me.muted))) {
      toast(context, 'ليس مسموحًا لك بإرسال الصوت في هذه المحفظة');
      return false;
    }
    final w = st.waitFor(h);
    if (w > 0) {
      toast(context, 'لا يمكنك الإرسال الآن، انتظر ${gapText(w)}');
      return false;
    }
    return true;
  }

  Future<void> _recToggle({bool cancel = false}) async {
    if (_recording) {
      _tick?.cancel();
      final secs = ((_now() - _recT) / 1000).round();
      String? p;
      try {
        if (cancel) {
          await _rec.cancel();
        } else {
          p = await _rec.stop();
        }
      } catch (_) {}
      setState(() => _recording = false);
      if (p != null && secs >= 1) {
        st.send(h, 'v', kIsWeb ? p : p.split('/').last, dur: secs, to: _toSheikh ? 'sheikh' : null);
        _toEnd();
      }
      return;
    }
    if (!_mayVoice()) return;
    try {
      if (!await _rec.hasPermission()) {
        if (mounted) toast(context, 'لا إذن للميكروفون');
        return;
      }
      var path = '';
      if (!kIsWeb) path = '${(await getApplicationDocumentsDirectory()).path}/mj_${_now()}.m4a';
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 16000, numChannels: 1), path: path);
      _recT = _now();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      setState(() => _recording = true);
    } catch (_) {
      if (mounted) toast(context, 'تعذّر بدء التسجيل');
    }
  }

  Future<void> _play(Map<String, dynamic> c) async {
    var p = '${c['x']}';
    if (!kIsWeb) p = Uri.file('${(await getApplicationDocumentsDirectory()).path}/$p').toString();
    AudioCtl.I.playUrl(p, '${c['m']}', tr('رسالة صوتية'));
  }

  void _photo() {
    if (!staff) {
      final me = st.meIn(h);
      if (!h.allowPhoto || (me != null && (me.noPhoto || me.muted))) {
        toast(context, 'ليس مسموحًا لك بإرسال الصور في هذه المحفظة');
        return;
      }
    }
    showSoon(context, title: tr('إرسال الصور'));
  }

  void _msgMenu(Map<String, dynamic> c) {
    final mine = _isMine(c);
    final fromStudent = c['r'] == 'student';
    final target = fromStudent ? h.member('${c['n']}') : null;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!mine)
            ListTile(
                leading: const Icon(Sf.flag_outlined, color: _red),
                title: Text(tr('إبلاغ عن الرسالة')),
                onTap: () {
                  Navigator.pop(ctx);
                  _report('${c['n']}', '${c['m']}', msg: c['k'] == 't' ? '${c['x']}' : tr('رسالة صوتية'));
                }),
          if (!mine && fromStudent)
            ListTile(
                leading: const Icon(Sf.block_rounded),
                title: Text('${tr('حظر')} ${c['m']}'),
                subtitle: Text(tr('لن ترى رسائله، وترفع الحظر من «حسابي»')),
                onTap: () {
                  Navigator.pop(ctx);
                  st.block('${c['n']}', '${c['m']}');
                  toast(context, 'تم الحظر');
                }),
          if (staff || mine)
            ListTile(
                leading: const Icon(Sf.delete_outline_rounded),
                title: Text(tr('حذف الرسالة')),
                onTap: () {
                  Navigator.pop(ctx);
                  h.chat.remove(c);
                  _save();
                }),
          if (staff && target != null) ...[
            ListTile(
                leading: Icon(target.muted ? Sf.volume_up_rounded : Sf.volume_off_rounded),
                title: Text(target.muted ? tr('السماح له بالكتابة') : tr('إيقاف رسائله')),
                onTap: () {
                  Navigator.pop(ctx);
                  target.muted = !target.muted;
                  _save();
                }),
            ListTile(
                leading: const Icon(Sf.ac_unit_rounded, color: _blue),
                title: Text(target.frozen ? tr('رفع التجميد') : tr('تجميد العضو')),
                onTap: () {
                  Navigator.pop(ctx);
                  target.frozen = !target.frozen;
                  _save();
                }),
          ],
        ]),
      ),
    );
  }

  Future<void> _report(String about, String name, {String? msg}) async {
    final why = await askText(context, 'سبب البلاغ', hint: tr('اكتب ما حدث باختصار'), lines: 3, ok: 'إرسال');
    if (why == null || !mounted) return;
    st.flag(h, about, name, why, msg: msg);
    toast(context, 'وصل بلاغك إلى المشرف');
  }

  Widget _bubble(Map<String, dynamic> c) {
    final cs = Theme.of(context).colorScheme;
    final mine = _isMine(c);
    final kind = '${c['k']}';
    final ann = kind == 'a';
    final t = DateTime.fromMillisecondsSinceEpoch((c['t'] as num).toInt());
    final Widget body = switch (kind) {
      'v' => InkWell(
          onTap: () => _play(c),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Sf.play_circle_fill_rounded, color: kEmerald, size: 34),
            const SizedBox(width: 8),
            Text('${tr('رسالة صوتية')} • ${ar((c['dur'] as num?)?.toInt() ?? 0)} ${tr('ث')}'),
          ]),
        ),
      _ => Text('${c['x']}', style: const TextStyle(height: 1.6)),
    };
    return Align(
      alignment: ann ? Alignment.center : (mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd),
      child: GestureDetector(
        onLongPress: () => _msgMenu(c),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: const BoxConstraints(maxWidth: 320),
          decoration: BoxDecoration(
            color: ann ? kGold.withValues(alpha: 0.16) : (mine ? kEmerald.withValues(alpha: 0.14) : cs.surface),
            borderRadius: BorderRadius.circular(16),
            border: c['to'] != null ? Border.all(color: kGold.withValues(alpha: 0.6)) : null,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (ann) const Padding(padding: EdgeInsetsDirectional.only(end: 4), child: Icon(Sf.campaign_rounded, size: 15, color: kGoldDeep)),
              Flexible(child: Text('${c['m']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: kGoldDeep, fontWeight: FontWeight.w700))),
              RoleBadge('${c['r']}', women: h.women),
              if (c['to'] != null) const Tag('خاصة', kGoldDeep),
            ]),
            const SizedBox(height: 2),
            body,
            Text('${ar(t.hour)}:${t.minute < 10 ? '0' : ''}${ar(t.minute)}', style: TextStyle(fontSize: 10, color: cs.onSurface.withValues(alpha: 0.5))),
          ]),
        ),
      ),
    );
  }

  Widget _chat() {
    final list = h.chat.where(_sees).toList();
    final secs = ((_now() - _recT) / 1000).floor();
    return Column(children: [
      if (_toSheikh)
        Container(
            width: double.infinity,
            color: kGold.withValues(alpha: 0.2),
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(tr('تكتب الآن للشيخ وحده • سجّل وِردك بصوتك وأرسله'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
      if (teacher && h.gap > 0)
        Container(
            width: double.infinity,
            color: kGold.withValues(alpha: 0.12),
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text('${tr('فاصل بين رسائل الطالب')}: ${gapText(h.gap)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
      Expanded(
        child: list.isEmpty
            ? Center(child: Text(tr('لا رسائل بعد.')))
            : ListView.builder(controller: _scroll, padding: const EdgeInsets.all(14), itemCount: list.length, itemBuilder: (_, i) => _bubble(list[i])),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
          child: _recording
              ? Row(children: [
                  IconButton(tooltip: tr('إلغاء'), icon: const Icon(Sf.delete_outline_rounded, color: _red), onPressed: () => _recToggle(cancel: true)),
                  const Icon(Sf.fiber_manual_record_rounded, color: _red, size: 16),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${tr('جارٍ التسجيل')} • ${ar(secs ~/ 60)}:${secs % 60 < 10 ? '0' : ''}${ar(secs % 60)}')),
                  IconButton.filled(onPressed: _recToggle, icon: const Icon(Sf.send_rounded)),
                ])
              : Row(children: [
                  if (role == Role.student)
                    IconButton(
                        tooltip: tr('للشيخ وحده'),
                        icon: Icon(_toSheikh ? Sf.lock_rounded : Sf.lock_open_rounded, color: _toSheikh ? kGoldDeep : null),
                        onPressed: () {
                          setState(() => _toSheikh = !_toSheikh);
                          toast(context, _toSheikh ? 'رسالتك القادمة تصل إلى الشيخ وحده' : 'رسالتك القادمة يراها الجميع');
                        }),
                  IconButton(tooltip: tr('صورة'), icon: const Icon(Sf.image_outlined), onPressed: _photo),
                  Expanded(
                    child: TextField(
                      controller: _msg,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: tr('اكتب رسالة…'),
                        filled: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  IconButton(tooltip: tr('تسجيل صوتي'), icon: const Icon(Sf.mic_none_rounded), onPressed: _recToggle),
                  IconButton.filled(onPressed: _sendText, icon: const Icon(Sf.send_rounded)),
                ]),
        ),
      ),
    ]);
  }

  // ───────────────────────── الأعضاء ─────────────────────────

  Future<void> _addMember() async {
    if (h.members.length >= h.capacity) {
      toast(context, 'لا مكان: اكتمل العدد');
      return;
    }
    final numb = await askText(context, 'رقم العضو (سبعة أرقام)', hint: '0000000', type: TextInputType.number, ok: 'التالي');
    if (numb == null || !mounted) return;
    if (numb.length != 7 || int.tryParse(numb) == null) {
      toast(context, 'الرقم يجب أن يكون سبعة أرقام');
      return;
    }
    if (h.member(numb) != null) {
      toast(context, 'ليس جديدًا: هذا الرقم في المحفظة من قبل');
      return;
    }
    final name = await askText(context, 'اسم العضو');
    if (name == null) return;
    h.members.add(Member.make(numb, name.isEmpty ? roleName(Role.student, woman: h.women) : name, free: role == Role.dev, paid: role != Role.dev));
    _save();
  }

  void _memberMenu(Member m) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(m.number)),
          if (staff) ...[
            SwitchListTile(
                value: m.muted,
                title: Text(tr('إيقاف رسائله')),
                onChanged: (v) {
                  m.muted = v;
                  _save();
                  Navigator.pop(ctx);
                }),
            SwitchListTile(
                value: m.frozen,
                title: Text(tr('تجميد العضو')),
                subtitle: Text(tr('لا يدخل المحفظة حتى يُرفع التجميد')),
                onChanged: (v) {
                  m.frozen = v;
                  _save();
                  Navigator.pop(ctx);
                }),
            ListTile(
                leading: const Icon(Sf.person_remove_alt_1_outlined, color: _red),
                title: Text(tr('إخراجه من المحفظة')),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (await askSure(context, 'إخراج العضو؟', body: m.name)) {
                    h.members.remove(m);
                    _save();
                  }
                }),
          ] else ...[
            ListTile(
                leading: const Icon(Sf.flag_outlined, color: _red),
                title: Text(tr('إبلاغ عن العضو')),
                onTap: () {
                  Navigator.pop(ctx);
                  _report(m.number, m.name);
                }),
            ListTile(
                leading: const Icon(Sf.block_rounded),
                title: Text(st.isBlocked(m.number) ? tr('رفع الحظر') : tr('حظر')),
                onTap: () {
                  Navigator.pop(ctx);
                  st.isBlocked(m.number) ? st.unblock(m.number) : st.block(m.number, m.name);
                }),
          ],
        ]),
      ),
    );
  }

  Widget _members() {
    final list = [...h.members]..sort((a, b) => (b.isNew ? 1 : 0) - (a.isNew ? 1 : 0));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
      if (teacher)
        FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _addMember,
            icon: const Icon(Sf.person_add_alt_1_rounded),
            label: Text(role == Role.dev ? tr('إضافة عضو برقمه (مجانًا)') : tr('إضافة عضو برقمه'))),
      const SizedBox(height: 8),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(tr('لا أعضاء بعد.'), textAlign: TextAlign.center)),
      for (final m in list)
        if (m.number != st.myNumber || staff)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: CircleAvatar(backgroundColor: kEmerald.withValues(alpha: 0.12), child: const Icon(Sf.person_rounded, color: kEmerald)),
              title: Row(children: [
                Flexible(child: Text(m.name, overflow: TextOverflow.ellipsis)),
                if (staff && m.isNew) Tag(h.women ? 'جديدة' : 'جديد', kEmerald),
                if (m.hafiz) const Tag('حافظ', kGoldDeep),
                if (m.reviewer) const Tag('مراجِع', _blue),
                if (h.kids && m.stars > 0) Tag('${ar(m.stars)} ${tr('نجمة')}', kGoldDeep),
                if (staff && m.regular) const Tag('مداوم', Color(0xFFE65100)),
                if (h.live && h.present.containsKey(m.number)) const Tag('متصل', _blue),
              ]),
              subtitle: staff
                  ? Text(
                      '${m.number} • ${tr('حضر')} ${ar(m.week)}/7${m.muted ? ' • ${tr('موقوف')}' : ''}${m.frozen ? ' • ${tr('مجمَّد')}' : ''}${m.free ? ' • ${tr('مجانًا')}' : ''}',
                      style: const TextStyle(fontSize: 12.5))
                  : null,
              trailing: const FwdIcon(),
              onTap: () => teacher ? _go(StudentScreen(h: h, m: m)) : (m.reviewer && role == Role.student ? showReviewCall(context, h, m) : _memberMenu(m)),
              onLongPress: () => _memberMenu(m),
            ),
          ),
    ]);
  }

  // ───────────────────────── المواعيد والإعلانات ─────────────────────────

  Widget _times() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
      for (var i = 0; i < h.times.length; i++)
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const IconSquare(Sf.notifications_active_rounded, kGoldDeep),
            title: Text(h.times[i]),
            trailing: teacher
                ? IconButton(
                    icon: const Icon(Sf.delete_outline_rounded),
                    onPressed: () {
                      final gone = h.times.removeAt(i);
                      h.clock.removeWhere((c) => c['x'] == gone);
                      syncMajlisReminders();
                      _save();
                    })
                : null,
          ),
        ),
      if (h.times.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(tr('لم يُحدَّد موعد'), textAlign: TextAlign.center)),
      if (teacher) ...[
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () async {
            final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 6, minute: 0));
            if (t == null || !mounted) return;
            final d = await askText(context, 'أيام الموعد', hint: tr('مثال: كل يوم، أو السبت والثلاثاء'));
            if (d == null || !mounted) return;
            final s = '${d.isEmpty ? tr('كل يوم') : d} • ${t.format(context)}';
            h.times.add(s);
            h.clock.add({'h': t.hour, 'm': t.minute, 'x': s});
            syncMajlisReminders();
            st.send(h, 'a', '${tr('موعد جديد')}: $s');
          },
          icon: const Icon(Sf.add_alarm_rounded),
          label: Text(tr('إضافة موعد')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final x = await askText(context, 'إعلان للمحفظة', lines: 4, ok: 'نشر');
            if (x == null || x.isEmpty) return;
            h.anns.add({'t': _now(), 'x': x});
            st.send(h, 'a', x);
          },
          icon: const Icon(Sf.campaign_outlined),
          label: Text(tr('نشر إعلان')),
        ),
        const SizedBox(height: 10),
        Text(tr('الموعد والإعلان يصلان إلى الأعضاء رسالةً في المنتدى، ويذكّر الجوال قبل الموعد بعشر دقائق.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
      ],
    ]);
  }

  // ───────────────────────── البلاغات والإعدادات ─────────────────────────

  void _flags() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
            Text(tr('البلاغات'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (h.flags.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(tr('لا بلاغات.'), textAlign: TextAlign.center)),
            for (final f in h.flags.reversed)
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${tr('على')}: ${f['aboutName']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      if (f['done'] == true) const Tag('أُغلق', kEmerald),
                    ]),
                    Text('${tr('المبلِّغ')}: ${f['fromName']} • ${agoText((f['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('${f['why']}', style: const TextStyle(height: 1.6)),
                    if (f['msg'] != null) Text('«${f['msg']}»', style: const TextStyle(fontSize: 12.5, color: kGoldDeep)),
                    if (f['done'] != true)
                      Wrap(spacing: 6, children: [
                        for (final a in const [('إيقاف رسائله', 'mute'), ('تجميد', 'freeze'), ('إخراج', 'out'), ('إغلاق', 'done')])
                          ActionChip(
                              label: Text(tr(a.$1)),
                              onPressed: () {
                                final m = h.member('${f['about']}');
                                if (m != null) {
                                  if (a.$2 == 'mute') m.muted = true;
                                  if (a.$2 == 'freeze') m.frozen = true;
                                  if (a.$2 == 'out') h.members.remove(m);
                                }
                                f['done'] = true;
                                _save();
                                setS(() {});
                              }),
                      ]),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  void _settings() {
    final isDev = role == Role.dev;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void up(VoidCallback f) {
            f();
            _save();
            setS(() {});
          }

          Future<void> edit(String title, String cur, void Function(String) set) async {
            final v = await askText(context, title, initial: cur);
            if (v != null && v.isNotEmpty) up(() => set(v));
          }

          return SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 20), children: [
              Text(tr('إعدادات المحفظة'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
              GroupCard(children: [
                GroupTile(icon: Sf.edit_outlined, color: kEmerald, title: tr('اسم المحفظة'), subtitle: h.name, onTap: () => edit('اسم المحفظة', h.name, (v) => h.name = v)),
                if (isDev) GroupTile(icon: Sf.person_rounded, color: kGoldDeep, title: tr('الشيخ'), subtitle: h.sheikh, onTap: () => edit('اسم الشيخ أو المعلّمة', h.sheikh, (v) => h.sheikh = v)),
                if (isDev)
                  GroupTile(
                      icon: Sf.shield_outlined,
                      color: _blue,
                      title: tr('مشرف الرسائل'),
                      subtitle: h.mod.isEmpty ? tr('لم يُعيَّن') : h.mod,
                      onTap: () => edit('اسم المشرف', h.mod, (v) => h.mod = v)),
                GroupTile(
                    icon: Sf.groups_rounded,
                    color: _blue,
                    title: tr('عدد المقاعد'),
                    subtitle: ar(h.capacity),
                    onTap: () async {
                      final v = int.tryParse(await askText(context, 'عدد المقاعد', initial: '${h.capacity}', type: TextInputType.number) ?? '');
                      if (v != null && v > 0) up(() => h.capacity = v);
                    }),
              ]),
              if (isDev)
                GroupCard(title: 'صلاحيات يعطيها المطوّر', children: [
                  SwitchListTile(
                      value: h.pm,
                      title: Text(tr('يراسل طلابه على الخاص')),
                      subtitle: Text(st.pmLocked ? tr('الخاص مقفل الآن على جميع الشيوخ') : tr('إذا أُغلق كتب لهم في المنتدى فقط'), style: const TextStyle(fontSize: 12.5)),
                      onChanged: (v) => up(() => h.pm = v)),
                  SwitchListTile(
                      value: h.publicOnce,
                      title: Text(tr('درس عام واحد لجميع المحافظ')),
                      subtitle: Text(tr('تنتهي الصلاحية وحدها بعد أن يلقي الدرس'), style: const TextStyle(fontSize: 12.5)),
                      onChanged: (v) => up(() => h.publicOnce = v)),
                  SwitchListTile(
                      value: h.kids,
                      title: Text(tr('محفظة أطفال')),
                      subtitle: Text(tr('نجوم ومكافآت، وتقرير يتابعه وليّ الأمر'), style: const TextStyle(fontSize: 12.5)),
                      onChanged: (v) => up(() => h.kids = v)),
                ]),
              GroupCard(title: 'مراجعة الطلاب بعضهم على بعض', children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('مدة اتصال المراجعة'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Pills<int>(values: const [5, 10, 15, 30], selected: h.reviewMins, label: (v) => '${ar(v)} ${tr('دقيقة')}', onChanged: (v) => up(() => h.reviewMins = v)),
                  ]),
                ),
              ]),
              GroupCard(title: 'المنتدى', children: [
                SwitchListTile(value: h.allowVoice, title: Text(tr('السماح للجميع بالرسائل الصوتية')), onChanged: (v) => up(() => h.allowVoice = v)),
                SwitchListTile(value: h.allowPhoto, title: Text(tr('السماح للجميع بإرسال الصور')), onChanged: (v) => up(() => h.allowPhoto = v)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('فاصل بين رسائل الطالب'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Pills<int>(values: const [0, 30, 60, 300, 3600, 86400], selected: h.gap, label: (v) => v == 86400 ? tr('رسالة في اليوم') : tr(gapText(v)), onChanged: (v) => up(() => h.gap = v)),
                  ]),
                ),
              ]),
              if (isDev)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: _red),
                      onPressed: () async {
                        if (await askSure(context, 'حذف المحفظة؟', body: h.name, ok: 'حذف')) {
                          st.remove(h);
                          if (!mounted) return;
                          Navigator.of(context)
                            ..pop()
                            ..pop();
                        }
                      },
                      icon: const Icon(Sf.delete_outline_rounded),
                      label: Text(tr('حذف المحفظة'))),
                ),
            ]),
          );
        },
      ),
    );
  }
}

/// The sheikh's page on one student: his level, what he memorized, and private notes no one else sees.
class StudentScreen extends StatefulWidget {
  final Halaqa h;
  final Member m;
  const StudentScreen({super.key, required this.h, required this.m});
  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  Halaqa get h => widget.h;
  Member get m => widget.m;
  MajlisStore get st => MajlisStore.I;

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    if (!m.seen) {
      m.seen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => st.save());
    }
  }

  void up(VoidCallback f) {
    f();
    st.save();
    setState(() {});
  }

  Future<void> _text(String title, String cur, void Function(String) set, {String hint = ''}) async {
    final v = await askText(context, title, initial: cur, hint: hint, lines: 3);
    if (v != null) up(() => set(v));
  }

  Future<void> _note() async {
    var kind = 'weak';
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => GlassDialog(
          title: Text(tr('ملاحظة خاصة')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Pills<String>(
                values: const ['weak', 'err', 'note'],
                selected: kind,
                label: (v) => tr(v == 'weak' ? 'ضعف' : (v == 'err' ? 'خطأ' : 'ملاحظة')),
                onChanged: (v) => setD(() => kind = v)),
            const SizedBox(height: 10),
            TextField(controller: c, autofocus: true, maxLines: 3, minLines: 1, decoration: InputDecoration(hintText: tr('مثال: ضعيف في سورة الفاتحة، أو أخطأ في آية كذا'))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ'))),
          ],
        ),
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) up(() => m.notes.add({'t': _now(), 'k': kind, 'x': c.text.trim()}));
  }

  void _cheer() {
    const ready = ['بارك الله فيك، تسميعك اليوم متقن.', 'أحسنت، واصل على هذا.', 'ما شاء الله، تقدّمك واضح.', 'راجع ما نبّهتك عليه، وأنت على خير.'];
    if (!st.mayPm(h)) {
      toast(context, 'لا يمكن: المراسلة الخاصة مقفلة، اكتب له في المنتدى');
      return;
    }
    void send(String x) {
      st.send(h, 't', x, to: m.number);
      toast(context, 'أُرسلت إليه رسالة خاصة');
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final x in ready)
            ListTile(
                leading: const Icon(Sf.emoji_events_outlined, color: kGoldDeep),
                title: Text(tr(x)),
                onTap: () {
                  Navigator.pop(ctx);
                  send(tr(x));
                }),
          ListTile(
              leading: const Icon(Sf.edit_outlined),
              title: Text(tr('اكتب رسالة')),
              onTap: () async {
                Navigator.pop(ctx);
                final v = await askText(context, 'رسالة خاصة إلى ${m.name}', lines: 4, ok: 'إرسال');
                if (v != null && v.isNotEmpty && mounted) send(v);
              }),
        ]),
      ),
    );
  }

  Widget _level(String title, int cur, void Function(int) set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Pills<int>(values: const [0, 1, 2, 3, 4], selected: cur, label: (v) => tr(_levels[v]), onChanged: (v) => up(() => set(v))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final isDev = st.roleIn(h) == Role.dev;
    final now = DateTime.now();
    final days = m.days.toSet();
    final mine = h.reports.where((r) => r['to'] == m.number).toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(m.name), actions: [
        BarIcon(tooltip: tr('تشجيع ورسالة خاصة'), icon: const Icon(Sf.emoji_events_outlined), onPressed: _cheer),
      ]),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 24, backgroundColor: kEmerald.withValues(alpha: 0.12), child: const Icon(Sf.person_rounded, color: kEmerald, size: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(m.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
                      if (m.hafiz) const Tag('حافظ', kGoldDeep),
                      if (m.regular) const Tag('مداوم', Color(0xFFE65100)),
                      if (m.reviewer) const Tag('مراجِع', _blue),
                    ]),
                    Text('${tr('رقم')} ${m.number} • ${tr('انضم')} ${dateText(m.joined)}', style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
                if (m.grade >= 0)
                  Column(children: [
                    Text(ar(m.grade), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: kEmerald)),
                    Text(tr('الدرجة'), style: const TextStyle(fontSize: 11)),
                  ]),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (var i = 6; i >= 0; i--)
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: days.contains(dayStamp(now.subtract(Duration(days: i)))) ? kEmerald : kEmerald.withValues(alpha: 0.1), shape: BoxShape.circle),
                    child: Text(ar(now.subtract(Duration(days: i)).day),
                        style: TextStyle(fontSize: 11.5, color: days.contains(dayStamp(now.subtract(Duration(days: i)))) ? Colors.white : null)),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('${tr('حضر')} ${ar(m.week)} ${tr('من آخر سبعة أيام')} • ${ar(m.minutes)} ${tr('دقيقة في الحلقات')}', style: const TextStyle(fontSize: 12.5)),
            ]),
          ),
        ),
        GroupCard(title: 'خريطة حفظه', children: [JuzMap(m: m, onChanged: () => up(() {}))]),
        GroupCard(title: 'المتابعة والاختبار', children: [
          GroupTile(
              icon: Sf.local_fire_department_outlined,
              color: const Color(0xFFE65100),
              title: tr('أيام متتالية'),
              subtitle: '${ar(m.streak)} ${tr('يوم')} • ${tr('غائب منذ')} ${ar(m.absent)} ${tr('يوم')}',
              trailing: const SizedBox.shrink()),
          GroupTile(
              icon: Sf.style_outlined,
              color: kEmerald,
              title: tr('بطاقاته اليومية'),
              subtitle: tr('ما سمّعه كل يوم وأخطاؤه وكلمة الشيخ'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CardsScreen(h: h, number: m.number, name: m.name)))),
          GroupTile(
              icon: Sf.fact_check_outlined,
              color: kGoldDeep,
              title: tr('اختبار'),
              subtitle: m.tests.isEmpty ? tr('عشر آيات عشوائية من حفظه') : '${tr('آخر اختبار')}: ${ar((m.tests.last['grade'] as num).toInt())} • ${dateText((m.tests.last['t'] as num).toInt())}',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TestScreen(h: h, m: m))).then((_) {
                    if (mounted) setState(() {});
                  })),
          GroupTile(
              icon: Sf.compare_arrows_rounded,
              color: kGoldDeep,
              title: tr('اختبار المتشابهات'),
              subtitle: tr('آيات تتشابه بداياتها'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TestScreen(h: h, m: m, alike: true))).then((_) {
                    if (mounted) setState(() {});
                  })),
          SwitchListTile(
              value: m.reviewer,
              title: Text(tr('مراجِع يسمّع لزملائه'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('يتصل به الطلاب للمراجعة، والاتصال مسجَّل'), style: const TextStyle(fontSize: 12.5)),
              onChanged: (v) => up(() => m.reviewer = v)),
          if (h.kids)
            ListTile(
              leading: const Icon(Sf.stars_rounded, color: kGold),
              title: Text('${tr('نجومه')}: ${ar(m.stars)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Sf.remove_circle_outline_rounded), onPressed: m.stars > 0 ? () => up(() => m.stars = m.stars - 1) : null),
                IconButton(icon: const Icon(Sf.add_circle_rounded, color: kEmerald), onPressed: () => up(() => m.stars = m.stars + 1)),
              ]),
            ),
        ]),
        GroupCard(title: 'التقييم', children: [
          GroupTile(
              icon: Sf.grade_outlined,
              color: kGoldDeep,
              title: tr('الدرجة'),
              subtitle: m.grade < 0 ? tr('لم تُعطَ') : '${ar(m.grade)} ${tr('من')} ${ar(100)}',
              onTap: () async {
                final v = int.tryParse(await askText(context, 'الدرجة من 100', type: TextInputType.number, initial: m.grade < 0 ? '' : '${m.grade}') ?? '');
                if (v != null && v >= 0 && v <= 100) up(() => m.grade = v);
              }),
          SwitchListTile(
              value: m.hafiz,
              secondary: const IconSquare(Sf.workspace_premium_outlined, kGoldDeep),
              title: Text(tr('حافظ'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              onChanged: (v) => up(() => m.hafiz = v)),
          GroupTile(
              icon: Sf.menu_book_outlined,
              color: kEmerald,
              title: tr('حفظ من … إلى …'),
              subtitle: m.memorized.isEmpty ? tr('لم يُكتب') : m.memorized,
              onTap: () => _text('ما حفظه', m.memorized, (v) => m.memorized = v, hint: tr('مثال: من الفاتحة إلى آل عمران'))),
          GroupTile(
              icon: Sf.playlist_remove_rounded,
              color: _red,
              title: tr('ما ينقصه'),
              subtitle: m.lacking.isEmpty ? tr('لم يُكتب') : m.lacking,
              onTap: () => _text('الآيات والسور التي تنقصه', m.lacking, (v) => m.lacking = v)),
          _level('الإتقان', m.mastery, (v) => m.mastery = v),
          _level('التجويد', m.tajweed, (v) => m.tajweed = v),
          GroupTile(
              icon: Sf.record_voice_over_outlined,
              color: _blue,
              title: tr('القراءات'),
              subtitle: m.qiraat.isEmpty ? tr('حفص عن عاصم') : m.qiraat,
              onTap: () => _text('القراءات التي يقرأ بها', m.qiraat, (v) => m.qiraat = v)),
        ]),
        GroupCard(title: 'ملاحظات خاصة (لا يراها غير الشيخ)', children: [
          if (m.notes.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('لا ملاحظات بعد.'), textAlign: TextAlign.center)),
          for (final n in m.notes.reversed)
            ListTile(
              leading: Icon(n['k'] == 'note' ? Sf.sticky_note_2_outlined : Sf.error_outline_rounded, color: n['k'] == 'note' ? kGoldDeep : _red),
              title: Text('${n['x']}', style: const TextStyle(height: 1.6)),
              subtitle: Text('${tr(n['k'] == 'weak' ? 'ضعف' : (n['k'] == 'err' ? 'خطأ' : 'ملاحظة'))} • ${dateText((n['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
              trailing: IconButton(icon: const Icon(Sf.close_rounded, size: 18), onPressed: () => up(() => m.notes.remove(n))),
            ),
          ListTile(leading: const Icon(Sf.add_rounded, color: kEmerald), title: Text(tr('أضف ملاحظة أو ضعفًا أو خطأ')), onTap: _note),
        ]),
        if (mine.isNotEmpty)
          GroupCard(title: 'صفحات سمّعها', children: [
            for (final r in mine.reversed.take(10))
              ListTile(
                leading: const Icon(Sf.assignment_turned_in_rounded, color: kEmerald),
                title: Text('${tr('صفحة')} ${ar((r['page'] as num).toInt())} • ${ar((r['items'] as List).length)} ${tr('ملاحظة')}'),
                subtitle: Text(dateText((r['t'] as num).toInt()), style: const TextStyle(fontSize: 12)),
                onTap: () => showReport(context, r),
              ),
          ]),
        StudentTools(h: h, m: m),
        GroupCard(title: 'الصلاحيات', children: [
          SwitchListTile(value: !m.muted, title: Text(tr('يكتب في المنتدى')), onChanged: (v) => up(() => m.muted = !v)),
          SwitchListTile(value: !m.noVoice, title: Text(tr('يرسل تسجيلًا صوتيًّا')), onChanged: (v) => up(() => m.noVoice = !v)),
          SwitchListTile(value: !m.noPhoto, title: Text(tr('يرسل صورًا')), onChanged: (v) => up(() => m.noPhoto = !v)),
          SwitchListTile(value: m.frozen, title: Text(tr('تجميد العضو')), subtitle: Text(tr('لا يدخل المحفظة حتى يُرفع التجميد')), onChanged: (v) => up(() => m.frozen = v)),
          if (isDev) SwitchListTile(value: m.free, title: Text(tr('دخول مجاني بلا اشتراك')), onChanged: (v) => up(() => m.free = v)),
          ListTile(
              leading: const Icon(Sf.person_remove_alt_1_outlined, color: _red),
              title: Text(tr('إخراجه من المحفظة')),
              onTap: () async {
                if (await askSure(context, 'إخراج العضو؟', body: m.name)) {
                  h.members.remove(m);
                  st.save();
                  if (mounted) Navigator.pop(context);
                }
              }),
        ]),
      ]),
    );
  }
}

void showReport(BuildContext context, Map<String, dynamic> r) {
  final items = (r['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text('${tr('ملاحظات الشيخ')} • ${tr('صفحة')} ${ar((r['page'] as num).toInt())}',
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        const SizedBox(height: 10),
        for (final it in items)
          ListTile(
            leading: const Icon(Sf.error_outline_rounded, color: Colors.red),
            title: Text('${it['w']}', style: TextStyle(fontFamily: quranFont(), fontSize: 20, color: Colors.red.shade700)),
            subtitle: Text('${it['ref']}${(it['note'] as String? ?? '').isEmpty ? '' : '\n${it['note']}'}'),
          ),
      ]),
    ),
  );
}

/// The live circle: the page opens for everyone, the sheikh marks the mistakes without interrupting,
/// a student raises his hand and is heard (voice only) once the sheikh allows him.
class LiveScreen extends StatefulWidget {
  final Halaqa h;
  const LiveScreen({super.key, required this.h});
  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  late int page = h.live ? h.livePage : UserStore.I.lastPage.clamp(1, 604);
  final Map<String, Map<String, dynamic>> marks = {};
  Member? reciter;
  Timer? _tick;

  Halaqa get h => widget.h;
  MajlisStore get st => MajlisStore.I;
  bool get teacher => st.isTeacher(h);
  bool get staff => st.isStaff(h);

  @override
  void initState() {
    super.initState();
    keepBarAway(context);
    if (h.live && !teacher) {
      h.present[st.myNumber] = _now();
      WidgetsBinding.instance.addPostFrameCallback((_) => st.save());
    }
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (!teacher && h.present.remove(st.myNumber) != null) {
      h.hands.remove(st.myNumber);
      Future.microtask(st.save);
    }
    super.dispose();
  }

  void _setPage(int p) {
    setState(() {
      page = p;
      marks.clear();
    });
    if (teacher && h.live) {
      h.livePage = p;
      st.save();
    }
  }

  Future<void> _tapWord(String key, LWord w) async {
    if (!teacher || w.end) return;
    if (marks.containsKey(key)) {
      setState(() => marks.remove(key));
      return;
    }
    final note = await askText(context, w.t, hint: tr('ملاحظة للطالب (اختياري): مثل خطأ في التشكيل'), ok: 'حدِّد الخطأ');
    if (note == null) return;
    setState(() => marks[key] = {'w': w.t, 'ref': QuranData.I.ayahs[w.g].ref, 'note': note});
  }

  Future<void> _send() async {
    final who = reciter;
    if (who == null) {
      toast(context, 'لا طالب محدَّد: اختر من يسمّع أولًا');
      _pickReciter();
      return;
    }
    final v = await askVerdict(context, h, who.name, marks.length);
    if (v == null || !mounted) return;
    final items = marks.values.toList();
    final r = {'page': page, 'items': items, 't': _now(), 'to': who.number, 'toName': who.name, 'verdict': v['verdict'], 'note': v['note'], 'public': v['public']};
    h.reports.add(r);
    who.attend(0);
    if (v['public'] == true && items.isNotEmpty) {
      st.send(h, 'a', '${tr('للفائدة، من أخطاء صفحة')} ${ar(page)}: ${items.map((e) => '${e['w']}${'${e['note']}'.isEmpty ? '' : ' (${e['note']})'}').join('، ')}');
    }
    final word = [if ('${v['verdict']}'.isNotEmpty) '${v['verdict']}', if ('${v['note']}'.isNotEmpty) '${v['note']}'].join(' • ');
    st.send(h, 't', '${tr('بطاقة اليوم')}: ${tr('صفحة')} ${ar(page)}، ${items.isEmpty ? tr('بلا أخطاء') : '${ar(items.length)} ${tr('موضع خطأ')}'}${word.isEmpty ? '' : '. $word'}', to: who.number);
    setState(marks.clear);
    toast(context, 'أُرسلت البطاقة إلى ${who.name}');
  }

  void _toggleLive() async {
    if (h.live) {
      if (!await askSure(context, 'إنهاء الحلقة؟')) return;
      h.endLive();
      st.save();
      if (mounted) Navigator.pop(context);
    } else {
      h.startLive(page);
      st.send(h, 'a', tr('بدأت الحلقة الآن'));
      setState(() {});
    }
  }

  String _nameOf(String n) => n == st.myNumber ? st.displayName(h) : (h.member(n)?.name ?? n);

  /// A name with the mark of a supporter beside it: his own account's here, and each member's
  /// once the members are tied to their accounts.
  Widget _named(String n) {
    final uid = n == st.myNumber ? Cloud.I.uid : '${h.member(n)?.d['uid'] ?? ''}';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: Text(_nameOf(n), maxLines: 1, overflow: TextOverflow.ellipsis)),
      if (uid.isNotEmpty) SupportBadge(uid: uid, size: 17),
    ]);
  }

  void _people() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        void up(VoidCallback f) {
          f();
          st.save();
          setS(() {});
          setState(() {});
        }

        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
            Text('${tr('المتصلون')} • ${ar(h.present.length)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (h.hands.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr('رفعوا أيديهم'), style: const TextStyle(fontWeight: FontWeight.w700, color: kGoldDeep))),
            for (final n in [...h.hands])
              ListTile(
                leading: const Icon(Sf.back_hand_rounded, color: kGoldDeep),
                title: _named(n),
                trailing: teacher
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: tr('رفض'), icon: const Icon(Sf.close_rounded, color: _red), onPressed: () => up(() => h.hands.remove(n))),
                        FilledButton(
                            onPressed: () => up(() {
                                  h.hands.remove(n);
                                  h.speaker = n;
                                  reciter = h.member(n);
                                }),
                            child: Text(tr('اسمح له'))),
                      ])
                    : null,
              ),
            const Divider(),
            if (h.present.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('لا أحد متصل الآن.'), textAlign: TextAlign.center)),
            for (final e in h.present.entries)
              ListTile(
                leading: Icon(h.speaker == e.key ? Sf.mic_rounded : Sf.headphones_rounded, color: h.speaker == e.key ? _red : kEmerald),
                title: _named(e.key),
                subtitle: Text('${tr('منضم منذ')} ${ar(((_now() - (e.value as num).toInt()) / 60000).floor())} ${tr('د')}${h.speaker == e.key ? ' • ${tr('يتكلم الآن')}' : ''}',
                    style: const TextStyle(fontSize: 12.5)),
                trailing: teacher && h.speaker == e.key ? TextButton(onPressed: () => up(() => h.speaker = ''), child: Text(tr('أسكته'))) : null,
              ),
            if (st.dev && h.live)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                    onPressed: () => up(() {
                          for (final m in h.members.take(4)) {
                            h.present.putIfAbsent(m.number, () => _now() - 60000 * (1 + h.present.length));
                          }
                          if (h.members.isNotEmpty && !h.hands.contains(h.members.first.number)) h.hands.add(h.members.first.number);
                        }),
                    icon: const Icon(Sf.science_outlined),
                    label: Text(tr('للمطوّر: جرّب بحضور الأعضاء ورفع يد'))),
              ),
          ]),
        );
      }),
    );
  }

  Future<void> _pickReciter() async {
    final m = await showModalBottomSheet<Member>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr('من يسمّع الآن؟'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
          for (final m in h.members) ListTile(leading: const Icon(Sf.person_rounded), title: Text(m.name), subtitle: Text(m.number), onTap: () => Navigator.pop(ctx, m)),
        ]),
      ),
    );
    if (m != null) setState(() => reciter = m);
  }

  Widget _chip(IconData i, String t, {Color? c, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ActionChip(
            avatar: Icon(i, size: 16, color: c ?? kEmerald),
            label: Text(t, style: const TextStyle(fontSize: 12.5)),
            onPressed: onTap,
            visualDensity: VisualDensity.compact),
      );

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    if (h.live && !teacher && page != h.livePage) page = h.livePage;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final mins = ((_now() - h.liveSince) / 60000).floor();
        final handUp = h.hands.contains(st.myNumber);
        final speaking = h.speaker == st.myNumber;
        return Scaffold(
        appBar: GlassAppBar(
          title: Text('${tr('حلقة')} ${h.name}'),
          actions: [
            BarIcon(tooltip: tr('البث الصوتي'), icon: const Icon(Sf.graphic_eq_rounded), onPressed: () => showSoon(context, title: tr('البث الصوتي المباشر'))),
            if (teacher) TextButton(onPressed: _toggleLive, child: Text(h.live ? tr('إنهاء') : tr('ابدأ البث'), style: TextStyle(color: h.live ? _red : kEmerald, fontWeight: FontWeight.w700))),
          ],
        ),
        body: Column(children: [
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              _chip(h.live ? Sf.podcasts_rounded : Sf.pause_circle_outline_rounded, h.live ? '${tr('مباشر')} • ${ar(mins)} ${tr('د')}' : tr('لم يبدأ البث'), c: h.live ? _red : null),
              _chip(Sf.headphones_rounded, '${ar(h.present.length)} ${tr('متصل')}', onTap: _people),
              if (h.hands.isNotEmpty) _chip(Sf.back_hand_rounded, '${ar(h.hands.length)} ${tr('يد مرفوعة')}', c: kGoldDeep, onTap: _people),
              if (h.speaker.isNotEmpty) _chip(Sf.mic_rounded, '${tr('يتكلم')}: ${_nameOf(h.speaker)}', c: _red, onTap: _people),
              if (teacher) _chip(Sf.person_search_rounded, reciter == null ? tr('من يسمّع؟') : '${tr('يسمّع')}: ${reciter!.name}', onTap: _pickReciter),
            ]),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              IconButton(onPressed: teacher && page > 1 ? () => _setPage(page - 1) : null, icon: const Icon(Sf.chevron_right_rounded)),
              Expanded(
                child: GestureDetector(
                  onTap: !teacher
                      ? null
                      : () async {
                          final n = int.tryParse(await askText(context, 'افتح صفحة', hint: tr('رقم الصفحة من 1 إلى 604'), type: TextInputType.number, ok: 'افتح') ?? '');
                          if (n != null && n >= 1 && n <= 604) _setPage(n);
                        },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${tr('صفحة')} ${ar(page)} • ${tr('سورة')} ${surahName(q.surahOfPage(page))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(teacher ? tr('الصفحة مفتوحة أمام الجميع • اضغط على الكلمة لتحديد الخطأ') : tr('الصفحة التي فتحها الشيخ'), style: const TextStyle(fontSize: 11.5)),
                  ]),
                ),
              ),
              IconButton(onPressed: teacher && page < 604 ? () => _setPage(page + 1) : null, icon: const FwdIcon()),
            ]),
          ),
          Expanded(
            child: MushafLayout.I.ready
                ? MushafLinesPage(key: ValueKey('s$page'), page: page, showInfo: false, marks: marks.keys.toSet(), onWordTap: _tapWord, onLongPress: (_) {})
                : Center(child: Text(tr('صفحات المصحف غير متوفرة في هذه النسخة'))),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: teacher
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      onPressed: _send,
                      icon: const Icon(Sf.send_rounded),
                      label: Text('${tr('أنهِ التسميع وأرسل البطاقة')} (${ar(marks.length)})'))
                  : staff
                      ? OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: _people, icon: const Icon(Sf.groups_rounded), label: Text(tr('المتصلون')))
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50), backgroundColor: speaking ? _red : (handUp ? kGoldDeep : kEmerald)),
                          onPressed: speaking
                              ? null
                              : () {
                                  handUp ? h.hands.remove(st.myNumber) : h.hands.add(st.myNumber);
                                  st.save();
                                },
                          icon: Icon(speaking ? Sf.mic_rounded : Sf.back_hand_rounded),
                          label: Text(speaking ? tr('أنت تتكلم الآن • صوت فقط') : (handUp ? tr('يدك مرفوعة • اضغط لإنزالها') : tr('ارفع يدك')))),
            ),
          ),
        ]),
      );
      },
    );
  }
}
