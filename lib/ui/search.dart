import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../services/mic_once.dart';

import '../data/browse_data.dart';
import '../data/gharib.dart';
import '../data/kutub.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../data/topics.dart';
import '../demo.dart';
import '../services/ask.dart';
import '../services/audio.dart';
import '../services/err_log.dart';
import '../services/offline_asr.dart';
import '../services/recite_ear.dart';
import '../services/recite_matcher.dart';
import '../services/kalima.dart';
import '../services/settings.dart';
import 'adhkar.dart' show DhikrScreen;
import 'ask.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'covers.dart';
import 'fiqh_book.dart';
import 'gharib_sheet.dart';
import 'glass_sheet.dart';
import 'kalima.dart';
import 'tasmee.dart';
import 'voice_kit.dart';
import 'kutub.dart';
import 'library.dart' show BookCover, KitabBook, bookNameAndEdition, Shelf, ShelfBook, shelfCoverWidth, SmallShelf;
import 'listen.dart' show ReciterMark;
import 'page_route.dart';
import 'reader.dart';
import 'reciters_screen.dart';

/// The kinds of what is searched, in the order of the row of choices.
enum Kind { all, surahs, ayahs, words, roots, topics, tafsir, books, reciters, adhkar, pictures }

const Map<Kind, String> _names = {
  Kind.all: 'الكل',
  Kind.surahs: 'السور',
  Kind.ayahs: 'نص القرآن',
  Kind.words: 'غريب القرآن',
  Kind.roots: 'المعجم',
  Kind.topics: 'موضوع الآيات',
  Kind.tafsir: 'التفسير',
  Kind.books: 'الكتب',
  Kind.reciters: 'القرّاء',
  Kind.adhkar: 'الأذكار',
  Kind.pictures: 'كلمة في صورة',
};

IconData _markOf(Kind k) => switch (k) {
      Kind.surahs => Sf.menu_book_rounded,
      Kind.ayahs => Sf.menu_book_rounded,
      Kind.words => CupertinoIcons.textformat_abc_dottedunderline,
      Kind.roots => CupertinoIcons.textformat_abc,
      Kind.topics => CupertinoIcons.square_stack_3d_up,
      Kind.tafsir => Sf.auto_stories_outlined,
      Kind.books => Sf.local_library_rounded,
      Kind.reciters => Sf.headphones_rounded,
      Kind.adhkar => CupertinoIcons.sun_max,
      Kind.pictures => Sf.image_outlined,
      Kind.all => Sf.search_rounded,
    };

/// The search comes down from the head of the page, as it was drawn down by the finger, and goes back up.
class DropRoute<T> extends MaterialPageRoute<T> {
  DropRoute({required super.builder});
  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);
  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.of(context).disableAnimations) return child;
    final c = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return AnimatedBuilder(
      animation: c,
      child: RepaintBoundary(child: child),
      builder: (_, w) {
        final v = c.value;
        return Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.translationValues(0, -46 * (1 - v), 0)..multiply(Matrix4.diagonal3Values(0.90 + 0.10 * v, 0.90 + 0.10 * v, 1)),
          child: Opacity(
            opacity: (v * 1.35).clamp(0.0, 1.0),
            child: ClipRRect(borderRadius: BorderRadius.circular(44 * (1 - v)), clipBehavior: v < 1 ? Clip.antiAlias : Clip.none, child: w),
          ),
        );
      },
    );
  }
}

/// «البحث»: one field for everything in the app. Under it a row of choices (the surahs, the text of the Quran, the
/// strange words, the dictionary, the subjects, the tafsir, the books, the reciters, the adhkar…); with «الكل» each
/// kind shows its first results in a group of its own, and what was searched is marked in them. Before anything is
/// written: the books, the juz's and what is read most.
class SearchScreen extends StatefulWidget {
  /// Opened already listening («ابحث بصوتك»).
  final bool voice;
  const SearchScreen({super.key, this.voice = false});

  /// For the picture tests alone: the page as it stands while listening (1) or after an ayah was found (2).
  static int peek = 0;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController();
  final _focus = FocusNode();
  Timer? _deb;
  Kind kind = Kind.all;

  /// How many pieces are still being read.
  int _busy = 0;

  /// Each search has its number: what comes late from an older one is let go.
  int _run = 0;

  List<int> surahs = const [], ayahs = const [], tafsir = const [];
  List<GharibHit> words = const [], roots = const [];
  List<(int, int, String)> topics = const [];
  List<KitabInfo> titles = const [];
  List<KitabHit> inside = const [];
  List<Reciter> reciters = const [];
  List<(DhikrCat, String)> adhkar = const [];
  List<KalimaItem> pictures = const [];

  final SpeechToText _stt = SpeechToText();
  bool _sttReady = false, listening = false;

  /// Searching by voice has two ears. The app's own (0) knows the Quran and nothing else, needs no internet, and finds
  /// an ayah from three of its words; the phone's (1) hears any speech: the name of a book, a reciter, a subject.
  int _ear = OfflineAsr.supported ? 0 : 1;
  bool _own = false, _ownUsed = false;
  String _said = '';

  /// The place found by the recited words: shown first, above everything else.
  LocHit? _hit;

  @override
  void initState() {
    super.initState();
    // brought once the page stands: some of them tell the pages behind that they have come
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.voice && mounted) _voice();
      // one after another, with a breath between them: all at once they held a weak phone still for seconds as
      // the page opened (the faults of 2027-01-01)
      () async {
        // the first of them waits until the page has opened and settled: on a weak phone they held it still as it
        // came in (told again from 2027.1.20). Each is named while it runs, so a hang says which one held the page
        await Future<void>.delayed(const Duration(milliseconds: 450));
        for (final (name, bring) in <(String, Future<void> Function())>[
          ('gharib', () async => Gharib.I.easeSearch()),
          ('topics', () async => Topics.I.load()),
          ('kutub', () async => Kutub.I.load()),
          ('adhkar', () async => AdhkarData.I.load()),
          ('kalima', () async => kKalimaOn ? KalimaStore.I.load() : null),
          ('timed', () async => Reciters.I.loadTimed()),
        ]) {
          if (!mounted) return;
          ErrLog.busy = 'بحث:$name';
          try {
            await bring();
          } catch (_) {}
          ErrLog.busy = '';
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }();
    });
    if (SearchScreen.peek == 1) {
      listening = _own = true;
    } else if (SearchScreen.peek == 2) {
      final g = QuranData.I.surahStart[67] + 1;
      _hit = LocHit(g, 0, g, 3, 4);
      _c.text = QuranData.I.cleanWords(g).take(7).join(' ');
      WidgetsBinding.instance.addPostFrameCallback((_) => _find());
    }
  }

  @override
  void dispose() {
    _deb?.cancel();
    _stt.cancel();
    if (_ownUsed) OfflineAsr.I.close();
    _c.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _stopVoice() async {
    if (_own) {
      _own = false;
      await OfflineAsr.I.pause();
      if (mounted) setState(() => listening = false);
    } else {
      await _stt.stop();
    }
  }

  /// The app's own ear: he recites, the words come into the box as they are heard, and the ayah is found.
  Future<bool> _hearAyah() async {
    final k = await earModel();
    if (k == null || !mounted) return false;
    FocusScope.of(context).unfocus();
    await AudioCtl.I.stop();
    await OfflineAsr.I.use(k);
    _ownUsed = true;
    _said = '';
    final e = await OfflineAsr.I.start(_heard);
    if (!mounted) return true;
    if (e != null) {
      toast(context, e);
      return true;
    }
    setState(() {
      listening = true;
      _own = true;
      _hit = null;
    });
    return true;
  }

  void _heard(String t, bool fin, bool faint) {
    if (!mounted || !_own || faint) return;
    final all = '$_said $t'.trim();
    if (fin) _said = all;
    if (all.isEmpty) return;
    final ws = [for (final w in all.split(' ')) if (normalizeAr(w).isNotEmpty) normalizeAr(w)];
    final h = ws.length >= 3 ? quranLocator().find(ws, minWords: 3, minLetters: 10) : null;
    // a breath, or the room's own sound, comes out as a letter or two: nothing is written until it is a word
    final letters = ws.fold<int>(0, (n, w) => n + w.length);
    if (h == null && (letters < 3 || (ws.length == 1 && letters < 4 && !fin))) return;
    if (h != null) {
      // found: the ayah's own words go into the box, so everything about it comes under it
      HapticFeedback.mediumImpact();
      _own = false;
      OfflineAsr.I.pause();
      _hit = h;
      listening = false;
      _c.text = QuranData.I.cleanWords(h.g).take(7).join(' ');
    } else {
      _c.text = ws.length > 9 ? ws.sublist(ws.length - 9).join(' ') : ws.join(' ');
    }
    _c.selection = TextSelection.collapsed(offset: _c.text.length);
    _deb?.cancel();
    if (h != null) {
      _find();
    } else {
      setState(() {});
      _deb = Timer(const Duration(milliseconds: 350), _find);
    }
  }

  Future<void> _setEar(int v) async {
    if (v == _ear) return;
    final was = listening;
    if (was) await _stopVoice();
    if (!mounted) return;
    setState(() => _ear = v);
    if (was) _voice();
  }

  Future<void> _voice() async {
    if (listening) {
      await _stopVoice();
      return;
    }
    if (_ear == 0 && OfflineAsr.supported && await _hearAyah()) return;
    if (!mounted) return;
    if (!_sttReady) {
      try {
        _sttReady = await _stt.ready(
          onError: (e) {
            if (mounted) setState(() => listening = false);
          },
          onStatus: (s) {
            if ((s == 'done' || s == 'notListening') && mounted) setState(() => listening = false);
          },
        );
      } catch (_) {}
    }
    if (!mounted) return;
    if (!_sttReady) {
      toast(context, tr('البحث بالصوت غير متاح هنا. جرّبه في تطبيق الأندرويد واسمح بالميكروفون.'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => listening = true);
    try {
      await _stt.listen(
        onResult: (r) {
          if (!mounted) return;
          _c.text = r.recognizedWords;
          _find();
        },
        localeId: 'ar_SA',
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (_) {
      if (mounted) setState(() => listening = false);
    }
  }

  void _onChanged(String v) {
    _deb?.cancel();
    _hit = null;
    if (v.trim().isEmpty) {
      _find();
      return;
    }
    setState(() {});
    _deb = Timer(const Duration(milliseconds: 260), _find);
  }

  void _clear() {
    surahs = ayahs = tafsir = const [];
    words = roots = const [];
    topics = const [];
    titles = const [];
    inside = const [];
    reciters = const [];
    adhkar = const [];
    pictures = const [];
  }

  Future<void> _find() async {
    final v = _c.text.trim();
    final run = ++_run;
    if (v.isEmpty) {
      setState(() {
        _clear();
        _busy = 0;
      });
      return;
    }
    final n = normalizeAr(v);
    final q = QuranData.I;
    var ay = q.search(v);
    if (ay.isEmpty) ay = q.looseSearch(v);
    setState(() {
      // a letter alone names nearly every surah: the surahs wait for more of the name
      surahs = n.length < 2 ? const [] : [for (var s = 1; s <= 114; s++) if (normKept(surahName(s)).contains(n)) s];
      ayahs = ay;
      words = Gharib.I.findWords(v);
      topics = Topics.I.find(v);
      titles = n.length < 2 ? const [] : [for (final b in Kutub.I.list) if (normKept('${b.title} ${b.author}').contains(n)) b];
      reciters = n.length < 3 ? const [] : [for (final r in recitersFound(v)) if (normKept(r.name).contains(n)) r];
      adhkar = n.length < 2
          ? const []
          : [
              for (final c in AdhkarData.I.cats)
                if (normKept(c.title).contains(n))
                  (c, c.items.isEmpty ? '' : c.items.first.text)
                else
                  for (final d in c.items.where((d) => normKept(d.text).contains(n)).take(1)) (c, d.text),
            ];
      pictures = !kKalimaOn || n.length < 2 ? const [] : [for (final it in KalimaStore.I.items) if (normKept(it.words).contains(n)) it];
      tafsir = const [];
      roots = const [];
      inside = const [];
      _busy = 3;
    });
    void take(void Function() put) {
      if (!mounted || run != _run) return;
      setState(() {
        put();
        _busy--;
      });
    }

    // what takes longer comes after, each in its own time
    unawaited(Future(() => Gharib.I.findRoots(v)).then((l) => take(() => roots = l), onError: (_) => take(() {})));
    unawaited(TafsirService.I.search(TafsirService.I.byId('muyassar'), v).then((l) => take(() => tafsir = l), onError: (_) => take(() {})));
    // inside the books last, once he has stopped typing for a moment, and only while this is still what he asks
    unawaited(Future<void>.delayed(const Duration(milliseconds: 600))
        .then((_) => !mounted || run != _run ? Future.value(const <KitabHit>[]) : Kutub.I.findInside(v, alive: () => mounted && run == _run))
        .then((l) => take(() => inside = l), onError: (_) => take(() {})));
  }

  void _try(String v) {
    _hit = null;
    _c.text = v;
    _c.selection = TextSelection.collapsed(offset: v.length);
    _find();
  }

  // ---- what he searched before

  static const _pastKey = 'foundBefore';
  List<String> get _past => AppSettings.I.textOf(_pastKey).split('\n').where((e) => e.isNotEmpty).toList();

  /// Kept when a result is opened: what was only being typed is not.
  void _keep() {
    final v = _c.text.trim();
    if (v.length < 2) return;
    AppSettings.I.setText(_pastKey, [v, ..._past.where((e) => e != v)].take(8).join('\n'));
  }

  void _go(Widget w) {
    _keep();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  }

  void _toAyah(int g) {
    _keep();
    MushafScreen.open(context, QuranData.I.ayahs[g].page, flashG: g);
  }

  void _toPage(int p) {
    _keep();
    MushafScreen.open(context, p);
  }

  // ---------- how a result is written

  /// [t] with every place of what is searched marked in it.
  Widget _marked(String said, {TextStyle? style, int lines = 2, int? g}) {
    // the numbers of the books are written as everywhere in the app (the mushaf's text has none)
    final t = g != null ? said : said.replaceAllMapped(RegExp('[\u0660-\u0669]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30));
    final tone = brownOf(context);
    final hit = TextStyle(backgroundColor: tone.withValues(alpha: isDark(context) ? 0.34 : 0.17));
    final query = _c.text.trim();
    var places = placesOf(t, query);
    if (places.isEmpty && g != null) places = _inUthmani(t, g, query);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (a, b) in places) {
      if (a < at || b <= a) continue;
      if (a > at) spans.add(TextSpan(text: t.substring(at, a)));
      spans.add(TextSpan(text: t.substring(a, b), style: hit));
      at = b;
    }
    if (at < t.length) spans.add(TextSpan(text: t.substring(at)));
    return Text.rich(TextSpan(children: spans, style: style), maxLines: lines, overflow: TextOverflow.ellipsis);
  }

  /// The mushaf writes some words otherwise than they are typed («الصلوة»): the words are then found by their order
  /// in the ayah as it is commonly written.
  List<(int, int)> _inUthmani(String t, int g, String query) {
    final want = normalizeAr(query).split(' ').where((w) => w.isNotEmpty).toList();
    final common = QuranData.I.cleanWords(g);
    final own = t.split(' ');
    if (want.isEmpty || common.length != own.where((w) => w.isNotEmpty).length) return const [];
    for (var i = 0; i + want.length <= common.length; i++) {
      var ok = true;
      for (var k = 0; k < want.length; k++) {
        if (!common[i + k].contains(want[k])) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final out = <(int, int)>[];
      var pos = 0, n = 0;
      for (final w in own) {
        if (w.isNotEmpty) {
          if (n >= i && n < i + want.length) out.add((pos, pos + w.length));
          n++;
        }
        pos += w.length + 1;
      }
      return out;
    }
    return const [];
  }

  Color get _face => Theme.of(context).colorScheme.surface;

  /// One line of a group: a name, a small word beside it, and what is said under it.
  Widget _line({Widget? lead, required Widget title, String? side, Widget? under, required VoidCallback onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(crossAxisAlignment: under == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
            if (lead != null) ...[lead, const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Flexible(child: title),
                  if (side != null) ...[
                    const SizedBox(width: 8),
                    Text(side, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context), height: 1.6)),
                  ],
                ]),
                if (under != null) ...[const SizedBox(height: 3), under],
              ]),
            ),
            if (under == null) FwdIcon(size: 18, color: softInk(context).withValues(alpha: 0.7)),
          ]),
        ),
      );

  static const _titleStyle = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5);
  TextStyle get _underStyle => TextStyle(fontSize: 14, height: 1.75, color: softInk(context));

  /// The rows of one kind.
  List<Widget> _rows(Kind k, int most) {
    final q = QuranData.I;
    switch (k) {
      case Kind.surahs:
        return [
          for (final s in surahs.take(most))
            _line(
              lead: SurahNumberBadge(s),
              title: _marked('سورة ${surahName(s)}', style: _titleStyle, lines: 1),
              side: '${tr(q.surahMeccan[s] ? 'مكية' : 'مدنية')} • ${tr('صفحة')} ${ar(q.surahPage(s))}',
              onTap: () => _toPage(q.surahPage(s)),
            ),
        ];
      case Kind.ayahs:
        return [
          for (final g in ayahs.take(most))
            _line(
              title: Text(surahName(q.ayahs[g].s), style: _titleStyle),
              side: '${ar(q.ayahs[g].a)} • ${tr('صفحة')} ${ar(q.ayahs[g].page)}',
              under: _marked(q.ayahs[g].text, g: g, lines: 3, style: TextStyle(fontFamily: quranFont(), fontSize: 18.5, height: 1.9, color: Theme.of(context).colorScheme.onSurface)),
              onTap: () => _toAyah(g),
            ),
        ];
      case Kind.words:
        return [
          for (final w in words.take(most))
            _line(
              title: _marked(w.word, style: _titleStyle, lines: 1),
              side: '${surahName(q.ayahs[w.g].s)} ${ar(q.ayahs[w.g].a)}',
              under: _marked(w.text, style: _underStyle, lines: 3),
              onTap: () => _toAyah(w.g),
            ),
        ];
      case Kind.roots:
        return [
          for (final w in roots.take(most))
            _line(
              title: _marked(w.word, style: _titleStyle, lines: 1),
              side: w.ref!.book.startsWith('المفردات') ? 'المفردات للراغب' : 'عمدة الحفاظ',
              under: _marked(wordsAbout(w.text.length > 700 ? w.text.substring(0, 700) : w.text, _c.text.trim()), style: _underStyle, lines: 3),
              onTap: () {
                _keep();
                showGharibEntry(context, w.ref!);
              },
            ),
        ];
      case Kind.topics:
        return [
          for (final (a, b, t) in topics.take(most))
            _line(
              title: Text(surahName(q.ayahs[a].s), style: _titleStyle),
              side: a == b ? ar(q.ayahs[a].a) : '${ar(q.ayahs[a].a)} ${tr('إلى')} ${ar(q.ayahs[b].a)}',
              under: _marked(t, style: _underStyle, lines: 3),
              onTap: () => _toAyah(a),
            ),
        ];
      case Kind.tafsir:
        return [
          for (final g in tafsir.take(most))
            _line(
              title: Text(surahName(q.ayahs[g].s), style: _titleStyle),
              side: ar(q.ayahs[g].a),
              under: FutureBuilder<String>(
                future: TafsirService.I.get('muyassar', g),
                builder: (_, s) => _marked(wordsAbout(s.data ?? ' ', _c.text.trim()), style: _underStyle, lines: 3),
              ),
              onTap: () => _toAyah(g),
            ),
        ];
      case Kind.books:
        return [
          for (final b in titles.take(most))
            _line(
              lead: BookCover(clothOf(b.id)),
              title: _marked(bookNameAndEdition(b.title).$1, style: _titleStyle, lines: 1),
              under: _marked(b.author.split('(').first.trim(), style: _underStyle, lines: 1),
              onTap: () async {
                _keep();
                if (!Kutub.I.have.contains(b.id)) {
                  toast(context, tr('جارٍ التنزيل…'));
                  if (!await Kutub.I.download(b)) {
                    if (mounted) toast(context, tr('تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة'));
                    return;
                  }
                }
                if (mounted) _go(KitabScreen(id: b.id));
              },
            ),
          for (final h in inside.take((most - titles.length).clamp(0, 400)))
            _line(
              lead: BookCover(clothOf(h.id)),
              title: Text(bookNameAndEdition(h.book.title).$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titleStyle),
              under: _marked(h.words, style: _underStyle, lines: 3),
              onTap: () => _go(KitabPageScreen(id: h.id, book: h.book, start: h.page)),
            ),
        ];
      case Kind.reciters:
        return [
          for (final r in reciters.take(most))
            _line(
              lead: ReciterMark(r.name, on: Reciters.I.currentId == r.id),
              title: _marked(r.name, style: _titleStyle, lines: 1),
              under: Text(tr(reciterKind(r)), maxLines: 1, overflow: TextOverflow.ellipsis, style: _underStyle),
              onTap: () => _go(ReciterSurahsScreen(r: r)),
            ),
        ];
      case Kind.adhkar:
        return [
          for (final (c, t) in adhkar.take(most))
            _line(
              title: _marked(c.title, style: _titleStyle, lines: 2),
              under: _marked(wordsAbout(t, _c.text.trim()), style: _underStyle, lines: 2),
              onTap: () => _go(DhikrScreen(cat: c)),
            ),
        ];
      case Kind.pictures:
        return [
          for (final it in pictures.take(most))
            _line(
              title: _marked(it.words, lines: 1, style: TextStyle(fontFamily: quranFont(), fontSize: 19, height: 1.7, color: Theme.of(context).colorScheme.onSurface)),
              side: '${surahName(it.s)} ${ar(it.a)}',
              onTap: () => _go(KalimaWordScreen(items: [it], index: 0)),
            ),
        ];
      case Kind.all:
        return const [];
    }
  }

  int _count(Kind k) => switch (k) {
        Kind.surahs => surahs.length,
        Kind.ayahs => ayahs.length,
        Kind.words => words.length,
        Kind.roots => roots.length,
        Kind.topics => topics.length,
        Kind.tafsir => tafsir.length,
        Kind.books => titles.length + inside.length,
        Kind.reciters => reciters.length,
        Kind.adhkar => adhkar.length,
        Kind.pictures => pictures.length,
        Kind.all => 0,
      };

  /// The head of a group: its mark, its name, and how many there are.
  Widget _head(Kind k) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
        child: Row(children: [
          Icon(_markOf(k), size: 20, color: brownOf(context)),
          const SizedBox(width: 9),
          Expanded(child: Text(tr(_names[k]!), style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
            decoration: BoxDecoration(color: brownOf(context).withValues(alpha: isDark(context) ? 0.2 : 0.11), borderRadius: BorderRadius.circular(14)),
            child: Text(ar(_count(k)), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brownOf(context), height: 1.5)),
          ),
        ]),
      );

  /// The rows in one white pane, fine lines between them; where there are more than is shown, the way to them all.
  Widget _group(Kind k, List<Widget> rows, {bool more = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
          ),
          child: Material(
            color: _face,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) _rule(),
                rows[i],
              ],
              if (more) ...[
                _rule(),
                InkWell(
                  onTap: () => _choose(k),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Text('${tr('عرض الكل')} (${ar(_count(k))})', textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: brownOf(context))),
                  ),
                ),
              ],
            ]),
          ),
        ),
      );

  Widget _rule() => Container(height: 0.6, margin: const EdgeInsets.symmetric(horizontal: 16), color: isDark(context) ? Colors.white12 : const Color(0x1F3C3C43));

  void _choose(Kind k) {
    HapticFeedback.selectionClick();
    setState(() => kind = k);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  final _scroll = ScrollController();

  // ---------- a number or a place written outright

  /// «50», «صفحة 50», «الجزء 5», «البقرة 255», «آية الكرسي»: the way straight to it.
  List<Widget> _places(String v) {
    final q = QuranData.I;
    final t = v.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}');
    final n = int.tryParse(RegExp(r'\d{1,3}').firstMatch(t)?.group(0) ?? '');
    final bare = normalizeAr(t.replaceAll(RegExp(r'\d+'), '')).replaceAll('ال', '').trim();
    final named = v.length < 3 ? null : AskStore.I.ayahIn(v);
    Widget way(String title, String sub, VoidCallback f) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: SoftCard(
            radius: 22,
            padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 10, 11),
            onTap: f,
            child: Row(children: [
              TintSquare(Sf.menu_book_rounded, brownOf(context), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                ]),
              ),
              const FwdIcon(size: 20),
            ]),
          ),
        );
    return [
      if (named != null) way(tr('اذهب إلى الآية'), '${q.ayahs[named].ref} • ${tr('صفحة')} ${ar(q.ayahs[named].page)}', () => _toAyah(named)),
      if (n != null && named == null) ...[
        if (n >= 1 && n <= 604 && (bare.isEmpty || bare == 'صفحه' || bare == 'ص'))
          way('${tr('صفحة')} ${ar(n)}', 'سورة ${surahName(q.surahOfPage(n))}', () => _toPage(n)),
        if (n >= 1 && n <= 30 && (bare.isEmpty || bare == 'جزء' || bare == 'ج'))
          way('${tr('الجزء')} ${ar(n)}', '${tr('صفحة')} ${ar(q.ayahs[q.juzStartG[n]].page)}', () => _toPage(q.ayahs[q.juzStartG[n]].page)),
        if (n >= 1 && n <= 114 && (bare.isEmpty || bare == 'سوره'))
          way('سورة ${surahName(n)}', '${tr('ترتيبها في المصحف')} ${ar(n)}', () => _toPage(q.surahPage(n))),
      ],
    ];
  }

  Widget _askRow(String v) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: SoftCard(
          radius: 22,
          tint: kAskTone,
          padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 10, 11),
          onTap: () => _go(v.isEmpty ? const AskScreen() : AskScreen(first: v)),
          child: Row(children: [
            const AskMark(size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(tr('اسأل تبيان'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4)),
                  const SizedBox(width: 8),
                  const AskTrialChip(),
                ]),
                Text(v.isEmpty ? tr('يدلّك على ما في التطبيق، ويجيبك من كتبه') : '«$v»', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ]),
            ),
            const FwdIcon(size: 20),
          ]),
        ),
      );

  // ---------- before anything is written

  Widget _title(String t, IconData i, {Widget? end}) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 16, 10),
        child: Row(children: [
          Icon(i, size: 20, color: brownOf(context)),
          const SizedBox(width: 9),
          Expanded(child: Text(tr(t), style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800))),
          if (end != null) end,
        ]),
      );

  /// A soft pill of glass with a word in it.
  Widget _pill(String t, VoidCallback onTap, {bool wide = false}) => Pulse(
        low: 0.96,
        child: Material(
          color: isDark(context) ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.86),
          shape: StadiumBorder(side: BorderSide(color: isDark(context) ? Colors.white.withValues(alpha: 0.12) : Colors.white)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: wide ? 14 : 10),
              child: Text(t, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: wide ? 16.5 : 14.5, fontWeight: FontWeight.w700, height: 1.35)),
            ),
          ),
        ),
      );

  List<Widget> _before() {
    final q = QuranData.I;
    final past = _past;
    const read = [36, 18, 67, 56, 55, 32];
    return [
      if (past.isNotEmpty) ...[
        _title('بحثت عنه', Sf.history_rounded,
            end: TextButton(
              onPressed: () {
                AppSettings.I.setText(_pastKey, '');
                setState(() {});
              },
              child: Text(tr('مسح'), style: TextStyle(color: brownOf(context), fontWeight: FontWeight.w700)),
            )),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [for (final e in past) _pill(e, () => _try(e))]),
        ),
      ],
      SmallShelf(
        child: Builder(
          builder: (context) => Shelf(
        title: 'الكتب',
        count: ar(Kutub.I.list.length + 1),
        onAll: () => _go(const KutubScreen()),
        items: [
          for (final b in Kutub.I.list.take(9)) KitabBook(b, key: ValueKey('f${b.id}')),
          ShelfBook(
            cover: ClassicCover(title: 'فقه الأدعية والأذكار', author: 'عبد الرزاق البدر', color: clothOf('fiqh'), width: shelfCoverWidth(context)),
            title: 'فقه الأدعية والأذكار',
            sub: 'عبد الرزاق البدر',
            state: 1,
            onTap: () => _go(const FiqhBookScreen()),
          ),
        ],
      ))),
      _title('الأجزاء', CupertinoIcons.square_grid_2x2),
      SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 30,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => _pill('${tr('الجزء')} ${ar(i + 1)}', () => _toPage(q.ayahs[q.juzStartG[i + 1] < 0 ? 0 : q.juzStartG[i + 1]].page)),
        ),
      ),
      _title('اقتراحات', CupertinoIcons.lightbulb),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          for (var i = 0; i < read.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                for (var k = i; k < i + 2; k++) ...[
                  if (k > i) const SizedBox(width: 10),
                  Expanded(child: _pill(surahName(read[k]), () => _toPage(q.surahPage(read[k])), wide: true)),
                ],
              ]),
            ),
          Row(children: [
            Expanded(child: _pill(tr('آية الكرسي'), () => _toAyah(q.gOf(2, 255)), wide: true)),
            const SizedBox(width: 10),
            Expanded(child: _pill('الصبر', () => _try('الصبر'), wide: true)),
          ]),
        ]),
      ),
      if (!AskStore.I.hide) ...[const SizedBox(height: 12), _askRow('')],
    ];
  }

  // ---------- the page

  Widget _field() {
    final soft = softInk(context);
    return Row(children: [
      Expanded(
        child: Glass(
          radius: kTopH / 2,
          child: SizedBox(
            height: kTopH,
            child: Row(children: [
              const SizedBox(width: 14),
              Icon(Sf.search_rounded, size: 21, color: soft),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _c,
                  focusNode: _focus,
                  autofocus: !Demo.on,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _keep(),
                  style: const TextStyle(fontSize: 16.5, height: 1.4),
                  decoration: InputDecoration(
                    hintText: listening ? tr(_own ? 'أسمعك… اقرأ الآية' : 'أستمع إليك…') : tr('سورة، آية، كلمة، كتاب، قارئ…'),
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (_c.text.isNotEmpty && !listening)
                IconButton(tooltip: tr('مسح'), onPressed: () => _try(''), icon: Icon(Sf.cancel_rounded, size: 20, color: soft))
              else
                IconButton(
                  tooltip: tr('البحث بالصوت'),
                  onPressed: _voice,
                  icon: Icon(listening ? Sf.stop_circle_rounded : Sf.mic_rounded, size: 21, color: listening ? const Color(0xFFC0503E) : brownOf(context)),
                ),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 10),
      GlassCircle(Sf.close_rounded, tip: tr('إغلاق'), onTap: () => Navigator.of(context).maybePop()),
    ]);
  }

  /// While he is heard: which ear listens, how loud he comes, and the way to stop.
  /// While he is heard: one slim line (asked 2027-01-01), the wave of his voice, what is listened for, and «إيقاف».
  /// The field over it already says what to do.
  Widget _voiceStrip() {
    const tone = Color(0xFFC0503E);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: SoftCard(
        radius: 26,
        tint: tone,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
        child: Row(children: [
          if (_own) const VoiceWave(color: tone, height: 22, width: 28) else const Icon(Sf.mic_rounded, color: tone, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: OfflineAsr.supported
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Pills<int>(values: const [0, 1], selected: _ear, label: (v) => tr(v == 0 ? 'آية أقرؤها' : 'كلام آخر'), onChanged: _setEar),
                    ),
                  )
                : Text(tr('قل ما تبحث عنه'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          ),
          TextButton(onPressed: _stopVoice, child: Text(tr('إيقاف'), style: const TextStyle(fontWeight: FontWeight.w800, color: tone))),
        ]),
      ),
    );
  }

  /// The ayah he recited, found by the app's own ear.
  Widget _hitCard(LocHit h) {
    final q = QuranData.I;
    final a = q.ayahs[h.g];
    const tone = Color(0xFF1F8FA6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SoftCard(
        radius: 24,
        tint: tone,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        onTap: () => _toAyah(h.g),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const TintSquare(Sf.my_location_rounded, tone, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('الآية التي قرأتها'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
                Text('سورة ${surahName(a.s)} • ${tr('الآية')} ${ar(a.a)} • ${tr('صفحة')} ${ar(a.page)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text(a.text, textDirection: TextDirection.rtl, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: quranFont(), fontSize: 21, height: 1.9)),
          Row(children: [
            Expanded(
              child: TextButton.icon(
                  onPressed: () => _toAyah(h.g),
                  style: TextButton.styleFrom(foregroundColor: brownOf(context)),
                  icon: const Icon(Sf.menu_book_rounded, size: 19),
                  label: Text(tr('افتح في المصحف'), style: const TextStyle(fontWeight: FontWeight.w800))),
            ),
            if (OfflineAsr.supported)
              Expanded(
                child: TextButton.icon(
                    onPressed: () => _go(TasmeeScreen(page: a.page, fromG: h.g, toG: q.surahEndG(a.s), rangeName: 'سورة ${surahName(a.s)}', autoStart: true)),
                    style: TextButton.styleFrom(foregroundColor: brownOf(context)),
                    icon: const Icon(Sf.mic_rounded, size: 19),
                    label: Text(tr('سمّع من هنا'), style: const TextStyle(fontWeight: FontWeight.w800))),
              ),
          ]),
        ]),
      ),
    );
  }

  /// The kinds, in one row that is drawn to the side; the chosen one is the raised pane, as everywhere in the app.
  Widget _kinds() {
    final dark = isDark(context);
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        itemCount: Kind.values.length - (kKalimaOn ? 0 : 1),
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final k = Kind.values[i];
          final on = k == kind;
          return Pulse(
            child: GestureDetector(
              onTap: () => _choose(k),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? brownOf(context).withValues(alpha: dark ? 0.90 : 0.92) : (dark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.80)),
                  borderRadius: BorderRadius.circular(21),
                  border: Border.all(color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white),
                ),
                child: Text(tr(_names[k]!),
                    style: TextStyle(fontSize: 14, height: 1.3, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? (dark ? Colors.black : Colors.white) : Theme.of(context).colorScheme.onSurface)),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = _c.text.trim();
    final top = MediaQuery.paddingOf(context).top;
    final head = top + 6 + kTopH + 10 + 42 + 8;
    final ground = Theme.of(context).scaffoldBackgroundColor;
    final list = <Widget>[];
    if (v.isEmpty) {
      list.addAll(_before());
    } else if (kind == Kind.all) {
      list.addAll(_places(v));
      if (v.length >= 2 && !listening && !AskStore.I.hide) list.add(_askRow(v));
      var some = false;
      for (final k in Kind.values.skip(1)) {
        final n = _count(k);
        if (n == 0) continue;
        some = true;
        final most = k == Kind.surahs ? 4 : 3;
        final rows = _rows(k, most);
        list
          ..add(_head(k))
          ..add(_group(k, rows, more: n > rows.length));
      }
      if (!some && _busy == 0 && _hit == null) list.add(_none());
    } else {
      final n = _count(kind);
      if (n == 0 && _busy == 0) {
        final way = _places(v);
        list.addAll(way.isEmpty ? [_none()] : way);
      } else if (n > 0) {
        list.add(_head(kind));
      }
    }
    if (_hit != null && v.isNotEmpty) list.insert(0, _hitCard(_hit!));
    if (listening) list.insert(0, _voiceStrip());
    // one kind alone: every result of it, each drawn when it comes into sight
    final full = v.isNotEmpty && kind != Kind.all ? _count(kind) : 0;
    return Scaffold(
      body: SheetPullClose(
        child: Stack(children: [
          ListenableBuilder(
            listenable: Kutub.I,
            builder: (context, _) => ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: EdgeInsets.only(top: head, bottom: barRoom(context) + 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: list.length + (full > 0 ? (full / 12).ceil() : 0) + 1,
              itemBuilder: (context, i) {
                if (i < list.length) return list[i];
                final part = i - list.length;
                if (part >= (full / 12).ceil()) {
                  return _busy > 0 ? const Padding(padding: EdgeInsets.all(22), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6)))) : const SizedBox.shrink();
                }
                final rows = _rows(kind, (part + 1) * 12).skip(part * 12).toList();
                return Padding(padding: const EdgeInsets.only(bottom: 10), child: _group(kind, rows));
              },
            ),
          ),
          // what passes under the head melts into the page
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: head + 10,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ground, ground.withValues(alpha: 0.94), ground.withValues(alpha: 0)], stops: const [0, 0.80, 1]),
                ),
              ),
            ),
          ),
          Positioned(left: 16, right: 16, top: top + 6, child: _field()),
          Positioned(left: 0, right: 0, top: top + 6 + kTopH + 10, child: _kinds()),
        ]),
      ),
    );
  }

  Widget _none() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 0),
        child: Column(children: [
          Icon(Sf.search_rounded, size: 34, color: softInk(context).withValues(alpha: 0.6)),
          const SizedBox(height: 10),
          Text(tr(AskStore.I.hide ? 'لا نتائج بهذه الكلمات. جرّب كلمة أقصر.' : 'لا نتائج بهذه الكلمات. جرّب كلمة أقصر، أو اسأل تبيان.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.8, color: softInk(context))),
        ]),
      );
}
