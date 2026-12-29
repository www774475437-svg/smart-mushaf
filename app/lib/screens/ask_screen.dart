import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/api.dart';
import '../services/auth.dart';
import '../services/push.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import '../widgets/common.dart';
import '../widgets/fatwa.dart';
import 'fatwa_screen.dart';
import 'login.dart';

/// زر «اسأل» في الشريط: سؤال جديد، وأسئلتي وأجوبتها.
class AskTab extends StatefulWidget {
  final ValueNotifier<int> part;
  const AskTab({super.key, required this.part});
  @override
  State<AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<AskTab> {
  @override
  Widget build(BuildContext context) => SafeArea(
      bottom: false,
      child: ListenableBuilder(
          listenable: Listenable.merge([widget.part, Auth.I]),
          builder: (context, _) => Column(children: [
                const SizedBox(height: 4),
                const PageHead(title: 'اسأل الشيخ'),
                Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: LensTabs(items: ['سؤال جديد', Auth.I.unseen > 0 ? 'أسئلتي (${Auth.I.unseen})' : 'أسئلتي'], selected: widget.part.value, onChanged: (i) => widget.part.value = i)),
                Expanded(child: widget.part.value == 0 ? AskForm(sent: () => widget.part.value = 1) : const MyQuestions()),
              ])));
}

class AskScreen extends StatelessWidget {
  final int sheikh;
  final Json? session;
  const AskScreen({super.key, this.sheikh = 0, this.session});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(session == null ? 'اسأل الشيخ' : '${session!['title']}')),
      body: AskForm(
          sheikh: sheikh,
          session: session,
          sent: () {
            Navigator.pop(context);
            pushPage(context, Scaffold(appBar: AppBar(title: const Text('أسئلتي')), body: const MyQuestions()));
          }));
}

class AskForm extends StatefulWidget {
  final int sheikh;
  final Json? session;
  final VoidCallback sent;
  const AskForm({super.key, this.sheikh = 0, this.session, required this.sent});
  @override
  State<AskForm> createState() => _AskFormState();
}

class _AskFormState extends State<AskForm> {
  final _t = TextEditingController(), _n = TextEditingController(), _c = TextEditingController();
  late int _sh = widget.sheikh;
  String _ch = '', _last = '';
  bool _private = false, _busy = false;
  List<Json> _near = [], _chapters = [], _sheikhs = [];
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      if (_t.text.isEmpty) _t.text = p.getString('askDraft') ?? '';
      _n.text = p.getString('askName') ?? '';
      _c.text = p.getString('askCountry') ?? '';
    });
    Api.I.open('/chapters').then((j) => mounted ? setState(() => _chapters = rows(j['items'])) : null, onError: (_) {});
    Api.I.open('/sheikhs').then((j) => mounted ? setState(() => _sheikhs = rows(j['items'])) : null, onError: (_) {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_t, _n, _c]) {
      c.dispose();
    }
    super.dispose();
  }

  void _typed(String v) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), () async {
      (await SharedPreferences.getInstance()).setString('askDraft', v);
      final q = v.trim();
      if (q.length < 12) return mounted ? setState(() => _near = []) : null;
      if (q == _last) return;
      _last = q;
      try {
        final j = await Api.I.open('/similar', {'q': q.length > 400 ? q.substring(0, 400) : q});
        if (mounted && _last == q) setState(() => _near = rows(j['items']));
      } catch (_) {}
    });
  }

  Future<void> _send() async {
    if (_t.text.trim().length < 10) return toast(context, 'اكتب سؤالك واضحًا', bad: true);
    FocusScope.of(context).unfocus();
    if (!await needLogin(context, 'سؤالك محفوظ في جهازك. سجّل دخولك ليُرسل ويصلك الجواب.') || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await Api.I.post('/questions', {'text': _t.text, 'name': _n.text, 'country': _c.text, 'chapter': _ch, 'sheikh': _sh, 'private': _private, if (widget.session != null) 'session': widget.session!['id']});
      final p = await SharedPreferences.getInstance();
      await p.remove('askDraft');
      await p.setString('askName', _n.text);
      await p.setString('askCountry', _c.text);
      unawaited(Push.I.start());
      if (!mounted) return;
      toast(context, 'وصل سؤالك، ورقمه ${r['id']}');
      _t.clear();
      _near = [];
      widget.sent();
    } catch (e) {
      if (mounted) toast(context, '$e', bad: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(context)), children: [
        Field('', _t, lines: 6, max: 4000, amiri: true, hint: 'اكتب المسألة واضحة، واذكر ما يؤثر في الجواب.', onChanged: _typed),
        if (_near.isNotEmpty)
          SoftCard(
              margin: const EdgeInsets.only(bottom: 16),
              tint: kAsk,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('قد يكون جوابك هنا', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                for (final f in _near)
                  InkWell(onTap: () => openFatwa(context, f['id'] as int), child: Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [NumTag(f['id']), const SizedBox(width: 10), Expanded(child: Text('${f['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.5)))]))),
              ])),
        if (widget.session == null && _sheikhs.isNotEmpty) Pick<int>('من تسأل؟', value: _sh, items: [(0, 'أي شيخ'), for (final s in _sheikhs) if (s['accepts'] == 1) (s['id'] as int, nameOf(s))], onChanged: (v) => setState(() => _sh = v)),
        if (_chapters.isNotEmpty) Pick<String>('الباب (إن عرفته)', value: _ch, items: chapterItems(_chapters, first: 'لا أعرف'), onChanged: (v) => setState(() => _ch = v)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Field('اسمك (اختياري)', _n, max: 60)), const SizedBox(width: 10), Expanded(child: Field('بلدك (اختياري)', _c, max: 40))]),
        Tick('لا تنشروا سؤالي', note: 'يصلك الجواب وحدك. وإن نُشر السؤال نُشر بلا اسمك.', value: _private, onChanged: (v) => setState(() => _private = v)),
        const SizedBox(height: 8),
        SoftButton(label: _busy ? 'يُرسل…' : 'أرسل السؤال', icon: CupertinoIcons.paperplane_fill, onTap: _busy ? null : _send),
      ]);
}

class MyQuestions extends StatefulWidget {
  const MyQuestions({super.key});
  @override
  State<MyQuestions> createState() => _MyQuestionsState();
}

class _MyQuestionsState extends State<MyQuestions> {
  final _k = GlobalKey<LoadedState>();
  Future<Json> _load() async {
    final j = await Api.I.get('/questions');
    final fresh = rows(j['items']).where((q) => q['state'] != 'new').toList();
    if (Auth.I.unseen > 0) {
      await Future.wait([for (final q in fresh.take(20)) Api.I.post('/questions/${q['id']}/seen').then((_) {}, onError: (_) {})]);
      unawaited(Auth.I.refresh());
    }
    return j;
  }

  Future<void> _more(Json q) async {
    final t = await askText(context, 'ما الذي تستوضح عنه؟', hint: 'لك استيضاح واحد عن كل جواب، ويصل إلى الشيخ نفسه', lines: 6);
    if (t == null || !mounted) return;
    try {
      await Api.I.post('/questions', {'text': t, 'parent': q['id'], 'private': q['private'] == 1});
      if (mounted) toast(context, 'وصل استيضاحك');
      await _k.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, '$e', bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Auth.I.signedIn) return ListView(padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(context)), children: const [LoginBox(why: 'سجّل دخولك لترى أسئلتك وأجوبتها.')]);
    return Loaded(
        key: _k,
        load: _load,
        builder: (context, j, reload) {
          final l = rows(j['items']);
          return RefreshIndicator.adaptive(
              onRefresh: reload,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
                if (l.isEmpty) const Padding(padding: EdgeInsets.only(top: 70), child: EmptyState(icon: CupertinoIcons.chat_bubble_text, text: 'لم تسأل بعد.')),
                for (final q in l)
                  SoftCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          _State('${q['state']}'),
                          const SizedBox(width: 10),
                          Expanded(child: Text('السؤال ${q['id']}، ${ago(q['at'] as num?)}${q['private'] == 1 ? '، خاص' : ''}', style: TextStyle(fontSize: 13, color: Pal.muted(context)))),
                          Builder(
                              builder: (c) => IconButton(
                                  tooltip: 'خيارات',
                                  icon: const Icon(CupertinoIcons.ellipsis, size: 20),
                                  onPressed: () async {
                                    if (!await confirm(context, 'حذف السؤال', 'يُحذف هذا السؤال وجوابه من حسابك.', yes: 'حذف', danger: true)) return;
                                    await Api.I.delete('/questions/${q['id']}').then((_) {}, onError: (_) {});
                                    await reload();
                                  })),
                        ]),
                        const SizedBox(height: 6),
                        RichAnswer('${q['text']}', size: 19),
                        if ('${q['answer']}'.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(q['state'] == 'declined' ? 'رسالة من المشايخ' : 'جواب ${q['answered']}', style: TextStyle(fontWeight: FontWeight.w700, color: Pal.accent(context))),
                          const SizedBox(height: 6),
                          RichAnswer('${q['answer']}', size: 19, refs: {if (q['fatwa_id'] != null) q['fatwa_id'] as int}, onRef: (n) => openFatwa(context, n)),
                        ],
                        if (q['state'] == 'answered')
                          Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Row(children: [
                                if (q['fatwa_id'] != null) Expanded(child: SoftButton(soft: true, height: 46, label: 'الفتوى ${q['fatwa_id']}', onTap: () => openFatwa(context, q['fatwa_id'] as int))),
                                if (q['fatwa_id'] != null) const SizedBox(width: 8),
                                if (!l.any((x) => x['parent'] == q['id'])) Expanded(child: SoftButton(soft: true, height: 46, label: 'أستوضح', onTap: () => _more(q))),
                              ])),
                      ])),
              ]));
        });
  }
}

class _State extends StatelessWidget {
  final String s;
  const _State(this.s);
  @override
  Widget build(BuildContext context) {
    final done = s == 'answered', c = done ? Pal.accent(context) : Pal.muted(context);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(9)),
        child: Text(done ? 'وصل الجواب' : s == 'declined' ? 'اعتُذر عنه' : 'ينتظر الجواب', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c)));
  }
}
