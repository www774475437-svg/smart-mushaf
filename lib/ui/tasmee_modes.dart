import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';

import '../services/day_store.dart';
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

/// The pages he has memorized: those marked on the map, those finished in the guided way, and the
/// pages of the surahs he marked memorized.
Set<int> memorizedPages() {
  final q = QuranData.I;
  final st = UserStore.I;
  final out = <int>{...st.pageStatus.keys};
  for (final h in DayStore.I.hifzDone) {
    final p = (h['page'] as num?)?.toInt();
    if (p != null) out.add(p);
  }
  for (final s in st.memorized) {
    if (s < 1 || s > 114) continue;
    for (var g = q.surahStart[s]; g <= q.surahEndG(s); g++) {
      out.add(q.ayahs[g].page);
    }
  }
  return out;
}

class _PageLinkScreenState extends State<PageLinkScreen> {
  /// A join is named by its first page: the end of [p] with the start of [p]+1.
  Set<int> mastered = {};
  List<int> joins = [];
  int tab = 0; // 0 new, 1 mastered
  int? page;
  final Map<int, int> last = {};
  SharedPreferences? _p;

  static const int _pass = 95;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await DayStore.I.load();
    final p = _p = await SharedPreferences.getInstance();
    mastered = {...(p.getStringList('linkDone') ?? const []).map(int.parse)};
    final mem = memorizedPages();
    joins = [for (var i = 1; i < 604; i++) if (mem.contains(i) && mem.contains(i + 1)) i];
    page = _firstNew();
    if (mounted) setState(() {});
  }

  List<int> get _shown => [for (final j in joins) if (mastered.contains(j) == (tab == 1)) j];

  int? _firstNew() {
    for (final j in joins) {
      if (!mastered.contains(j)) return j;
    }
    return null;
  }

  (int, int) _range(int pg) {
    final q = QuranData.I;
    final a = q.pageAyahs[pg], b = q.pageAyahs[pg + 1];
    final tail = a.length >= 2 ? a[a.length - 2] : a.first;
    final to = b.length >= 2 ? b[1] : b.last;
    return (tail, to);
  }

  Future<void> _go(int pg) async {
    final (from, to) = _range(pg);
    final t = DateTime.now().millisecondsSinceEpoch;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TasmeeScreen(page: QuranData.I.ayahs[from].page, fromG: from, toG: to, rangeName: 'ربط الصفحات')));
    // back on this page when he presses «تم»
    final r = TasmeeScreen.lastResult;
    if (!mounted || r == null || r.$3 < t || r.$1 + r.$2 < 3) return;
    final pct = (r.$1 * 100 / (r.$1 + r.$2)).round();
    last[pg] = pct;
    if (pct >= _pass) {
      mastered.add(pg);
      _p?.setStringList('linkDone', [for (final m in mastered) '$m']);
      final next = _firstNew();
      toast(context, next == null ? 'أتقنتَ كل الروابط، ما شاء الله' : 'أتقنتَ هذا الربط (${ar(pct)}٪). التالي: صفحة ${ar(next)}');
      setState(() => page = tab == 0 ? next : page);
    } else {
      toast(context, 'الربط يحتاج تثبيتًا (${ar(pct)}٪). أعده حتى يبلغ ${ar(_pass)}٪');
      setState(() {});
    }
  }

  Widget _tabs(ColorScheme cs) {
    Widget one(int i, String t, int n) {
      final sel = tab == i;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() {
            tab = i;
            final l = _shown;
            page = l.isEmpty ? null : (l.contains(page) ? page : l.first);
          }),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? cs.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: sel ? Border.all(color: kEmerald, width: 1.4) : null,
            ),
            child: Text('${tr(t)}  ${ar(n)}', style: TextStyle(fontWeight: FontWeight.w800, color: sel ? kEmerald : cs.onSurfaceVariant)),
          ),
        ),
      );
    }

    final nNew = joins.where((j) => !mastered.contains(j)).length;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(13)),
      child: Row(children: [one(0, 'لم تُتقن', nNew), const SizedBox(width: 4), one(1, 'المتقنة', joins.length - nNew)]),
    );
  }

  Widget _btn(String t, IconData i, VoidCallback onTap, {bool soft = false}) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: soft ? Colors.transparent : kEmerald.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: soft ? cs.outlineVariant : kEmerald, width: soft ? 1 : 1.6)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: soft ? cs.onSurfaceVariant : kEmerald),
            const SizedBox(width: 10),
            Text(tr(t), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: soft ? cs.onSurface : kEmerald)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final cs = Theme.of(context).colorScheme;
    final shown = _shown;
    final pg = page;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ربط الصفحات'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
        _tabs(cs),
        const SizedBox(height: 14),
        if (joins.isEmpty)
          Padding(
            padding: const EdgeInsets.all(26),
            child: Text(tr('الربط يكون بين صفحتين حفظتهما. علِّم صفحاتك المحفوظة في خريطة الحفظ، أو احفظ بطريقة الحفظ، فتظهر هنا روابطها.'),
                textAlign: TextAlign.center, style: const TextStyle(height: 1.9)),
          )
        else if (pg == null || shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(26),
            child: Text(tab == 0 ? tr('أتقنتَ كل روابط محفوظك، ما شاء الله. راجعها من «المتقنة».') : tr('لم تُتقن ربطًا بعد.'),
                textAlign: TextAlign.center, style: const TextStyle(height: 1.9)),
          )
        else ...[
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text('${tr('صفحة')} ${ar(pg)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.link_rounded, color: kGoldDeep, size: 20)),
                Text('${tr('صفحة')} ${ar(pg + 1)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (mastered.contains(pg)) const Icon(Icons.verified_rounded, color: kEmerald, size: 22),
                if (last[pg] != null) Text(' ${ar(last[pg]!)}٪', style: TextStyle(fontWeight: FontWeight.w800, color: last[pg]! >= _pass ? kEmerald : _red)),
              ]),
              Text(surahName(q.surahOfPage(pg)), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              const Divider(height: 22),
              Text(tr('آخر الصفحة'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
              const SizedBox(height: 4),
              Text([for (final g in q.pageAyahs[pg].skip(math.max(0, q.pageAyahs[pg].length - 2))) '${q.ayahs[g].text} ﴿${ar(q.ayahs[g].a)}﴾'].join(' '),
                  textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: TextStyle(fontFamily: quranFont(), fontSize: 22, height: 2.1)),
              const SizedBox(height: 8),
              Text(tr('ثم تكمل أنت من أول الصفحة التالية غيبًا'), style: TextStyle(fontSize: 13, height: 1.7, color: cs.onSurfaceVariant)),
            ]),
          ),
          const SizedBox(height: 14),
          _btn(mastered.contains(pg) ? 'راجع الربط' : 'سمِّع الربط', Icons.mic_rounded, () => _go(pg)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _btn('السابق', Icons.chevron_right_rounded, () {
              final i = shown.indexOf(pg);
              if (i > 0) setState(() => page = shown[i - 1]);
            }, soft: true)),
            const SizedBox(width: 10),
            Expanded(
                child: _btn('التالي', Icons.chevron_left_rounded, () {
              final i = shown.indexOf(pg);
              if (i >= 0 && i < shown.length - 1) setState(() => page = shown[i + 1]);
            }, soft: true)),
          ]),
          const SizedBox(height: 18),
          Text(tab == 0 ? tr('روابط لم تُتقن') : tr('روابط أتقنتها'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final j in shown.take(120))
              InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => setState(() => page = j),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: j == pg ? kEmerald.withValues(alpha: 0.10) : Colors.transparent,
                    border: Border.all(color: j == pg ? kEmerald : cs.outlineVariant, width: j == pg ? 1.5 : 1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text('${ar(j)} – ${ar(j + 1)}', style: TextStyle(fontWeight: FontWeight.w700, color: j == pg ? kEmerald : cs.onSurface)),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('${tr('يُعدّ الربط متقنًا إذا بلغ تسميعه')} ${ar(_pass)}٪.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
        ],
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

  Widget _btn(String t, IconData i, VoidCallback onTap, {bool soft = false, double h = 56}) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: soft ? Colors.transparent : kEmerald.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: soft ? cs.outlineVariant : kEmerald, width: soft ? 1 : 1.6)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: h,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: soft ? cs.onSurfaceVariant : kEmerald, size: 21),
            const SizedBox(width: 8),
            Text(tr(t), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: soft ? cs.onSurface : kEmerald)),
          ]),
        ),
      ),
    );
  }

  void _setJuz(int j) => setState(() {
        juz = j.clamp(1, 30);
        spots = [];
        score.clear();
      });

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final cs = Theme.of(context).colorScheme;
    final done = score.length == spots.length && spots.isNotEmpty;
    final avg = score.isEmpty ? 0 : (score.values.reduce((a, b) => a + b) / score.length).round();
    final p1 = q.ayahs[q.juzStartG[juz]].page, p2 = q.ayahs[_end].page;
    return Scaffold(
      appBar: AppBar(title: Text(tr('اختبار الجزء'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
        // the juz, large in the middle, with a step on each side
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6))),
          child: Row(children: [
            IconButton(onPressed: juz > 1 ? () => _setJuz(juz - 1) : null, icon: const Icon(Icons.chevron_right_rounded, size: 30)),
            Expanded(
              child: Column(children: [
                Text('${tr('الجزء')} ${ar(juz)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text('${surahName(q.ayahs[q.juzStartG[juz]].s)} • ${tr('الصفحات')} ${ar(p1)}–${ar(p2)}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              ]),
            ),
            IconButton(onPressed: juz < 30 ? () => _setJuz(juz + 1) : null, icon: const Icon(Icons.chevron_left_rounded, size: 30)),
          ]),
        ),
        const SizedBox(height: 12),
        _btn(spots.isEmpty ? 'ابدأ الاختبار' : 'أسئلة أخرى', spots.isEmpty ? Icons.play_arrow_rounded : Icons.refresh_rounded, _draw, soft: spots.isNotEmpty),
        if (spots.isEmpty)
          Padding(
              padding: const EdgeInsets.fromLTRB(10, 22, 10, 0),
              child: Column(children: [
                for (final l in const [
                  ('١', 'تُسحب خمسة مواضع متفرقة من الجزء.'),
                  ('٢', 'في كل موضع تُعطى أول الآية.'),
                  ('٣', 'تكمل منها خمس آيات غيبًا، ويسمعك التطبيق.'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(border: Border.all(color: kGoldDeep, width: 1.4), borderRadius: BorderRadius.circular(7)),
                        child: Text(l.$1, style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(tr(l.$2), style: const TextStyle(height: 1.7))),
                    ]),
                  ),
              ])),
        if (spots.isNotEmpty) ...[
          const SizedBox(height: 14),
          // where he stands: five marks, one for each question
          Row(children: [
            for (var i = 0; i < spots.length; i++)
              Expanded(
                child: Container(
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: score[spots[i]] == null ? cs.outlineVariant.withValues(alpha: 0.5) : (score[spots[i]]! >= 90 ? kEmerald : _red),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text('${ar(score.length)} ${tr('من')} ${ar(spots.length)}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ],
        if (done)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              border: Border.all(color: avg >= 90 ? kEmerald : _red, width: 1.6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              Text('${ar(avg)}٪', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: avg >= 90 ? kEmerald : _red)),
              Text(avg >= 90 ? tr('حفظك لهذا الجزء متين، ما شاء الله') : tr('راجع المواضع الحمراء ثم أعد الاختبار'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        for (var i = 0; i < spots.length; i++)
          Container(
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: kGoldDeep, borderRadius: BorderRadius.circular(7)),
                    child: Text(ar(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${surahName(q.ayahs[spots[i]].s)} • ${tr('صفحة')} ${ar(q.ayahs[spots[i]].page)}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600))),
                  if (score[spots[i]] != null)
                    Text('${ar(score[spots[i]]!)}٪', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: score[spots[i]]! >= 90 ? kEmerald : _red)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                child: Text('${q.ayahs[spots[i]].text.split(' ').take(4).join(' ')} …',
                    textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 24, height: 2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _btn(score[spots[i]] == null ? 'سمِّع من هنا' : 'أعد التسميع', Icons.mic_rounded, () => _ask(spots[i]), soft: score[spots[i]] != null, h: 48),
              ),
            ]),
          ),
      ]),
    );
  }
}
