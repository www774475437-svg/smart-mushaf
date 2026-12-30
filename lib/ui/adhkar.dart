import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';

import '../data/browse_data.dart';
import '../data/quran.dart';
import '../services/day_store.dart';
import '../services/rate_ask.dart';
import '../services/umrah_pts.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import 'common.dart';
import 'fiqh_book.dart';
import 'reader.dart';

/// Chapters of «حصن المسلم» that the book of al-Badr explains, by a part of the chapter's title there.
const _explained = <int, String>{
  0: 'أذكار طرفي النهار',
  1: 'ومن أذكار النوم',
  2: 'أذكار الاستيقاظ من النوم',
  7: 'أذكار الخروج من المنزل',
  8: 'أذكار دخول المنزل',
  12: 'ما يقوله من سمع الأذان',
  17: 'أذكار استفتاح الصلاة',
  23: 'أذكار التشهد',
  26: 'الأذكار بعد السلام',
  27: 'دعاء الاستخارة',
  31: 'دعاء القنوت',
  33: 'دعاء الغم والهم والحزن',
  34: 'أذكار الكرب',
  40: 'ما يقوله من عليه دين',
  62: 'دعاء الاستسقاء',
  66: 'ما يقال عند رؤية الهلال',
  68: 'أذكار الطعام والشراب',
  76: 'ما يقال عند العطاس',
  81: 'ما يقال عند الغضب',
  84: 'كفارة المجلس',
  95: 'أذكار ركوب الدابة والسفر',
};

/// The page of «فقه الأدعية والأذكار» on which each dhikr stands by its own words (the chapter, the dhikr's
/// place in it, the page), found by matching the two books word for word.
const _explainedAt = <int, Map<int, int>>{
  0: {2: 595, 3: 599, 4: 578, 8: 597, 9: 603, 10: 601, 11: 588, 16: 597, 17: 784, 18: 595, 19: 617, 20: 613, 22: 589},
  1: {2: 633, 3: 644, 4: 644, 5: 644, 8: 647, 9: 652, 10: 601, 12: 638},
  2: {0: 600, 1: 656, 2: 660},
  3: {0: 685},
  6: {0: 866, 1: 691, 2: 881},
  7: {0: 672, 1: 675},
  10: {0: 695},
  11: {0: 695},
  12: {1: 701, 3: 702},
  14: {0: 875},
  17: {0: 704, 1: 705, 2: 706, 3: 712, 5: 711},
  18: {1: 714, 2: 714, 3: 716, 4: 715},
  19: {1: 721, 2: 719},
  20: {1: 714, 2: 714, 3: 716, 4: 715, 5: 725, 6: 724},
  21: {0: 726},
  23: {0: 727},
  24: {0: 702, 1: 730},
  25: {0: 731, 1: 732, 2: 577, 3: 577, 4: 745, 6: 733, 7: 734},
  26: {1: 742, 2: 742, 3: 743, 6: 879, 7: 613},
  27: {0: 751},
  29: {0: 664},
  31: {0: 746, 1: 724},
  33: {0: 761},
  34: {0: 756, 1: 756, 2: 759, 3: 756},
  35: {0: 766},
  40: {0: 775},
  48: {0: 796, 1: 798},
  50: {0: 579},
  51: {0: 800},
  52: {0: 772},
  54: {0: 806, 1: 808, 3: 809},
  56: {0: 811},
  57: {0: 810},
  59: {0: 813},
  60: {1: 822},
  61: {0: 823},
  62: {0: 818},
  65: {0: 817},
  66: {0: 831},
  67: {0: 852},
  69: {0: 851, 1: 852},
  71: {0: 853},
  72: {0: 853},
  75: {0: 876},
  76: {0: 861},
  78: {0: 867},
  79: {0: 868},
  80: {0: 868},
  81: {0: 872},
  82: {0: 878},
  84: {0: 881},
  91: {0: 793},
  95: {0: 840},
  96: {0: 846},
  97: {0: 879},
  99: {0: 843},
  100: {0: 842},
  103: {0: 589},
  106: {0: 702},
  107: {0: 855, 2: 855},
  108: {0: 858},
  109: {0: 879},
  123: {0: 787},
  128: {0: 576, 4: 724, 5: 576},
  129: {0: 607, 3: 658, 11: 658},
};

/// The big slanted card that opens the book «فقه الأدعية والأذكار».
class FiqhBookCard extends StatelessWidget {
  const FiqhBookCard({super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FiqhBookScreen())),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF3C362D), Color(0xFF2A251E), Color(0xFF1C1914)],
            ),
            boxShadow: const [BoxShadow(color: Color(0x335A4020), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Row(children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x66F1D9A6)),
              ),
              child: const Icon(Sf.auto_stories_rounded, color: Color(0xFFF6E3B8), size: 34),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('فقه الأدعية والأذكار'),
                    style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.5)),
                Text(tr('عبد الرزاق بن عبد المحسن البدر'),
                    style: TextStyle(color: Color(0xFFF1D9A6), fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.6)),
                SizedBox(height: 4),
                Text(tr('شرح الأذكار والأدعية ومعانيها في ثلاثة أجزاء'),
                    style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.5)),
              ]),
            ),
            const FwdIcon(color: Color(0xFFF1D9A6), size: 28),
          ]),
        ),
      ),
    );
  }
}

/// «الأذكار»: the book card on top, the daily ones as large buttons, then every chapter under its heading.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});
  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    AdhkarData.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(DhikrCat c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DhikrScreen(cat: c)));

  @override
  Widget build(BuildContext context) {
    final cats = AdhkarData.I.cats;
    final q = _q.trim();
    return Scaffold(
      backgroundColor: pageTint(context, adhkarTone),
      appBar: GlassAppBar(title: Text(tr('الأذكار')), backgroundColor: pageTint(context, adhkarTone)),
      body: cats.isEmpty
          ? const LoadingBody()
          : ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                const FiqhBookCard(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v),
                    decoration: InputDecoration(
                      hintText: tr('بحث في الأذكار'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (q.isEmpty) ...[
                  const SectionTitle('أذكار اليوم'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      _Daily('الصباح والمساء', Sf.wb_twilight_rounded, const Color(0xFFB07A2A), () => _open(cats[0])),
                      const SizedBox(width: 10),
                      _Daily('النوم', Sf.nightlight_round, const Color(0xFF4A5A94), () => _open(cats[1])),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      _Daily('الاستيقاظ', Sf.wb_sunny_rounded, const Color(0xFF7A8A3A), () => _open(cats[2])),
                      const SizedBox(width: 10),
                      _Daily('بعد الصلاة', Sf.mosque_rounded, const Color(0xFF2F6F5E), () => _open(cats[26])),
                    ]),
                  ),
                  for (final g in AdhkarData.groups) ...[
                    SectionTitle(g.$1),
                    RowsCard(tone: adhkarTone, [
                      for (final i in g.$2)
                        if (i < cats.length) (cats[i].title, null, () => _open(cats[i])),
                    ]),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 18, 26, 0),
                    child: Text(tr('الأذكار من كتاب «حصن المسلم» لسعيد بن علي بن وهف القحطاني.'),
                        style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Builder(builder: (context) {
                    final hits = [
                      for (final c in cats)
                        if (c.title.contains(q) || c.items.any((d) => _plain(d.text).contains(_plain(q)))) c,
                    ];
                    if (hits.isEmpty) {
                      return Padding(padding: EdgeInsets.all(30), child: Center(child: Text(tr('لا نتائج'))));
                    }
                    return RowsCard([for (final c in hits) (c.title, null, () => _open(c))]);
                  }),
                ],
              ],
            ),
    );
  }
}

final RegExp _tashkeel = RegExp('[\u064B-\u065F\u0670\u0640]');
String _plain(String s) => s.replaceAll(_tashkeel, '');

class _Daily extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Daily(this.title, this.icon, this.color, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        child: Row(children: [
          TintSquare(icon, color, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, maxLines: 1, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.4)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One chapter: each remembrance in its own card, with a counter to press as many times as it is said.
class DhikrScreen extends StatefulWidget {
  final DhikrCat cat;

  /// The line of «اليوم» this chapter was opened from (adhkarM or adhkarE): saying the whole chapter ticks it.
  final String? dayKey;
  const DhikrScreen({super.key, required this.cat, this.dayKey});
  @override
  State<DhikrScreen> createState() => _DhikrScreenState();
}

class _DhikrScreenState extends State<DhikrScreen> {
  final Map<int, int> _done = {};

  void _tap(int i) {
    final need = widget.cat.items[i].count;
    final now = _done[i] ?? 0;
    if (now >= need) return;
    HapticFeedback.selectionClick();
    setState(() => _done[i] = now + 1);
    UserStore.I.addDhikr();
    if (now + 1 >= need) {
      HapticFeedback.mediumImpact();
      _whole();
    }
  }

  /// When every remembrance of the morning and evening is said, its line in «اليوم» is ticked by itself:
  /// the line he came from, or, opened from elsewhere, the morning's before noon and the evening's after.
  void _whole() {
    final items = widget.cat.items;
    for (var i = 0; i < items.length; i++) {
      if ((_done[i] ?? 0) < items[i].count) return;
    }
    // the Umrah contest: the remembrances of the morning and evening said whole, each by his own presses
    if (widget.cat.id == 0) UmrahPts.earn(adhkarSaid: true);
    if (items.length > 1) RateAsk.joy();
    final ds = DayStore.I;
    final k = widget.dayKey ?? (widget.cat.id == 0 ? (DateTime.now().hour < 12 ? 'adhkarM' : 'adhkarE') : null);
    if (k == null || !ds.items.contains(k) || ds.isDone(k)) return;
    ds.setDone(k, true);
    if (mounted) toast(context, tr('تمّت الأذكار، ووُضعت علامتها في «اليوم»'));
  }

  /// The chapters beside this one in the book.
  List<DhikrCat> _near() {
    final all = AdhkarData.I.cats;
    final at = all.indexWhere((c) => c.id == widget.cat.id);
    if (at < 0) return const [];
    final from = (at - 2).clamp(0, all.length);
    return [for (var i = from; i < all.length && i <= from + 5; i++) if (i != at) all[i]];
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.cat.items;
    final finished = [for (var i = 0; i < items.length; i++) (_done[i] ?? 0) >= items[i].count].where((x) => x).length;
    final chapter = _explained[widget.cat.id];
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final size = readSize();
        return Scaffold(
          appBar: GlassAppBar(
            title: Text(widget.cat.title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
            actions: const [TextSizeButton()],
          ),
          body: ListView(
            padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 40)),
            children: [
              // the head of the chapter: how much of it is said, in a ring, with a word on how to count
              if (items.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SoftCard(
                    tint: finished == items.length ? const Color(0xFF2E8B63) : null,
                    radius: 24,
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    child: Row(children: [
                      ProgressRing(
                        value: finished / items.length,
                        size: 58,
                        stroke: 6,
                        alive: false,
                        color: finished == items.length ? const Color(0xFF2E8B63) : brownOf(context),
                        child: finished == items.length
                            ? const Icon(Sf.check_rounded, size: 24, color: Color(0xFF2E8B63))
                            : Text('${ar(finished)}/${ar(items.length)}',
                                textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brownOf(context))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(finished == items.length ? tr('أتممت هذا الباب، تقبّل الله منك') : '${tr('قلتَ')} ${ar(finished)} ${tr('من')} ${ar(items.length)}',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                          Text(tr('اضغط على الذكر كلما قلته، فينقص عدّاده حتى يتمّ'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                        ]),
                      ),
                      if (_done.isNotEmpty)
                        IconButton(
                          tooltip: tr('إعادة العدّ'),
                          icon: Icon(Sf.refresh_rounded, size: 21, color: softInk(context)),
                          onPressed: () => setState(_done.clear),
                        ),
                    ]),
                  ),
                ),
              if (chapter != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    onTap: () => openFiqhChapter(context, chapter),
                    child: Row(children: [
                      Icon(Sf.auto_stories_rounded, color: brownOf(context)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(tr('شرح هذا الباب من «فقه الأدعية والأذكار»'),
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.5)),
                      ),
                      FwdIcon(color: softInk(context)),
                    ]),
                  ),
                ),
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _DhikrCard(
                    d: items[i],
                    at: items.length > 1 ? i + 1 : 0,
                    of: items.length,
                    chapter: chapter,
                    page: _explainedAt[widget.cat.id]?[i],
                    open: items.length <= 2,
                    done: _done[i] ?? 0,
                    size: size,
                    onTap: () => _tap(i),
                    onReset: () => setState(() => _done.remove(i)),
                  ),
                ),
              // the book it is from, and, under a chapter of one or two, the chapters beside it in the book
              if (items.length <= 2) ...[
                for (final (i, p) in [for (var i = 0; i < items.length; i++) (i, _explainedAt[widget.cat.id]?[i])])
                  if (p != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: FiqhHere(page: p, text: items[i].text, size: math.max(15, size - 6))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                  child: Text(tr('من كتاب «حصن المسلم» لسعيد بن علي بن وهف القحطاني.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                ),
                const SectionTitle('أبواب قريبة'),
                RowsCard(tone: brownOf(context), [
                  for (final c in _near()) (c.title, null, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DhikrScreen(cat: c)))),
                ]),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DhikrCard extends StatelessWidget {
  final Dhikr d;
  final int done;
  final double size;
  final VoidCallback onTap, onReset;

  /// The chapter of «فقه الأدعية والأذكار» that explains this remembrance, when there is one.
  final String? chapter;

  /// Its place in its chapter (0 when the chapter is this one alone), and how many the chapter holds.
  final int at, of;
  /// The page of the book on which this very dhikr is explained; and whether that is already shown under it.
  final int? page;
  final bool open;
  const _DhikrCard({this.page, this.open = false, required this.d, required this.done, required this.size, required this.onTap, required this.onReset, this.chapter, this.at = 0, this.of = 0});

  static final Map<String, List<int>> _found = {};

  /// The ayahs this remembrance is made of (empty when it is not from the Quran).
  static List<int> ayahsOf(String text) => _found.putIfAbsent(text, () {
        final q = QuranData.I;
        final t = normalizeAr(text);
        if (t.length < 14) return const [];
        final n = q.norm;
        final out = <int>[];
        var covered = 0;
        for (var g = 0; g < n.length && out.length < 12; g++) {
          if (n[g].length >= 12 && t.contains(n[g])) {
            out.add(g);
            covered += n[g].length;
          }
        }
        // an ayah only when most of the text is the ayah itself, not a hadith that quotes a few words
        return covered * 10 >= t.length * 6 ? out : const [];
      });

  void _explain(BuildContext context) {
    final gs = ayahsOf(d.text);
    if (gs.isEmpty) {
      if (page != null) {
        openFiqhPage(context, page!);
      } else if (chapter != null) {
        openFiqhChapter(context, chapter!);
      }
      return;
    }
    final q = QuranData.I;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        controller: SheetGrip.of(ctx),
        expand: false,
        initialChildSize: 1.0,
        maxChildSize: 1.0,
        minChildSize: 0.2,
        snap: true,
        snapSizes: const [0.5],
        snapAnimationDuration: const Duration(milliseconds: 260),
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 0, 18, 30), children: [
          Text(tr('الشرح'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          Text(tr('من التفسير الميسر'), style: TextStyle(fontSize: 12.5, color: softInk(ctx))),
          const SizedBox(height: 10),
          for (final g in gs) ...[
            Text('﴿${q.ayahs[g].text}﴾', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 22, height: 2.0)),
            FutureBuilder<String>(
              future: TafsirService.I.get('muyassar', g),
              builder: (c, sn) => Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: Text(sn.data ?? (sn.hasError ? tr('تعذّر تحميل التفسير') : '…'), textAlign: TextAlign.justify, style: const TextStyle(fontSize: 15.5, height: 1.9)),
              ),
            ),
            // the source: a touch opens the ayah in the mushaf, and the back arrow there returns here
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => MushafScreen.open(ctx, q.ayahs[g].page, flashG: g),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Icon(Sf.menu_book_rounded, size: 17, color: brownOf(ctx)),
                  const SizedBox(width: 6),
                  Text('${tr('المصدر')}: ${tr('سورة')} ${surahName(q.ayahs[g].s)}، ${tr('الآية')} ${ar(q.ayahs[g].a)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brownOf(ctx))),
                  const Spacer(),
                  FwdIcon(color: brownOf(ctx), size: 18),
                ]),
              ),
            ),
            const Divider(height: 22),
          ],
          if (chapter != null)
            SoftButton(label: tr('شرح الباب من «فقه الأدعية والأذكار»'), icon: Sf.auto_stories_rounded, soft: true, onTap: () => openFiqhChapter(ctx, chapter!)),
        ]),
      ),
    );
  }

  static String times(int n) {
    if (n == 1) return 'مرة واحدة';
    if (n == 2) return 'مرتان';
    if (n >= 3 && n <= 10) return '${ar(n)} مرات';
    return '${ar(n)} مرة';
  }

  @override
  Widget build(BuildContext context) {
    final full = done >= d.count;
    final brown = brownOf(context);
    final ayah = ayahsOf(d.text).isNotEmpty;
    final canExplain = ayah || ((page != null || chapter != null) && !(open && page != null));
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (at > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                  color: (full ? const Color(0xFF2E8B63) : brown).withValues(alpha: isDark(context) ? 0.2 : 0.11), borderRadius: BorderRadius.circular(20)),
              child: Text('${ar(at)} / ${ar(of)}',
                  textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: full ? const Color(0xFF2E8B63) : brown)),
            ),
          ),
        Text(ayah ? '﴿${d.text}﴾' : d.text,
            textAlign: TextAlign.justify,
            style: TextStyle(fontFamily: ayah ? quranFont() : 'Scheherazade', fontSize: size, height: 2.0, color: full ? softInk(context) : null)),
        const SizedBox(height: 8),
        Divider(height: 1, color: isDark(context) ? Colors.white10 : Colors.black12),
        Row(children: [
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  value: d.count == 0 ? 1 : (done / d.count).clamp(0.0, 1.0),
                  strokeWidth: 3.2,
                  color: full ? const Color(0xFF2E8B63) : brown,
                  backgroundColor: brown.withValues(alpha: 0.15),
                ),
              ),
              full
                  ? const Icon(Sf.check_rounded, size: 20, color: Color(0xFF2E8B63))
                  : Text(ar(d.count - done), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
            ]),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: d.count == 1 && canExplain
                  // said once: nothing to count, so the place gives the explanation instead
                  ? SizedBox(width: 112, child: SoftButton(label: tr('الشرح'), soft: true, height: 34, onTap: () => _explain(context)))
                  : Text(full ? tr('تمّ') : times(d.count),
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: full ? const Color(0xFF2E8B63) : softInk(context))),
            ),
          ),
          if (done > 0)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: tr('إعادة العدّ'),
              icon: Icon(Sf.refresh_rounded, size: 20, color: softInk(context)),
              onPressed: onReset,
            ),
          CopyShare(d.text),
        ]),
      ]),
    );
  }
}

/// «الدعاء»: its merits and manners from the book, then the supplications of the Quran and of the Sunnah.
class DuaScreen extends StatefulWidget {
  const DuaScreen({super.key});
  @override
  State<DuaScreen> createState() => _DuaScreenState();
}

class _DuaScreenState extends State<DuaScreen> {
  @override
  void initState() {
    super.initState();
    AdhkarData.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final cats = AdhkarData.I.cats;
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      backgroundColor: pageTint(context, duaTone),
      appBar: GlassAppBar(title: Text(tr('الأدعية من القرآن والسنة')), backgroundColor: pageTint(context, duaTone)),
      body: ListView(
        padding: barPad(context, const EdgeInsets.only(bottom: 40)),
        children: [
          const SectionTitle('الدعاء من القرآن والسنة'),
          RowsCard(tone: duaTone, [
            ('الدعاء من القرآن', '${ar(quranDuas.length)} دعاءً بنصّ المصحف', () => go(const QuranDuaScreen())),
            ('الدعاء من السنة', 'أبواب الأدعية المأثورة', () => go(const SunnahDuaScreen())),
          ]),
          const SectionTitle('فضائل وآداب الدعاء'),
          RowsCard(tone: duaTone, [
            for (final t in const [
              ('فضل الدعاء', 'فضل الدعاء'),
              ('شروط إجابة الدعاء وموانعها', 'إجابة الدعاء موقوفةٌ'),
              ('أسباب إجابة الدعاء', 'أربعة أسباب لإجابة الدعاء'),
              ('جوامع الكلم والأدعية المأثورة', 'جوامع الكلم'),
              ('من آداب الدعاء', 'جملة من آداب الدعاء'),
              ('أوقات يستجاب فيها الدعاء', 'أوقات يستجاب فيها الدعاء'),
              ('أحوال يستجاب فيها الدعاء', 'أحوال للمسلم يستجاب فيها الدعاء'),
              ('من تستجاب دعوتهم', 'من تستجاب دعوتهم'),
              ('رفع اليدين في الدعاء', 'رفع اليدين في الدعاء'),
              ('التحذير من الاعتداء في الدعاء', 'التحذير من الاعتداء في الدعاء'),
            ])
              (t.$1, null, () => openFiqhChapter(context, t.$2)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 12, 26, 0),
            child: Text(tr('أبواب الفضائل والآداب تفتح مواضعها من كتاب «فقه الأدعية والأذكار» لعبد الرزاق البدر.'),
                style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
          ),
          if (cats.isNotEmpty) ...[
            const SectionTitle('أدعية تكثر الحاجة إليها'),
            RowsCard(tone: duaTone, [
              for (final i in const [33, 34, 40, 27, 128])
                if (i < cats.length) (cats[i].title, null, () => go(DhikrScreen(cat: cats[i]))),
            ]),
          ],
        ],
      ),
    );
  }
}

/// The supplications of the Quran, each in the words of the mushaf with its surah and ayah.
class QuranDuaScreen extends StatelessWidget {
  const QuranDuaScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final size = readSize();
        final list = [
          for (final d in quranDuas)
            if (quranDuaText(d).isNotEmpty) d,
        ];
        return Scaffold(
          backgroundColor: pageTint(context, duaTone),
          appBar: GlassAppBar(title: Text(tr('الدعاء من القرآن')), backgroundColor: pageTint(context, duaTone), actions: const [TextSizeButton()]),
          body: list.isEmpty
              ? const LoadingBody(failed: true)
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final d = list[i];
                    final t = quranDuaText(d);
                    final ref = quranDuaRef(d);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: SoftCard(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('﴿$t﴾',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: quranFont(), fontSize: size + 1, height: 2.1)),
                          const SizedBox(height: 6),
                          Row(children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  final g = quranDuaG(d);
                                  MushafScreen.open(context, QuranData.I.ayahs[g].page, flashG: g);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                  child: Row(children: [
                                    Icon(Sf.menu_book_rounded, size: 17, color: brownOf(context)),
                                    const SizedBox(width: 6),
                                    Text(ref, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: brownOf(context))),
                                  ]),
                                ),
                              ),
                            ),
                            CopyShare('﴿$t﴾ [$ref]'),
                          ]),
                        ]),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

/// The chapters of supplications that came in the Sunnah.
class SunnahDuaScreen extends StatelessWidget {
  const SunnahDuaScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cats = AdhkarData.I.cats;
    return Scaffold(
      backgroundColor: pageTint(context, duaTone),
      appBar: GlassAppBar(title: Text(tr('الدعاء من السنة')), backgroundColor: pageTint(context, duaTone)),
      body: cats.isEmpty
          ? const LoadingBody()
          : ListView(
              padding: const EdgeInsets.only(top: 12, bottom: 40),
              children: [
                RowsCard(tone: duaTone, [
                  for (final i in AdhkarData.sunnahDuas)
                    if (i < cats.length)
                      (
                        cats[i].title,
                        null,
                        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DhikrScreen(cat: cats[i]))),
                      ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
                  child: Text(tr('من كتاب «حصن المسلم» لسعيد بن علي بن وهف القحطاني.'),
                      style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                ),
              ],
            ),
    );
  }
}
