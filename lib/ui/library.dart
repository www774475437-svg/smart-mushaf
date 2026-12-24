import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'asma.dart';
import '../data/book_marks.dart';
import '../data/kutub.dart';
import 'book_saved.dart';
import '../data/layout.dart';
import '../services/audio.dart';
import '../services/tts.dart';
import 'ayah_sheet.dart';
import 'books.dart';
import 'reciter_sheet.dart' show AudioTafsir, AudioTafsirService;
import 'browse_kit.dart';
import 'common.dart';
import 'covers.dart';
import 'extras.dart';
import 'fihris.dart';
import 'fiqh_book.dart';
import 'hajuri.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'index_screen.dart';
import 'kutub.dart';
import 'majlis.dart' show askSure;
import 'memorize.dart';
import 'more_screen.dart';
import 'mukhtasar_audio.dart';
import 'quiz.dart';
import 'reader.dart';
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
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookReadScreen(t: t)));
}

class BookReadScreen extends StatefulWidget {
  final TafsirSource t;
  const BookReadScreen({super.key, required this.t});
  @override
  State<BookReadScreen> createState() => _BookReadScreenState();
}

class _BookReadScreenState extends State<BookReadScreen> {
  late int _page;
  int? _sel;
  Widget? _body;
  String _bodyKey = '';

  @override
  void initState() {
    super.initState();
    // the book keeps a place of its own; the first time, it opens where the mushaf is being read
    _page = AppSettings.I.numOf('bkAt_${widget.t.id}', UserStore.I.lastPage).clamp(1, 604);
  }

  Future<void> _openAyah(int g) async {
    setState(() => _sel = g);
    await showAyahSheet(context, g);
    if (mounted) setState(() => _sel = null);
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
                onPage: (p) {
                  if (p == _page) return;
                  _page = p;
                  final id = widget.t.id;
                  Future.microtask(() => AppSettings.I.setNum('bkAt_$id', p));
                },
              );
            }
            return Scaffold(
              backgroundColor: col.bg,
              body: Stack(children: [
                // the page begins under the bar, which stays: it is the way back
                Positioned.fill(
                  child: MediaQuery(data: mq.copyWith(padding: mq.padding.copyWith(top: top + 52)), child: _body!),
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
              ]),
            );
          },
        ),
      );
}

/// The recorded tafsirs, opened inside the library: a surah is chosen, then a tafsir, then one of its
/// lessons, which plays in the app's own player without leaving this place.
class AudioTafsirScreen extends StatefulWidget {
  const AudioTafsirScreen({super.key});
  @override
  State<AudioTafsirScreen> createState() => _AudioTafsirScreenState();
}

class _AudioTafsirScreenState extends State<AudioTafsirScreen> {
  late int _surah = QuranData.I.surahOfPage(UserStore.I.lastPage.clamp(1, 604));
  late Future<List<AudioTafsir>> _list = AudioTafsirService.list();
  int? _busy;

  Future<void> _pickSurah() async {
    final s = await showModalBottomSheet<int>(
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
                title: Text('${ar(i)}. ${surahName(i)}', style: TextStyle(fontWeight: i == _surah ? FontWeight.w800 : FontWeight.w500)),
                trailing: i == _surah ? const Icon(Sf.check_circle_rounded) : null,
                onTap: () => Navigator.pop(ctx, i),
              ),
          ]),
        ),
      ),
    );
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
                    TextButton(onPressed: () => setState(() => _list = AudioTafsirService.list()), child: Text(tr('أعد المحاولة'))),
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
                  // «درر» stands first, large, with one of its quotes in it; the mushaf under it, lower
                  if (kDurarOn && !kDurarInBar) const _DurarFace(),
                  _NowReading(lp: lp, books: books),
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
                  Shelf(title: 'الكتب المسموعة', items: [for (final a in heardBooks) heardBook(a)]),
                  Shelf(title: 'الأذكار والدعاء', items: dhikrBooks),
                  // the other shelves, each a door to its books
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
  // kept from an edition the book has since moved from: its words find their page in the new one
  final moved = kKitabMoved[m.book];
  final id = moved != null && !Kutub.I.have.contains(m.book) ? moved : m.book;
  final at = id != m.book ? (kitabPageOf(k, m.text) ?? 0) : m.page;
  nav.push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: id, book: k, start: at.clamp(0, k.pages.length - 1))));
}

/// How wide a cover stands on a shelf: three and a bit fit across, the next peeking at the edge.
double shelfCoverWidth(BuildContext c) => ((MediaQuery.sizeOf(c).width.clamp(320.0, 700.0) - 16 - 3 * 14) / 3.35).clamp(84.0, 132.0);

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
              if (badge != null) PositionedDirectional(end: -4, bottom: -4, child: badge),
            ]),
            const SizedBox(height: 9),
            Text(tr(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.35)),
            if (sub != null && sub!.isNotEmpty)
              Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, height: 1.4)),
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
        height: height ?? w * 1.42 + 62,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          clipBehavior: Clip.none,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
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


/// What the mushaf shows now, as the top of the library: the mushaf itself as it looks, what is read in
/// it and in which reading, the place he stopped, and «متابعة القراءة»; the cover and its arrow open
/// the readings and their printings.
class _NowReading extends StatelessWidget {
  final int lp;
  final List<String> books;
  const _NowReading({required this.lp, required this.books});

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    final rw = mushafEditionLabel();
    Widget chip(String t, VoidCallback f, {IconData? icon}) => Pulse(
          low: 0.95,
          child: Material(
            color: brown.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: f,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(13, 0, 9, 0),
                child: SizedBox(
                  height: 42,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(t, style: TextStyle(color: brown, fontSize: 13.5, fontWeight: FontWeight.w800)),
                    if (icon != null) Icon(icon, color: brown, size: 17) else const SizedBox(width: 4),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: DarkHead(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => showRiwayaChoice(context), child: MushafCover(size: 62, riwaya: AppSettings.I.riwaya)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('تقرأ الآن'), style: TextStyle(color: soft, fontSize: 12, fontWeight: FontWeight.w700)),
                Text(bookLabel(books), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: paneInk(context), fontSize: 17.5, fontWeight: FontWeight.w800, height: 1.45)),
                InkWell(
                  onTap: () => showRiwayaChoice(context),
                  child: Text(rw, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: brown, fontSize: 12, height: 1.5, fontWeight: FontWeight.w700)),
                ),
                Text('سورة ${surahName(q.surahOfPage(lp))} • صفحة ${ar(lp)} • الجزء ${ar(q.juzOfPage(lp))}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 12, height: 1.6)),
              ]),
            ),
          ]),
          const SizedBox(height: 9),
          // how far into the mushaf the place is
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: lp / 604, minHeight: 4, backgroundColor: brown.withValues(alpha: 0.12), color: brown),
          ),
          const SizedBox(height: 11),
          Row(children: [
            Expanded(child: GoldButton(label: tr('متابعة القراءة'), height: 42, onTap: () => MushafScreen.open(context, lp))),
            const SizedBox(width: 8),
            chip(tr('تغيير'), () => showBookPicker(context)),
            const SizedBox(width: 8),
            chip(tr('الرواية'), () => showRiwayaChoice(context), icon: Sf.expand_more_rounded),
          ]),
        ]),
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
  static const tone = Color(0xFF6B4FA0);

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
    final dark = isDark(context);
    final face = Theme.of(context).colorScheme.surface;
    final soft = softInk(context);
    final all = DurarStore.I.all;
    // one quote for the day, the same until tomorrow
    final d = all.isEmpty ? null : all[DateTime.now().day % all.length];
    final ink = dark ? Color.lerp(tone, Colors.white, 0.45)! : tone;
    void open() => navRequest.value = kTabDurar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Pulse(
        low: 0.985,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              stops: const [0, 0.5, 1],
              colors: [
                Color.alphaBlend(tone.withValues(alpha: dark ? 0.34 : 0.20), face),
                Color.alphaBlend(tone.withValues(alpha: dark ? 0.16 : 0.08), face),
                Color.alphaBlend(const Color(0xFFC9A24A).withValues(alpha: dark ? 0.10 : 0.07), face),
              ],
            ),
            border: Border.all(color: tone.withValues(alpha: dark ? 0.30 : 0.16)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.28 : 0.06), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const TintSquare(Sf.format_quote_rounded, tone, size: 50, full: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('درر'), style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.35)),
                        Text(tr('اقتباسات القرّاء من القرآن وكتب أهل العلم بمصادرها'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                      ]),
                    ),
                    if (all.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
                        child: Text('${ar(all.length)} ${tr('درّة')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ink)),
                      ),
                  ]),
                  const SizedBox(height: 13),
                  // one of the quotes themselves
                  Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 14, 11),
                    decoration: BoxDecoration(
                      color: face.withValues(alpha: dark ? 0.35 : 0.72),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: tone.withValues(alpha: 0.10)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d == null ? tr('اقرأ ما استوقف القرّاء من كتب أهل العلم، وانشر ما استوقفك: ظلّل نصًّا في أي كتاب، ثم اضغط «درّة».') : '«${d.text.trim()}»',
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, height: 1.85, fontWeight: FontWeight.w600)),
                      if (d != null && (d.title.isNotEmpty || d.author.isNotEmpty)) ...[
                        const SizedBox(height: 4),
                        Text([if (d.title.isNotEmpty) d.title, if (d.author.isNotEmpty) d.author].join(' • '),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink)),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Container(
                      height: 42,
                      padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 12, 0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(21),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.14)!, tone]),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
                        boxShadow: [BoxShadow(color: tone.withValues(alpha: 0.26), blurRadius: 12, offset: const Offset(0, 5))],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(tr('تصفّح درر'), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 2),
                        const FwdIcon(color: Colors.white, size: 17),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(tr('تتجدّد كل يوم'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: soft))),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// For the pictures taken of the app's pages: the head of the library as it stands, «درر» first and
/// the mushaf under it.
class LibraryHeadPeek extends StatelessWidget {
  const LibraryHeadPeek({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: const [_DurarFace(), _NowReading(lp: 83, books: [])]);
}
