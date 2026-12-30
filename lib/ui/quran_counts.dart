import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_lines.dart';

/// Counting the words of the Quran from the text kept inside the app (no network).
/// The counting is of whole words as written in ordinary spelling, without the marks.
class QCount {
  QCount._();
  static final QCount I = QCount._();

  bool ready = false;
  late final List<List<String>> words; // the words of each ayah, by its place among the 6236
  final Map<String, int> freq = {};
  int mushafWords = 0;

  /// Letters that join the front of a word: «و ف ب ل ك» and what is built of them, with «ال».
  static const pre = [
    '', 'و', 'ف', 'ب', 'ل', 'ك', 'ول', 'وب', 'فل', 'فب', 'وك', 'لل', 'ولل', 'فلل', 'بال', 'وبال', 'فبال', 'وال', 'فال', 'ال', 'كال', 'وكال', 'ا', 'اف', 'او'
  ];

  /// The forms of the Name, each as it is written.
  static const allah = ['الله', 'والله', 'بالله', 'لله', 'ولله', 'تالله', 'فالله', 'فلله', 'ابالله', 'وتالله'];

  void build() {
    if (ready) return;
    final q = QuranData.I;
    final n = q.norm;
    words = List.generate(n.length, (g) {
      final ws = n[g].replaceAll('﻿', '').split(' ')..removeWhere((e) => e.isEmpty);
      for (final w in ws) {
        freq[w] = (freq[w] ?? 0) + 1;
      }
      return ws;
    });
    final lay = MushafLayout.I;
    if (lay.ready) {
      for (final p in lay.hafsPages) {
        for (final l in p) {
          for (final w in l.words) {
            if (w.end) continue;
            mushafWords++;
          }
        }
      }
    }
    ready = true;
  }

  int count(Iterable<String> forms) => forms.fold(0, (a, f) => a + (freq[f] ?? 0));

  /// The forms of [stem] found in the text, with the joined letters before it (and the alif of
  /// the accusative after it when [acc]).
  Map<String, int> formsOf(String stem, {bool acc = false}) {
    final out = <String, int>{};
    for (final p in pre) {
      for (final s in acc ? const ['', 'ا'] : const ['']) {
        final k = '$p$stem$s';
        final c = freq[k];
        if (c != null) out[k] = c;
      }
    }
    return out;
  }

  /// Every ayah that holds one of [forms], with how many times.
  List<(int, int)> places(Set<String> forms) {
    final out = <(int, int)>[];
    for (var g = 0; g < words.length; g++) {
      var c = 0;
      for (final w in words[g]) {
        if (forms.contains(w)) c++;
      }
      if (c > 0) out.add((g, c));
    }
    return out;
  }
}

/// (the name as shown, its stems in plain spelling, whether it takes the accusative alif)
const _names = <(String, List<String>, bool)>[
  ('محمد ﷺ', ['محمد'], false),
  ('أحمد ﷺ', ['احمد'], false),
  ('آدم', ['ادم'], false),
  ('إدريس', ['ادريس'], false),
  ('نوح', ['نوح'], true),
  ('إبراهيم', ['ابراهيم'], false),
  ('لوط', ['لوط'], true),
  ('إسماعيل', ['اسماعيل'], false),
  ('إسحاق', ['اسحاق'], false),
  ('يعقوب', ['يعقوب'], false),
  ('يوسف', ['يوسف'], false),
  ('شعيب', ['شعيب'], true),
  ('أيوب', ['ايوب'], false),
  ('موسى', ['موسي'], false),
  ('هارون', ['هارون'], false),
  ('داود', ['داوود', 'داود'], false),
  ('سليمان', ['سليمان'], false),
  ('يونس', ['يونس'], false),
  ('زكريا', ['زكريا'], false),
  ('عيسى', ['عيسي'], false),
  ('مريم', ['مريم'], false),
  ('لقمان', ['لقمان'], false),
  ('عمران', ['عمران'], false),
  ('جبريل', ['جبريل'], false),
  ('إبليس', ['ابليس'], false),
  ('فرعون', ['فرعون'], false),
  ('هامان', ['هامان'], false),
  ('طالوت', ['طالوت'], false),
  ('جالوت', ['جالوت'], false),
  ('جهنم', ['جهنم'], false),
  ('رمضان', ['رمضان'], false),
];

class QuranCountsScreen extends StatefulWidget {
  const QuranCountsScreen({super.key});
  @override
  State<QuranCountsScreen> createState() => _QuranCountsScreenState();
}

class _QuranCountsScreenState extends State<QuranCountsScreen> {
  final _c = TextEditingController();
  String _q = '';
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 60), () {
      QCount.I.build();
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _open(String title, Map<String, int> forms) {
    if (forms.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountPlacesScreen(title: title, forms: forms)));
  }

  Widget _row(String label, int n, VoidCallback? onTap, {String? note, bool strong = false}) {
    final brown = brownOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: strong ? 17 : 15.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w600, height: 1.4)),
              if (note != null) Text(note, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.5)),
            ]),
          ),
          Text(ar(n), style: TextStyle(fontSize: strong ? 20 : 17, fontWeight: FontWeight.w800, color: brown)),
          if (onTap != null) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Sf.chevron_left_rounded, size: 20, color: softInk(context))),
        ]),
      ),
    );
  }

  Widget _card(List<Widget> rows) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: softInk(context).withValues(alpha: 0.18)),
              rows[i],
            ],
          ]),
        ),
      );

  Widget _fact(String label, String value, {String? note}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.4)),
              if (note != null) Text(note, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.55)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: brownOf(context))),
        ]),
      );

  String _n(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final qc = QCount.I;
    final q = QuranData.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أعداد القرآن'))),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 120),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: TextField(
                    controller: _c,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _q = normalizeAr(v).replaceAll(' ', '')),
                    decoration: InputDecoration(
                      hintText: tr('اكتب كلمة لتعرف كم مرة وردت'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      suffixIcon: _q.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Sf.close_rounded),
                              onPressed: () {
                                _c.clear();
                                setState(() => _q = '');
                              }),
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (_q.isNotEmpty) ..._search(qc),
                if (_q.isEmpty) ...[
                  const SectionTitle('لفظ الجلالة'),
                  _card([
                    _row('لفظ الجلالة «الله»', qc.count(QCount.allah), () => _open('لفظ الجلالة', {for (final f in QCount.allah) if (qc.freq[f] != null) f: qc.freq[f]!}),
                        note: tr('مجموع الصيغ التي تحته'), strong: true),
                    for (final f in QCount.allah)
                      if (qc.freq[f] != null) _row(_show(f), qc.freq[f]!, () => _open(_show(f), {f: qc.freq[f]!})),
                    if (qc.freq['اللهم'] != null)
                      _row('اللهم', qc.freq['اللهم']!, () => _open('اللهم', {'اللهم': qc.freq['اللهم']!}), note: tr('لم تُحسب في المجموع')),
                  ]),
                  const SectionTitle('أسماء وردت في القرآن'),
                  _card([
                    for (final it in _names)
                      _nameRow(qc, it),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                    child: Text(tr('العدّ للاسم وحده وما اتصل بأوله من حروف مثل الواو والباء واللام، من نص القرآن المحفوظ في التطبيق.'),
                        style: TextStyle(fontSize: 12, color: softInk(context), height: 1.6)),
                  ),
                  const SectionTitle('أعداد عامة'),
                  _card([
                    _fact(tr('السور'), ar(114)),
                    _fact(tr('السور المكية'), ar([for (var s = 1; s <= 114; s++) if (q.surahMeccan[s]) s].length), note: tr('بحسب ما في مصحف المدينة')),
                    _fact(tr('السور المدنية'), ar([for (var s = 1; s <= 114; s++) if (!q.surahMeccan[s]) s].length)),
                    _fact(tr('الآيات'), _n(q.ayahs.length), note: tr('بالعدّ الكوفي، وهو عدّ مصحف المدينة برواية حفص')),
                    _fact(tr('الأجزاء'), ar(30)),
                    _fact(tr('الأحزاب'), ar(60)),
                    _fact(tr('أرباع الأحزاب'), ar(240)),
                    _fact(tr('صفحات مصحف المدينة'), ar(604)),
                    _fact(tr('مواضع السجود'), ar(q.ayahs.where((a) => a.sajda).length), note: tr('المعلَّمة في مصحف المدينة')),
                  ]),
                  const SectionTitle('عدد الكلمات'),
                  _card([
                    _fact(tr('عن عطاء بن يسار'), _n(77439), note: tr('رواه الفضل بن شاذان، ونقله القرطبي في مقدمة تفسيره')),
                    if (qc.mushafWords > 0) _fact(tr('كلمات مصحف المدينة كما رُسمت'), _n(qc.mushafWords), note: tr('عدّها التطبيق من صفحات المصحف، وما اتصل رسمه عُدّ كلمة واحدة')),
                  ]),
                  const SectionTitle('عدد الحروف'),
                  _card([
                    _fact(tr('عن عطاء بن يسار'), _n(323015)),
                    _fact(tr('عن مجاهد'), _n(321180)),
                    _fact(tr('ما أحصاه القرّاء للحجّاج'), _n(340740)),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                    child: Text(tr('اختلفت أعداد الحروف والكلمات عند العلماء لاختلاف طريقة العدّ، كعدّ الحرف المشدّد حرفًا أو حرفين. والأقوال من مقدمة تفسير القرطبي.'),
                        style: TextStyle(fontSize: 12, color: softInk(context), height: 1.6)),
                  ),
                  const SectionTitle('عدد الآيات عند أهل العدّ'),
                  _card([
                    _fact(tr('الكوفي'), _n(6236), note: tr('وعليه مصحف المدينة')),
                    _fact(tr('المدني الأول'), _n(6217)),
                    _fact(tr('المدني الأخير'), _n(6214)),
                    _fact(tr('المكي'), _n(6219), note: tr('وقيل 6210')),
                    _fact(tr('البصري'), _n(6204), note: tr('وقيل 6205')),
                    _fact(tr('الشامي'), _n(6226), note: tr('وقيل 6225')),
                    _fact(tr('الحمصي'), _n(6232)),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                    child: Text(tr('الاختلاف في مواضع رؤوس الآيات لا في نص القرآن، فالقرآن واحد عند الجميع. والأعداد من «البيان في عدّ آي القرآن» للداني.'),
                        style: TextStyle(fontSize: 12, color: softInk(context), height: 1.6)),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _nameRow(QCount qc, (String, List<String>, bool) it) {
    final forms = <String, int>{for (final s in it.$2) ...qc.formsOf(s, acc: it.$3)};
    final total = forms.values.fold(0, (a, b) => a + b);
    return _row(it.$1, total, total == 0 ? null : () => _open(it.$1, forms));
  }

  String _show(String f) => const {'ابالله': 'أبالله'}[f] ?? f;

  List<Widget> _search(QCount qc) {
    final exact = qc.freq[_q] ?? 0;
    final forms = qc.formsOf(_q, acc: true);
    final total = forms.values.fold(0, (a, b) => a + b);
    final list = forms.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [
      const SizedBox(height: 8),
      if (total == 0)
        Padding(
          padding: const EdgeInsets.all(30),
          child: Text(tr('لم ترد هذه الكلمة بهذا اللفظ. اكتبها كما تُكتب في الإملاء المعتاد، كلمة واحدة.'),
              textAlign: TextAlign.center, style: TextStyle(color: softInk(context), height: 1.7)),
        )
      else
        _card([
          _row('«$_q» ${tr('وما اتصل بها')}', total, () => _open(_q, forms), note: tr('الكلمة وحدها، ومع الواو والفاء والباء واللام وأل'), strong: true),
          if (exact > 0 && forms.length > 1) _row('«$_q» ${tr('وحدها')}', exact, () => _open(_q, {_q: exact})),
          for (final e in list)
            if (e.key != _q) _row(e.key, e.value, () => _open(e.key, {e.key: e.value})),
        ]),
    ];
  }
}

/// The places of a word: each ayah with the word coloured, and the mushaf page behind a touch.
class CountPlacesScreen extends StatelessWidget {
  final String title;
  final Map<String, int> forms;
  const CountPlacesScreen({super.key, required this.title, required this.forms});

  @override
  Widget build(BuildContext context) {
    final set = forms.keys.toSet();
    final places = QCount.I.places(set);
    final total = places.fold(0, (a, e) => a + e.$2);
    final q = QuranData.I;
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
          child: Row(children: [
            Text('${ar(total)} ${tr('مرة')}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: brown)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${tr('في')} ${ar(places.length)} ${tr('آية')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: softInk(context))),
            ),
            if (places.isNotEmpty)
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountFlipScreen(title: title, places: places, start: 0))),
                icon: const Icon(Sf.menu_book_rounded, size: 18),
                label: Text(tr('تصفّح المواضع')),
              ),
          ]),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 120),
            itemCount: places.length,
            separatorBuilder: (_, __) => Divider(height: 1, indent: 18, endIndent: 18, color: softInk(context).withValues(alpha: 0.16)),
            itemBuilder: (context, i) {
              final g = places[i].$1;
              final ay = q.ayahs[g];
              final raw = q.clean[g].replaceAll('﻿', '').split(' ');
              return InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CountFlipScreen(title: title, places: places, start: i))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 11, 18, 11),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text('${ar(i + 1)}', style: TextStyle(fontSize: 12, color: softInk(context), fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Text('${surahName(ay.s)} ${ar(ay.a)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
                      const SizedBox(width: 8),
                      Text('${tr('صفحة')} ${ar(ay.page)}', style: TextStyle(fontSize: 12, color: softInk(context))),
                      if (places[i].$2 > 1) ...[
                        const Spacer(),
                        Text('${ar(places[i].$2)} ${tr('مرات')}', style: TextStyle(fontSize: 12, color: brown, fontWeight: FontWeight.w700)),
                      ],
                    ]),
                    const SizedBox(height: 5),
                    Text.rich(
                      TextSpan(children: [
                        for (final w in raw)
                          TextSpan(
                              text: '$w ',
                              style: set.contains(normalizeAr(w))
                                  ? TextStyle(color: const Color(0xFFB3261E), fontWeight: FontWeight.w800, backgroundColor: const Color(0xFFB3261E).withValues(alpha: 0.08))
                                  : null),
                      ]),
                      textDirection: TextDirection.rtl,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16.5, height: 1.9),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Turning through the places one after another on the mushaf's own pages, the ayah tinted.
class CountFlipScreen extends StatefulWidget {
  final String title;
  final List<(int, int)> places;
  final int start;
  const CountFlipScreen({super.key, required this.title, required this.places, required this.start});
  @override
  State<CountFlipScreen> createState() => _CountFlipScreenState();
}

class _CountFlipScreenState extends State<CountFlipScreen> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _i = widget.start;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int d) {
    final n = (_i + d).clamp(0, widget.places.length - 1);
    if (n != _i) _pc.animateToPage(n, duration: const Duration(milliseconds: 320), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final ay = q.ayahs[widget.places[_i].$1];
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text('${tr('موضع')} ${ar(_i + 1)} ${tr('من')} ${ar(widget.places.length)} • ${surahName(ay.s)} ${ar(ay.a)}', style: TextStyle(fontSize: 12.5, color: softInk(context))),
        ]),
      ),
      body: Stack(children: [
        // the mushaf turns from right to left whatever the language of the app
        Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
          controller: _pc,
          itemCount: widget.places.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (context, i) {
            final g = widget.places[i].$1;
            final page = q.ayahs[g].page.clamp(1, 604);
            return FutureBuilder<bool>(
              future: MushafLayout.I.ensureFont(page),
              builder: (context, snap) => snap.connectionState != ConnectionState.done
                  ? const Center(child: CircularProgressIndicator())
                  : MushafLinesPage(page: page, selectedG: g, onLongPress: (_) {}, compact: true),
            );
          },
        ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.of(context).padding.bottom + 96,
          child: Center(
            child: Glass(
              radius: 26,
              tint: 0.92,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: tr('السابق'), onPressed: _i > 0 ? () => _go(-1) : null, icon: const Icon(Sf.chevron_right_rounded, size: 30)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('${ar(_i + 1)} / ${ar(widget.places.length)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: brown)),
                ),
                IconButton(tooltip: tr('التالي'), onPressed: _i < widget.places.length - 1 ? () => _go(1) : null, icon: const Icon(Sf.chevron_left_rounded, size: 30)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
