import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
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

Future<Json> sGet(String p, [Map<String, String>? q]) => Api.I.get('/staff$p', q);
Future<Json> sPost(String p, [Object b = const {}]) => Api.I.post('/staff$p', b);
Future<bool> run(BuildContext c, Future<void> Function() f, [String? done]) async {
  try {
    await f();
    if (c.mounted && done != null) toast(c, done);
    return true;
  } catch (e) {
    if (c.mounted) toast(c, '$e', bad: true);
    return false;
  }
}

/// لوحة المشايخ والمشرفين.
class PanelTab extends StatefulWidget {
  final ScrollController controller;
  const PanelTab({super.key, required this.controller});
  static final waiting = ValueNotifier<int>(0);
  @override
  State<PanelTab> createState() => _PanelTabState();
}

class _PanelTabState extends State<PanelTab> {
  Json? _s;
  List<Json>? _q;
  String _state = 'new';
  String? _err;
  @override
  void initState() {
    super.initState();
    _load();
    unawaited(Push.I.start());
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([sGet(''), sGet('/questions', {'state': _state})]);
      if (!mounted) return;
      setState(() {
        _s = r[0];
        _q = rows(r[1]['items']);
        _err = null;
      });
      PanelTab.waiting.value = (_s!['questions'] as num).toInt() + (_s!['messages'] as num).toInt();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _open(Widget w) async {
    await pushPage(context, w);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s, a = Auth.I;
    final states = [('new', 'الجديدة'), if (a.sheikh > 0) ('mine', 'إليّ'), ('answered', 'المجابة'), ('declined', 'المعتذر')];
    Widget badge(Object? n) => (n as num? ?? 0) > 0
        ? Row(mainAxisSize: MainAxisSize.min, children: [Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: kAsk, borderRadius: BorderRadius.circular(10)), child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))), const SizedBox(width: 8), Icon(CupertinoIcons.chevron_left, size: 18, color: Pal.muted(context))])
        : Icon(CupertinoIcons.chevron_left, size: 18, color: Pal.muted(context));
    return SafeArea(
        bottom: false,
        child: RefreshIndicator.adaptive(
            onRefresh: _load,
            child: ListView(controller: widget.controller, physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
              const PageHead(title: 'اللوحة'),
              if (s == null) (_err == null ? const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator.adaptive())) : EmptyState(icon: CupertinoIcons.wifi_slash, text: _err!, action: SizedBox(width: 190, child: SoftButton(label: 'إعادة المحاولة', soft: true, onTap: _load)))) else ...[
                SoftCard(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Row(children: [
                      for (final (n, t) in [(s['questions'], 'ينتظر'), (s['fatwas'], 'فتوى'), (s['week'], 'هذا الأسبوع'), (s['views'], 'قراءة')])
                        Expanded(child: Column(children: [FittedBox(child: Text('$n', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))), Text(t, style: TextStyle(fontSize: 12.5, color: Pal.muted(context)))])),
                    ])),
                GroupCard(children: [
                  if (a.sheikh > 0) GroupTile(icon: CupertinoIcons.square_pencil_fill, title: 'فتوى جديدة', onTap: () => _open(const FatwaEditor())),
                  GroupTile(icon: CupertinoIcons.doc_text_fill, title: 'الفتاوى', subtitle: (s['review'] as num) > 0 ? '${s['review']} تنتظر المراجعة' : null, onTap: () => _open(StaffFatwas(state: (s['review'] as num) > 0 ? 'review' : 'published'))),
                  GroupTile(icon: CupertinoIcons.text_alignright, title: 'الملخصات', subtitle: 'مقترحة من كلام الشيخ، تنتظر اعتمادك', onTap: () => _open(const SummariesScreen())),
                  GroupTile(icon: CupertinoIcons.chat_bubble_2_fill, title: 'مراسلة المشايخ', trailing: badge(s['messages']), onTap: () => _open(const ThreadsScreen())),
                  GroupTile(icon: CupertinoIcons.calendar, title: 'مجلس الفتوى', subtitle: 'أعلن وقتًا تستقبل فيه الأسئلة', onTap: () => _open(const SessionEditor())),
                  if (a.sheikh > 0) GroupTile(icon: CupertinoIcons.person_crop_circle_fill, title: 'صفحتي', onTap: () => _open(SheikhEditor(id: a.sheikh))),
                  if (a.role != 'sheikh') GroupTile(icon: CupertinoIcons.flag_fill, title: 'البلاغات', trailing: badge(s['reports']), onTap: () => _open(const ReportsScreen())),
                  if (a.owner) GroupTile(icon: CupertinoIcons.person_2_fill, title: 'المشايخ والمشرفون', subtitle: 'دعوة وإزالة', onTap: () => _open(const PeopleScreen())),
                  if (a.owner) GroupTile(icon: CupertinoIcons.gear_alt_fill, title: 'إعدادات الموقع', onTap: () => _open(const SiteSettings())),
                ]),
                const Heading('الأسئلة'),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: LensTabs(items: [for (final x in states) x.$2], selected: states.indexWhere((x) => x.$1 == _state).clamp(0, states.length - 1), onChanged: (i) {
                  setState(() { _state = states[i].$1; _q = null; });
                  _load();
                })),
                if (_q == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator.adaptive())) else if (_q!.isEmpty) const Padding(padding: EdgeInsets.only(top: 20), child: EmptyState(icon: CupertinoIcons.tray, text: 'لا أسئلة هنا.')),
                for (final q in _q ?? const <Json>[])
                  SoftCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      onTap: () => _open(QuestionScreen(q['id'] as int)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('${q['text']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.7)),
                        const SizedBox(height: 8),
                        Text([q['id'], ago(q['at'] as num?), '${q['sheikh']}'.isEmpty ? 'لأي شيخ' : 'إلى ${q['sheikh']}', if ('${q['country']}'.isNotEmpty) q['country'], if (q['private'] == 1) 'خاص', if (q['parent'] != null) 'استيضاح', if ('${q['answered']}'.isNotEmpty) 'أجاب ${q['answered']}'].join('، '), style: TextStyle(fontSize: 13, color: Pal.muted(context))),
                      ])),
              ],
            ])));
  }
}

class QuestionScreen extends StatefulWidget {
  final int id;
  const QuestionScreen(this.id, {super.key});
  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  Future<void> _suggest() async => suggestInto(context, _a.text, _qt.text, _sum);
  final _a = TextEditingController(), _title = TextEditingController(), _qt = TextEditingController(), _sum = TextEditingController();
  Json? _q;
  String? _err;
  String _ch = '';
  bool _publish = true, _modern = false, _more = false, _busy = false;
  List<Json> _chapters = [], _sheikhs = [];
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _t?.cancel();
    for (final c in [_a, _title, _qt, _sum]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([sGet('/questions/${widget.id}'), Api.I.open('/chapters'), Api.I.open('/sheikhs')]);
      if (!mounted) return;
      final q = r[0];
      setState(() {
        _q = q;
        _chapters = rows(r[1]['items']);
        _sheikhs = rows(r[2]['items']);
        _a.text = '${q['draft'] ?? ''}'.isNotEmpty ? '${q['draft']}' : '${q['answer']}';
        _title.text = '${q['suggest']}';
        _qt.text = '${q['text']}';
        _ch = '${q['chapter']}'.isEmpty ? 'mutafarriq' : '${q['chapter']}';
        _publish = q['private'] != 1;
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _send({int link = 0}) async {
    if (link == 0 && _a.text.trim().length < 2) return toast(context, 'اكتب الجواب', bad: true);
    _t?.cancel();
    setState(() => _busy = true);
    Json? r;
    final ok = await run(context, () async => r = await sPost('/questions/${widget.id}/answer', link > 0 ? {'link': link} : {'answer': _a.text, 'publish': _publish, 'title': _title.text, 'question': _qt.text, 'summary': _sum.text, 'chapter': _ch, 'modern': _modern}));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      final f = (r?['fatwa'] as num? ?? 0).toInt();
      toast(context, link > 0 ? 'أُحيل السائل إلى الفتوى $link' : f > 0 ? 'نُشرت الفتوى $f ووصلت السائل' : 'وصل الجواب إلى السائل');
      Navigator.pop(context);
    }
  }

  Future<void> _consult() async {
    final p = rows((await sGet('/people'))['items']).where((x) => x['email'] != Auth.I.email).toList();
    if (!mounted) return;
    final to = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (s) => SafeArea(child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text('من تستشير؟', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          if (_q!['private'] != 1) ListTile(leading: const Icon(CupertinoIcons.person_3_fill), title: const Text('مجلس المشايخ (الجميع)'), onTap: () => Navigator.pop(s, '')),
          for (final x in p) ListTile(leading: NameCircle('${x['name']}', size: 38), title: Text('${x['title'] ?? ''} ${x['name']}'.trim()), onTap: () => Navigator.pop(s, '${x['email']}')),
        ])));
    if (to == null || !mounted) return;
    final t = await askText(context, 'رسالتك (اختياري)', lines: 5);
    if (t == null || !mounted) return;
    await run(context, () async {
      final id = to.isEmpty ? 1 : (await sPost('/threads', {'email': to}))['id'];
      await sPost('/threads/$id', {'text': t, 'question': widget.id});
    }, 'أُرسلت الاستشارة');
  }

  Future<void> _assign() async {
    final to = await showModalBottomSheet<int>(context: context, isScrollControlled: true, builder: (s) => SafeArea(child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text('أحل السؤال إلى', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          ListTile(leading: const Icon(CupertinoIcons.person_3_fill), title: const Text('أي شيخ'), onTap: () => Navigator.pop(s, 0)),
          for (final x in _sheikhs) ListTile(leading: NameCircle('${x['name']}', size: 38), title: Text(nameOf(x)), onTap: () => Navigator.pop(s, x['id'] as int)),
        ])));
    if (to == null || !mounted) return;
    if (await run(context, () => sPost('/questions/${widget.id}/assign', {'sheikh': to}), 'أُحيل السؤال') && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    if (q == null) return Scaffold(appBar: AppBar(), body: _err == null ? const Center(child: CircularProgressIndicator.adaptive()) : EmptyState(icon: CupertinoIcons.exclamationmark_circle, text: _err!));
    final open = q['state'] != 'answered', can = Auth.I.sheikh > 0 && (open || q['answered'] == Auth.I.me?['staff_name']), near = rows(q['similar']), par = q['parentQ'] as Map?;
    return Scaffold(
        appBar: AppBar(title: Text('السؤال ${q['id']}'), actions: [
          Builder(builder: (c) => TopAction(CupertinoIcons.ellipsis, tip: 'خيارات', onTap: () async {
                final v = await showModalBottomSheet<String>(context: context, builder: (s) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ListTile(leading: const Icon(CupertinoIcons.arrow_turn_up_left), title: const Text('أحل إلى شيخ'), onTap: () => Navigator.pop(s, 'assign')),
                      ListTile(leading: const Icon(CupertinoIcons.chat_bubble_2), title: const Text('استشر المشايخ'), onTap: () => Navigator.pop(s, 'ask')),
                      if (open) ListTile(leading: const Icon(CupertinoIcons.xmark_circle), title: const Text('اعتذار عن الجواب'), onTap: () => Navigator.pop(s, 'decline')),
                      if (Auth.I.role != 'sheikh') ListTile(leading: const Icon(CupertinoIcons.nosign, color: kRed), title: const Text('إيقاف السائل', style: TextStyle(color: kRed)), onTap: () => Navigator.pop(s, 'block')),
                    ])));
                if (!context.mounted) return;
                if (v == 'assign') await _assign();
                if (v == 'ask') await run(context, _consult);
                if (v == 'decline' && context.mounted) {
                  final t = await askText(context, 'رسالة إلى السائل (اختياري)', lines: 4);
                  if (t != null && context.mounted && await run(context, () => sPost('/questions/${widget.id}/decline', {'note': t}), 'أُرسل الاعتذار') && context.mounted) Navigator.pop(context);
                }
                if (v == 'block' && context.mounted && await confirm(context, 'إيقاف السائل', 'لن يستطيع صاحب هذا السؤال إرسال أسئلة أخرى.', yes: 'إيقاف', danger: true) && context.mounted) await run(context, () => sPost('/questions/${widget.id}/block'), 'أُوقف');
              })),
          const SizedBox(width: 10),
        ]),
        body: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(16, 4, 16, 50), children: [
          SoftCard(
              tint: kAsk,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text([ago(q['at'] as num?), if ('${q['name']}'.isNotEmpty) q['name'], if ('${q['country']}'.isNotEmpty) q['country']].join('، '), style: TextStyle(fontSize: 13, color: Pal.muted(context))),
                if (q['private'] == 1) const Padding(padding: EdgeInsets.only(top: 6), child: Text('طلب صاحبه ألا يُنشر، فيصله الجواب وحده.', style: TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(height: 8),
                RichAnswer('${q['text']}', size: 20),
              ])),
          if (par != null) SoftCard(margin: const EdgeInsets.only(top: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('هذا استيضاح عن جواب سابق', style: TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 6), RichAnswer('${par['text']}\nالجواب:\n${par['answer']}', size: 17)])),
          if (near.isNotEmpty)
            SoftCard(
                margin: const EdgeInsets.only(top: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('سبق جواب قريب منه', style: TextStyle(fontWeight: FontWeight.w700)),
                  for (final f in near)
                    Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [
                      Expanded(child: InkWell(onTap: () => openFatwa(context, f['id'] as int), child: Row(children: [NumTag(f['id']), const SizedBox(width: 8), Expanded(child: Text('${f['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.5)))]))),
                      if (can && open) TextButton(onPressed: _busy ? null : () async { if (await confirm(context, 'إحالة السائل', 'يصله رابط الفتوى ${f['id']} جوابًا عن سؤاله.', yes: 'إرسال')) await _send(link: f['id'] as int); }, child: const Text('أحله إليها')),
                    ])),
                ])),
          const SizedBox(height: 18),
          if (can) ...[
            Field('الجواب', _a, lines: 9, max: 60000, amiri: true, note: 'اكتب رقم فتوى سابقة فيصير رابطًا، مثل: الفتوى رقم 1024', onChanged: (v) {
              _t?.cancel();
              _t = Timer(const Duration(milliseconds: 1500), () => sPost('/questions/${widget.id}/draft', {'text': v}).then((_) {}, onError: (_) {}));
            }),
            if (q['private'] != 1) Tick('انشر الفتوى في الموقع', note: 'بلا اسم السائل', value: _publish, onChanged: (v) => setState(() => _publish = v)),
            if (_publish) ...[
              Field('العنوان', _title),
              Pick<String>('الباب', value: _ch, items: chapterItems(_chapters).skip(1).toList(), onChanged: (v) => setState(() => _ch = v)),
              Field('الملخص (اختياري)', _sum, lines: 2, max: 1200, note: 'يظهر فوق الجواب. راجعه قبل الإرسال'),
              Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: _suggest, child: const Text('اقترح من كلامي بنصه'))),
              if (!_more) TextButton(onPressed: () => setState(() => _more = true), child: const Text('خيارات أخرى')) else ...[
                Field('نص السؤال كما يُنشر', _qt, lines: 3, max: 6000, note: 'احذف منه ما يدل على صاحبه'),
                Tick('من النوازل المعاصرة', value: _modern, onChanged: (v) => setState(() => _modern = v)),
              ],
            ],
            const SizedBox(height: 10),
            SoftButton(label: _busy ? 'يُرسل…' : 'أرسل الجواب', icon: CupertinoIcons.paperplane_fill, onTap: _busy ? null : _send),
          ] else if ('${q['answer']}'.isNotEmpty)
            SoftCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('جواب ${q['answered']}', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 6), RichAnswer('${q['answer']}', size: 19)])),
        ]));
  }
}

/// يضع في حقل الملخص جُملًا من الجواب بنصها، والشيخ يراجعها.
Future<void> suggestInto(BuildContext c, String answer, String question, TextEditingController to) async {
  if (answer.trim().length < 2) return toast(c, 'اكتب الجواب أولًا', bad: true);
  await run(c, () async {
    final s = '${(await sPost('/suggest', {'answer': answer, 'question': question}))['summary']}';
    if (s.isNotEmpty) {
      to.text = s;
    } else if (c.mounted) {
      toast(c, 'لا تكفي من الجواب جملة وحدها، فاكتب الملخص بيدك');
    }
  });
}

class SummariesScreen extends StatefulWidget {
  const SummariesScreen({super.key});
  @override
  State<SummariesScreen> createState() => _SummariesScreenState();
}

class _SummariesScreenState extends State<SummariesScreen> {
  final _c = <int, TextEditingController>{};
  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('الملخصات')),
      body: Loaded(
          load: () => sGet('/summaries'),
          builder: (context, j, reload) {
            final all = rows(j['items']), l = all.where((x) => '${x['summary']}'.isNotEmpty).toList(), none = all.length - l.length;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              Text('جُمل من كلام الشيخ بنصها، ولا يظهر منها شيء للناس حتى تعتمده.${none > 0 ? ' وبقيت $none لا تكفي منها جملة وحدها، فيُكتب ملخصها باليد من «الفتاوى».' : ''}', style: TextStyle(height: 1.7, color: Pal.muted(context))),
              const SizedBox(height: 12),
              if (l.isEmpty) const EmptyState(icon: CupertinoIcons.text_alignright, text: 'لا ملخصات تنتظر.'),
              for (final x in l)
                SoftCard(
                    key: ValueKey(x['id']),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('${x['id']}: ${x['title']}', style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
                      const SizedBox(height: 10),
                      Field('', _c.putIfAbsent(x['id'] as int, () => TextEditingController(text: '${x['summary']}')), lines: 3, max: 1200, amiri: true),
                      Row(children: [
                        Expanded(child: SoftButton(height: 46, soft: true, label: 'قراءة الجواب', onTap: () => openFatwa(context, x['id'] as int))),
                        const SizedBox(width: 8),
                        Expanded(child: SoftButton(height: 46, label: 'اعتماد', onTap: () async {
                          if (await run(context, () => sPost('/summaries', {'id': x['id'], 'summary': _c[x['id']]!.text}), 'ظهر الملخص في الفتوى')) await reload();
                        })),
                      ]),
                    ])),
            ]);
          }));
}

class StaffFatwas extends StatefulWidget {
  final String state;
  const StaffFatwas({super.key, this.state = 'published'});
  @override
  State<StaffFatwas> createState() => _StaffFatwasState();
}

class _StaffFatwasState extends State<StaffFatwas> {
  late String _s = widget.state;
  final _q = TextEditingController();
  int _n = 0;
  @override
  Widget build(BuildContext context) {
    final st = [('published', 'المنشورة'), if (Auth.I.role != 'sheikh') ('review', 'للمراجعة'), ('draft', 'المسودات'), ('hidden', 'المخفية')];
    return Scaffold(
        appBar: AppBar(title: const Text('الفتاوى')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: SearchPill(controller: _q, hint: 'رقم الفتوى أو كلمة من عنوانها', autofocus: false, onChanged: (v) { final n = ++_n; Future.delayed(const Duration(milliseconds: 500), () => mounted && n == _n ? setState(() {}) : null); })),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: LensTabs(items: [for (final x in st) x.$2], selected: st.indexWhere((x) => x.$1 == _s).clamp(0, 3), onChanged: (i) => setState(() => _s = st[i].$1))),
          Expanded(child: Loaded(key: ValueKey('$_s ${_q.text}'), load: () => sGet('/fatwas', {'state': _s, 'q': _q.text}), builder: (context, j, reload) {
            final l = rows(j['items']);
            return l.isEmpty ? const EmptyState(icon: CupertinoIcons.doc_text, text: 'لا فتاوى هنا.') : ListView(padding: const EdgeInsets.only(bottom: 40), children: [for (final f in l) FatwaCard(f, small: true, onTap: () async { await pushPage(context, FatwaEditor(id: f['id'] as int)); await reload(); })]);
          })),
        ]));
  }
}

class FatwaEditor extends StatefulWidget {
  final int id;
  const FatwaEditor({super.key, this.id = 0});
  @override
  State<FatwaEditor> createState() => _FatwaEditorState();
}

class _FatwaEditorState extends State<FatwaEditor> {
  final _c = {for (final k in ['title', 'question', 'summary', 'answer', 'audio']) k: TextEditingController()};
  String _ch = 'mutafarriq', _st = 'published';
  bool _modern = false, _feat = false, _busy = false, _ready = false;
  String? _err;
  List<Json> _chapters = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ch = rows((await Api.I.open('/chapters'))['items']), f = widget.id > 0 ? await sGet('/fatwas/${widget.id}') : null;
      if (!mounted) return;
      setState(() {
        _chapters = ch;
        if (f != null) {
          _c.forEach((k, c) => c.text = '${f[k] ?? ''}');
          _ch = '${f['chapter']}';
          _st = '${f['state']}';
          _modern = f['modern'] == 1;
          _feat = f['featured'] == 1;
        }
        _ready = true;
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ed = Auth.I.role == 'editor';
    return Scaffold(
        appBar: AppBar(title: Text(widget.id > 0 ? 'الفتوى ${widget.id}' : 'فتوى جديدة')),
        body: !_ready
            ? (_err == null ? const Center(child: CircularProgressIndicator.adaptive()) : EmptyState(icon: CupertinoIcons.exclamationmark_circle, text: _err!))
            : ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(16, 6, 16, 50), children: [
                Field('العنوان', _c['title']!, hint: 'يُؤخذ من السؤال إن تُرك'),
                Pick<String>('الباب', value: _ch, items: chapterItems(_chapters).skip(1).toList(), onChanged: (v) => setState(() => _ch = v)),
                Field('السؤال', _c['question']!, lines: 4, max: 6000, amiri: true, readOnly: ed),
                Field('الملخص (اختياري)', _c['summary']!, lines: 2, max: 1200, note: 'يظهر فوق الجواب'),
                Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: () => suggestInto(context, _c['answer']!.text, _c['question']!.text, _c['summary']!), child: const Text('اقترح من كلام الشيخ بنصه'))),
                Field('الجواب', _c['answer']!, lines: 9, max: 60000, amiri: true, readOnly: ed, note: ed ? 'نص الشيخ لا يغيّره المشرف' : 'الآيات بين ﴿ ﴾ والأحاديث بين « » تأخذ ألوانها، ورقم الفتوى يصير رابطًا'),
                Field('رابط الصوتية (اختياري)', _c['audio']!, ltr: true, max: 400, type: TextInputType.url),
                Pick<String>('الحال', value: _st, items: [('published', 'منشورة'), ('draft', 'مسودة'), ('hidden', 'مخفية'), if (_st == 'review') ('review', 'تنتظر المراجعة')], onChanged: (v) => setState(() => _st = v)),
                Tick('من النوازل المعاصرة', value: _modern, onChanged: (v) => setState(() => _modern = v)),
                if (Auth.I.role != 'sheikh') Tick('من المختارات', value: _feat, onChanged: (v) => setState(() => _feat = v)),
                const SizedBox(height: 10),
                SoftButton(label: 'حفظ', onTap: _busy ? null : () async {
                  setState(() => _busy = true);
                  final ok = await run(context, () => sPost('/fatwas', {for (final e in _c.entries) e.key: e.value.text, if (widget.id > 0) 'id': widget.id, 'chapter': _ch, 'state': _st, 'modern': _modern, 'featured': _feat}), 'حُفظت الفتوى');
                  if (!context.mounted) return;
                  setState(() => _busy = false);
                  if (ok) Navigator.pop(context);
                }),
              ]));
  }
}

class ThreadsScreen extends StatelessWidget {
  const ThreadsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('مراسلة المشايخ')),
      body: Loaded(
          load: () async => {'t': (await sGet('/threads'))['items'], 'p': (await sGet('/people'))['items']},
          builder: (context, j, reload) {
            final t = rows(j['t']), p = rows(j['p']).where((x) => x['email'] != Auth.I.email).toList();
            Future<void> go(int id, String n) async {
              await pushPage(context, ChatScreen(id: id, name: n));
              await reload();
            }

            return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              GroupCard(children: [
                for (final x in t)
                  ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: x['group'] == true ? const IconSquare(CupertinoIcons.person_3_fill, color: Color(0xFF17657A), size: 44) : NameCircle('${x['name'] ?? ''}'),
                      title: Text('${x['name'] ?? 'محادثة'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${x['last']}'.isEmpty ? (x['group'] == true ? 'يراه كل المشايخ والمشرفين' : 'لا رسائل بعد') : '${x['last']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: (x['unread'] as num) > 0 ? CircleAvatar(radius: 12, backgroundColor: kAsk, child: Text('${x['unread']}', style: const TextStyle(color: Colors.white, fontSize: 12.5))) : null,
                      onTap: () => go(x['id'] as int, '${x['name'] ?? 'محادثة'}')),
              ]),
              GroupCard(title: 'مراسلة خاصة', children: [
                if (p.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('لم ينضم غيرك بعد.')),
                for (final x in p) ListTile(leading: NameCircle('${x['name']}', size: 40), title: Text('${x['title'] ?? ''} ${x['name']}'.trim()), onTap: () => run(context, () async => go((await sPost('/threads', {'email': x['email']}))['id'] as int, '${x['name']}'))),
              ]),
            ]);
          }));
}

class ChatScreen extends StatefulWidget {
  final int id;
  final String name;
  const ChatScreen({super.key, required this.id, required this.name});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _l = <Json>[], _c = TextEditingController();
  Timer? _t;
  bool _busy = false, _loading = false;
  String? _err;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _t = Timer.periodic(const Duration(seconds: 7), (_) => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ? _load() : null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final r = rows((await sGet('/threads/${widget.id}', {'after': '${_l.isEmpty ? 0 : _l.last['id']}'}))['items']);
      if (mounted) setState(() { _l.addAll(r); _err = null; });
    } catch (e) {
      if (mounted && _l.isEmpty) setState(() => _err = '$e');
    }
    _loading = false;
  }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    setState(() => _busy = true);
    if (await run(context, () => sPost('/threads/${widget.id}', {'text': t}))) {
      _c.clear();
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(children: [
        Expanded(
            child: _err != null
                ? EmptyState(icon: CupertinoIcons.wifi_slash, text: _err!)
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    itemCount: _l.length,
                    itemBuilder: (context, i) {
                      final m = _l[_l.length - 1 - i], me = m['me'] == 1, c = me ? (isDark(context) ? Colors.black : Colors.white) : inkOf(context), at = DateTime.fromMillisecondsSinceEpoch((m['at'] as num).toInt());
                      return Align(
                          alignment: me ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: GestureDetector(
                              onLongPress: () { Clipboard.setData(ClipboardData(text: '${m['text']}')); toast(context, 'نُسخت'); },
                              child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(15, 9, 15, 7),
                                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
                                  decoration: BoxDecoration(color: me ? Pal.accent(context) : Pal.card(context), borderRadius: BorderRadiusDirectional.only(topStart: const Radius.circular(20), topEnd: const Radius.circular(20), bottomStart: Radius.circular(me ? 20 : 6), bottomEnd: Radius.circular(me ? 6 : 20))),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    if (!me && widget.id == 1) Text('${m['name']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Pal.accent(context))),
                                    if (m['question_id'] != null)
                                      InkWell(onTap: () => pushPage(context, QuestionScreen(m['question_id'] as int)), child: Container(margin: const EdgeInsets.only(bottom: 6, top: 2), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: c.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)), child: Text('السؤال ${m['question_id']}: ${m['qtext'] ?? 'حُذف'}', maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.6, color: c)))),
                                    if ('${m['text']}'.isNotEmpty) Text('${m['text']}', style: TextStyle(fontSize: 16, height: 1.65, color: c)),
                                    Text('${at.day}/${at.month}  ${at.hour % 12 == 0 ? 12 : at.hour % 12}:${at.minute.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 11.5, color: c.withValues(alpha: .65))),
                                  ]))));
                    })),
        SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 8),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: TextField(controller: _c, minLines: 1, maxLines: 5, maxLength: 6000, decoration: const InputDecoration(hintText: 'اكتب رسالتك', counterText: '', contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12)))),
                  const SizedBox(width: 8),
                  GlassButton(CupertinoIcons.arrow_up, tip: 'إرسال', color: Pal.accent(context), onTap: _busy ? null : _send),
                ]))),
      ]));
}

class SessionEditor extends StatefulWidget {
  const SessionEditor({super.key});
  @override
  State<SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends State<SessionEditor> {
  final _t = TextEditingController(), _a = TextEditingController(), _l = TextEditingController();
  DateTime? _from;
  int _hours = 1, _sh = Auth.I.sheikh;
  @override
  void dispose() {
    for (final c in [_t, _a, _l]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now(), d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 90)), initialDate: _from ?? now);
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_from ?? now.add(const Duration(hours: 1))));
    if (t != null) setState(() => _from = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('مجلس الفتوى')),
      body: Loaded(
          load: () async => {'s': (await Api.I.open('/sessions'))['items'], 'h': (await Api.I.open('/sheikhs'))['items']},
          builder: (context, j, reload) {
            final l = rows(j['s']).where((x) => Auth.I.role != 'sheikh' || x['sheikh_id'] == Auth.I.sheikh).toList(), h = rows(j['h']);
            if (_sh == 0 && h.isNotEmpty) _sh = h.first['id'] as int;
            final f = _from;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 50), children: [
              Text('وقت تحدده، ترسل الناس فيه أسئلتها وتجيب عنها، وتجتمع أجوبته في صفحة واحدة.', style: TextStyle(height: 1.7, color: Pal.muted(context))),
              const SizedBox(height: 14),
              if (Auth.I.role != 'sheikh') Pick<int>('الشيخ', value: _sh, items: [for (final x in h) (x['id'] as int, nameOf(x))], onChanged: (v) => setState(() => _sh = v)),
              Field('العنوان', _t, max: 120, hint: 'مجلس فتاوى الصيام'),
              GroupCard(padding: const EdgeInsets.only(bottom: 14), children: [GroupTile(icon: CupertinoIcons.clock_fill, title: f == null ? 'اختر وقت البداية' : '${f.day}/${f.month}/${f.year}، ${f.hour % 12 == 0 ? 12 : f.hour % 12}:${f.minute.toString().padLeft(2, '0')} ${f.hour < 12 ? 'صباحًا' : 'مساءً'}', subtitle: 'بتوقيت جوالك', onTap: _pick)]),
              Pick<int>('مدته', value: _hours, items: const [(1, 'ساعة'), (2, 'ساعتان'), (3, '3 ساعات'), (6, '6 ساعات'), (24, 'يوم كامل')], onChanged: (v) => setState(() => _hours = v)),
              Field('رابط البث (اختياري)', _l, ltr: true, max: 400),
              Field('وصف قصير (اختياري)', _a, max: 600, lines: 2),
              SoftButton(label: 'أعلن المجلس', onTap: () async {
                if (f == null) return toast(context, 'اختر وقت البداية', bad: true);
                if (await run(context, () => sPost('/sessions', {'sheikh': _sh, 'title': _t.text, 'about': _a.text, 'link': _l.text, 'starts': f.millisecondsSinceEpoch, 'ends': f.add(Duration(hours: _hours)).millisecondsSinceEpoch}), 'أُعلن المجلس')) { _t.clear(); await reload(); }
              }),
              for (final x in l)
                SoftCard(margin: const EdgeInsets.only(top: 12), child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['title']}', style: const TextStyle(fontWeight: FontWeight.w700)), Text({'open': 'مفتوح الآن', 'soon': 'لم يبدأ', 'done': 'انتهى'}['${x['state']}'] ?? '', style: TextStyle(color: Pal.muted(context), fontSize: 13.5))])),
                  if (x['state'] != 'done') TextButton(onPressed: () async { if (await run(context, () => sPost('/sessions', {'id': x['id'], 'close': true}), 'انتهى المجلس')) await reload(); }, child: const Text('إنهاء')),
                ])),
            ]);
          }));
}

class SheikhEditor extends StatefulWidget {
  final int id;
  const SheikhEditor({super.key, required this.id});
  @override
  State<SheikhEditor> createState() => _SheikhEditorState();
}

class _SheikhEditorState extends State<SheikhEditor> {
  final _name = TextEditingController(), _title = TextEditingController(), _bio = TextEditingController();
  final _links = [for (var i = 0; i < 5; i++) (TextEditingController(), TextEditingController())];
  bool _accepts = true, _filled = false;
  @override
  void dispose() {
    for (final c in [_name, _title, _bio, for (final l in _links) ...[l.$1, l.$2]]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('صفحة الشيخ')),
      body: Loaded(
          load: () => Api.I.open('/sheikhs'),
          builder: (context, j, _) {
            final s = rows(j['items']).where((x) => x['id'] == widget.id).firstOrNull;
            if (s == null) return const EmptyState(icon: CupertinoIcons.person_crop_circle, text: 'الصفحة مخفية الآن');
            if (!_filled) {
              _filled = true;
              _name.text = '${s['name']}';
              _title.text = '${s['title']}';
              _bio.text = '${s['bio']}';
              _accepts = s['accepts'] == 1;
              for (final (i, l) in (s['links'] as List).take(5).indexed) {
                _links[i].$1.text = '${(l as List)[0]}';
                _links[i].$2.text = '${l[1]}';
              }
            }
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 50), children: [
              if (Auth.I.owner) ...[Field('اللقب', _title, max: 60), Field('الاسم', _name, max: 80)],
              Field('الترجمة', _bio, lines: 7, max: 6000, amiri: true),
              const Text('الروابط', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final (a, b) in _links) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 2, child: Field('', a, max: 40, hint: 'قناة تيليجرام')), const SizedBox(width: 8), Expanded(flex: 3, child: Field('', b, max: 400, ltr: true, hint: 'https://'))]),
              Tick('يستقبل الأسئلة', value: _accepts, onChanged: (v) => setState(() => _accepts = v)),
              const SizedBox(height: 10),
              SoftButton(label: 'حفظ', onTap: () async {
                if (await run(context, () => sPost('/sheikh', {'id': widget.id, 'name': _name.text, 'title': _title.text, 'bio': _bio.text, 'accepts': _accepts, 'links': [for (final (a, b) in _links) if (b.text.trim().isNotEmpty) [a.text.trim().isEmpty ? 'رابط' : a.text, b.text]]}), 'حُفظت الصفحة') && context.mounted) Navigator.pop(context);
              }),
            ]);
          }));
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('البلاغات')),
      body: Loaded(
          load: () => sGet('/reports'),
          builder: (context, j, reload) {
            final l = rows(j['items']);
            return l.isEmpty ? const EmptyState(icon: CupertinoIcons.flag, text: 'لا بلاغات.') : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              for (final x in l)
                SoftCard(margin: const EdgeInsets.only(bottom: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${x['fatwa_id']}: ${x['title']}', style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
                  const SizedBox(height: 6),
                  Text('${x['text']}', style: const TextStyle(height: 1.7)),
                  Row(children: [
                    Expanded(child: Text(ago(x['at'] as num?), style: TextStyle(fontSize: 13, color: Pal.muted(context)))),
                    TextButton(onPressed: () => pushPage(context, FatwaEditor(id: x['fatwa_id'] as int)), child: const Text('تعديل الفتوى')),
                    TextButton(onPressed: () async { if (await run(context, () => sPost('/reports', {'id': x['id']}))) await reload(); }, child: const Text('تمّت')),
                  ]),
                ])),
            ]);
          }));
}

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('المشايخ والمشرفون')),
      body: Loaded(
          load: () async => {'p': (await sGet('/people'))['items'], 'i': (await sGet('/invites'))['items'], 's': (await Api.I.open('/sheikhs'))['items']},
          builder: (context, j, reload) {
            const role = {'owner': 'المدير العام', 'sheikh': 'شيخ', 'editor': 'مشرف'}, st = {'open': 'لم يُستعمل', 'used': 'انضم', 'expired': 'انتهت مدته', 'revoked': 'أُلغي'};
            return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: SoftButton(label: 'دعوة شيخ أو دكتور أو مشرف', icon: CupertinoIcons.person_add_solid, onTap: () async { await pushPage(context, const InviteMaker()); await reload(); })),
              GroupCard(title: 'الموجودون', children: [
                for (final x in rows(j['p']))
                  ListTile(
                      leading: NameCircle('${x['name']}', size: 42),
                      title: Text('${x['title'] ?? ''} ${x['name']}'.trim(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${x['kind'] == 'doctor' ? 'دكتور' : role['${x['role']}']}، ${x['email']}'),
                      onTap: x['sheikh_id'] == null ? null : () => pushPage(context, SheikhEditor(id: x['sheikh_id'] as int)),
                      trailing: x['role'] == 'owner' ? null : IconButton(tooltip: 'إزالة', icon: const Icon(CupertinoIcons.minus_circle, color: kRed), onPressed: () async {
                        if (await confirm(context, 'إزالة ${x['name']}', 'يتوقف دخوله إلى اللوحة، وتبقى فتاواه المنشورة باسمه.', yes: 'إزالة', danger: true) && context.mounted && await run(context, () => Api.I.delete('/staff/people', {'email': x['email']}))) await reload();
                      })),
              ]),
              if (rows(j['s']).any((x) => !rows(j['p']).any((y) => y['sheikh_id'] == x['id'])))
                GroupCard(title: 'صفحات بلا حساب', children: [
                  for (final x in rows(j['s']).where((x) => !rows(j['p']).any((y) => y['sheikh_id'] == x['id'])))
                    ListTile(leading: NameCircle('${x['name']}', size: 42), title: Text(nameOf(x), style: const TextStyle(fontWeight: FontWeight.w700)), trailing: TextButton(child: const Text('اربطها ببريده'), onPressed: () async {
                      final mail = await askText(context, 'بريد ${x['name']}', hint: 'البريد الذي يدخل به', type: TextInputType.emailAddress);
                      if (mail == null || mail.isEmpty || !context.mounted) return;
                      final owner = await confirm(context, 'المدير العام؟', 'المدير العام يدعو المشايخ والمشرفين ويزيلهم.', yes: 'نعم، مدير عام');
                      if (context.mounted && await run(context, () => sPost('/bind', {'id': x['id'], 'email': mail, 'owner': owner}), 'رُبطت الصفحة ببريده')) await reload();
                    })),
                ]),
              GroupCard(title: 'الدعوات', children: [
                if (rows(j['i']).isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('لا دعوات بعد.')),
                for (final x in rows(j['i']))
                  ListTile(title: Text('${x['name']}'), subtitle: Text('${x['email']}، ${st['${x['state']}']}'), trailing: x['state'] != 'open' ? null : TextButton(onPressed: () async { if (await run(context, () => Api.I.delete('/staff/invites/${x['id']}'))) await reload(); }, child: const Text('إلغاء'))),
              ]),
            ]);
          }));
}

class InviteMaker extends StatefulWidget {
  const InviteMaker({super.key});
  @override
  State<InviteMaker> createState() => _InviteMakerState();
}

class _InviteMakerState extends State<InviteMaker> {
  final _n = TextEditingController(), _t = TextEditingController(text: 'الشيخ'), _e = TextEditingController();
  String _what = 'sheikh';
  Json? _r;
  @override
  void dispose() {
    for (final c in [_n, _t, _e]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _msg => 'السلام عليكم ورحمة الله وبركاته\n${_t.text} ${_n.text}، هذا رابط انضمامك إلى ${AppConfig.name}، وهو لبريدك وحده:\n${_r!['link']}'.replaceAll('  ', ' ');
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('دعوة جديدة')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 50), children: [
        Text('يُنشأ رابط لبريده وحده، ويُستعمل مرة واحدة، وينتهي حين يدخل أو بعد 7 أيام.', style: TextStyle(height: 1.7, color: Pal.muted(context))),
        const SizedBox(height: 14),
        if (_r == null) ...[
          LensTabs(items: const ['شيخ', 'دكتور', 'مشرف'], selected: ['sheikh', 'doctor', 'editor'].indexOf(_what), onChanged: (i) => setState(() { _what = ['sheikh', 'doctor', 'editor'][i]; _t.text = ['الشيخ', 'الدكتور', ''][i]; })),
          const SizedBox(height: 16),
          Field('اللقب', _t, max: 60),
          Field('الاسم', _n, max: 80),
          Field('بريده', _e, ltr: true, type: TextInputType.emailAddress),
          SoftButton(label: 'أنشئ رابط الدعوة', onTap: () => run(context, () async { final r = await sPost('/invites', {'name': _n.text, 'title': _t.text, 'email': _e.text, 'role': _what == 'editor' ? 'editor' : 'sheikh', 'kind': _what == 'doctor' ? 'doctor' : 'sheikh'}); setState(() => _r = r); })),
        ] else
          SoftCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('الرابط جاهز لـ ${_n.text}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(_r!['mailed'] == true ? 'أرسلناه إلى بريده أيضًا. انسخه الآن، فلا يظهر مرة أخرى.' : 'أرسله إليه الآن، فلا يظهر مرة أخرى.', style: TextStyle(height: 1.7, color: Pal.muted(context))),
            const SizedBox(height: 14),
            Builder(builder: (c) => SoftButton(label: 'أرسل الرابط', icon: CupertinoIcons.share, onTap: () { final b = c.findRenderObject() as RenderBox?; SharePlus.instance.share(ShareParams(text: _msg, sharePositionOrigin: b == null ? null : b.localToGlobal(Offset.zero) & b.size)); })),
            const SizedBox(height: 10),
            SoftButton(soft: true, label: 'نسخ الرسالة', icon: CupertinoIcons.doc_on_doc, onTap: () { Clipboard.setData(ClipboardData(text: _msg)); toast(context, 'نُسخت الرسالة'); }),
          ])),
      ]));
}

class SiteSettings extends StatefulWidget {
  const SiteSettings({super.key});
  @override
  State<SiteSettings> createState() => _SiteSettingsState();
}

class _SiteSettingsState extends State<SiteSettings> {
  final _n = TextEditingController();
  bool _ask = true, _filled = false, _busy = false;
  @override
  void dispose() {
    _n.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('إعدادات الموقع')),
      body: Loaded(
          load: () => sGet('/settings'),
          builder: (context, s, reload) {
            if (!_filled) {
              _filled = true;
              _ask = s['ask'] == true;
              _n.text = '${s['notice']}';
            }
            final err = '${s['alemad_error']}';
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 50), children: [
              Tick('استقبال الأسئلة مفتوح', value: _ask, onChanged: (v) => setState(() => _ask = v)),
              Field('إعلان في الصفحة الرئيسية (اختياري)', _n, lines: 2, max: 400),
              SoftButton(label: 'حفظ', onTap: () => run(context, () => sPost('/settings', {'ask': _ask, 'notice': _n.text}), 'حُفظت')),
              const SizedBox(height: 18),
              SoftCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('الربط بتطبيق الشيخ سلمان', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(err.isNotEmpty ? 'آخر محاولة لم تنجح: $err' : (s['alemad_at'] as num) > 0 ? 'يعمل. آخر جديد وصل ${ago(s['alemad_at'] as num)}' : 'لم يصل شيء بعد.', style: TextStyle(height: 1.7, color: err.isNotEmpty ? kRed : Pal.muted(context))),
                const SizedBox(height: 10),
                SoftButton(soft: true, label: _busy ? 'يُحدّث…' : 'تحديث الآن', onTap: _busy ? null : () async { setState(() => _busy = true); await run(context, () async { final r = await sPost('/sync'); if (context.mounted) toast(context, 'جديد ${r['added']}، ومعدّل ${r['changed']}'); }); if (mounted) setState(() => _busy = false); }),
              ])),
              Padding(padding: const EdgeInsets.all(12), child: Text('البريد: ${s['mail'] == true ? 'يعمل' : 'لم يُفعّل بعد'}\nالإشعارات: ${s['push'] == true ? 'تعمل' : 'لم تُفعّل بعد'}\nتعديل الأبواب والسجل من لوحة الموقع.', style: TextStyle(height: 1.9, color: Pal.muted(context)))),
            ]);
          }));
}
