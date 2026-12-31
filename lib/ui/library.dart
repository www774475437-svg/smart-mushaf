import 'dart:math' as math;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../data/tafsir_book.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'asma.dart';
import '../data/book_marks.dart';
import '../data/kutub.dart';
import 'book_pager.dart' show BookLeaf, BookLook;
import 'book_reader.dart';
import 'book_saved.dart';
import '../data/layout.dart';
import '../services/audio.dart';
import '../services/tts.dart';
import 'ayah_sheet.dart';
import 'books.dart';
import 'reciter_sheet.dart' show AudioTafsir, AudioTafsirService;
import 'browse_kit.dart';
import 'common.dart';
import 'notices.dart';
import 'covers.dart';
import 'durar.dart' show DurarMini;
import 'extras.dart';
import 'fihris.dart';
import 'fiqh_book.dart';
import 'hajuri.dart';
import 'hints.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'index_screen.dart';
import 'kutub.dart';
import 'majlis.dart' show askSure;
import 'memorize.dart';
import 'more_screen.dart';
import 'mukhtasar_audio.dart';
import 'quiz.dart';
import 'search.dart';

/// The cover of a book in a row of a list: a small cloth cover tooled in gold, in the book's own colour.
class BookCover extends StatelessWidget {
  final Color color;
  final IconData icon;
  const BookCover(this.color, {super.key, this.icon = Sf.menu_book_rounded});
  @override
  Widget build(BuildContext context) => ClassicCover(title: '', color: color, width: 40);
}

/// The name of a book of the library and its edition, as its catalogue writes them
/// («صحيح البخاري - ط السلطانية» → «صحيح البخاري», «الطبعة السلطانية»).
(String, String?) bookNameAndEdition(String t) {
  final i = t.indexOf(' - ');
  if (i < 0) return (t.trim(), null);
  var e = t.substring(i + 3).trim();
  if (e.startsWith('ط ')) e = 'طبعة ${e.substring(2)}';
  if (e.startsWith('ت ')) e = 'تحقيق ${e.substring(2)}';
  return (t.substring(0, i).trim(), e);
}

/// The names the imams are known by: a long line of ancestry on a cover says less than these.
const _knownAuthors = <String, String>{
  'البخاري': 'الإمام البخاري',
  'مسلم بن الحجاج': 'الإمام مسلم',
  'النووي': 'الإمام النووي',
  'أبو داود': 'أبو داود',
  'أبي داود': 'أبو داود',
  'الترمذي': 'الترمذي',
  'النسائي': 'النسائي',
  'ابن ماجه': 'ابن ماجه',
  'مالك بن أنس': 'الإمام مالك',
  'أحمد بن حنبل': 'الإمام أحمد',
  'ابن تيمية': 'ابن تيمية',
  'ابن حجر': 'ابن حجر',
  'ابن رجب': 'ابن رجب',
  'ابن قدامة': 'ابن قدامة',
  'محمد بن عبد الوهاب': 'محمد بن عبد الوهاب',
  'السعدي': 'السعدي',
  'الوادعي': 'مقبل الوادعي',
  'الآجري': 'الآجري',
  'الجمزوري': 'الجمزوري',
  'ابن الجزري': 'ابن الجزري',
  'القاسم بن سلام': 'أبو عبيد',
};

/// An author's name made short enough for a cover: the name he is known by; else the part before the
/// first comma or bracket, and of a long name its last word — never a kunya alone, nor a broken «بن …».
String shortAuthor(String a) {
  final whole = a.split('(').first.trim();
  final plain = whole.replaceAll(RegExp('[\u064b-\u0652\u0670]'), '');
  final words = plain.replaceAll('،', ' ').split(' ').where((w) => w.isNotEmpty).toList();
  // only a long name is shortened to the known one: «عبد الرحمن السعدي» stays as it is written
  if (words.length > 4 || plain.contains('،')) {
    for (final e in _knownAuthors.entries) {
      if (plain.contains(e.key)) return e.value;
    }
  }
  var x = whole.split('،').first.trim();
  final first = x.replaceAll(RegExp('[\u064b-\u0652\u0670]'), '');
  // a kunya before the comma is not the name: the whole line is read instead
  if (whole.contains('،') && (first.startsWith('أبو ') || first.startsWith('أبي ')) && first.split(' ').length <= 3) x = words.join(' ');
  final w = x.split(' ').where((e) => e.isNotEmpty).toList();
  if (w.length > 4) {
    var i = w.length - 1;
    if (i > 0 && w[i - 1] == 'ابن') i--;
    x = w.sublist(i).join(' ');
  }
  return x;
}

const Color _cTafsir = Color(0xFF6E4A1E);
const Color _cLugha = Color(0xFF4A5B43);
const Color _cLang = Color(0xFF3F5568);
const Color _cDhikr = Color(0xFF7A5A2E);

Color _colorOf(TafsirSource t) => clothOf(t.id);

/// Opens [t] on a page of its own, over the library: every ayah with the book under it. The mushaf
/// itself is left as it is (its khatma, its place, and what is chosen under its ayahs), so the book is
/// read here and the mushaf there, and going back simply returns to the library.
void openBook(BuildContext context, TafsirSource t) {
  // a book in Arabic opens as a book, as those of the scholars do; a translation under its ayahs, as it is read.
  // Each can be turned to the other ways of reading from its foot
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => t.lang == 'ar' ? TafsirBookScreen(t: t) : BookReadScreen(t: t)));
}

/// The tongues written from the right among the books of the library.
bool bookRtl(TafsirSource t) => const {'ar', 'ur', 'fa', 'ps', 'ku', 'ckb', 'ug', 'sd', 'dv', 'he'}.contains(t.lang);

/// A book of the library has a place of its own, apart from the mushaf: it begins at الفاتحة and afterwards opens
/// where it was left. Until 2026-12-31 a book opened the first time where the mushaf was being read, and kept that
/// place as its own, so every book stood at the surah he was reading; those places are put back to the beginning,
/// once (asked 2026-12-31).
void booksApart() {
  final st = AppSettings.I;
  if (st.numOf('bkApart') == 1) return;
  for (final t in [...kTafsirs, ...TafsirService.I.library]) {
    if (st.numOf('bkLeaf_${t.id}', -1) != -1) st.setNum('bkLeaf_${t.id}', -1);
    if (st.numOf('bkAt_${t.id}', 1) != 1) st.setNum('bkAt_${t.id}', 1);
  }
  st.setNum('bkApart', 1);
}

/// A tafsir read as a book: its pages turned or running, searched, marked, coloured and quoted, as every book of the
/// library. «مع الآيات» at its foot shows it under the ayahs of the mushaf instead, and leads back here.
class TafsirBookScreen extends StatefulWidget {
  final TafsirSource t;

  /// The ayah it opens at, or the page of the book ([leaf]); neither: where he left it.
  final int? g, leaf;

  /// 0 like the book, 1 as one running text.
  final int mode;
  const TafsirBookScreen({super.key, required this.t, this.g, this.leaf, this.mode = 0});
  @override
  State<TafsirBookScreen> createState() => _TafsirBookScreenState();
}

class _TafsirBookScreenState extends State<TafsirBookScreen> {
  TafsirBook? _b;
  TafsirSource get t => widget.t;
  String get _id => 'tf_${t.id}';

  @override
  void initState() {
    super.initState();
    booksApart();
    keepBarAway(context);
    TafsirBook.of(t).then((b) {
      if (!mounted) return;
      if (b == null || b.leaves.isEmpty) {
        // its text is not on the phone and did not come: ayah by ayah, as each is brought
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BookReadScreen(t: t)));
        return;
      }
      setState(() => _b = b);
    }, onError: (_) {
      if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => BookReadScreen(t: t)));
    });
  }

  int _start(TafsirBook b) {
    final l = widget.leaf, g = widget.g;
    if (l != null) return l.clamp(0, b.leaves.length - 1);
    if (g != null) return b.leafOf(g);
    final was = AppSettings.I.numOf('bkLeaf_${t.id}', -1);
    if (was >= 0) return was.clamp(0, b.leaves.length - 1);
    // where it was left under its ayahs; the first time, at الفاتحة: a book is apart from the mushaf's own place
    final ids = QuranData.I.pageAyahs[AppSettings.I.numOf('bkAt_${t.id}', 1).clamp(1, 604)];
    return b.leafOf(ids.isEmpty ? 0 : ids.first);
  }

  /// «البقرة 255», «2:255», or the name of a surah alone.
  static int? placeOf(String v) {
    final q = QuranData.I;
    final n = normalizeAr(v).replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAll('سوره', ' ').replaceAll('الايه', ' ').replaceAll('ايه', ' ');
    final nums = [for (final m in RegExp(r'\d+').allMatches(n)) int.parse(m[0]!)];
    final name = n.replaceAll(RegExp(r'[\d:،,/\-]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    var s = 0, a = 1;
    if (name.isEmpty) {
      if (nums.isEmpty) return null;
      s = nums.first;
      if (nums.length > 1) a = nums[1];
    } else {
      for (final way in [(String x) => x == name, (String x) => x == 'ال$name', (String x) => x.startsWith(name), (String x) => x.contains(name)]) {
        for (var k = 1; k <= 114 && s == 0; k++) {
          if (way(normalizeAr(surahName(k)))) s = k;
        }
        if (s > 0) break;
      }
      if (nums.isNotEmpty) a = nums.first;
    }
    if (s < 1 || s > 114) return null;
    if (a < 1 || a > q.surahCount[s]) return null;
    return q.gOf(s, a);
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    if (b == null) {
      return Scaffold(
        backgroundColor: BookLook.I.ground(context),
        appBar: GlassAppBar(title: Text(t.name)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final q = QuranData.I;
    String places(int i) {
      final a = q.ayahs[b.from[i]], z = q.ayahs[b.to[i]];
      return a.s != z.s || a.a == z.a ? ar(a.a) : '${ar(a.a)}–${ar(z.a)}';
    }

    final ltr = !bookRtl(t);
    return BookReaderScreen(
      start: _start(b),
      mode: widget.mode,
      book: BookSource(
        id: _id,
        title: t.name,
        author: t.author,
        count: b.leaves.length,
        leafAt: (i) => BookLeaf(
          [for (final p in b.leaves[i]) (p.$1, p.$2 == 1)],
          const [],
          'سورة ${surahName(q.ayahs[b.from[i]].s)} • الآية ${places(i)}',
          ayahs: {for (var k = 0; k < b.leaves[i].length; k++) if (b.leaves[i][k].$2 == 2) k},
          myNote: Kutub.I.noteOf(_id, i),
          ltr: ltr,
        ),
        chapterOf: (i) => 'سورة ${surahName(q.ayahs[b.from[i]].s)} • الآية ${places(i)}',
        textOf: (i) => [for (final p in b.leaves[i]) p.$1].join('\n'),
        refOf: (i) => '${surahName(q.ayahs[b.from[i]].s)} ${ar(q.ayahs[b.from[i]].a)}',
        citeOf: (i) => '[${t.name}، ${q.ayahs[b.from[i]].ref}]',
        heads: [for (var s = 1; s <= 114; s++) ('${ar(s)}. ${surahName(s)}', 1, b.leafOf(q.gOf(s, 1)))],
        volPage: (i) => (1, i + 1),
        // its place is one, whichever way it is read: the page of the book, and the page of the mushaf it speaks of
        onAt: (i) => Future.microtask(() {
          AppSettings.I.setNum('bkLeaf_${t.id}', i);
          AppSettings.I.setNum('bkAt_${t.id}', q.ayahs[b.from[i]].page);
        }),
        verseAt: (i) => b.from[i],
        seek: (v) {
          final g = placeOf(v);
          return g == null ? null : b.leafOf(g);
        },
        seekHint: 'البقرة 255',
        other: (
          'مع الآيات',
          (c, i) => Navigator.of(c).pushReplacement(MaterialPageRoute(builder: (_) => BookReadScreen(t: t, page: q.ayahs[b.from[i]].page))),
        ),
      ),
    );
  }
}

class BookReadScreen extends StatefulWidget {
  final TafsirSource t;

  /// The page of the mushaf it opens at, when it is come to from the book itself.
  final int? page;
  const BookReadScreen({super.key, required this.t, this.page});
  @override
  State<BookReadScreen> createState() => _BookReadScreenState();
}

class _BookReadScreenState extends State<BookReadScreen> {
  late int _page;
  int? _sel;
  Widget? _body;
  String _bodyKey = '';
  final BookScrollCtl _ctl = BookScrollCtl();

  /// Where the line at the foot stands while the finger moves it.
  double? _drag;

  @override
  void initState() {
    super.initState();
    booksApart();
    // the book keeps a place of its own, apart from the mushaf's: the first time it opens at الفاتحة
    _page = (widget.page ?? AppSettings.I.numOf('bkAt_${widget.t.id}', 1)).clamp(1, 604);
    // it has a foot of its own (the line of the mushaf's pages, the ways of reading): the app's bar stands aside
    keepBarAway(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Hints.show(context, 'book_ayahs', tr('اسحب الخط الذي في الأسفل لتنتقل بين السور، ومن الخانات تحته اختر طريقة القراءة: كالكتاب، أو نص متصل، أو مع الآيات.'),
            icon: Sf.swipe_rounded, over: BookFoot.height + 22);
      }
    });
  }

  @override
  void dispose() {
    Hints.drop('book_ayahs');
    super.dispose();
  }

  Future<void> _openAyah(int g) async {
    setState(() => _sel = g);
    await showAyahSheet(context, g);
    if (mounted) setState(() => _sel = null);
  }

  void _keep(int p) {
    final id = widget.t.id;
    Future.microtask(() {
      AppSettings.I.setNum('bkAt_$id', p);
      // the book's own page follows from this one the next time it is read as a book
      AppSettings.I.setNum('bkLeaf_$id', -1);
    });
  }

  void _go(int p) {
    final to = p.clamp(1, 604);
    _ctl.toPage(to);
    setState(() => _page = to);
    _keep(to);
  }

  /// The first ayah of a page of the mushaf, as the foot names it («البقرة 255»).
  String _ref(int p) {
    final ids = QuranData.I.pageAyahs[p.clamp(1, 604)];
    if (ids.isEmpty) return '';
    final a = QuranData.I.ayahs[ids.first];
    return '${surahName(a.s)} ${ar(a.a)}';
  }

  Future<void> _surahs() async {
    final ids = QuranData.I.pageAyahs[_page];
    final s = await pickSurah(context, ids.isEmpty ? 1 : QuranData.I.ayahs[ids.first].s);
    if (s != null && mounted) _go(QuranData.I.ayahs[QuranData.I.gOf(s, 1)].page);
  }

  void _asBook(int mode) {
    final ids = QuranData.I.pageAyahs[_page.clamp(1, 604)];
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => TafsirBookScreen(t: widget.t, g: ids.isEmpty ? null : ids.first, mode: mode)));
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: ListenableBuilder(
          listenable: AppSettings.I,
          builder: (context, _) {
            final th = AppSettings.I.theme;
            final col = pageColors(th);
            final night = th == ReadTheme.night;
            final ic = night ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810);
            final mq = MediaQuery.of(context);
            final top = mq.padding.top;
            final foot = math.max(10.0, mq.padding.bottom - 8);
            final key = '$_sel|${th.index}|${MushafLayout.I.rwId}';
            if (_body == null || key != _bodyKey) {
              _bodyKey = key;
              _body = BookPage(
                key: ValueKey('lib-${widget.t.id}'),
                page: _page,
                books: [widget.t.id],
                selectedG: _sel,
                onLongPress: _openAyah,
                continuous: true,
                own: true,
                controller: _ctl,
                onPage: (p) {
                  if (p == _page) return;
                  // the line at the foot follows the page read
                  if (mounted) setState(() => _page = p);
                  _keep(p);
                },
              );
            }
            return Scaffold(
              backgroundColor: col.bg,
              body: Stack(children: [
                // the page begins under the bar, which stays: it is the way back; and ends above the foot
                Positioned.fill(
                  child: MediaQuery(data: mq.copyWith(padding: mq.padding.copyWith(top: top + 52, bottom: foot + BookFoot.height - 40)), child: _body!),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: top + 70,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [col.bg, col.bg, col.bg.withValues(alpha: 0)],
                          stops: const [0, 0.8, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: top + 6,
                  left: 14,
                  right: 14,
                  child: Row(children: [
                    GlassCircle(Sf.chevron_left_rounded, tip: tr('رجوع'), onTap: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Center(
                        child: Glass(
                          dark: night,
                          radius: kTopH / 2,
                          child: Container(
                            height: kTopH,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(widget.t.name, maxLines: 1, style: TextStyle(color: ic, fontWeight: FontWeight.w600, fontSize: 15)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8 + kTopH),
                  ]),
                ),
                // the same foot as the book's: the line of the pages, the index of the surahs, and the three ways of
                // reading, in the words of the reader's own tongue (asked 2026-12-31)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: foot,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Directionality(
                        textDirection: uiDir,
                        child: Theme(
                          data: buildTheme(night),
                          child: BookFoot(
                            at: _drag ?? (_page - 1).toDouble(),
                            count: 604,
                            label: _ref((_drag ?? (_page - 1).toDouble()).round() + 1),
                            onMove: (v) => setState(() => _drag = v),
                            onMoved: (v) {
                              _drag = null;
                              _go(v.round() + 1);
                            },
                            modes: const ['كالكتاب', 'نص متصل', 'مع الآيات'],
                            mode: 2,
                            onMode: (m) {
                              if (m < 2) _asBook(m);
                            },
                            onIndex: _surahs,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      );
}

/// The surahs to choose one of, in a sheet; [now] is marked.
Future<int?> pickSurah(BuildContext context, int now) => showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: ListView(children: [
            for (var i = 1; i <= 114; i++)
              ListTile(
                dense: true,
                title: Text('${ar(i)}. ${surahName(i)}', style: TextStyle(fontWeight: i == now ? FontWeight.w800 : FontWeight.w500)),
                trailing: i == now ? const Icon(Sf.check_circle_rounded) : null,
                onTap: () => Navigator.pop(ctx, i),
              ),
          ]),
        ),
      ),
    );

/// The recorded tafsirs, opened inside the library: a surah is chosen, then a tafsir, then one of its
/// lessons, which plays in the app's own player without leaving this place.
class AudioTafsirScreen extends StatefulWidget {
  const AudioTafsirScreen({super.key});
  @override
  State<AudioTafsirScreen> createState() => _AudioTafsirScreenState();
}

class _AudioTafsirScreenState extends State<AudioTafsirScreen> {
  // its own surah, apart from the mushaf's place: الفاتحة the first time, then the one last chosen (asked 2026-12-31)
  late int _surah = AppSettings.I.numOf('atSurah', 1).clamp(1, 114);
  late Future<List<AudioTafsir>> _list = AudioTafsirService.list();
  int? _busy;

  Future<void> _pickSurah() async {
    final s = await pickSurah(context, _surah);
    if (s != null) AppSettings.I.setNum('atSurah', s);
    if (s != null && mounted) setState(() => _surah = s);
  }

  Future<void> _open(AudioTafsir t) async {
    if (_busy != null) return;
    setState(() => _busy = t.id);
    var ls = <Map<String, dynamic>>[];
    try {
      ls = await AudioTafsirService.lessons(t.id, _surah);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = null);
    if (ls.isEmpty) {
      toast(context, 'لا توجد تسجيلات لسورة ${surahName(_surah)} في هذا التفسير');
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          Center(child: Text('${t.name} • سورة ${surahName(_surah)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          const SizedBox(height: 10),
          for (final l in ls)
            ListTile(
              leading: const Icon(Sf.play_arrow_rounded),
              title: Text('${l['name'] ?? 'درس'}'),
              onTap: () {
                Tts.I.stop();
                AudioCtl.I.playUrl('${l['url']}', t.name, '${l['name'] ?? surahName(_surah)}');
                Navigator.pop(ctx);
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget card(Widget child) => Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Material(color: Colors.transparent, child: child),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('التفاسير الصوتية'))),
      body: FutureBuilder<List<AudioTafsir>>(
        future: _list,
        builder: (context, snap) {
          final l = snap.data ?? const <AudioTafsir>[];
          return ListView(
            padding: barPad(context, const EdgeInsets.only(bottom: 40, top: 8)),
            children: [
              card(ListTile(
                leading: const Icon(Sf.menu_book_rounded),
                title: Text('سورة ${surahName(_surah)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(tr('اضغط لتختار سورة أخرى')),
                trailing: const Icon(Sf.expand_more_rounded),
                onTap: _pickSurah,
              )),
              card(ListTile(
                leading: const Icon(Sf.headphones_rounded),
                title: const Text('تفسير الشيخ يحيى الحجوري', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('دروس مسجَّلة • سورة ${surahName(_surah)}'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HajuriTafsirScreen(surah: _surah))),
              )),
              if (snap.connectionState != ConnectionState.done)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
              else if (l.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Text(tr('تعذّر جلب قائمة التفاسير. تحقق من الإنترنت.'), textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    TextButton(onPressed: () => setState(() {
                          _list = AudioTafsirService.list();
                        }), child: Text(tr('أعد المحاولة'))),
                  ]),
                )
              else
                for (final t in l)
                  card(ListTile(
                    leading: const Icon(Sf.headphones_rounded),
                    title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: _busy == t.id
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : const Icon(Sf.chevron_left_rounded),
                    onTap: () => _open(t),
                  )),
            ],
          );
        },
      ),
    );
  }
}

/// One book of the Quran's library: its cover, its name and author, and whether it is on the phone.
/// A touch opens it (downloading it first when it has to be on the phone); a long press removes a downloaded one.
class BookTile extends StatefulWidget {
  final TafsirSource t;
  final VoidCallback? onChanged;

  /// Stands on a shelf as its cover, with its name under it.
  final bool shelf;
  const BookTile(this.t, {super.key, this.onChanged, this.shelf = false});
  @override
  State<BookTile> createState() => _BookTileState();
}

class _BookTileState extends State<BookTile> {
  bool _offline = false;
  double? _prog;

  TafsirSource get t => widget.t;
  bool get _has => t.remote ? TafsirService.I.downloaded.contains(t.id) : (t.bundled || _offline);

  @override
  void initState() {
    super.initState();
    if (!t.remote && !t.bundled) {
      TafsirService.I.isAvailableOffline(t).then((v) {
        if (v && mounted) setState(() => _offline = true);
      });
    }
  }

  Future<bool> _download() async {
    if (_prog != null) return false;
    setState(() => _prog = 0.03);
    try {
      await TafsirService.I.download(t, (p) {
        if (mounted) setState(() => _prog = p.clamp(0.03, 1.0).toDouble());
      });
      _offline = true;
      widget.onChanged?.call();
      return true;
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر التنزيل. تحقق من الإنترنت.'));
      return false;
    } finally {
      if (mounted) setState(() => _prog = null);
    }
  }

  Future<void> _open() async {
    // a book of the library has to be on the phone; the others can also be read online
    if (t.remote && !_has) {
      if (!await _download()) return;
    }
    if (mounted) openBook(context, t);
  }

  Future<void> _remove() async {
    if (!_has || t.bundled) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => GlassDialog(
        content: Text('حذف «${t.name}» من الجوال؟ يمكنك تنزيله مرة أخرى متى شئت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('لا'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('حذف'))),
        ],
      ),
    );
    if (ok != true) return;
    await TafsirService.I.remove(t);
    if (AppSettings.I.books.contains(t.id)) AppSettings.I.books = [...AppSettings.I.books.where((e) => e != t.id)];
    if (mounted) setState(() => _offline = false);
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final Widget end;
    if (_prog != null) {
      end = SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(value: _prog, strokeWidth: 3, color: brown)),
        ),
      );
    } else if (_has) {
      end = const SizedBox(width: 48, height: 48, child: Icon(Sf.check_circle_rounded, color: Color(0xFF2E7D5B), size: 24));
    } else {
      end = IconButton(
        tooltip: tr('تنزيل ليُقرأ بلا إنترنت'),
        onPressed: _download,
        icon: Icon(Sf.cloud_download_rounded, color: brown, size: 24),
      );
    }
    if (widget.shelf) {
      return ShelfBook(
        cover: ClassicCover(title: t.title, author: t.author.isEmpty ? null : shortAuthor(t.author), color: _colorOf(t), width: shelfCoverWidth(context)),
        title: t.title,
        sub: _prog != null ? 'جارٍ التنزيل…' : (t.author.isEmpty ? null : shortAuthor(t.author)),
        state: _prog != null ? _prog! : (_has ? 1.0 : 0.0),
        onTap: _open,
        onLongPress: _remove,
      );
    }
    return RowTile(
      leading: BookCover(_colorOf(t)),
      title: t.title,
      sub: _prog != null ? 'جارٍ التنزيل…' : (t.author.isEmpty ? null : t.author),
      trailing: end,
      onTap: _open,
      onLongPress: _remove,
    );
  }
}

/// «المكتبة»: what is being read, the books on the phone, the shelves by kind,
/// then memorization and the reader's own marks.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    Kutub.I.load();
  }

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w)).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final svc = TafsirService.I;
    final q = QuranData.I;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([AppSettings.I, UserStore.I, Kutub.I]),
          builder: (context, _) {
            final st = UserStore.I;
            final lp = st.lastPage.clamp(1, 604);
            final tafsirs = [...kTafsirs, ...svc.library.where((t) => t.group == 'tafsir')];
            final lugha = svc.library.where((t) => t.group == 'lugha').toList();
            final langs = svc.library.where((t) => t.group == 'lang').toList();
            final mine = [
              ...kTafsirs.where((t) => t.bundled),
              ...svc.library.where((t) => svc.downloaded.contains(t.id)),
            ];
            final books = AppSettings.I.books;
            final fiqh = AppSettings.I.numOf('fiqhPage', -1);
            final f = normalizeAr(_q.trim());
            final hits = f.isEmpty
                ? const <TafsirSource>[]
                : [...tafsirs, ...lugha, ...langs].where((t) => normalizeAr('${t.name} ${t.author} ${t.langName}').contains(f)).toList();
            final heardBooks = <(String, String, IconData, Widget)>[
              ('شرح تفسير ابن كثير', 'دروس الشيخ يحيى الحجوري مسموعة، سورة سورة', Sf.school_rounded, const HajuriTafsirScreen()),
              ('المختصر في التفسير', 'مسموع: تُتلى الآية ثم يُقرأ تفسيرها • مركز تفسير', Sf.record_voice_over_rounded, const MukhtasarAudioScreen()),
            ];
            Widget heardTile((String, String, IconData, Widget) a) => RowTile(
                  leading: TintSquare(a.$3, listTone(a.$3 == Sf.school_rounded ? 3 : 6)),
                  title: tr(a.$1),
                  sub: tr(a.$2),
                  onTap: () => _go(a.$4),
                );
            ShelfBook heardBook((String, String, IconData, Widget) a) => ShelfBook(
                  cover: ClassicCover(title: a.$1, author: a.$1.contains('ابن كثير') ? 'الشيخ يحيى الحجوري' : 'مركز تفسير', color: clothOf(a.$1), width: shelfCoverWidth(context)),
                  title: a.$1,
                  sub: tr('مسموع'),
                  mark: Sf.headphones_rounded,
                  onTap: () => _go(a.$4),
                );
            final fiqhBook = ShelfBook(
              cover: ClassicCover(title: 'فقه الأدعية والأذكار', author: 'عبد الرزاق البدر', color: clothOf('fiqh'), width: shelfCoverWidth(context)),
              title: 'فقه الأدعية والأذكار',
              sub: 'عبد الرزاق البدر',
              state: 1,
              onTap: () => _go(const FiqhBookScreen()),
            );
            final dhikrBooks = <Widget>[
              ShelfBook(
                cover: ClassicCover(title: 'حصن المسلم', author: 'القحطاني', color: clothOf('hisn'), width: shelfCoverWidth(context)),
                title: 'حصن المسلم',
                sub: 'القحطاني',
                state: 1,
                onTap: () => _go(const AdhkarScreen()),
              ),
              ShelfBook(
                cover: ClassicCover(title: 'الأدعية من القرآن والسنة', color: clothOf('dua'), width: shelfCoverWidth(context)),
                title: 'الأدعية من القرآن والسنة',
                sub: tr('بنص المصحف'),
                state: 1,
                onTap: () => _go(const DuaScreen()),
              ),
              ShelfBook(
                cover: ClassicCover(title: 'شرح أسماء الله الحسنى', author: 'القحطاني', color: clothOf('asma'), width: shelfCoverWidth(context)),
                title: 'شرح أسماء الله الحسنى',
                sub: 'القحطاني',
                state: 1,
                onTap: () => _go(const AsmaScreen()),
              ),
              fiqhBook,
            ];
            // the books he opened and left in the middle: the book of the remembrances, and those of the library
            final going = <Widget>[
              if (fiqh > 0) fiqhBook,
              for (final b in Kutub.I.list)
                if (Kutub.I.have.contains(b.id) && Kutub.I.lastPage(b.id) > 0) KitabBook(b, key: ValueKey('g${b.id}')),
              for (final id in books)
                for (final t in [...tafsirs, ...lugha, ...langs].where((t) => t.id == id).take(1))
                  BookTile(t, key: ValueKey('b${t.id}'), shelf: true, onChanged: () => setState(() {})),
            ];
            final audioHits = f.isEmpty ? const <Widget>[] : [for (final a in heardBooks) if (normalizeAr('${a.$1} ${a.$2} كتب مسموعة صوتي').contains(f)) heardTile(a)];
            return HeadedList(
              padding: EdgeInsets.only(bottom: barRoom(context)),
              head: BigHead('المكتبة', actions: [
                (Sf.search_rounded, 'البحث في القرآن', () => _go(const SearchScreen())),
                bellAct(context),
                (Sf.settings_outlined, 'الإعدادات', () => navRequest.value = kTabSettings),
              ]),
              search: HeadSearch(hint: 'ابحث عن كتاب أو مؤلف', onChanged: (v) => setState(() => _q = v)),
              children: [
                if (f.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  if (hits.isEmpty && audioHits.isEmpty)
                    Padding(padding: EdgeInsets.all(30), child: Center(child: Text(tr('لا نتائج'))))
                  else
                    ListCard([...audioHits, for (final t in hits) BookTile(t, key: ValueKey('h${t.id}'), onChanged: () => setState(() {}))]),
                ] else ...[
                  // «درر» stands first, large, with one of its quotes in it. (The mushaf's own card, «تقرأ الآن», is gone
                  // from here, as he asked: the mushaf's page has it all at its head.)
                  if (kDurarOn && !kDurarInBar) const _DurarFace(),
                  // the books he has been reading, where he left them
                  if (going.isNotEmpty) Shelf(title: 'أكمل القراءة', items: going),
                  Shelf(
                    title: 'كتب أهل العلم',
                    count: ar(Kutub.I.list.length + 1),
                    onAll: () => _go(const KutubScreen()),
                    items: [
                      for (final b in Kutub.I.list.take(9)) KitabBook(b, key: ValueKey('k${b.id}')),
                      fiqhBook,
                    ],
                  ),
                  Shelf(
                    title: 'كتب التفسير',
                    count: ar(tafsirs.length),
                    onAll: () => _go(ShelfScreen(title: tr('كتب التفسير'), books: tafsirs)),
                    items: [for (final t in tafsirs.take(10)) BookTile(t, key: ValueKey('s${t.id}'), shelf: true, onChanged: () => setState(() {}))],
                  ),
                  if (mine.length > 1)
                    Shelf(
                      title: 'على جوالك',
                      count: ar(mine.length),
                      onAll: () => _go(ShelfScreen(title: tr('الكتب المنزَّلة'), books: mine)),
                      items: [for (final t in mine.take(10)) BookTile(t, key: ValueKey('m${t.id}'), shelf: true, onChanged: () => setState(() {}))],
                    ),
                  // «غريب القرآن» and the other doors stand here, and the heard books under the remembrances (asked 2026-12-30)
                  Shelf(
                    title: 'أبواب أخرى',
                    height: 150,
                    items: [
                      ShelfDoor(
                        title: 'غريب القرآن والإعراب',
                        sub: '${ar(lugha.length)} كتب في معاني الكلمات',
                        colors: [for (final t in lugha.take(3)) clothOf(t.id)],
                        onTap: () => _go(ShelfScreen(title: tr('غريب القرآن والإعراب'), books: lugha)),
                      ),
                      ShelfDoor(
                        title: 'الترجمات',
                        sub: '${ar(langs.length)} ترجمة بلغات أخرى',
                        colors: [for (final t in langs.take(3)) clothOf(t.id)],
                        mark: Sf.translate_rounded,
                        onTap: () => _go(ShelfScreen(title: tr('الترجمات'), books: langs, byLanguage: true)),
                      ),
                      ShelfDoor(
                        title: 'التفاسير الصوتية',
                        sub: tr('دروس مسجَّلة لكل سورة'),
                        colors: [clothOf('a1'), clothOf('a2'), clothOf('a3')],
                        mark: Sf.headphones_rounded,
                        onTap: () => _go(const AudioTafsirScreen()),
                      ),
                    ],
                  ),
                  Shelf(title: 'الأذكار والدعاء', items: dhikrBooks),
                  Shelf(title: 'الكتب المسموعة', items: [for (final a in heardBooks) heardBook(a)]),
                  Shelf(
                    title: 'الحفظ والمراجعة',
                    height: 134,
                    items: [
                      ToolCard(icon: Sf.record_voice_over_rounded, tone: 7, title: 'الحفظ والتسميع', sub: tr('التسميع بالصوت، واختبار الإخفاء'), onTap: () => _go(const MemorizeScreen())),
                      ToolCard(
                          icon: Sf.flag_rounded,
                          tone: 9,
                          title: 'خطة الحفظ اليومية',
                          sub: st.hasPlan ? planText() : tr('ورد كل يوم مع تذكير'),
                          onTap: () => _go(const HifzPlanScreen())),
                      ToolCard(
                          icon: Sf.rule_rounded,
                          tone: 8,
                          title: 'أخطائي',
                          sub: st.mistakes.isEmpty ? tr('لا أخطاء محفوظة') : '${ar(st.mistakes.length)} آية تحتاج مراجعة',
                          onTap: () => _go(const MemorizeScreen(tab: 2))),
                      ToolCard(
                          icon: Sf.grid_view_rounded,
                          tone: 10,
                          title: 'خريطة الحفظ',
                          sub: '${ar(st.memorized.length)} سورة محفوظة من ${ar(114)}',
                          onTap: () => _go(const HifzMapScreen())),
                      ToolCard(icon: Sf.quiz_rounded, tone: 11, title: 'اختبار الحفظ', sub: tr('ثمانية أنواع من الأسئلة'), onTap: () => _go(const QuizScreen(kind: 2))),
                      ToolCard(icon: Sf.emoji_events_rounded, tone: 12, title: 'الإنجازات', sub: tr('الأهداف والأوسمة'), onTap: () => _go(const AchievementsScreen())),
                    ],
                  ),
                  Shelf(
                    title: 'علاماتي',
                    height: 134,
                    items: [
                      ToolCard(
                          icon: Sf.bookmarks_rounded,
                          tone: 13,
                          title: 'الفهرس والعلامات',
                          sub: tr('السور والأجزاء، وعلاماتك وتظليلاتك'),
                          onTap: () => showFihris(context, page: lp, onGo: (p, g) {
                                mushafRequest.value = (p, g);
                                navRequest.value = kTabMushaf;
                              })),
                      ToolCard(
                          icon: Sf.format_list_numbered_rtl_rounded,
                          tone: 14,
                          title: 'فهرس السور',
                          sub: tr('وقراءة السورة بالرواية المختارة'),
                          onTap: () => _go(const IndexScreen())),
                      ToolCard(
                          icon: Sf.collections_bookmark_rounded,
                          tone: 15,
                          title: 'محفوظات الكتب',
                          sub: tr('تظليلاتك واقتباساتك في الكتب'),
                          onTap: () => _go(BookSavedScreen(onOpen: (m) => openSavedMark(context, m)))),
                      ToolCard(
                          icon: Sf.sticky_note_2_rounded,
                          tone: 16,
                          title: 'ملاحظاتي',
                          sub: st.notes.isEmpty ? tr('ما تكتبه على الآيات') : '${ar(st.notes.length)} ملاحظة',
                          onTap: () => _go(const NotesScreen())),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 18, 26, 0),
                    child: Text(
                        tr('الكتاب يُحمَّل حين تفتحه أول مرة ثم يُقرأ بلا إنترنت؛ العلامة الخضراء تعني أنه على جوالك، والضغط المطوّل على كتاب منزَّل يحذفه.'),
                        style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One shelf of the library: its books with a search, each showing whether it is on the phone.
class ShelfScreen extends StatefulWidget {
  final String title;
  final List<TafsirSource> books;

  /// The translations stand under the names of their languages.
  final bool byLanguage;
  const ShelfScreen({super.key, required this.title, required this.books, this.byLanguage = false});
  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final f = normalizeAr(_q.trim());
    final l = f.isEmpty
        ? widget.books
        : widget.books.where((t) => normalizeAr('${t.name} ${t.author} ${t.langName}').contains(f)).toList();
    final groups = <String, List<TafsirSource>>{};
    if (widget.byLanguage) {
      for (final t in l) {
        groups.putIfAbsent(t.langName, () => []).add(t);
      }
    }
    final names = groups.keys.toList()..sort();
    return Scaffold(
      appBar: GlassAppBar(title: Text(widget.title)),
      body: ListView(
        padding: barPad(context, const EdgeInsets.only(bottom: 40)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: tr('بحث'),
                prefixIcon: const Icon(Sf.search_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
          ),
          if (l.isEmpty)
            Padding(padding: EdgeInsets.all(30), child: Center(child: Text(tr('لا نتائج'))))
          else if (widget.byLanguage)
            for (final n in names) ...[
              SectionTitle(n),
              ListCard([for (final t in groups[n]!) BookTile(t, key: ValueKey(t.id))]),
            ]
          else
            ListCard([for (final t in l) BookTile(t, key: ValueKey(t.id))]),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
            child: Text(tr('اضغط على الكتاب ليُفتح مع المصحف، وعلى السحابة لتنزيله فيُقرأ بلا إنترنت.'),
                style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
          ),
        ],
      ),
    );
  }
}

/// The books that are read by themselves, not under the ayahs.
class _DhikrShelf extends StatelessWidget {
  const _DhikrShelf();
  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    const ok = SizedBox(width: 48, height: 48, child: Icon(Sf.check_circle_rounded, color: Color(0xFF2E7D5B), size: 24));
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الأذكار والدعاء'))),
      body: ListView(padding: barPad(context, const EdgeInsets.only(top: 12, bottom: 40)), children: [
        ListCard([
          RowTile(
            leading: BookCover(clothOf('fiqh')),
            title: tr('فقه الأدعية والأذكار'),
            sub: tr('عبد الرزاق بن عبد المحسن البدر • ثلاثة أجزاء'),
            trailing: ok,
            onTap: () => go(const FiqhBookScreen()),
          ),
          RowTile(
            leading: BookCover(clothOf('hisn')),
            title: tr('حصن المسلم'),
            sub: tr('سعيد بن علي بن وهف القحطاني • الأذكار بأبوابها'),
            trailing: ok,
            onTap: () => go(const AdhkarScreen()),
          ),
          RowTile(
            leading: BookCover(clothOf('dua')),
            title: tr('الأدعية من القرآن والسنة'),
            sub: tr('أدعية القرآن بنص المصحف، وأبواب الدعاء المأثور'),
            trailing: ok,
            onTap: () => go(const DuaScreen()),
          ),
          RowTile(
            leading: BookCover(clothOf('asma')),
            title: tr('شرح أسماء الله الحسنى'),
            sub: tr('سعيد بن علي بن وهف القحطاني • 99 اسمًا'),
            trailing: ok,
            onTap: () => go(const AsmaScreen()),
          ),
        ]),
      ]),
    );
  }
}


/// Opens a tafsir read as a book at one of its pages, when [book] is one of them.
bool openTafsirLeaf(BuildContext context, String book, int page) {
  if (!book.startsWith('tf_')) return false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TafsirBookScreen(t: TafsirService.I.byId(book.substring(3)), leaf: page)));
  return true;
}

/// Opens the book of something he kept, at its page.
Future<void> openSavedMark(BuildContext context, BookMark m) async {
  final nav = Navigator.of(context);
  if (m.book == 'fiqh') {
    await FiqhBook.I.load();
    if (!context.mounted) return;
    nav.push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: m.page.clamp(0, FiqhBook.I.pages.length - 1))));
    return;
  }
  if (openTafsirLeaf(context, m.book, m.page)) return;
  final k = await Kutub.I.open(m.book);
  if (!context.mounted) return;
  if (k == null) {
    toast(context, tr('الكتاب غير محمَّل. حمّله من «كتب أهل العلم» أولًا.'));
    return;
  }
  // kept from an edition the book has since moved from: its words find their page in the new one
  final moved = kKitabMoved[m.book];
  final id = moved != null && !Kutub.I.have.contains(m.book) ? moved : m.book;
  final at = id != m.book ? (kitabPageOf(k, m.text) ?? 0) : m.page;
  nav.push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: id, book: k, start: at.clamp(0, k.pages.length - 1))));
}

/// How wide a cover stands on a shelf: three and a bit fit across, the next peeking at the edge.
double shelfCoverWidth(BuildContext c) =>
    c.dependOnInheritedWidgetOfExactType<SmallShelf>()?.width ?? ((MediaQuery.sizeOf(c).width.clamp(320.0, 700.0) - 16 - 3 * 14) / 3.35).clamp(84.0, 132.0);

/// A shelf whose books stand small, each as wide as [width]: in the search the books are as small as the pages of the
/// mushaf shown under «الوضع», so more of them are seen at once (asked 2026-12-30 and again 2026-12-31).
class SmallShelf extends InheritedWidget {
  final double width;
  const SmallShelf({super.key, this.width = 56, required super.child});
  @override
  bool updateShouldNotify(SmallShelf old) => old.width != width;
}

/// One book standing on a shelf: its cover, with a small mark of whether it is on the phone,
/// and its name and author under it.
class ShelfBook extends StatelessWidget {
  final Widget cover;
  final String title;
  final String? sub;

  /// null: nothing to show; 0: to be downloaded; 1: on the phone; between: downloading.
  final double? state;
  final IconData? mark;
  final VoidCallback? onTap, onLongPress;
  const ShelfBook({super.key, required this.cover, required this.title, this.sub, this.state, this.mark, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final w = shelfCoverWidth(context);
    final small = w < 70;
    final soft = softInk(context);
    Widget? badge;
    final st = state;
    if (mark != null) {
      badge = _Badge(child: Icon(mark, size: 14, color: Colors.white), color: const Color(0xFF5856D6));
    } else if (st != null) {
      badge = st >= 1
          ? const _Badge(child: Icon(Sf.check_rounded, size: 14, color: Colors.white), color: Color(0xFF2E7D5B))
          : st <= 0
              ? _Badge(child: Icon(Sf.cloud_download_rounded, size: 13, color: brownOf(context)), color: Colors.white)
              : _Badge(
                  color: Colors.white,
                  child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(value: st, strokeWidth: 2.2, color: brownOf(context))),
                );
    }
    return SizedBox(
      width: w,
      child: Pulse(
        low: 0.95,
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          behavior: HitTestBehavior.opaque,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              cover,
              if (badge != null)
                PositionedDirectional(end: -4, bottom: -4, child: small ? Transform.scale(scale: 0.72, alignment: AlignmentDirectional.bottomEnd, child: badge) : badge),
            ]),
            SizedBox(height: small ? 7 : 9),
            Text(tr(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: small ? 11.5 : 13.5, fontWeight: FontWeight.w800, height: 1.35)),
            if (sub != null && sub!.isNotEmpty)
              Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: small ? 10 : 11.5, color: soft, height: 1.4)),
          ]),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final Widget child;
  final Color color;
  const _Badge({required this.child, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        child: child,
      );
}

/// A shelf: its name and «الكل», then its books in one row that slides sideways,
/// the next one always showing a little at the edge.
class Shelf extends StatelessWidget {
  final String title;
  final String? count;
  final VoidCallback? onAll;
  final List<Widget> items;
  final double? height;
  const Shelf({super.key, required this.title, this.count, this.onAll, required this.items, this.height});

  @override
  Widget build(BuildContext context) {
    final w = shelfCoverWidth(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 14, 10),
        child: Row(children: [
          Expanded(child: Text(tr(title), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          if (onAll != null)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(count == null ? tr('الكل') : '${tr('الكل')} • $count',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: brownOf(context))),
                  const SizedBox(width: 2),
                  FwdIcon(color: brownOf(context), size: 15),
                ]),
              ),
            ),
        ]),
      ),
      SizedBox(
        height: height ?? w * 1.42 + (w < 70 ? 58 : 62),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          clipBehavior: Clip.none,
          itemCount: items.length,
          separatorBuilder: (_, __) => SizedBox(width: w < 70 ? 12 : 14),
          itemBuilder: (_, i) => items[i],
        ),
      ),
    ]);
  }
}

/// A door to a whole shelf: three of its covers fanned out, its name and how many books it holds.
class ShelfDoor extends StatelessWidget {
  final String title, sub;
  final List<Color> colors;
  final IconData? mark;
  final VoidCallback onTap;
  const ShelfDoor({super.key, required this.title, required this.sub, required this.colors, this.mark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      low: 0.96,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 168,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 74,
              child: Stack(clipBehavior: Clip.none, children: [
                for (var i = 0; i < colors.length && i < 3; i++)
                  PositionedDirectional(
                    start: i * 30.0,
                    top: i.isEven ? 6 : 0,
                    child: Transform.rotate(angle: (i - 1) * 0.07, child: ClassicCover(title: '', color: colors[i], width: 46)),
                  ),
                if (mark != null)
                  PositionedDirectional(
                    end: 0,
                    top: 0,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: Icon(mark, size: 17, color: brownOf(context)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context))),
          ]),
        ),
      ),
    );
  }
}

/// A tool of memorizing or of his own marks: a card with its sign, its name and a word about it.
class ToolCard extends StatelessWidget {
  final IconData icon;
  final int tone;
  final String title, sub;
  final VoidCallback onTap;
  const ToolCard({super.key, required this.icon, required this.tone, required this.title, required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      low: 0.96,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 156,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TintSquare(icon, listTone(tone)),
            const Spacer(),
            Text(tr(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.3)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: softInk(context), height: 1.35)),
          ]),
        ),
      ),
    );
  }
}

/// A book of «كتب أهل العلم» on a shelf: brought to the phone at the first touch, then opened.
class KitabBook extends StatelessWidget {
  final KitabInfo b;
  const KitabBook(this.b, {super.key});

  @override
  Widget build(BuildContext context) {
    final k = Kutub.I;
    final (name, edition) = bookNameAndEdition(b.title);
    return ListenableBuilder(
      listenable: k,
      builder: (context, _) => ShelfBook(
        cover: ClassicCover(title: name, edition: edition, author: shortAuthor(b.author), color: clothOf(b.id), width: shelfCoverWidth(context), image: kOldTitlePages[b.id]),
        title: name,
        sub: shortAuthor(b.author),
        state: k.busy.containsKey(b.id) ? (k.busy[b.id] ?? 0.05).clamp(0.05, 0.99) : (k.have.contains(b.id) ? 1.0 : 0.0),
        onTap: () async {
          if (!k.have.contains(b.id)) {
            final ok = await k.download(b);
            if (!ok && context.mounted) toast(context, tr('تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة'));
            if (!ok || !context.mounted) return;
          }
          if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabScreen(id: b.id)));
        },
        onLongPress: !k.have.contains(b.id)
            ? null
            : () async {
                if (await askSure(context, 'حذف «$name» من الجوال؟ يمكنك تحميله مرة أخرى متى شئت.')) k.remove(b);
              },
      ),
    );
  }
}


/// «درر» at the head of the library, in the place the mushaf's card had and of its size: not a mark
/// alone but one of the quotes themselves, with its source, and the way in.
class _DurarFace extends StatefulWidget {
  const _DurarFace();
  @override
  State<_DurarFace> createState() => _DurarFaceState();
}

class _DurarFaceState extends State<_DurarFace> {
  @override
  void initState() {
    super.initState();
    DurarStore.I.addListener(_again);
  }

  @override
  void dispose() {
    DurarStore.I.removeListener(_again);
    super.dispose();
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final all = DurarStore.I.all;
    // a piece of the page itself, small: the quote of the day and the one after it, as they stand there
    final at = all.isEmpty ? 0 : DateTime.now().day % all.length;
    final shown = [for (var i = 0; i < math.min(8, all.length); i++) all[(at + i) % all.length]];
    void open() => navRequest.value = kTabDurar;
    // the same pane and the same colours as the mushaf's card under it
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Pulse(
        low: 0.985,
        child: GestureDetector(
          onTap: open,
          child: DarkHead(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // the name as it is written at the head of its own page
                    Text('دُرَر', style: TextStyle(fontFamily: 'Ruqaa', color: paneInk(context), fontSize: 30, fontWeight: FontWeight.w700, height: 1.2)),
                    Text(tr('ما استوقف القرّاء من كتب أهل العلم'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                  ]),
                ),
                if (all.isNotEmpty) Text('${ar(all.length)} ${tr('درّة')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
              ]),
              const SizedBox(height: 10),
              if (shown.isEmpty)
                Text(tr('اقرأ ما استوقف القرّاء من كتب أهل العلم، وانشر ما استوقفك: ظلّل نصًّا في أي كتاب، ثم اضغط «درّة».'),
                    style: TextStyle(color: paneInk(context), fontSize: 14, height: 1.8, fontWeight: FontWeight.w500))
              else
                DurarMini(shown),
              const SizedBox(height: 12),
              SoftButton(label: tr('تصفّح درر'), soft: true, height: 38, onTap: open),
            ]),
          ),
        ),
      ),
    );
  }
}

/// For the pictures taken of the app's pages: the head of the library as it stands.
class LibraryHeadPeek extends StatelessWidget {
  const LibraryHeadPeek({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: const [_DurarFace()]);
}
