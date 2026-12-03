import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'common.dart';
import 'hifz_method.dart';
import 'tasmee.dart';

const _red = Color(0xFFC62828);
const _amber = Color(0xFFE0A526);

void _recite(BuildContext context, int from, int to, String name) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[from].page, fromG: from, toG: to, rangeName: name)));
}

/// The other ways of reciting for one who memorizes, gathered behind one button. The reciting
/// screen itself stays as it is.
class TasmeeModesScreen extends StatelessWidget {
  const TasmeeModesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget row(IconData i, Color c, String t, String sub, Widget to) => InkWell(
          onTap: () => go(to),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(9)),
                child: Icon(i, color: c),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(t), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                  Text(tr(sub), style: const TextStyle(fontSize: 12.5, height: 1.6)),
                ]),
              ),
              const FwdIcon(),
            ]),
          ),
        );
    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
            child: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Divider(height: 1, indent: 76), rows[i]]
            ]),
          ),
        ]);
    return Scaffold(
      appBar: AppBar(title: Text(tr('أوضاع الحفظ والتسميع'))),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        group('الحفظ الجديد', [
          row(Icons.school_rounded, kEmerald, 'طريقة الحفظ', 'قراءة فاستماع فتكرار، ثم يسمّع لك التطبيق ولا تنتقل حتى تتقن', const HifzMethodScreen()),
        ]),
        group('المراجعة', [
          row(Icons.auto_graph_rounded, kGoldDeep, 'المراجعة الذكية', 'صفحاتك مرتّبة من الأضعف، فتبدأ بما تخطئ فيه أكثر', const SmartReviewScreen()),
          row(Icons.link_rounded, kEmerald, 'ربط الصفحات', 'آخر الصفحة مع أول التي بعدها، حيث يتعثّر الحافظ', const PageLinkScreen()),
        ]),
        group('الاختبار', [
          row(Icons.compare_arrows_rounded, kGoldDeep, 'المتشابهات', 'آيتان متشابهتان معًا، والفرق بينهما بلون', const AlikeScreen()),
          row(Icons.fact_check_rounded, kEmerald, 'اختبار الجزء', 'مواضع متفرقة من جزء تختاره، كأنك أمام لجنة', const JuzExamScreen()),
        ]),
      ]),
    );
  }
}

/// His pages from the weakest: what the map marks red, then yellow, then where his mistakes gather.
class SmartReviewScreen extends StatelessWidget {
  const SmartReviewScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: AppBar(title: Text(tr('المراجعة الذكية'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          final errs = <int, int>{};
          for (final m in st.mistakes) {
            final p = q.ayahs[m.g].page;
            errs[p] = (errs[p] ?? 0) + m.count;
          }
          final pages = <int>{...errs.keys, ...st.pageStatus.entries.where((e) => e.value >= 2).map((e) => e.key)}.toList();
          int weight(int p) => (st.pageStatus[p] == 3 ? 100 : (st.pageStatus[p] == 2 ? 40 : 0)) + (errs[p] ?? 0) * 6;
          pages.sort((a, b) => weight(b) - weight(a));
          if (pages.isEmpty) {
            return Center(
                child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Text(tr('لا صفحات ضعيفة بعد. سمِّع بعض الصفحات، فيرتّب لك التطبيق ما يحتاج مراجعة.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.8))));
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kEmerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  onPressed: () => _recite(context, q.pageAyahs[pages.first].first, q.pageAyahs[pages.first].last, 'المراجعة الذكية'),
                  icon: const Icon(Icons.mic_rounded),
                  label: Text('${tr('ابدأ بالأضعف')}: ${tr('صفحة')} ${ar(pages.first)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            ),
            const SizedBox(height: 10),
            for (final p in pages.take(60))
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Container(
                    width: 10,
                    height: 40,
                    decoration: BoxDecoration(color: st.pageStatus[p] == 3 || (errs[p] ?? 0) >= 4 ? _red : _amber, borderRadius: BorderRadius.circular(3)),
                  ),
                  title: Text('${tr('صفحة')} ${ar(p)} • ${surahName(q.surahOfPage(p))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text((errs[p] ?? 0) > 0 ? '${ar(errs[p]!)} ${tr('خطأ مسجَّل')}' : tr('معلَّمة ضعيفة في خريطة الحفظ'), style: const TextStyle(fontSize: 12.5)),
                  trailing: const Icon(Icons.mic_none_rounded, color: kEmerald),
                  onTap: () => _recite(context, q.pageAyahs[p].first, q.pageAyahs[p].last, 'المراجعة الذكية'),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// The end of a page shown, and he goes on into the next: the last two ayahs with the first two.
class PageLinkScreen extends StatefulWidget {
  const PageLinkScreen({super.key});
  @override
  State<PageLinkScreen> createState() => _PageLinkScreenState();
}

class _PageLinkScreenState extends State<PageLinkScreen> {
  late int page = UserStore.I.lastPage.clamp(1, 603);
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final a = q.pageAyahs[page], b = q.pageAyahs[page + 1];
    final tail = a.length >= 2 ? a.sublist(a.length - 2) : a;
    final to = b.length >= 2 ? b[1] : b.last;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ربط الصفحات'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
        Container(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            IconButton(onPressed: page < 603 ? () => setState(() => page++) : null, icon: const Icon(Icons.chevron_right_rounded)),
            Expanded(
              child: Text('${tr('آخر صفحة')} ${ar(page)} ${tr('مع أول صفحة')} ${ar(page + 1)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            IconButton(onPressed: page > 1 ? () => setState(() => page--) : null, icon: const Icon(Icons.chevron_left_rounded)),
          ]),
        ),
        const SizedBox(height: 12),
        Text(tr('آخر الصفحة'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
        Container(
          margin: const EdgeInsets.only(top: 6, bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
          child: Text([for (final g in tail) '${q.ayahs[g].text} ﴿${ar(q.ayahs[g].a)}﴾'].join(' '),
              textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: TextStyle(fontFamily: quranFont(), fontSize: 22, height: 2.1)),
        ),
        Text(tr('ثم تكمل أنت من أول الصفحة التالية غيبًا'), style: const TextStyle(height: 1.7)),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kEmerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => _recite(context, tail.first, to, 'ربط الصفحات'),
              icon: const Icon(Icons.mic_rounded),
              label: Text(tr('سمِّع الربط'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ),
      ]),
    );
  }
}

Map<String, List<int>>? _groups;

/// Ayahs that open with the same three words, group by group.
Map<String, List<int>> alikeGroups() => _groups ??= () {
      final q = QuranData.I;
      final x = <String, List<int>>{};
      for (var g = 0; g < q.ayahs.length; g++) {
        final w = q.cleanWords(g);
        if (w.length < 5) continue;
        (x[w.take(3).join(' ')] ??= []).add(g);
      }
      x.removeWhere((_, v) => v.length < 2 || v.length > 4);
      return x;
    }();

/// Two look-alike ayahs one over the other; what is not in the other is coloured.
class AlikeScreen extends StatefulWidget {
  const AlikeScreen({super.key});
  @override
  State<AlikeScreen> createState() => _AlikeScreenState();
}

class _AlikeScreenState extends State<AlikeScreen> {
  late int juz = QuranData.I.juzOfPage(UserStore.I.lastPage.clamp(1, 604));

  Widget _ayah(int g, Set<String> others) {
    final q = QuranData.I;
    final shown = q.ayahs[g].text.split(' ');
    final clean = q.cleanWords(g);
    final same = shown.length == clean.length;
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < shown.length; i++)
          TextSpan(text: '${shown[i]} ', style: same && !others.contains(clean[i]) ? const TextStyle(color: _red, fontWeight: FontWeight.w700) : null),
        TextSpan(text: '﴿${ar(q.ayahs[g].a)}﴾'),
      ]),
      textDirection: TextDirection.rtl,
      style: TextStyle(fontFamily: quranFont(), fontSize: 21, height: 2.05),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final groups = alikeGroups().values.where((v) => v.any((g) => q.ayahs[g].juz == juz)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('المتشابهات'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Row(children: [
          Text(tr('الجزء'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          DropdownButton<int>(value: juz, items: [for (var j = 1; j <= 30; j++) DropdownMenuItem(value: j, child: Text(ar(j)))], onChanged: (v) => setState(() => juz = v ?? juz)),
          const Spacer(),
          Text('${ar(groups.length)} ${tr('موضع')}', style: const TextStyle(fontSize: 12.5)),
        ]),
        if (groups.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا متشابهات في هذا الجزء بهذا الضابط.'), textAlign: TextAlign.center)),
        for (final v in groups.take(40))
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final g in v) ...[
                Row(children: [
                  Expanded(child: Text(q.ayahs[g].ref, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kGoldDeep))),
                  InkWell(
                    onTap: () => _recite(context, g, g, 'المتشابهات'),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.mic_none_rounded, size: 18, color: kEmerald),
                        Text(tr('سمِّعها'), style: const TextStyle(fontSize: 12.5, color: kEmerald, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                ]),
                _ayah(g, {for (final o in v) if (o != g) ...q.cleanWords(o)}),
                if (g != v.last) const Divider(height: 14),
              ],
            ]),
          ),
      ]),
    );
  }
}

/// Five places across a juz, picked by chance. At each he is given the opening and goes on from memory.
class JuzExamScreen extends StatefulWidget {
  const JuzExamScreen({super.key});
  @override
  State<JuzExamScreen> createState() => _JuzExamScreenState();
}

class _JuzExamScreenState extends State<JuzExamScreen> {
  late int juz = QuranData.I.juzOfPage(UserStore.I.lastPage.clamp(1, 604));
  List<int> spots = [];
  final Map<int, int> score = {};

  int get _end => juz < 30 ? QuranData.I.juzStartG[juz + 1] - 1 : QuranData.I.ayahs.length - 1;

  void _draw() {
    final q = QuranData.I;
    final a = q.juzStartG[juz], b = _end;
    final r = math.Random();
    final n = b - a + 1;
    final set = <int>{};
    // one from each fifth of the juz, so the questions are spread over it
    for (var i = 0; i < 5; i++) {
      set.add(a + (n * i ~/ 5) + r.nextInt(math.max(1, n ~/ 5 - 3)));
    }
    setState(() {
      spots = set.toList()..sort();
      score.clear();
    });
  }

  Future<void> _ask(int g) async {
    final t = DateTime.now().millisecondsSinceEpoch;
    final to = math.min(g + 4, _end);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[g].page, fromG: g, toG: to, rangeName: 'اختبار الجزء ${ar(juz)}')));
    final r = TasmeeScreen.lastResult;
    if (r != null && r.$3 >= t && r.$1 + r.$2 >= 3 && mounted) setState(() => score[g] = (r.$1 * 100 / (r.$1 + r.$2)).round());
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final done = score.length == spots.length && spots.isNotEmpty;
    final avg = score.isEmpty ? 0 : (score.values.reduce((a, b) => a + b) / score.length).round();
    return Scaffold(
      appBar: AppBar(title: Text(tr('اختبار الجزء'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Row(children: [
          Text(tr('الجزء'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          DropdownButton<int>(
              value: juz,
              items: [for (var j = 1; j <= 30; j++) DropdownMenuItem(value: j, child: Text(ar(j)))],
              onChanged: (v) => setState(() {
                    juz = v ?? juz;
                    spots = [];
                    score.clear();
                  })),
          const Spacer(),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kEmerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
              onPressed: _draw,
              child: Text(spots.isEmpty ? tr('اسحب الأسئلة') : tr('أسئلة أخرى'))),
        ]),
        if (spots.isEmpty)
          Padding(
              padding: const EdgeInsets.all(26),
              child: Text(tr('تُسحب لك خمسة مواضع متفرقة من الجزء. في كل موضع تُعطى أول الآية، فتكمل منها خمس آيات غيبًا.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.9))),
        if (done)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kEmerald.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Text('${tr('نتيجة الاختبار')}: ${ar(avg)}٪', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
        for (var i = 0; i < spots.length; i++)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text('${tr('السؤال')} ${ar(i + 1)}', style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
                const Spacer(),
                if (score[spots[i]] != null) Text('${ar(score[spots[i]]!)}٪', style: TextStyle(fontWeight: FontWeight.w800, color: score[spots[i]]! >= 90 ? kEmerald : _red)),
              ]),
              Text('${tr('اقرأ من قوله تعالى')}:', style: const TextStyle(fontSize: 12.5)),
              Text('${q.ayahs[spots[i]].text.split(' ').take(4).join(' ')} …',
                  textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 23, height: 2)),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(onPressed: () => _ask(spots[i]), icon: const Icon(Icons.mic_rounded), label: Text(score[spots[i]] == null ? tr('سمِّع') : tr('أعد'))),
              ),
            ]),
          ),
      ]),
    );
  }
}
