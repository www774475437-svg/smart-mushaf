import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'asma.dart';
import '../data/book_marks.dart';
import '../data/kutub.dart';
import 'book_saved.dart';
import 'books.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'extras.dart';
import 'fihris.dart';
import 'fiqh_book.dart';
import 'hajuri.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'index_screen.dart';
import 'kutub.dart';
import 'memorize.dart';
import 'more_screen.dart';
import 'mukhtasar_audio.dart';
import 'quiz.dart';
import 'reader.dart';
import 'search.dart';

/// The cover of a book: a small upright plate in the shelf's colour.
class BookCover extends StatelessWidget {
  final Color color;
  final IconData icon;
  const BookCover(this.color, {super.key, this.icon = Sf.menu_book_rounded});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 52,
      decoration: BoxDecoration(
        borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(4), end: Radius.circular(9)),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color.lerp(color, Colors.white, 0.16)!, color, Color.lerp(color, Colors.black, 0.22)!],
        ),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 5, offset: Offset(0, 2))],
      ),
      child: Stack(children: [
        // the spine
        PositionedDirectional(
          start: 5,
          top: 0,
          bottom: 0,
          child: Container(width: 1.4, color: Colors.white.withValues(alpha: 0.28)),
        ),
        Center(child: Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 19)),
      ]),
    );
  }
}

const Color _cTafsir = Color(0xFF6E4A1E);
const Color _cLugha = Color(0xFF4A5B43);
const Color _cLang = Color(0xFF3F5568);
const Color _cDhikr = Color(0xFF7A5A2E);

Color _colorOf(TafsirSource t) => t.group == 'lang' ? _cLang : (t.group == 'lugha' ? _cLugha : _cTafsir);

/// Opens the mushaf with [t] under every ayah.
void openBook(BuildContext context, TafsirSource t) {
  AppSettings.I.books = [t.id];
  MushafScreen.open(context, UserStore.I.lastPage.clamp(1, 604));
}

/// One book of the Quran's library: its cover, its name and author, and whether it is on the phone.
/// A touch opens it (downloading it first when it has to be on the phone); a long press removes a downloaded one.
class BookTile extends StatefulWidget {
  final TafsirSource t;
  final VoidCallback? onChanged;
  const BookTile(this.t, {super.key, this.onChanged});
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
      builder: (c) => AlertDialog(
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
          listenable: Listenable.merge([AppSettings.I, UserStore.I]),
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
            final audio = [for (final a in heardBooks) heardTile(a)];
            final audioHits = f.isEmpty ? const <Widget>[] : [for (final a in heardBooks) if (normalizeAr('${a.$1} ${a.$2} كتب مسموعة صوتي').contains(f)) heardTile(a)];
            return HeadedList(
              padding: EdgeInsets.only(bottom: barRoom(context)),
              head: BigHead('المكتبة', actions: [
                (Sf.search_rounded, 'البحث في القرآن', () => _go(const SearchScreen())),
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
                  // what the mushaf shows now
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [Color(0xFF3C362D), Color(0xFF2A251E), Color(0xFF1C1914)],
                        ),
                      ),
                      child: Row(children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24)),
                          child: const Icon(Sf.auto_stories_rounded, color: Color(0xFFF6E3B8), size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: InkWell(
                            onTap: () => MushafScreen.open(context, lp),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(tr('تقرأ الآن'), style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              Text(bookLabel(books),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                              Text('سورة ${surahName(q.surahOfPage(lp))} • صفحة ${ar(lp)}',
                                  style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 12.5, height: 1.5)),
                            ]),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: const Color(0xFFF6E3B8)),
                          onPressed: () => showBookPicker(context),
                          child: Text(tr('تغيير'), style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ]),
                    ),
                  ),
                  const SectionTitle('متابعة القراءة'),
                  ListCard([
                    RowTile(
                      leading: const BookCover(Color(0xFF2F5D4E)),
                      title: tr('المصحف'),
                      sub: 'سورة ${surahName(q.surahOfPage(lp))} • صفحة ${ar(lp)} • الجزء ${ar(q.juzOfPage(lp))}',
                      onTap: () {
                        if (books.isNotEmpty) AppSettings.I.books = const [];
                        MushafScreen.open(context, lp);
                      },
                    ),
                    RowTile(
                      leading: const BookCover(_cDhikr, icon: Sf.auto_stories_rounded),
                      title: tr('فقه الأدعية والأذكار'),
                      sub: fiqh > 0 && FiqhBook.I.pages.length > fiqh
                          ? 'الجزء ${ar(FiqhBook.I.pages[fiqh].vol)} • صفحة ${ar(FiqhBook.I.pages[fiqh].no)}'
                          : 'عبد الرزاق بن عبد المحسن البدر',
                      onTap: () => _go(const FiqhBookScreen()),
                    ),
                  ]),
                  if (mine.isNotEmpty) ...[
                    SectionTitle('الكتب المنزَّلة',
                        trailing: mine.length > 4
                            ? TextButton(
                                onPressed: () => _go(ShelfScreen(title: tr('الكتب المنزَّلة'), books: mine)),
                                child: Text('الكل • ${ar(mine.length)}'))
                            : null),
                    ListCard([for (final t in mine.take(4)) BookTile(t, key: ValueKey('m${t.id}'), onChanged: () => setState(() {}))]),
                  ],
                  // the tafsirs that are listened to are books too
                  const SectionTitle('الكتب المسموعة'),
                  ListCard([for (final a in audio) a]),
                  const SectionTitle('أبواب المكتبة'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Sf.local_library_rounded, listTone(1)),
                      title: tr('كتب أهل العلم'),
                      sub: tr('صحيح البخاري ومسلم، وفضائل القرآن، والتجويد، وغيرها • تُحمَّل عند الحاجة'),
                      onTap: () => _go(const KutubScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.menu_book_rounded, listTone(2)),
                      title: tr('كتب التفسير'),
                      sub: '${ar(tafsirs.length)} تفسيرًا، منها ابن كثير والطبري والبغوي والسعدي',
                      onTap: () => _go(ShelfScreen(title: tr('كتب التفسير'), books: tafsirs)),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.spellcheck_rounded, listTone(3)),
                      title: tr('غريب القرآن والإعراب'),
                      sub: '${ar(lugha.length)} كتب في معاني الكلمات والإعراب',
                      onTap: () => _go(ShelfScreen(title: tr('غريب القرآن والإعراب'), books: lugha)),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.translate_rounded, listTone(4)),
                      title: tr('الترجمات'),
                      sub: '${ar(langs.length)} ترجمة وتفسيرًا بلغات أخرى',
                      onTap: () => _go(ShelfScreen(title: tr('الترجمات'), books: langs, byLanguage: true)),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.volunteer_activism_rounded, listTone(5)),
                      title: tr('الأذكار والدعاء والأسماء الحسنى'),
                      sub: tr('حصن المسلم، فقه الأدعية والأذكار، شرح الأسماء الحسنى'),
                      onTap: () => _go(const _DhikrShelf()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.headphones_rounded, listTone(6)),
                      title: tr('التفاسير والشروح الصوتية'),
                      sub: tr('في خانة «استمع»'),
                      onTap: () => navRequest.value = kTabListen,
                    ),
                  ]),
                  const SectionTitle('الحفظ والمراجعة'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Sf.record_voice_over_rounded, listTone(7)),
                      title: tr('الحفظ والتسميع'),
                      sub: tr('التسميع بالصوت، واختبار الإخفاء'),
                      onTap: () => _go(const MemorizeScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.rule_rounded, listTone(8)),
                      title: tr('أخطائي'),
                      sub: st.mistakes.isEmpty ? 'لا أخطاء محفوظة' : '${ar(st.mistakes.length)} آية تحتاج مراجعة',
                      onTap: () => _go(const MemorizeScreen(tab: 2)),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.flag_rounded, listTone(9)),
                      title: tr('خطة الحفظ اليومية'),
                      sub: st.hasPlan ? planText() : 'ورد كل يوم مع تذكير',
                      onTap: () => _go(const HifzPlanScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.grid_view_rounded, listTone(10)),
                      title: tr('خريطة الحفظ'),
                      sub: '${ar(st.memorized.length)} سورة محفوظة من ${ar(114)}',
                      onTap: () => _go(const HifzMapScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.quiz_rounded, listTone(11)),
                      title: tr('اختبار الحفظ'),
                      sub: tr('ثمانية أنواع من الأسئلة'),
                      onTap: () => _go(const QuizScreen(kind: 2)),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.emoji_events_rounded, listTone(12)),
                      title: tr('الإنجازات'),
                      sub: tr('الأهداف والأوسمة'),
                      onTap: () => _go(const AchievementsScreen()),
                    ),
                  ]),
                  const SectionTitle('علاماتي'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Sf.bookmarks_rounded, listTone(13)),
                      title: tr('الفهرس والعلامات'),
                      sub: tr('السور والأجزاء، وعلاماتك وتظليلاتك'),
                      onTap: () => showFihris(context, page: lp, onGo: (p, g) {
                        mushafRequest.value = (p, g);
                        navRequest.value = kTabMushaf;
                      }),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.format_list_numbered_rtl_rounded, listTone(14)),
                      title: tr('فهرس السور'),
                      sub: tr('السور والأجزاء، وقراءة السورة بالرواية المختارة'),
                      onTap: () => _go(const IndexScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.collections_bookmark_rounded, listTone(15)),
                      title: tr('محفوظات الكتب'),
                      sub: tr('تظليلاتك واقتباساتك وعلاماتك في كتب المكتبة'),
                      onTap: () => _go(BookSavedScreen(onOpen: (m) => openSavedMark(context, m))),
                    ),
                    RowTile(
                      leading: TintSquare(Sf.sticky_note_2_rounded, listTone(16)),
                      title: tr('ملاحظاتي'),
                      sub: st.notes.isEmpty ? 'ما تكتبه على الآيات' : '${ar(st.notes.length)} ملاحظة',
                      onTap: () => _go(const NotesScreen()),
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
                    child: Text(
                        tr('الكتاب يُفتح مع المصحف: كل آية وتحتها شرحها. علامة الصح تعني أنه على جوالك ويُقرأ بلا إنترنت، والضغط المطوّل على كتاب منزَّل يحذفه.'),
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
            leading: const BookCover(_cDhikr, icon: Sf.auto_stories_rounded),
            title: tr('فقه الأدعية والأذكار'),
            sub: tr('عبد الرزاق بن عبد المحسن البدر • ثلاثة أجزاء'),
            trailing: ok,
            onTap: () => go(const FiqhBookScreen()),
          ),
          RowTile(
            leading: const BookCover(_cDhikr, icon: Sf.wb_sunny_rounded),
            title: tr('حصن المسلم'),
            sub: tr('سعيد بن علي بن وهف القحطاني • الأذكار بأبوابها'),
            trailing: ok,
            onTap: () => go(const AdhkarScreen()),
          ),
          RowTile(
            leading: const BookCover(_cDhikr, icon: Sf.volunteer_activism_rounded),
            title: tr('الأدعية من القرآن والسنة'),
            sub: tr('أدعية القرآن بنص المصحف، وأبواب الدعاء المأثور'),
            trailing: ok,
            onTap: () => go(const DuaScreen()),
          ),
          RowTile(
            leading: const BookCover(_cDhikr, icon: Sf.menu_book_rounded),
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


/// Opens the book of something he kept, at its page.
Future<void> openSavedMark(BuildContext context, BookMark m) async {
  final nav = Navigator.of(context);
  if (m.book == 'fiqh') {
    await FiqhBook.I.load();
    if (!context.mounted) return;
    nav.push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: m.page.clamp(0, FiqhBook.I.pages.length - 1))));
    return;
  }
  final k = await Kutub.I.open(m.book);
  if (!context.mounted) return;
  if (k == null) {
    toast(context, tr('الكتاب غير محمَّل. حمّله من «كتب أهل العلم» أولًا.'));
    return;
  }
  nav.push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: m.book, book: k, start: m.page.clamp(0, k.pages.length - 1))));
}
