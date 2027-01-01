import 'dart:async';
import 'dart:math' as math;

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'page_route.dart';
import 'page_flick.dart';
import 'package:flutter/services.dart';
import 'package:flutter/physics.dart' show SpringDescription, Simulation;
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/notify.dart';
import '../services/store.dart';
import '../services/wird_run.dart';
import 'ayah_sheet.dart';
import '../data/gharib.dart';
import 'gharib_sheet.dart';
import '../data/layout.dart';
import 'books.dart';
import 'khatma.dart';
import 'watch_card.dart';
import 'listen_way.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'fihris.dart';
import 'topics_screen.dart';
import 'mushaf_lines.dart';
import 'player.dart';
import 'reciter_sheet.dart';
import 'read_way.dart';
import 'browse_mode.dart';
import 'search.dart';
import 'tasmee.dart';
import '../data/tafsir.dart';

const _basmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

class MushafScreen extends StatefulWidget implements WholePage {
  final int page;
  final int? flashG;

  /// True for the mushaf that lives among the main sections, under the bar's first place.
  final bool embedded;
  const MushafScreen({super.key, required this.page, this.flashG, this.embedded = false});

  /// From a main section the mushaf's own place is shown at [page], with nothing sliding over the bar.
  /// From a page above the sections the mushaf fades in over it, and going back returns there.
  static Future<void> open(BuildContext c, int page, {int? flashG}) {
    final nav = Navigator.of(c);
    if (!nav.canPop()) {
      mushafRequest.value = (page.clamp(1, 604), flashG);
      navRequest.value = kTabMushaf;
      return Future<void>.value();
    }
    return nav.push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, __, ___) => MushafScreen(page: page, flashG: flashG),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
    ));
  }

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  late PageController _pc;
  final ItemScrollController _isc = ItemScrollController();
  final ItemPositionsListener _ipl = ItemPositionsListener.create();
  final ScrollOffsetController _soc = ScrollOffsetController();

  int page = 1;
  bool bars = true;
  int? selectedG;
  int? _builtScroll;
  final BookScrollCtl _bsc = BookScrollCtl();
  Widget? _scrollW, _bookW;
  String _scrollKey = '', _bookKey = '';

  /// How the page is read now: 0 turning pages, 1 the mushaf as one vertical strip, 2 a book as one vertical strip.
  int get _mode => !AppSettings.I.scrollMode ? 0 : (AppSettings.I.books.isEmpty ? 1 : 2);

  /// The phone on its side: the mushaf lies open, two pages side by side, the odd one on the right.
  bool _spread = false;

  /// The place of a page in the turning pages: itself, or the first of its pair when the mushaf lies open.
  int _ix(int p) => _spread ? ((p - 1) ~/ 2) * 2 : p - 1;
  Timer? _autoTimer;
  bool autoOn = false;
  bool autoWide = false;
  int? _backPage;
  int _autoMs = 0;
  Timer? _autoFold;
  Timer? _autoFade;
  bool autoFaint = false;
  final ValueNotifier<double> _autoProg = ValueNotifier(0);
  bool autoPaused = false;
  int? _lastAudioG;
  Timer? _saveTimer;
  final Map<int, Widget> _pageCache = {};
  int? _cacheSel;
  String _cacheBooks = '';

  /// The one tip shown on this visit (each tip is shown until its ✕ is pressed, once).
  String? _hint;
  static const _hints = {
    'reader_long': 'اضغط مطوّلًا على أي آية لترى خياراتها: التفسير، والاستماع، والنسخ، والمشاركة.',
    'reader_double': 'اضغط مرتين على كلمة لترى معناها من كتب الغريب.',
    'reader_books': 'اضغط على الاسم في أعلى الصفحة لتقرأ كل آية وتحتها تفسيرها أو ترجمتها.',
    'reader_mic': 'الزر المستدير أسفل الصفحة يبدأ تسميع هذه الصفحة من حفظك.',
    'book_pinch': 'باعد أو قارب بين إصبعين لتكبير أو تصغير حجم النص.',
    'book_back': 'للعودة: اضغط على الاسم في الأعلى ثم «العودة إلى المصحف»، أو اضغط مرتين على أيقونة «المصحف» في الأسفل لتعود إلى مصحف المدينة.',
    'reader_tap': 'اضغط على الصفحة مرة لتخفي الأزرار وتقرأ بلا شيء فوقها، واضغط مرة أخرى لتعود.',
    'reader_name': 'اضغط على اسم المصحف في الأعلى لتختار الرواية والطبعة، أو لتقرأ مع التفسير والترجمة.',
    'reader_menu': 'زر الخطوط الثلاثة في الأعلى يفتح الفهرس: السور والأجزاء وعلاماتك وملاحظاتك. وبجانبه زر التقليب التلقائي.',
    'reader_auto': 'زر السهمين في الأعلى يمرّر الصفحة وحدها ببطء وأنت تقرأ، وتضبط سرعته من خيارات القراءة.',
    'reader_head': 'اضغط على اسم السورة في أعلى الصفحة ليفتح لك الفهرس على مكانك.',
  };

  void _pickHint() {
    final st = AppSettings.I;
    final order = st.books.isNotEmpty
        ? ['book_back', 'book_pinch']
        : ['reader_long', 'reader_tap', 'reader_name', 'reader_menu', 'reader_double', 'reader_head', 'reader_auto', 'reader_books', 'reader_mic'];
    _hint = null;
    for (final h in order) {
      if (!st.hintSeen(h)) {
        _hint = h;
        break;
      }
    }
  }

  void Function(BuildContext context, int page)? _headWas, _pageWas, _headMine, _pageMine;

  @override
  void initState() {
    super.initState();
    // the page's head answers to the mushaf in sight. A second mushaf opened over this one takes the
    // head's tap for itself, and gives it back when it closes: left with it, the index would call a
    // page that is no longer there, and choosing a surah would do nothing
    _headWas = mushafHeadTap;
    _pageWas = mushafPageTap;
    mushafHeadTap = _headMine = (c, p) => showFihris(c, page: p, onGo: _fromIndex);
    mushafPageTap = _pageMine = (c, p) => showBrowseMode(c, page: p, onGo: (n) => _fromIndex(n, null));
    keepBarAway(context);
    page = widget.page.clamp(1, 604);
    MushafLayout.I.preload(page);
    selectedG = widget.flashG;
    _pc = PageController(initialPage: page - 1);
    _ipl.itemPositions.addListener(_onPos);
    TasmeeScreen.left.addListener(_fromTasmee);
    AudioCtl.I.addListener(_onAudio);
    WirdRun.I.addListener(_onWird);
    WirdRun.I.load();
    _followTimer = Timer.periodic(const Duration(milliseconds: 400), (_) => _followTick());
    WidgetsBinding.instance.addPostFrameCallback((_) => UserStore.I.setLastPage(page));
    if (widget.embedded) {
      mushafRequest.addListener(_onRequest);
      rootTab.addListener(_onTab);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onRequest());
    }
    if (AppSettings.I.keepAwake && _onScreen) WakelockPlus.enable();
    _armHide();
    _pickHint();
    if (widget.flashG != null) {
      Timer(const Duration(seconds: 3), () {
        if (mounted && selectedG == widget.flashG) setState(() => selectedG = null);
      });
    }
  }

  bool get _onScreen => !widget.embedded || rootTab.value == kTabMushaf;

  /// Another page asked for a page of the mushaf: go there and light the ayah.
  void _onRequest() {
    final r = mushafRequest.value;
    if (r == null || !mounted) return;
    mushafRequest.value = null;
    _fromIndex(r.$1, r.$2);
    if (!bars) setState(() => bars = true);
    _armHide();
  }

  /// He recited from here and turned the pages there: the mushaf stands at the page he ended at, so that leaving
  /// the recitation is no leap from one place to another.
  void _fromTasmee() {
    final p = TasmeeScreen.left.value;
    if (p == null || !mounted || !_onScreen) return;
    TasmeeScreen.left.value = null;
    if (p != page) _goTo(p, animate: false);
  }

  /// The mushaf's place was opened or left.
  void _onTab() {
    if (!mounted) return;
    if (rootTab.value == kTabMushaf) {
      final lp = UserStore.I.lastPage.clamp(1, 604);
      if (lp != page) _goTo(lp, animate: false);
      if (AppSettings.I.keepAwake) WakelockPlus.enable();
      if (!bars) setState(() => bars = true);
      _armHide();
    } else {
      if (autoOn) _stopAuto();
      WakelockPlus.disable();
    }
  }

  @override
  void dispose() {
    if (identical(mushafHeadTap, _headMine)) mushafHeadTap = _headWas;
    if (identical(mushafPageTap, _pageMine)) mushafPageTap = _pageWas;
    _wirdFold?.cancel();
    if (widget.embedded) {
      mushafRequest.removeListener(_onRequest);
      rootTab.removeListener(_onTab);
    }
    _autoTimer?.cancel();
    AppSettings.I.autoRun = false;
    AppSettings.I.headsOpen = false;
    _autoFold?.cancel();
    _autoFade?.cancel();
    _hideTimer?.cancel();
    if (_pendPage != null) {
      // he left in the middle of a turn: the page he was turning to is the one kept
      final p = _pendPage!;
      _saveTimer?.cancel();
      Future.microtask(() => UserStore.I.setLastPage(p));
    } else if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      final p = page;
      Future.microtask(() => UserStore.I.setLastPage(p));
    }
    _drop.dispose();
    _ipl.itemPositions.removeListener(_onPos);
    TasmeeScreen.left.removeListener(_fromTasmee);
    AudioCtl.I.removeListener(_onAudio);
    WirdRun.I.removeListener(_onWird);
    _followTimer?.cancel();
    WakelockPlus.disable();
    _farTimer?.cancel();
    _pc.dispose();
    _sliding.dispose();
    _reachTimer?.cancel();
    _pendTimer?.cancel();
    _reach.dispose();
    _landed.dispose();
    super.dispose();
  }

  Timer? _hideTimer;

  /// The bars and the player leave by themselves after five quiet seconds.
  void _armHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(kBarsRest, () {
      if (mounted && bars) setState(() => bars = false);
    });
  }

  /// Two taps on a word: its meaning from the gharib books. A word the books do not
  /// explain opens nothing; instead the explained words of the page turn red for a few seconds, and one touch opens any of them.
  Future<void> _wordMeaning(LWord w) async {
    await Gharib.I.load();
    if (!mounted) return;
    final refs = Gharib.I.refs(w);
    if (refs.isEmpty) {
      gharibFlash.value = -1;
      gharibFlash.value = w.g;
      return;
    }
    showGharibSheet(context, w, refs);
  }

  /// The wird in hand moved to another page: the mushaf follows it.
  void _onWird() {
    if (!mounted) return;
    final w = WirdRun.I;
    if (w.active && w.curPage != page && !_wirdMove) {
      _wirdMove = true;
      _goTo(w.curPage);
      _wirdMove = false;
    }
    if (w.active != _wirdWas) setState(() => _wirdWas = w.active);
  }

  bool _wirdMove = false, _wirdWas = false;
  Timer? _farTimer;
  int _farAhead = 1;

  void _setPage(int p) {
    if (p == page) return;
    final ahead = p > page ? 1 : -1;
    setState(() => page = p);
    // he turned the page himself while the wird walks: it goes on from there
    if (WirdRun.I.active && !_wirdMove) WirdRun.I.userTo(p);
    // The pages he is heading to are made ready, the way he is turning, so a quick run of turns never
    // meets a page still being prepared. This runs in the middle of a turn, so only the nearest ones are
    // opened at once; the far ones wait until the turn has come to rest, and take nothing from its motion.
    () async {
      await warmMushafPage(p + ahead);
      await warmMushafPage(p + 2 * ahead);
      await warmMushafPage(p - ahead);
    }();
    _farAhead = ahead;
    _farTimer ??= Timer(const Duration(milliseconds: 340), () {
      _farTimer = null;
      if (!mounted) return;
      final c = page, a = _farAhead;
      () async {
        for (final q in [c + a, c + 2 * a, c - a, c + 3 * a, c + 4 * a]) {
          await warmMushafPage(q);
        }
      }();
    });
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      UserStore.I.setLastPage(page);
    });
  }

  void _onPos() {
    if (!AppSettings.I.scrollMode || !mounted) return;
    final pos = _ipl.itemPositions.value.where((p) => p.itemTrailingEdge > 0.3).toList();
    if (pos.isEmpty) return;
    pos.sort((a, b) => a.index.compareTo(b.index));
    final p = pos.first.index + 1;
    if (p != page) {
      // the page after the next is made ready while this one is still passing
      warmMushafPage(p > page ? p + 2 : p - 2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setPage(p);
      });
    }
  }

  /// Shows or hides the headings of a page brought closer ([change]). In the long scroll the pages grow or
  /// shrink with them, so the place he is reading is held where it is on the screen.
  void _headsChange(VoidCallback change) {
    final st = AppSettings.I;
    final was = st.bareNow;
    change();
    if (st.bareNow == was || st.books.isNotEmpty || st.numOf('zoom', 100) <= 104) return;
    st.poke();
    if (!st.scrollMode || !_isc.isAttached) return;
    final pos = _ipl.itemPositions.value.where((p) => p.itemTrailingEdge > 0.02).toList()..sort((a, b) => a.index.compareTo(b.index));
    if (pos.isEmpty) return;
    final at = pos.first, h = MediaQuery.sizeOf(context).height;
    // the head of the topmost page, when it is above the screen, takes its height with it
    final head = at.itemLeadingEdge * h < 0 ? 30.0 : 0.0;
    _isc.jumpTo(index: at.index, alignment: at.itemLeadingEdge + (was ? -head : head) / h);
  }

  /// The headings are as the settings say again once the page is back at its size.
  bool get _closer => _canPinch && AppSettings.I.numOf('zoom', 100) > 104;

  void _onAudio() {
    final g = AudioCtl.I.currentG;
    if (g == null || g == _lastAudioG) return;
    final prev = _lastAudioG;
    _lastAudioG = g;
    if (!AppSettings.I.followAudio) return;
    final p = QuranData.I.ayahs[g].page;
    // Turn the page with the reciter only while the reader is still on the page being recited.
    // If he moved to another page to look at something, leave him there (the return button brings him back).
    final wasOn = prev == null || QuranData.I.ayahs[prev].page == page;
    // in vertical reading the page glides after the reciter by itself; only the start of a recitation jumps to its page
    if (AppSettings.I.scrollMode && AppSettings.I.books.isEmpty && prev != null && MushafLayout.I.ready) return;
    if (_mode == 2 && prev != null) return;
    if (p != page && wasOn) _goTo(p);
  }

  Timer? _followTimer;
  int _touchMs = 0;

  double get _itemH {
    final mq = MediaQuery.of(context);
    return OpenBook.down(mq);
  }

  /// Where the middle of an ayah lies down its own page: 0 at the page's head, 1 at its foot.
  double? _ayahIn(int g) {
    final lay = MushafLayout.I;
    final p = QuranData.I.ayahs[g].page;
    if (!lay.ready || p < 1 || p > lay.pages.length) return null;
    final lines = lay.pages[p - 1];
    var a = -1, b = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].words.any((w) => w.g == g)) {
        if (a < 0) a = i;
        b = i;
      }
    }
    if (a < 0 || lines.isEmpty) return null;
    final h = _itemH;
    return (34 + (h - 82) * ((a + b + 1) / 2 / lines.length)) / h;
  }

  /// Vertical reading with a reciter: the page moves by itself, evenly and without jumps, so the
  /// ayah being recited stays about the middle of the screen. A touch leaves the page to the reader for a moment.
  /// The place is reckoned from the ayah's own page as it stands on the screen now, not from the head of the mushaf:
  /// a page brought closer, or a phone whose pages are a little taller or shorter than reckoned, used to add its
  /// difference five hundred times over, and the ayah was left at the head of the screen or not followed at all.
  void _followTick() {
    if (!mounted || !_onScreen || autoOn) return;
    final st = AppSettings.I;
    final a = AudioCtl.I;
    if (!st.scrollMode || st.books.isNotEmpty || !st.followAudio || !a.active || !a.playing) return;
    final g = a.currentG;
    if (g == null || DateTime.now().millisecondsSinceEpoch - _touchMs < 3500) return;
    final pos = _ipl.itemPositions.value;
    if (pos.isEmpty) return;
    final inPage = _ayahIn(g);
    if (inPage == null) return;
    final idx = QuranData.I.ayahs[g].page - 1;
    // its own page when it is in sight; otherwise the nearest page that is
    var it = pos.first;
    for (final x in pos) {
      if ((x.index - idx).abs() < (it.index - idx).abs()) it = x;
    }
    final span = it.itemTrailingEdge - it.itemLeadingEdge;
    if (span <= 0) return;
    // where the ayah stands down the screen (0 its head, 1 its foot), and how far that is from the middle
    final at = it.itemLeadingEdge + (idx - it.index + inPage) * span;
    final off = at - 0.45;
    final view = _itemH / span;
    final delta = off * view;
    // far from the recited place: he went to look at something else, so he is left there
    if (off.abs() > span * 1.3 || delta.abs() < 3) return;
    final cap = view * 0.05;
    final step = (delta * 0.25).clamp(-cap, cap).toDouble();
    try {
      _soc.animateScroll(offset: step, duration: const Duration(milliseconds: 400), curve: Curves.linear);
    } catch (_) {}
  }

  final ValueNotifier<bool> _sliding = ValueNotifier<bool>(false);

  /// Told at every far move: the page he lands on comes up softly instead of taking the other's place at once.
  final ValueNotifier<int> _landed = ValueNotifier<int>(0);

  int _jumpSeq = 0;

  /// A far page is opened once its own letters are in hand (a blink), so it is never seen without
  /// them: the page he was on stays in sight until then. A newer move, or his own turn, drops it.
  void _jumpReady(int p) {
    final lay = MushafLayout.I;
    final seq = _jumpSeq;
    final ps = [p, if (_spread) p + 1, if (_spread) p - 1].where((x) => x >= 1 && x <= 604).toList();
    if (AppSettings.I.books.isNotEmpty || !lay.ready || !lay.glyphsShown || ps.every(lay.fontReady)) {
      _aim.target = null;
      _reachNear();
      _pc.jumpToPage(_ix(p));
      _landed.value++;
      return;
    }
    Future.wait([for (final x in ps) warmMushafPage(x)]).timeout(const Duration(milliseconds: 1200), onTimeout: () => const <void>[]).whenComplete(() {
      if (!mounted || seq != _jumpSeq || !_pc.hasClients) return;
      _aim.target = null;
      _reachNear();
      _pc.jumpToPage(_ix(p));
      _landed.value++;
    });
  }

  void _goTo(int p, {bool animate = true}) {
    p = p.clamp(1, 604);
    _jumpSeq++;
    // the place is kept at once, whatever way he came here and whether he leaves or stays
    UserStore.I.setLastPage(p);
    if (AppSettings.I.scrollMode && AppSettings.I.books.isEmpty) {
      if (_isc.isAttached) {
        if (animate && (p - page).abs() <= 3) {
          _isc.scrollTo(index: p - 1, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
        } else {
          _isc.jumpTo(index: p - 1);
          _landed.value++;
        }
      }
    } else if (AppSettings.I.scrollMode) {
      _bsc.toPage(p);
    } else if (_pc.hasClients) {
      if (animate && (p - page).abs() <= 3) {
        _aim.target = null;
        _pc.animateToPage(_ix(p), duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
      } else {
        _jumpReady(p);
      }
    }
    _setPage(p);
  }

  /// Coming from the index: open the page and light the ayah for a moment.
  void _fromIndex(int p, int? g) {
    if (!mounted) {
      // the index was opened from a mushaf page that has since been rebuilt (the phone was turned or
      // unfolded, say): the page he chose is handed to the mushaf that stands in its place
      if (widget.embedded) mushafRequest.value = (p.clamp(1, 604), g);
      return;
    }
    if ((p - page).abs() > 1) _backPage = page;
    _goTo(p, animate: false);
    if (g == null) return;
    setState(() => selectedG = g);
    Timer(const Duration(milliseconds: 1800), () {
      if (mounted && selectedG == g) setState(() => selectedG = null);
    });
  }

  // ---------- auto scroll ----------
  Future<void> _startAuto({bool ask = false}) async {
    // the mushaf itself: sideways or upward is asked first, unless the reader fixed his choice
    if (AppSettings.I.books.isEmpty && (ask || !readWayFixed())) {
      final v = await askReadWay(context);
      if (v == null || !mounted) return;
      // where the way of reading has just changed the page is drawn anew first, or the drawing would stop what starts here
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    setState(() {
      autoOn = true;
      autoPaused = false;
    });
    _headsChange(() => AppSettings.I.autoRun = true);
    WakelockPlus.enable();
    _schedule();
    _openAuto();
  }

  /// The fingers on the page now, and when one of them last moved.
  final Set<int> _hands = {};
  int _handMs = 0;
  bool _handed = false;
  (int, double)? _handAt;
  int _glideMs = 0;

  /// His own hand moves the page as if nothing were turning it: while a finger is on it, and while the page
  /// still runs on from his push, the automatic turning waits, and goes on by itself when the page is still.
  /// (It used to push the page every second whatever the hand did, which stopped his own move under his finger.)
  bool _handBusy() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_hands.isNotEmpty) {
      // a finger that was never told of its lifting does not hold the page for ever
      if (now - (_handMs > _touchMs ? _handMs : _touchMs) > 15000) {
        _hands.clear();
      } else {
        _handed = true;
        _handAt = null;
        return true;
      }
    }
    if (!_handed) return false;
    final pos = _mode == 1 ? _ipl.itemPositions.value : const <ItemPosition>[];
    if (pos.isNotEmpty) {
      final it = pos.reduce((a, b) => a.index <= b.index ? a : b);
      final at = (it.index, it.itemLeadingEdge), was = _handAt;
      _handAt = at;
      if (was == null || was.$1 != at.$1 || (was.$2 - at.$2).abs() * MediaQuery.sizeOf(context).height > 0.75) return true;
    } else if (now - _touchMs < 900) {
      return true;
    }
    _handed = false;
    _handAt = null;
    // and it takes the page up again at once
    _glideMs = 1000;
    return false;
  }

  void _schedule() {
    _autoTimer?.cancel();
    _autoMs = 0;
    _glideMs = 0;
    _handed = false;
    _autoProg.value = 0;
    final h = MediaQuery.of(context).size.height;
    // one clock for both ways of reading: it fills the little dial, and at its end the page turns
    _autoTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (autoPaused || !mounted) return;
      if (_handBusy()) return;
      final secs = AppSettings.I.autoSeconds;
      _autoMs += 200;
      _glideMs += 200;
      // every vertical strip glides (the mushaf, a tafsir or another book); turned pages turn
      if (_mode != 0) {
        if (_glideMs >= 1000) {
          _glideMs = 0;
          _soc.animateScroll(offset: h * 1.1 / secs, duration: const Duration(milliseconds: 1000), curve: Curves.linear);
        }
        if (_autoMs >= secs * 1000) _autoMs = 0;
      } else if (_autoMs >= secs * 1000) {
        _autoMs = 0;
        if (_pc.hasClients && _ix(page) + (_spread ? 2 : 1) < 604) {
          _aim.target = null;
          _pc.animateToPage(_ix(page) + (_spread ? 2 : 1), duration: const Duration(milliseconds: 650), curve: Curves.easeInOut);
        }
      }
      _autoProg.value = _autoMs / (secs * 1000);
    });
  }

  /// The wide control shows for three seconds, then shrinks to the small dial.
  void _openAuto() {
    _autoFold?.cancel();
    _autoFade?.cancel();
    setState(() {
      autoWide = true;
      autoFaint = false;
    });
    // clear enough to see through at once, fainter still after a moment, then back to the little dial
    _autoFade = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => autoFaint = true);
    });
    _autoFold = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => autoWide = false);
    });
  }

  void _stopAuto() {
    _autoTimer?.cancel();
    _autoFold?.cancel();
    _autoFade?.cancel();
    _autoTimer = null;
    if (!AppSettings.I.keepAwake) WakelockPlus.disable();
    if (mounted) {
      setState(() => autoOn = false);
      _headsChange(() => AppSettings.I.autoRun = false);
    } else {
      AppSettings.I.autoRun = false;
    }
  }

  void _changeAutoSpeed(bool faster) {
    const steps = [10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300];
    final cur = AppSettings.I.autoSeconds;
    var i = steps.indexWhere((s) => s >= cur);
    if (i < 0) i = steps.length - 1;
    i = faster ? (i - 1).clamp(0, steps.length - 1) : (i + 1).clamp(0, steps.length - 1);
    AppSettings.I.autoSeconds = steps[i];
    _schedule();
    setState(() {});
    _openAuto();
  }

  // ---------- actions ----------
  /// The ayah he last touched, for the colours of the long-pressed mark.
  int? _touchedG;

  Future<void> _openAyah(int g) async {
    _touchedG = g;
    setState(() => selectedG = g);
    await showAyahSheet(context, g);
    if (mounted) setState(() => selectedG = null);
  }

  /// «التمييز» from the page's mark: the colours for the ayah he last touched on this page, or the one
  /// being recited here, or else the page's first ayah.
  void _ayahColours(int page) {
    final here = QuranData.I.pageAyahs[page];
    if (here.isEmpty) return;
    final playing = AudioCtl.I.active ? AudioCtl.I.currentG : null;
    final g = (_touchedG != null && here.contains(_touchedG)) ? _touchedG! : (playing != null && here.contains(playing) ? playing : here.first);
    final ay = QuranData.I.ayahs[g];
    showModalBottomSheet(
      context: context,
      builder: (c) => ListenableBuilder(
        listenable: UserStore.I,
        builder: (c, _) {
          final cur = UserStore.I.highlights[g];
          final sel = Theme.of(c).colorScheme.primary;
          Widget dot({Color? fill, required bool on, required VoidCallback tap, Widget? child}) => GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  tap();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fill,
                    border: Border.all(color: on ? sel : (fill == null ? Colors.grey.withValues(alpha: 0.5) : Colors.transparent), width: on ? 3 : 1.2),
                  ),
                  child: child,
                ),
              );
          return SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SheetHeader(title: tr('التمييز'), sub: '${surahName(ay.s)} • ${tr('الآية')} ${ar(ay.a)}'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  dot(on: cur == null, tap: () => UserStore.I.setHighlight(g, null), child: Icon(Sf.block_rounded, size: 22, color: Colors.grey.withValues(alpha: 0.7))),
                  for (var i = 0; i < kHighlightColors.length; i++)
                    dot(fill: kHighlightColors[i], on: cur == i, tap: () {
                      UserStore.I.setHighlight(g, i);
                      Navigator.of(c).maybePop();
                    }),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }

  void _playPage() {
    final a = AudioCtl.I;
    if (a.active) {
      a.toggle();
      return;
    }
    final ids = QuranData.I.pageAyahs[page];
    if (ids.isEmpty) return;
    final first = ids.first;
    a.playRange(first, QuranData.I.surahEndG(QuranData.I.ayahs[first].s), continueAfter: true);
  }

  // the mushaf reads from right to left in every language of the interface
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final st = AppSettings.I;
        final col = pageColors(st.theme);
        if (st.headsOpen && st.numOf('zoom', 100) <= 104) st.headsOpen = false;
        // a page read with its books is turned sideways like the mushaf itself
        final mode = _mode;
        final scroll = mode == 1;
        final bk = st.books.join(',');
        if (bk != _cacheBooks) {
          final was = _cacheBooks;
          _cacheBooks = bk;
          _pageCache.clear();
          if (was.isEmpty != bk.isEmpty) _pickHint();
        }
        // on its side the mushaf lies open, unless he turned that off or the page is drawn closer
        final sz = MediaQuery.sizeOf(context);
        final spread =
            mode == 0 && st.books.isEmpty && sz.width > sz.height * 1.15 && st.numOf('spreadOff', 0) == 0 && st.numOf('zoom', 100) <= 100;
        var fresh = false;
        if (spread != _spread) {
          _spread = spread;
          _pageCache.clear();
          fresh = true;
        }
        if (_builtScroll != null && _builtScroll != mode) {
          _autoTimer?.cancel();
          autoOn = false;
          st.autoRun = false;
          _scrollW = null;
          _bookW = null;
          if (mode == 0) fresh = true;
        }
        if (fresh) {
          final old = _pc;
          _pc = PageController(initialPage: _ix(page), viewportFraction: _spread ? 0.5 : 1.0);
          WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        }
        _builtScroll = mode;
        return Scaffold(
          backgroundColor: col.bg,
          body: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (e) {
              _touchMs = DateTime.now().millisecondsSinceEpoch;
              _hands.add(e.pointer);
              _armHide();
              _pinchDown(e);
            },
            onPointerMove: (e) {
              _handMs = DateTime.now().millisecondsSinceEpoch;
              _pinchMove(e);
            },
            onPointerUp: (e) {
              _touchMs = DateTime.now().millisecondsSinceEpoch;
              _hands.remove(e.pointer);
              _pinchUp(e);
            },
            onPointerCancel: (e) {
              _hands.remove(e.pointer);
              _pinchUp(e);
            },
            child: Stack(
            children: [
              Positioned.fill(
                child: NotificationListener<ScrollNotification>(
                  // while the pages move the player draws itself small, then comes back
                  onNotification: (n) {
                    if (n.depth > 1) return false;
                    if (n is ScrollStartNotification || (n is ScrollUpdateNotification && n.dragDetails != null)) {
                      _calm?.cancel();
                      // not at the very moment the page stirs: it waits a little, and draws itself small only
                      // if the pages are still moving then, so a jump to a page or a quick turn does not
                      // make it fold and open again in a blink
                      if (!_moving && AudioCtl.I.active) {
                        _stir ??= Timer(const Duration(milliseconds: 380), () {
                          _stir = null;
                          if (mounted && !_moving && AudioCtl.I.active) setState(() => _moving = true);
                        });
                      }
                    } else if (n is ScrollEndNotification) {
                      _stir?.cancel();
                      _stir = null;
                      _calm?.cancel();
                      // the long strip is back the moment the pages stand (it used to wait a second and a half,
                      // 2026-12-30); a hair's wait only, so the end of one pull and the start of the next are one move
                      _calm = Timer(const Duration(milliseconds: 90), () {
                        if (mounted && _moving) setState(() => _moving = false);
                      });
                    }
                    return false;
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => bars = !bars),
                    // drawn down on a page that does not scroll: the search comes down (asked 2026-12-30)
                    onVerticalDragStart: _canDrop(mode) ? (_) => _drop.value = 0 : null,
                    onVerticalDragUpdate: _canDrop(mode) ? _dropMove : null,
                    onVerticalDragEnd: _canDrop(mode) ? (d) => _dropEnd(d.primaryVelocity ?? 0) : null,
                    onVerticalDragCancel: _canDrop(mode) ? () => _dropEnd(0) : null,
                    child: _SoftLanding(landed: _landed, child: scroll ? _scrollView() : (mode == 2 ? _bookScroll() : _pageView())),
                  ),
                ),
              ),
              _topBar(col),
              Positioned(top: MediaQuery.of(context).padding.top + 8, left: 0, right: 0, child: _dropMark(col)),
              // the tip leaves with the buttons and comes back with them: it never sits alone over the page
              if (_hint != null)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 62,
                  left: 14,
                  right: 14,
                  child: GlassFade(
                    show: bars,
                    under: _under(col),
                    child: HintCard(
                      id: _hint!,
                      text: _hints[_hint!]!,
                      icon: _hint == 'book_pinch' ? Sf.pinch_rounded : Sf.touch_app_rounded,
                      onClose: () => setState(() => _hint = null),
                    ),
                  ),
                ),
              Positioned(
                top: MediaQuery.of(context).padding.top + (_hint != null && bars ? 168 : (bars ? 60 : 30)),
                left: 0,
                right: 0,
                child: _khatmaDone(),
              ),
              // the wird's control keeps one tidy place: the corner above the bottom bar
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                start: 12,
                bottom: MediaQuery.of(context).padding.bottom + (bars ? 150 : 12),
                child: _wirdBar(),
              ),
              Positioned(left: 0, right: 0, bottom: 0, child: _bottomArea(col)),
              // when the bars have left, the reciting button stays within reach; not over a tafsir
              // or a translation, where it would cover the text (the one in the bar remains)
              // the phone on its side: in the margin at the right, off the writing
              if (st.books.isEmpty && lyingPhone(sz))
                Builder(builder: (context) {
                  final m = OpenBook.of(sz, MediaQuery.paddingOf(context));
                  return Positioned(
                    right: _spread ? m.outer : (OpenBook.ends(MediaQuery.paddingOf(context)) - kTopH) / 2,
                    width: _spread ? m.side : kTopH,
                    top: 70,
                    bottom: 52,
                    child: Center(
                      child: GlassFade(
                        show: !bars,
                        under: _under(col),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          if (autoOn && !autoWide) ...[_autoDial(col), const SizedBox(height: 10)],
                          if (!autoOn && _closer && st.zoomBare) ...[_headsButton(), const SizedBox(height: 10)],
                          _micButton(),
                        ]),
                      ),
                    ),
                  );
                }),
              if (st.books.isEmpty && (!lyingPhone(sz) || (autoOn && autoWide)))
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: GlassFade(
                    show: !bars,
                    under: _under(col),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          if (autoOn && autoWide) Padding(padding: const EdgeInsets.only(bottom: 8), child: _autoWideBar(col)),
                          if (!lyingPhone(sz)) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          // the little dial of the automatic turning sits beside the reciting button
                          // and in its place, on a page brought closer, the one that shows its headings
                          SizedBox(width: 50, child: autoOn ? _autoDial(col) : (_closer && st.zoomBare ? _headsButton() : null)),
                          const SizedBox(width: 10),
                          _micButton(),
                          const SizedBox(width: 60),
                          ]),
                        ]),
                      ),
                    ),
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  // ---- the search, drawn down over the page

  /// How far the finger has drawn it: the round mark of the search comes down with the finger, and at its end the
  /// search itself opens.
  final ValueNotifier<double> _drop = ValueNotifier(0);
  bool _dropped = false;
  static const _dropWay = 96.0;

  bool _canDrop(int mode) => mode == 0 && AppSettings.I.books.isEmpty && AppSettings.I.numOf('zoom', 100) <= 100;

  void _dropMove(DragUpdateDetails d) {
    // two fingers bring the page closer; they draw nothing down
    if (_dropped || _fingers.length > 1 || _pinching) return;
    _drop.value = (_drop.value + d.delta.dy / _dropWay).clamp(0.0, 1.0);
    if (_drop.value >= 1) _dropOpen();
  }

  void _dropEnd(double v) {
    if (_dropped) {
      _dropped = false;
      return;
    }
    if (v > 700 && _drop.value > 0.22) {
      _dropOpen();
      _dropped = false;
      return;
    }
    _drop.value = 0;
  }

  void _dropOpen() {
    _dropped = true;
    _drop.value = 0;
    HapticFeedback.lightImpact();
    Navigator.of(context).push(DropRoute(builder: (_) => const SearchScreen()));
  }

  Widget _dropMark(PageColors col) => ValueListenableBuilder<double>(
        valueListenable: _drop,
        builder: (context, v, child) => IgnorePointer(
          child: AnimatedOpacity(
            opacity: (v * 1.6).clamp(0.0, 1.0),
            duration: Duration(milliseconds: v == 0 ? 160 : 0),
            child: Transform.translate(offset: Offset(0, 74 * v - 34), child: Transform.scale(scale: 0.72 + 0.28 * v, child: child)),
          ),
        ),
        child: Center(
          child: Glass(
            dark: st_night,
            radius: 25,
            child: SizedBox(width: 50, height: 50, child: Icon(Sf.search_rounded, size: 23, color: st_night ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810))),
          ),
        ),
      );

  /// The round button that opens the recitation on this page.
  Widget _micButton() => AppSettings.I.numOf('micShown', 1) == 1
      ? Glass(
          dark: st_night,
          radius: kTopH / 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              AudioCtl.I.stop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page, autoStart: true, fromMushaf: true)));
            },
            child: SizedBox(width: kTopH, height: kTopH, child: Icon(Sf.mic_rounded, color: st_night ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810), size: 22)),
          ),
        )
      // the button hidden: a long press on its very place brings it back
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () {
            HapticFeedback.mediumImpact();
            AppSettings.I.setNum('micShown', 1);
          },
          child: const SizedBox(width: kTopH, height: kTopH),
        );

  bool _moving = false;
  Timer? _calm;
  Timer? _stir;

  // Two fingers on the mushaf page bring it closer or send it back (the page then flows and scrolls).
  final Map<int, Offset> _fingers = {};
  double _pinchDist = 0;
  int _pinchFrom = 100;
  bool _pinching = false;

  bool get _canPinch => AppSettings.I.books.isEmpty && MushafLayout.I.ready && quranFont() == 'UthmanicHafs';

  void _pinchDown(PointerDownEvent e) {
    if (!_canPinch) return;
    _fingers[e.pointer] = e.position;
    if (_fingers.length == 2) {
      final p = _fingers.values.toList();
      _pinchDist = (p[0] - p[1]).distance;
      _pinchFrom = AppSettings.I.numOf('zoom', 100).clamp(100, 240).toInt();
      if (!_pinching) setState(() => _pinching = true);
    }
  }

  void _pinchMove(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.position;
    if (!_pinching || _fingers.length != 2 || _pinchDist < 20) return;
    final p = _fingers.values.toList();
    final want = (_pinchFrom * (p[0] - p[1]).distance / _pinchDist).clamp(100.0, 240.0);
    // in steps, so the page is not laid out again at every hair of movement
    final step = (want / 6).round() * 6;
    final int z = step < 106 ? 100 : step.clamp(100, 240).toInt();
    if (z != AppSettings.I.numOf('zoom', 100)) {
      if (z == 100 || AppSettings.I.numOf('zoom', 100) == 100) HapticFeedback.selectionClick();
      AppSettings.I.setNum('zoom', z);
    }
  }

  void _pinchUp(PointerEvent e) {
    _fingers.remove(e.pointer);
    if (_pinching && _fingers.length < 2) {
      if (mounted) setState(() => _pinching = false);
    }
  }

  Widget _pageView() {
    // The same page widget is handed back while nothing in it changed, so showing the bars
    // or moving to the next page does not rebuild the pages on screen.
    if (_cacheSel != selectedG) {
      _pageCache.clear();
      _cacheSel = selectedG;
    }
    _pageCache.removeWhere((k, _) => (k + 1 - page).abs() > 4);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _aimDown,
      // read here before the pages hear of it, so the turn knows how long the finger stayed
      onPointerUp: (e) {
        if (e.pointer == _aimFirst) _aim.held = e.timeStamp - _aim.downAt;
        _aimOn.remove(e.pointer);
      },
      onPointerCancel: (e) => _aimOn.remove(e.pointer),
      child: _pages(),
    );
  }

  /// A finger comes down on the pages: where they stand, and where they were going, is kept for the turn.
  final PageAim _aim = PageAim();
  final Set<int> _aimOn = {};
  int _aimFirst = -1;
  void _aimDown(PointerDownEvent e) {
    // a second finger beside the first begins no turn of its own
    final first = _aimOn.isEmpty;
    _aimOn.add(e.pointer);
    if (first) {
      _aimFirst = e.pointer;
      _aim.downAt = e.timeStamp;
      _aim.held = null;
    }
    if (!first || _spread || !_pc.hasClients) return;
    try {
      final pos = _pc.position;
      final span = pos.viewportDimension;
      if (!pos.hasPixels || span <= 0) return;
      final cur = pos.pixels / span;
      final near = cur.roundToDouble();
      final resting = (cur - near).abs() < 0.02;
      final t = _aim.target;
      _aim.from = cur;
      // flicks one after another send the pages a few ahead of where they are
      _aim.base = resting || t == null || (t - cur).abs() > 3.05 ? near : t;
      if (resting) _aim.target = null;
    } catch (_) {}
  }

  /// How far ahead pages are kept built, in screens. A page is a whole piece of work to build. With exactly
  /// one screen, the page beyond the next was built at the first stir of the finger, and that held the turn
  /// back at its start. A hair more than one screen keeps two pages ready on each side while the mushaf is
  /// still, so a turn only slides what is already made, and the page after them is made as the turn comes
  /// to rest. At opening and at a far move it is one screen, so no more is built at once than before.
  static const double _reachStill = 1.001;
  final ValueNotifier<double> _reach = ValueNotifier<double>(1.0);
  Timer? _reachTimer;
  bool _reachBegun = false;

  void _reachSoon(int ms) {
    _reachTimer?.cancel();
    _reachTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) _reach.value = _reachStill;
    });
  }

  /// Before a far move: only the page landed on and its two neighbours are built, the rest a moment later.
  void _reachNear() {
    // never in the middle of a frame being built
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) return;
    _reach.value = 1.0;
    _reachSoon(420);
  }

  Widget _pages() {
    if (!_reachBegun) {
      _reachBegun = true;
      _reachSoon(700);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollEndNotification && n.depth == 0 && n.metrics.axis == Axis.horizontal) _pageNow();
        return false;
      },
      child: ValueListenableBuilder<double>(valueListenable: _reach, builder: (context, reach, child) => _pagesNow(reach)),
    );
  }

  /// The page the pages have turned to, kept until they come to rest.
  int? _pendPage;
  Timer? _pendTimer;
  void _pageSoon(int p) {
    _pendPage = p;
    // should the pages never tell of their rest, it is taken up all the same
    _pendTimer?.cancel();
    _pendTimer = Timer(const Duration(milliseconds: 700), _pageNow);
  }

  void _pageNow() {
    _pendTimer?.cancel();
    _pendTimer = null;
    final p = _pendPage;
    if (p == null || !mounted) return;
    _pendPage = null;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setPage(p);
      });
    } else {
      _setPage(p);
    }
  }

  Widget _pagesNow(double reach) {
    return PageView.builder(
      scrollCacheExtent: ScrollCacheExtent.viewport(reach),
      key: ValueKey(_spread ? 'pages2' : 'pages'),
      controller: _pc,
      itemCount: 604,
      onPageChanged: (i) {
        // his own turn: a far move still waiting for its page is dropped
        _jumpSeq++;
        // The pages tell of the new page at the middle of the turn. All that follows from it (the bars,
        // the number, the reciter's place, the letters of the pages ahead) used to be done there and then,
        // in the middle of the motion, and the turn caught on it. It waits now until the pages are still.
        _pageSoon(i + 1);
      },
      allowImplicitScrolling: true,
      // the open mushaf rests on a pair of pages, and a turn goes on by two
      padEnds: !_spread,
      // the pages are brought to rest by the physics below, in both shapes
      pageSnapping: false,
      physics: _pinching ? const NeverScrollableScrollPhysics() : (_spread ? const _SpreadPhysics() : QuickPagePhysics(aim: _aim)),
      itemBuilder: (_, i) => _pageCache.putIfAbsent(
          i,
          () => RepaintBoundary(
              child: AppSettings.I.books.isNotEmpty
                  ? BookPage(page: i + 1, books: AppSettings.I.books, selectedG: selectedG, onLongPress: _openAyah)
                  : MushafPage(
                      page: i + 1, expand: true, selectedG: selectedG, onLongPress: _openAyah, onWordDoubleTap: _wordMeaning, onRibbonHold: _ayahColours))),
    );
  }

  Widget _scrollView() {
    // The very same list is handed back while nothing in it changed, so passing from a page to
    // the next (which only moves the number in the bar) does not build the pages again.
    final mq = MediaQuery.of(context);
    final key = '$selectedG|${mq.padding.top}|${mq.padding.bottom}|${mq.size.height}';
    if (_scrollW == null || key != _scrollKey) {
      _scrollKey = key;
      final sel = selectedG;
      _scrollW = ScrollablePositionedList.builder(
        key: const ValueKey('scroll'),
        itemCount: 604,
        initialScrollIndex: page - 1,
        itemScrollController: _isc,
        itemPositionsListener: _ipl,
        scrollOffsetController: _soc,
        minCacheExtent: mq.size.height * 0.6,
        padding: EdgeInsets.only(top: mq.padding.top, bottom: mq.padding.bottom + 60),
        itemBuilder: (_, i) => RepaintBoundary(
            child: MushafPage(page: i + 1, expand: false, selectedG: sel, onLongPress: _openAyah, onWordDoubleTap: _wordMeaning, onRibbonHold: _ayahColours)),
      );
    }
    return _scrollW!;
  }

  /// A tafsir or a translation read downwards: every ayah with its book under it, one after another.
  Widget _bookScroll() {
    final key = '$selectedG|${AppSettings.I.books.join(',')}';
    if (_bookW == null || key != _bookKey) {
      _bookKey = key;
      _bookW = BookPage(
        key: const ValueKey('bookscroll'),
        page: page,
        books: List<String>.of(AppSettings.I.books),
        selectedG: selectedG,
        onLongPress: _openAyah,
        continuous: true,
        controller: _bsc,
        onPage: (p) {
          if (mounted && p != page) _setPage(p);
        },
      );
    }
    return _bookW!;
  }

  /// Marks today's wird of the khatma as read, from the top of its last page.
  Widget _khatmaDone() {
    return ListenableBuilder(
      listenable: UserStore.I,
      builder: (context, _) {
        final us = UserStore.I;
        final next = us.khatmaNext;
        if (WirdRun.I.active || !us.hasKhatma || us.khatmaPaused || next == 0 || us.khatmaTo(next) != page) return const SizedBox.shrink();
        return Center(
          child: Pulse(
            low: 0.94,
            child: Material(
              color: const Color(0xFF2E8B63),
              shape: const StadiumBorder(),
              elevation: 3,
              shadowColor: Colors.black38,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  us.toggleKhatmaDay(next);
                  Notify.syncKhatma();
                  toast(context, 'سُجّل الورد ${ar(next)} في ختمتك');
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Sf.check_circle_rounded, color: Colors.white, size: 19),
                    const SizedBox(width: 7),
                    Text(tr('أتممتُ الوِرد'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _wirdOpen = true;
  Timer? _wirdFold;

  /// Opens the wird's control, and folds it back to its small pill after a few quiet seconds.
  void _wirdPoke() {
    _wirdFold?.cancel();
    if (!_wirdOpen && mounted) setState(() => _wirdOpen = true);
    _wirdFold = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _wirdOpen = false);
    });
  }

  /// One round button of the page's glass controls.
  Widget _ctlBtn(IconData i, VoidCallback f, String tip, {Color? c}) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return Tooltip(
      message: tip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          f();
        },
        child: SizedBox(width: 40, height: 40, child: Icon(i, size: 22, color: c ?? ink)),
      ),
    );
  }

  /// The time a page stays, on two small lines between the minus and the plus.
  Widget _ctlTime(String big, String small) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(big, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink, height: 1.1)),
      Text(small, style: TextStyle(fontSize: 10.5, color: ink.withValues(alpha: 0.6), height: 1.1)),
    ]);
  }

  /// While the wird walks: pause, the time a page stays, and leaving it. It rests as a small
  /// pill in its corner and opens at a touch.
  Widget _wirdBar() {
    return ListenableBuilder(
      listenable: WirdRun.I,
      builder: (context, _) {
        final w = WirdRun.I;
        if (!w.active) return const SizedBox.shrink();
        // it shows whole for a moment as the wird starts, then folds by itself
        _wirdFold ??= Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => _wirdOpen = false);
        });
        final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
        void act(VoidCallback f) {
          f();
          _wirdPoke();
        }

        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: AlignmentDirectional.centerStart,
          child: Glass(
            dark: AppSettings.I.theme == ReadTheme.night, radius: 24,
            tint: 0.9,
            child: _wirdOpen
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      _ctlBtn(Sf.close_rounded, w.stop, tr('إيقاف الورد')),
                      _ctlBtn(w.paused ? Sf.play_arrow_rounded : Sf.pause_rounded, () => act(w.toggle), w.paused ? tr('متابعة') : tr('توقف'), c: WirdRun.kGreen),
                      _ctlBtn(Sf.remove_rounded, () => act(() => w.faster(true)), tr('أسرع')),
                      _ctlTime(w.secsLabel, tr('للصفحة')),
                      _ctlBtn(Sf.add_rounded, () => act(() => w.faster(false)), tr('أبطأ')),
                    ]),
                  )
                : InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: _wirdPoke,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(w.paused ? Sf.pause_rounded : Sf.auto_stories_rounded, size: 18, color: WirdRun.kGreen),
                        const SizedBox(width: 6),
                        Text(w.secsLabel, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink)),
                      ]),
                    ),
                  ),
          ),
        );
      },
    );
  }

  /// While a recitation goes on in another page: an arrow at the middle of the side that page
  /// lies on, which brings the reader back to what is being recited.
  // ignore: unused_element
  Widget _backToReciter() {
    return ListenableBuilder(
      listenable: AudioCtl.I,
      builder: (context, _) {
        final a = AudioCtl.I;
        final g = a.active ? a.currentG : null;
        if (g == null) return const SizedBox.shrink();
        final rp = QuranData.I.ayahs[g].page;
        if (rp == page) return const SizedBox.shrink();
        final ahead = rp > page;
        final vertical = _mode != 0;
        return Align(
          // the mushaf reads from right to left: the pages ahead lie to the left
          alignment: ahead ? Alignment.centerLeft : Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Pulse(
              low: 0.9,
              child: Tooltip(
                message: 'العودة إلى ما يقرؤه القارئ • ص ${ar(rp)}',
                child: Material(
                  color: const Color(0xFF2E8B63).withValues(alpha: 0.94),
                  shape: const CircleBorder(side: BorderSide(color: Colors.white70, width: 1.4)),
                  elevation: 4,
                  shadowColor: Colors.black45,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _goTo(rp),
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(
                          vertical
                              ? (ahead ? Sf.keyboard_double_arrow_down_rounded : Sf.keyboard_double_arrow_up_rounded)
                              : (ahead ? Sf.keyboard_double_arrow_left_rounded : Sf.keyboard_double_arrow_right_rounded),
                          color: Colors.white,
                          size: 26),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _topBar(PageColors col) {
    final night = st_night;
    final ic = night ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810);
    // the same size as the top buttons of every other page: 44 high, each mark 42 wide
    final cs = MediaQuery.of(context).size.width < 380 ? 40.0 : kTopH;
    // one mark inside a group of glass: no face of its own, the group is the glass
    Widget mark(IconData icon, String tip, VoidCallback onTap, {Color? color, Widget? child, VoidCallback? onLong}) => Tooltip(
          message: tip,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            onLongPress: onLong == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    onLong();
                  },
            child: SizedBox(width: cs - 2, height: cs, child: Center(child: child ?? Icon(icon, color: color ?? ic, size: cs < kTopH ? cs * 0.5 : kTopIcon))),
          ),
        );
    // marks that do alike share one pane, as Apple groups the items of a toolbar
    Widget group(List<Widget> marks) => Pulse(
          low: 0.94,
          child: Glass(
            dark: night,
            radius: cs / 2,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Row(mainAxisSize: MainAxisSize.min, children: marks)),
          ),
        );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: GlassFade(
          show: bars,
          from: const Offset(0, -0.35),
          under: _under(col),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: ListenableBuilder(
                listenable: UserStore.I,
                builder: (context, _) {
                  return HeroMode(
                    // the marks go over to an opened page only while they show
                    enabled: bars,
                    child: Row(
                    children: [
                      TopMorph(side: 'lead', child: group([
                        mark(Sf.menu_rounded, 'الفهرس', () => showFihris(context, page: page, onGo: _fromIndex)),
                        // the same buttons whatever is open: the mushaf, a tafsir or another book;
                        // pressed long, the choice of the way comes back, even when he fixed it
                        mark(autoOn ? Sf.pause_circle_outline_rounded : Sf.swipe_vertical_rounded, 'تمرير تلقائي', autoOn ? _stopAuto : _startAuto,
                            color: autoOn ? col.accent : null, onLong: autoOn ? null : () => _startAuto(ask: true)),
                      ])),
                      const SizedBox(width: 8),
                      // the name of what is being read: the mushaf, a tafsir or a translation
                      Expanded(
                        child: Center(
                          child: Pulse(
                            low: 0.95,
                            child: Glass(
                              dark: night,
                              radius: cs / 2,
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () => showBookPicker(context),
                                child: Container(
                                  height: cs,
                                  padding: EdgeInsets.symmetric(horizontal: cs < 40 ? 10 : 15),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        // another reading in the mushaf's place: its name under the mushaf's, smaller
                                        child: () {
                                          final rwName = AppSettings.I.books.isEmpty ? mushafRiwayaName() : null;
                                          final name = Text(bookLabel(AppSettings.I.books),
                                              maxLines: 1,
                                              style: TextStyle(color: ic, fontWeight: FontWeight.w600, fontSize: rwName == null ? 15 : 13.5, height: 1.2));
                                          if (rwName == null) return name;
                                          return Column(mainAxisSize: MainAxisSize.min, children: [
                                            name,
                                            Text(rwName,
                                                maxLines: 1,
                                                style: TextStyle(color: ic.withValues(alpha: 0.7), fontWeight: FontWeight.w600, fontSize: 10.5, height: 1.2)),
                                          ]);
                                        }(),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(Sf.expand_more_rounded, size: 18, color: ic.withValues(alpha: 0.5)),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TopMorph(side: 'trail', child: group([
                        if (UserStore.I.hasKhatma)
                          mark(Sf.auto_stories_rounded, 'الختمة', () => showKhatmaSheet(context, onGo: _fromIndex),
                              child: Stack(alignment: Alignment.center, children: [
                                SizedBox(
                                  width: cs - 12,
                                  height: cs - 12,
                                  child: CircularProgressIndicator(
                                    value: UserStore.I.khatmaDone.length / UserStore.I.khatmaDays,
                                    strokeWidth: 2.2,
                                    strokeCap: StrokeCap.round,
                                    color: const Color(0xFF34C759),
                                    backgroundColor: ic.withValues(alpha: 0.12),
                                  ),
                                ),
                                Icon(Sf.auto_stories_rounded, color: ic, size: cs * 0.36),
                              ])),
                        // the search beside the settings, as at the head of the library
                        mark(Sf.search_rounded, tr('البحث'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen()))),
                        mark(Sf.settings_outlined, 'خيارات القراءة', () => showReadingOptions(context, onAutoChanged: () {
                              if (autoOn) _schedule();
                            })),
                      ])),
                    ],
                  ),
                  );
                },
              ),
            ),
          ),
      ),
    );
  }

  bool get st_night => AppSettings.I.theme == ReadTheme.night;

  /// The colour the page has under frosted glass: its paper with the ink of its letters spread in it.
  Color _under(PageColors col) => Color.lerp(col.bg, col.text, st_night ? 0.05 : 0.10)!;

  Widget _bottomArea(PageColors col) {
    final ic = accentOf(st_night);
    final lying = lyingPhone(MediaQuery.sizeOf(context));
    // while the page is being chosen the player gives its place to the word over the finger: at once,
    // for glass that fades is the heaviest thing a phone draws
    final voice = ValueListenableBuilder<bool>(
              valueListenable: _sliding,
              child: AudioBar(
                page: page,
                compact: _moving,
                onPlay: _playPage,
                onLocate: () {
                  final g = AudioCtl.I.currentG;
                  if (g != null) _goTo(QuranData.I.ayahs[g].page);
                },
              ),
              builder: (_, sliding, child) => Visibility(visible: !sliding, maintainSize: true, maintainAnimation: true, maintainState: true, child: child!),
            );
    // the page slider floats on a pane of glass like the bar under it, so the page shows through
    // it keeps one size, at rest and under the finger
    final slide = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Glass(
                dark: st_night,
                radius: 21,
                child: Builder(builder: (context) {
                  return Container(
                    child: SafeArea(
                top: false,
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                  child: Row(
                    children: [
                      if (_backPage != null && _backPage != page)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: Tooltip(
                            message: 'العودة إلى الصفحة ${ar(_backPage!)}',
                            child: Material(
                              color: (st_night ? Colors.white : Colors.black).withValues(alpha: 0.07),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  final to = _backPage!;
                                  setState(() => _backPage = page);
                                  _goTo(to, animate: false);
                                },
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Icon(Sf.undo_rounded, size: 18, color: st_night ? const Color(0xFFE9E3D2) : const Color(0xFF2A2318)),
                                    Text('${_backPage!}',
                                        style: TextStyle(
                                            fontSize: 11, height: 1.0, fontWeight: FontWeight.w800, color: st_night ? const Color(0xFFE9E3D2) : const Color(0xFF2A2318))),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: _PageSlider(
                          page: page,
                          night: st_night,
                          tone: ic,
                          onStart: () => _sliding.value = true,
                          onEnd: (from, to) {
                            _sliding.value = false;
                            if (to == page) return;
                            // a far move leaves a way back to where he was
                            if ((to - from).abs() > 1) _backPage = from;
                            _goTo(to, animate: false);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
                  );
                }),
              ),
            );
    return GlassFade(
        // it sinks softly away with the top line, and rises again with it
        show: bars,
        from: const Offset(0, 0.12),
        under: _under(col),
        // on a tablet the player, the slider and the bar keep the width they have on a phone, in the middle
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: lying ? 760 : 520),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (autoOn && AppSettings.I.books.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: autoWide ? _autoWideBar(col) : _autoDial(col),
                ),
              ),
            // on its side the phone has no height to spare: the player and the slider stand in one row
            if (lying)
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: voice), Expanded(child: slide)])
            else ...[
              voice,
              const SizedBox(height: 6),
              slide,
            ],
            Container(
              color: Colors.transparent,
              padding: const EdgeInsets.only(top: 4),
              child: SafeArea(
                top: false,
                // (on the way in from another section their bar stands here for a moment: this one waits under it)
                child: ValueListenableBuilder<bool>(
                  valueListenable: rootBarHold,
                  builder: (_, hold, bar) => Opacity(opacity: hold && widget.embedded ? 0 : 1, child: bar),
                  child: NavPill(
                  selected: kTabMushaf,
                  onTap: _toSection,
                  onSearch: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                  onMic: () {
                    AudioCtl.I.stop();
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page, autoStart: true, fromMushaf: true)));
                  },
                ),
                ),
              ),
            ),
          ],
        ),
          ),
        ),
    );
  }

  /// Leaves the mushaf for one of the main sections of the app.
  DateTime _mushafTap = DateTime(2000);

  void _toSection(int i) {
    if (i == kTabMushaf) {
      // two quick touches on «المصحف» bring the plain Madinah mushaf back, from any book and from any
      // other reading
      final now = DateTime.now();
      if (now.difference(_mushafTap).inMilliseconds < 500) {
        backToMadinah().then((did) {
          if (did && mounted) toast(context, tr('عدت إلى مصحف المدينة'));
        });
      }
      _mushafTap = now;
      return;
    }
    navRequest.value = i;
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.popUntil((r) => r.isFirst);
  }

  Color get _autoTone => st_night ? const Color(0xFFBFA878) : const Color(0xFF9A7B45);
  Color get _autoFace => st_night ? const Color(0xFF161618) : const Color(0xFFFFFBF2);

  /// On a page brought closer: shows the juz, the surah and the number of the page, and hides them again.
  Widget _headsButton() {
    final open = AppSettings.I.headsOpen;
    final ink = st_night ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810);
    return Align(
      alignment: Alignment.center,
      child: Tooltip(
        message: tr(open ? 'إخفاء العناوين' : 'إظهار العناوين'),
        child: Glass(
          dark: st_night,
          radius: kTopH / 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              _headsChange(() => AppSettings.I.headsOpen = !open);
            },
            child: SizedBox(width: kTopH, height: kTopH, child: Icon(open ? Sf.article_rounded : Sf.article_outlined, color: ink, size: 21)),
          ),
        ),
      ),
    );
  }

  /// The little dial: a small round of glass, its hand going round once for every page. A touch opens the control.
  Widget _autoDial(PageColors col) {
    return Glass(
      dark: AppSettings.I.theme == ReadTheme.night, radius: 22,
      tint: 0.9,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _openAuto,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: ValueListenableBuilder<double>(
            valueListenable: _autoProg,
            builder: (c, v, _) => CustomPaint(size: const Size(36, 36), painter: _DialPainter(v, _autoTone, autoPaused)),
          ),
        ),
      ),
    );
  }

  /// The control of the automatic turning, of the same glass and order as the wird's: leave,
  /// pause, slower, the time of a page, faster. Fainter after a moment.
  Widget _autoWideBar(PageColors col) {
    final secs = AppSettings.I.autoSeconds;
    void act(VoidCallback f) {
      f();
      if (autoOn) _openAuto();
    }

    final label = secs >= 60 ? '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}' : '${ar(secs)} ث';
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 500),
      opacity: autoFaint ? 0.6 : 1,
      child: Glass(
        dark: AppSettings.I.theme == ReadTheme.night, radius: 24,
        tint: 0.9,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _ctlBtn(Sf.close_rounded, () => act(_stopAuto), tr('إيقاف التمرير')),
            _ctlBtn(autoPaused ? Sf.play_arrow_rounded : Sf.pause_rounded, () => act(() => setState(() => autoPaused = !autoPaused)),
                autoPaused ? tr('متابعة') : tr('توقف مؤقت'),
                c: _autoTone),
            _ctlBtn(Sf.remove_rounded, () => act(() => _changeAutoSpeed(false)), tr('أبطأ')),
            _ctlTime(label, tr('للصفحة')),
            _ctlBtn(Sf.add_rounded, () => act(() => _changeAutoSpeed(true)), tr('أسرع')),
          ]),
        ),
      ),
    );
  }
}

/// A small clock face: the ring fills and the hand goes round once for every page.
class _DialPainter extends CustomPainter {
  final double v;
  final Color tone;
  final bool paused;
  _DialPainter(this.v, this.tone, this.paused);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = tone.withValues(alpha: 0.22);
    canvas.drawCircle(c, r, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = tone;
    const top = -1.5707963267948966;
    final sweep = 6.283185307179586 * v.clamp(0.0, 1.0);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), top, sweep, false, arc);
    if (paused) {
      final bar = Paint()..color = tone;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c.translate(-4, 0), width: 4, height: 13), const Radius.circular(2)), bar);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c.translate(4, 0), width: 4, height: 13), const Radius.circular(2)), bar);
      return;
    }
    // the hand, turning the way a clock's does
    final a = top + sweep;
    final tip = Offset(c.dx + (r - 5) * math.cos(a), c.dy + (r - 5) * math.sin(a));
    canvas.drawLine(c, tip, Paint()
      ..color = tone
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(c, 2.6, Paint()..color = tone);
  }

  @override
  bool shouldRepaint(covariant _DialPainter o) => o.v != v || o.paused != paused || o.tone != tone;
}

/// «إطار الصفحة»: the leaves of the book seen at the outer edge of the page, and the soft fold at its inner
/// one, as a mushaf lying open: the right edge for an odd page, the left for an even one. Off unless he
/// turns it on.
class PaperEdge extends StatelessWidget {
  final int page;
  final Widget child;
  const PaperEdge({super.key, required this.page, required this.child});
  @override
  Widget build(BuildContext context) {
    if (!AppSettings.I.showPageFrame) return child;
    final col = pageColors(AppSettings.I.theme);
    return Stack(fit: StackFit.passthrough, children: [
      child,
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _PaperPaint(page.isOdd, page, col.bg)))),
    ]);
  }
}

class _PaperPaint extends CustomPainter {
  final bool right;
  final int page;
  final Color bg;
  _PaperPaint(this.right, this.page, this.bg);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    // drawn for the right edge, and turned over for the left
    if (!right) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final night = ThemeData.estimateBrightnessForColor(bg) == Brightness.dark;
    final shade = night ? Colors.white : (AppSettings.I.silver ? const Color(0xFF555555) : const Color(0xFF6B5433));
    // the leaves under this one are more on the side with more of the book left
    final left = right ? page / 604 : 1 - page / 604;
    final n = 3 + (4 * left).round();
    const step = 1.7;
    final from = s.width - n * step;
    // the shadow the page throws on the leaves under it
    canvas.drawRect(Rect.fromLTRB(from - 7, 0, from, s.height), Paint()..shader = ui.Gradient.linear(Offset(from - 7, 0), Offset(from, 0), [shade.withValues(alpha: 0), shade.withValues(alpha: night ? 0.07 : 0.13)]));
    for (var i = 0; i < n; i++) {
      final x = from + i * step;
      canvas.drawRect(Rect.fromLTRB(x, 0, x + step, s.height), Paint()..color = Color.alphaBlend(shade.withValues(alpha: (night ? 0.05 : 0.05) + 0.018 * i), bg));
      canvas.drawRect(Rect.fromLTRB(x, 0, x + 0.6, s.height), Paint()..color = shade.withValues(alpha: night ? 0.22 : 0.34));
    }
    // the fold in the middle of the open book
    canvas.drawRect(Rect.fromLTRB(0, 0, 15, s.height), Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(15, 0), [shade.withValues(alpha: night ? 0.10 : 0.17), shade.withValues(alpha: 0)]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PaperPaint o) => o.right != right || o.page != page || o.bg != bg;
}

/// One page of the mushaf.
class MushafPage extends StatefulWidget {
  final int page;
  final bool expand;
  final int? selectedG;
  final void Function(int g) onLongPress;
  final void Function(LWord w)? onWordDoubleTap;
  final ValueChanged<int>? onRibbonHold;
  const MushafPage(
      {super.key, required this.page, required this.expand, this.selectedG, required this.onLongPress, this.onWordDoubleTap, this.onRibbonHold});
  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  final Map<int, LongPressGestureRecognizer> _recs = {};

  LongPressGestureRecognizer _rec(int g) =>
      _recs.putIfAbsent(g, () => LongPressGestureRecognizer()..onLongPress = () => widget.onLongPress(g));

  @override
  void dispose() {
    AppSettings.I.removeListener(_all);
    AudioCtl.I.removeListener(_maybe);
    UserStore.I.removeListener(_maybe);
    gharibFlash.removeListener(_onFlash);
    WirdRun.I.removeListener(_maybe);
    _flashTimer?.cancel();
    for (final r in _recs.values) {
      r.dispose();
    }
    super.dispose();
  }

  String _last = '';

  /// What this page shows from the audio and the user's marks. The page is rebuilt only
  /// when this changes, not on every tick of the player or every save.
  String _sig() {
    final ids = QuranData.I.pageAyahs[widget.page];
    final a = AudioCtl.I;
    final g = a.active ? a.currentG : null;
    final st = UserStore.I;
    final b = StringBuffer(g != null && ids.contains(g) ? '$g' : '-');
    for (final id in ids) {
      final h = st.highlights[id];
      if (h != null) b.write('|$id:$h');
      if (st.isAyahBookmarked(id)) b.write('|b$id');
      if (st.notes.containsKey(id)) b.write('|n$id');
    }
    if (st.isPageBookmarked(widget.page)) b.write('|pb');
    if (st.hasKhatma) b.write('|k${st.khatmaNext}${st.khatmaPaused ? 'p' : ''}');
    b.write('|${WirdRun.I.sig(ids)}');
    return b.toString();
  }

  void _all() {
    if (mounted) setState(() {});
  }

  Set<String>? _flash;
  Timer? _flashTimer;

  void _onFlash() {
    final g = gharibFlash.value;
    if (g < 0 || !mounted || !QuranData.I.pageAyahs[widget.page].contains(g)) return;
    final keys = Gharib.I.pageKeys(widget.page);
    _flashTimer?.cancel();
    setState(() => _flash = keys);
    // long enough to choose one of the red words and touch it
    _flashTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _flash = null);
    });
    if (keys.isEmpty) toast(context, tr('ليس في هذه الصفحة كلمات لها غريب في الكتب'));
  }

  void _maybe() {
    final s = _sig();
    if (s == _last) return;
    _last = s;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _last = _sig();
    AppSettings.I.addListener(_all);
    AudioCtl.I.addListener(_maybe);
    UserStore.I.addListener(_maybe);
    gharibFlash.addListener(_onFlash);
    WirdRun.I.addListener(_maybe);
    Gharib.I.load();
  }

  @override
  void didUpdateWidget(covariant MushafPage old) {
    super.didUpdateWidget(old);
    _last = _sig();
  }

  @override
  Widget build(BuildContext context) => _build(context);

  Widget _build(BuildContext context) {
    if (MushafLayout.I.ready && quranFont() == 'UthmanicHafs') {
      final pg = MushafLinesPage(
          page: widget.page,
          selectedG: widget.selectedG,
          marks: _flash,
          // while the explained words are red, one touch on any of them opens its meaning at once
          onMarkTap: _flash == null ? null : widget.onWordDoubleTap,
          compact: !widget.expand,
          headLink: true,
          onRibbonHold: widget.onRibbonHold,
          onLongPress: widget.onLongPress,
          onWordDoubleTap: widget.onWordDoubleTap);
      if (widget.expand || AppSettings.I.numOf('zoom', 100) > 104) return PaperEdge(page: widget.page, child: pg);
      // vertical scrolling: the very same page with its lines the same size, the pages close together
      final mq = MediaQuery.of(context);
      return SizedBox(height: OpenBook.down(mq), child: PaperEdge(page: widget.page, child: pg));
    }
    final q = QuranData.I;
    final st = AppSettings.I;
    final col = pageColors(st.theme);
    final ids = q.pageAyahs[widget.page];
    final fs = st.fontSize;
    final audioG = AudioCtl.I.active ? AudioCtl.I.currentG : null;
    final hl = UserStore.I.highlights;

    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    final base = TextStyle(fontFamily: quranFont(), fontSize: fs, height: 2.05, color: col.text);

    void flush() {
      if (spans.isEmpty) return;
      blocks.add(Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        style: base,
      ));
      spans = <InlineSpan>[];
    }

    for (final g in ids) {
      final ay = q.ayahs[g];
      if (ay.a == 1) {
        flush();
        blocks.add(_SurahBanner(s: ay.s, col: col));
        if (ay.s != 1 && ay.s != 9) {
          blocks.add(Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(_basmala,
                textAlign: TextAlign.center,
                style: base.copyWith(fontSize: fs * 0.95, height: 1.9)),
          ));
        }
      }
      Color? bg;
      if (g == audioG) {
        bg = col.accent.withValues(alpha: 0.26);
      } else if (g == widget.selectedG) {
        bg = kEmerald.withValues(alpha: 0.18);
      } else if (hl[g] != null) {
        bg = kHighlightColors[hl[g]!.clamp(0, kHighlightColors.length - 1)].withValues(alpha: 0.42);
      }
      final rec = _rec(g);
      spans.add(TextSpan(text: '${ay.text} ', style: TextStyle(backgroundColor: bg), recognizer: rec));
      if (ay.sajda) {
        spans.add(TextSpan(text: tr('۩ '), style: TextStyle(color: col.accent, backgroundColor: bg), recognizer: rec));
      }
      spans.add(TextSpan(
        text: '${ayahMark(ay.a)} ',
        style: TextStyle(color: col.accent, backgroundColor: bg, fontSize: fs * 0.82),
        recognizer: rec,
      ));
    }
    flush();

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
      child: Row(
        children: [
          // the page's ribbon is here too, so no page of the mushaf is without it
          PageRibbon(page: widget.page, night: st.theme == ReadTheme.night, onHold: widget.onRibbonHold),
          Text('سورة ${surahName(q.surahOfPage(widget.page))}',
              style: TextStyle(color: col.accent, fontWeight: FontWeight.w700, fontSize: 13.5)),
          const Spacer(),
          Text('الجزء ${ar(q.juzOfPage(widget.page))}',
              style: TextStyle(color: col.accent, fontWeight: FontWeight.w700, fontSize: 13.5)),
        ],
      ),
    );
    final footer = Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: col.frame.withValues(alpha: 0.6)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(ar(widget.page), style: TextStyle(color: col.text, fontSize: 13)),
        ),
      ),
    );

    final frame = st.showPageFrame
        ? BoxDecoration(
            border: Border.all(color: col.frame.withValues(alpha: 0.55), width: 1.2),
            borderRadius: BorderRadius.circular(10),
          )
        : null;

    if (widget.expand) {
      return Container(
        color: col.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 62, 10, 70),
            child: Container(
              decoration: frame,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  header,
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: c.maxHeight),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: blocks,
                          ),
                        ),
                      ),
                    ),
                  ),
                  footer,
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      color: col.bg,
      padding: EdgeInsets.fromLTRB(10, widget.page == 1 ? MediaQuery.of(context).padding.top + 66 : 8, 10, 8),
      child: Container(
        decoration: frame,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [header, ...blocks, footer, if (widget.page == 604) const SizedBox(height: 120)],
        ),
      ),
    );
  }
}

class _SurahBanner extends StatelessWidget {
  final int s;
  final PageColors col;
  const _SurahBanner({required this.s, required this.col});
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          col.frame.withValues(alpha: 0.10),
          col.frame.withValues(alpha: 0.26),
          col.frame.withValues(alpha: 0.10),
        ]),
        border: Border.all(color: col.frame, width: 1.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(q.surahMeccan[s] ? tr('مكية') : 'مدنية', style: TextStyle(color: col.accent, fontSize: 12)),
          Expanded(
            child: Text('سورة ${surahName(s)}',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: quranFont(), fontSize: 22, color: col.text, height: 1.6)),
          ),
          Text('آياتها ${ar(q.surahCount[s])}', style: TextStyle(color: col.accent, fontSize: 12)),
        ],
      ),
    );
  }
}

/// The small pill player: reciter name and play button (like a quiet mushaf).
class AudioBar extends StatelessWidget {
  final int? page;
  final VoidCallback? onPlay;

  /// Jumps back to the page of the ayah being recited.
  final VoidCallback? onLocate;

  /// The pages are moving: the player keeps small.
  final bool compact;
  const AudioBar({super.key, this.page, this.onPlay, this.onLocate, this.compact = false});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AudioCtl.I, Reciters.I, AppSettings.I]),
      builder: (context, _) {
        final a = AudioCtl.I;
        final dark = AppSettings.I.theme == ReadTheme.night;
        final green = dark ? const Color(0xFFF2F2F2) : const Color(0xFF1C1810);
        if (a.error != null && !a.active) {
          return Container(
            margin: const EdgeInsets.fromLTRB(40, 0, 40, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: Colors.red.shade700, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Expanded(child: Text(a.error!, style: const TextStyle(color: Colors.white, fontSize: 13))),
              GestureDetector(
                onTap: () {
                  a.error = null;
                  a.stop();
                },
                child: const Icon(Sf.close, color: Colors.white),
              ),
            ]),
          );
        }
        if (!a.active && onPlay == null) return const SizedBox.shrink();
        if (a.active) return MiniPlayer(page: page, onLocate: onLocate, dark: dark, compact: compact);
        final q = QuranData.I;
        final r = a.playingReciter ?? Reciters.I.current;
        String title = a.active ? (a.customTitle ?? r.name) : Reciters.I.current.name;
        String? where;
        if (a.active) {
          if (a.customTitle != null) {
            where = a.customSub;
          } else if (a.surahPlaying != null) {
            where = 'سورة ${surahName(a.surahPlaying!)}';
          } else if (a.currentG != null) {
            final ay = q.ayahs[a.currentG!];
            where = '${surahName(ay.s)}: ${ay.a}';
          }
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, end: 110),
          child: Glass(
          dark: dark,
          radius: 30,
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              // the reciter's name chooses the recitation; the rest of the pane opens the full player
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!a.active) onPlay?.call();
                    openNowPlaying(context);
                  },
                  child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => showReciterSheet(context, page: page),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 15)),
                              if (where != null)
                                Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: green.withValues(alpha: 0.6))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Sf.keyboard_arrow_down_rounded, size: 18, color: green.withValues(alpha: 0.5)),
                      ],
                    ),
                  ),
                ),
                ),
                ),
              ),
              if (a.active) ...[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('السرعة'),
                  onPressed: () {
                    const speeds = [1.0, 1.25, 1.5];
                    final i = speeds.indexOf(AppSettings.I.speed);
                    a.setSpeed(speeds[(i + 1) % speeds.length]);
                  },
                  icon: Text('${AppSettings.I.speed}×', style: TextStyle(color: green, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('إيقاف'),
                  icon: Icon(Sf.stop_rounded, color: green),
                  onPressed: a.stop,
                ),
              ],
              // the ayahs shown as a film, in a card over the page («وضع السيارة» lives in «استماع»)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: tr('المشاهدة'),
                icon: WatchMark(color: green, size: 22),
                onPressed: () => openWatchCard(context, onPlay: onPlay),
              ),
              IconButton(
                icon: Icon(a.active && a.playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: green, size: 26),
                onPressed: a.active ? a.toggle : onPlay,
              ),
            ],
          ),
          ),
          ),
        );
      },
    );
  }
}

/// Quick options sheet for reading.
Future<void> showReadingOptions(BuildContext context, {VoidCallback? onAutoChanged}) {
  return showGlassPanel<void>(
    context,
    builder: (ctx) => ListenableBuilder(
      listenable: AppSettings.I,
      builder: (ctx, _) {
        final st = AppSettings.I;
        return SafeArea(
          top: false,
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('الوضع'), style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                // five faces: the sugar day (the default), the app's earlier white, paper, night and silver
                Seg<int>(
                  values: const [0, 1, 2, 3, 4],
                  selected: st.face,
                  label: (i) => const ['نهاري', 'أبيض', 'ورقي', 'ليلي', 'فضّي'][i],
                  onChanged: (i) => st.face = i,
                ),
                const SizedBox(height: 8),
                // under each button the mushaf's own page, very small, in that face
                FaceMinis(face: st.face, onChanged: (i) => st.face = i),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Sf.grid_view_rounded),
                  title: Text(tr('وضع التصفح'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  subtitle: Text(tr('صفحات المصحف صغيرة أمامك، تختار منها'), style: const TextStyle(fontSize: 12)),
                  trailing: const FwdIcon(),
                  onTap: () {
                    final f = mushafPageTap;
                    Navigator.of(ctx).pop();
                    if (f != null) f(context, UserStore.I.lastPage.clamp(1, 604));
                  },
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Sf.palette_outlined),
                  title: Text(tr('المصحف الموضوعي'), style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('تلوين الآيات بحسب الموضوع')),
                  trailing: Switch(value: st.topicColors, onChanged: (v) => st.topicColors = v),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TopicsScreen())),
                ),
                Text(tr('طريقة القراءة'), style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ReadWayCards(compact: true, vertical: st.scrollMode, onChanged: (v) => st.scrollMode = v),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(tr('اعتمد هذه الطريقة في التمرير التلقائي'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('إن أطفأته سُئلت عنها كلما بدأت التمرير التلقائي'), style: const TextStyle(fontSize: 11.5)),
                  value: readWayFixed(),
                  onChanged: (v) => st.setNum('autoWayFixed', v ? 1 : 0),
                ),
                // the recitation goes on by itself from a surah to the one after it, unless turned off here
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(tr('التلاوة المتصلة'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('بعد كل سورة تبدأ التي تليها وحدها، حتى آخر المصحف'), style: const TextStyle(fontSize: 11.5)),
                  value: st.continueNext,
                  onChanged: (v) => st.continueNext = v,
                ),
                // the way of listening to what is not on the phone: small here, the same two cards as its window
                const SizedBox(height: 6),
                Text(tr('طريقة الاستماع'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ListenWayCards(compact: true, way: st.numOf('listenWay', 0).clamp(0, 1), onChanged: (v) => st.setNum('listenWay', v)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(tr('اعتمد هذه الطريقة في الاستماع'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('إن أطفأته سُئلت عنها كلما شغّلت تلاوة ليست في جهازك'), style: const TextStyle(fontSize: 11.5)),
                  value: st.numOf('listenWayFixed', 0) == 1,
                  onChanged: (v) => st.setNum('listenWayFixed', v ? 1 : 0),
                ),
                // the phone on its side shows the mushaf open, two pages facing each other, unless turned off here
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(tr('المصحف مفتوحًا على الجنب'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('إذا قلبتَ الهاتف على جنبه ظهرت صفحتان متقابلتان كالمصحف المفتوح'), style: const TextStyle(fontSize: 11.5)),
                  value: st.numOf('spreadOff', 0) == 0,
                  onChanged: (v) => st.setNum('spreadOff', v ? 0 : 1),
                ),
                const SizedBox(height: 8),
                if (MushafLayout.I.ready && quranFont() == 'UthmanicHafs' && st.books.isEmpty) ...[
                  Text('${tr('التقريب')}: ${ar(st.numOf('zoom', 100).clamp(100, 240).toInt())}٪', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Slider(
                    min: 100,
                    max: 240,
                    divisions: 14,
                    value: st.numOf('zoom', 100).clamp(100, 240).toDouble(),
                    onChanged: (v) => st.setNum('zoom', v.round()),
                  ),
                  Text(tr('أو باعد بين إصبعين على الصفحة لتقريبها، وقارب بينهما لتعود كما كانت.'),
                      style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
                  const SizedBox(height: 14),
                  Text(tr('ألوان التجويد'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Seg<int>(
                    values: const [0, 1, 2],
                    selected: st.numOf('tajweed', 1).clamp(0, 2),
                    label: (v) => const ['بلا ألوان', 'عند التقريب', 'دائمًا'][v],
                    onChanged: (v) => st.setNum('tajweed', v),
                  ),
                  if (st.numOf('tajweed', 1) > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('تُجلب صفحات التجويد الملوّنة من الشبكة أول مرة، ثم تبقى في جهازك.'),
                          style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
                    ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(tr('إخفاء العناوين عند التقريب'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    subtitle: Text(tr('يبقى نص المصحف وحده، وزر بجانب المايكروفون يُظهر اسم السورة والجزء ورقم الصفحة'), style: const TextStyle(fontSize: 11.5)),
                    value: st.zoomBare,
                    onChanged: (v) => st.setNum('zoomBare', v ? 1 : 0),
                  ),
                  const SizedBox(height: 10),
                ],
                Text('حجم الخط: ${ar(st.fontSize.round())}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Slider(min: 16, max: 40, divisions: 24, value: st.fontSize, onChanged: (v) => st.fontSize = v),
                Text('سرعة التمرير التلقائي: ${st.scrollMode ? 'الصفحة في' : 'صفحة كل'} ${ar(st.autoSeconds)} ثانية',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Slider(
                  min: 10,
                  max: 300,
                  divisions: 29,
                  value: st.autoSeconds.toDouble().clamp(10.0, 300.0),
                  onChanged: (v) {
                    st.autoSeconds = v.round();
                    onAutoChanged?.call();
                  },
                ),
                Text(tr('مؤقّت النوم (إيقاف التلاوة بعد)'), style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ListenableBuilder(
                  listenable: AudioCtl.I,
                  builder: (c, _) {
                    final at = AudioCtl.I.sleepAt;
                    final left = at == null ? 0 : at.difference(DateTime.now()).inMinutes + 1;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Pills<int>(
                          values: const [0, 15, 30, 60],
                          selected: at == null ? 0 : -1,
                          label: (m) => m == 0 ? 'بلا مؤقّت' : '${ar(m)} دقيقة',
                          onChanged: (m) => AudioCtl.I.setSleep(m),
                        ),
                        if (at != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('تتوقف التلاوة بعد ${ar(left)} دقيقة', style: const TextStyle(color: kGoldDeep)),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('إطار الصفحة')),
                  subtitle: Text(tr('حافة أوراق المصحف على طرف الصفحة'), style: const TextStyle(fontSize: 11.5)),
                  value: st.showPageFrame,
                  onChanged: (v) => st.showPageFrame = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('تقليب الصفحات مع التلاوة')),
                  value: st.followAudio,
                  onChanged: (v) => st.followAudio = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('زر التسميع (المايكروفون)')),
                  subtitle: Text(tr('إن أخفيته فاضغط مطوّلًا على مكانه في أسفل الصفحة ليعود، أو شغّله من هنا'), style: const TextStyle(fontSize: 11.5)),
                  value: st.numOf('micShown', 1) == 1,
                  onChanged: (v) async {
                    if (v) return st.setNum('micShown', 1);
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (d) => GlassDialog(
                        title: Text(tr('إخفاء زر التسميع؟')),
                        content: Text(tr('يختفي المايكروفون من أسفل الصفحة. ولإعادته اضغط مطوّلًا على مكانه نفسه، أو شغّله من هنا: خيارات المصحف ثم «زر التسميع».')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('إبقاؤه'))),
                          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('إخفاء'), style: const TextStyle(color: Color(0xFFFF3B30)))),
                        ],
                      ),
                    );
                    if (ok == true) st.setNum('micShown', 0);
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}


/// The handle of the pages' slider: a dark capsule lying in the groove with the page's number written on
/// it in white. Under the finger it grows a little and the number leaves it, for the card over it says
/// where it is.
class _PageThumb extends SliderComponentShape {
  final int page;
  final bool night;
  const _PageThumb(this.page, this.night);
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(46, 22);
  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final c = context.canvas;
    final a = activationAnimation.value.clamp(0.0, 1.0);
    final w = 46 + 8 * a, h = 21 + 3 * a;
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: w, height: h), Radius.circular(h / 2));
    final face = night ? const Color(0xFFF4F1EA) : const Color(0xFF15120E);
    c.drawRRect(r.shift(const Offset(0, 1.5)), Paint()..color = Colors.black.withValues(alpha: 0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawRRect(r, Paint()..color = face);
    if (a < 0.98) {
      final tp = TextPainter(
          text: TextSpan(
              text: '$page',
              style: TextStyle(
                  fontFamily: 'Tajawal', fontSize: 13, fontWeight: FontWeight.w800, color: (night ? const Color(0xFF15120E) : Colors.white).withValues(alpha: 1 - a), height: 1.1)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(c, center - Offset(tp.width / 2, tp.height / 2 - 0.5));
    }
  }
}


/// The bubble that rises over the page slider while it is dragged: glass, with the surah's name and under it
/// the page, the juz and the hizb; it follows the finger and stays inside the screen.
class _PageBubble extends SliderComponentShape {
  final int page;
  final bool night;

  /// Only while the finger is on the handle: let go, the word is gone at once, and does not stay a moment over
  /// the reciter's strip above it.
  final bool held;
  const _PageBubble(this.page, this.night, this.held);
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(200, 64);
  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    if (!held) return;
    final t = Curves.easeOutBack.transform(activationAnimation.value.clamp(0.0, 1.0));
    if (t <= 0.01) return;
    final c = context.canvas;
    final q = QuranData.I;
    final ink = night ? const Color(0xFFF4F1EA) : const Color(0xFF1F1B14);
    final name = TextPainter(
        text: TextSpan(text: surahName(q.surahOfPage(page)), style: TextStyle(fontFamily: 'Tajawal', fontSize: 17, fontWeight: FontWeight.w800, color: ink, height: 1.2)),
        textDirection: TextDirection.rtl)
      ..layout();
    final sub = TextPainter(
        text: TextSpan(
            text: '${tr('الصفحة')} $page',
            style: TextStyle(fontFamily: 'Tajawal', fontSize: 13.5, fontWeight: FontWeight.w700, color: ink, height: 1.2)),
        textDirection: TextDirection.rtl)
      ..layout();
    final w = math.max(math.max(name.width, sub.width) + 44, 200.0);
    const h = 58.0;
    // above the handle, kept inside the slider's box on both sides
    final box = parentBox.localToGlobal(Offset.zero);
    final screenW = sizeWithOverflow.width;
    var cx = center.dx;
    final gx = box.dx + cx;
    if (gx - w / 2 < 8) cx += 8 - (gx - w / 2);
    if (gx + w / 2 > screenW - 8) cx -= gx + w / 2 - (screenW - 8);
    final cy = center.dy - 26 - h / 2 - 8 * t;
    c.save();
    c.translate(cx, cy + h / 2);
    c.scale(0.6 + 0.4 * t);
    c.translate(-cx, -(cy + h / 2));
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h), const Radius.circular(20));
    c.drawRRect(r.shift(const Offset(0, 5)), Paint()..color = Colors.black.withValues(alpha: 0.16 * t)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    c.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: night
                  ? [const Color(0xEB3A3A3E), const Color(0xEB26262A)]
                  : [const Color(0xF2F1F0EE), const Color(0xF2E4E3E1)])
              .createShader(r.outerRect));
    c.drawRRect(
        r.deflate(0.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            Colors.white.withValues(alpha: night ? 0.30 : 0.95),
            (night ? Colors.white : accentOf(false)).withValues(alpha: 0.18),
          ]).createShader(r.outerRect));
    name.paint(c, Offset(cx - name.width / 2, cy - h / 2 + 8));
    sub.paint(c, Offset(cx - sub.width / 2, cy - h / 2 + 10 + name.height));
    c.restore();
  }
}

/// A far move in the mushaf: the page landed on rises from the paper in a fifth of a second.
class _SoftLanding extends StatefulWidget {
  final ValueNotifier<int> landed;
  final Widget child;
  const _SoftLanding({required this.landed, required this.child});
  @override
  State<_SoftLanding> createState() => _SoftLandingState();
}

class _SoftLandingState extends State<_SoftLanding> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  void _go() => _c.forward(from: 0.12);

  @override
  void initState() {
    super.initState();
    widget.landed.addListener(_go);
  }

  @override
  void dispose() {
    widget.landed.removeListener(_go);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _a, child: widget.child);
}

/// The slider of the pages. The page the finger has reached is its own while it moves, so the mushaf, its
/// bars and its glass are not built again at every step; they are told once, when it is let go.
class _PageSlider extends StatefulWidget {
  final int page;
  final bool night;
  final Color tone;
  final VoidCallback onStart;
  final void Function(int from, int to) onEnd;
  const _PageSlider({required this.page, required this.night, required this.tone, required this.onStart, required this.onEnd});
  @override
  State<_PageSlider> createState() => _PageSliderState();
}

class _PageSliderState extends State<_PageSlider> {
  int? _at;

  @override
  Widget build(BuildContext context) {
    final page = _at ?? widget.page;
    final night = widget.night;
    final q = QuranData.I;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 10,
        activeTrackColor: widget.tone,
        inactiveTrackColor: (night ? Colors.white : Colors.black).withValues(alpha: 0.10),
        thumbColor: Colors.white,
        // the handle itself carries the page's number; while it is dragged a glass word rises over it
        // with the surah, the page and the juz it has reached
        thumbShape: _PageThumb(page, night),
        trackShape: _GlassTrack(night, _at != null),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
        overlayColor: Colors.transparent,
        showValueIndicator: ShowValueIndicator.onlyForContinuous,
        valueIndicatorShape: _PageBubble(page, night, _at != null),
        valueIndicatorColor: night ? const Color(0xF22A2A2E) : const Color(0xF7FFFFFF),
        valueIndicatorTextStyle: TextStyle(fontFamily: 'Tajawal', fontSize: 14, fontWeight: FontWeight.w700, color: night ? Colors.white : const Color(0xFF1F1B14)),
      ),
      // as slim as the player above it, so the three panes read as one family
      child: SizedBox(
        height: 38,
        child: RepaintBoundary(
          child: Slider(
            min: 1,
            max: 604,
            value: page.toDouble(),
            label: '${surahName(q.surahOfPage(page))}  ·  ${tr('الصفحة')} $page  ·  ${tr('الجزء')} ${q.juzOfPage(page)}',
            onChangeStart: (_) {
              setState(() => _at = widget.page);
              widget.onStart();
            },
            onChanged: (v) {
              final p = v.round();
              if (p == page) return;
              // a light tick at every new juz
              if (q.juzOfPage(p) != q.juzOfPage(page)) HapticFeedback.selectionClick();
              setState(() => _at = p);
            },
            onChangeEnd: (v) {
              final from = widget.page;
              setState(() => _at = null);
              widget.onEnd(from, v.round());
            },
          ),
        ),
      ),
    );
  }
}

/// The page slider's groove: one soft capsule in the app's own warm colour, the same from end to end.
/// Under the finger it lightens toward its middle, as a pane that is being pressed.
class _GlassTrack extends SliderTrackShape with BaseSliderTrackShape {
  final bool night;
  final bool sliding;
  const _GlassTrack(this.night, [this.sliding = false]);
  @override
  void paint(PaintingContext context, Offset offset,
      {required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required Animation<double> enableAnimation,
      required TextDirection textDirection,
      required Offset thumbCenter,
      Offset? secondaryOffset,
      bool isDiscrete = false,
      bool isEnabled = false,
      double additionalActiveTrackHeight = 0}) {
    final rect = getPreferredRect(parentBox: parentBox, offset: offset, sliderTheme: sliderTheme, isEnabled: isEnabled, isDiscrete: isDiscrete);
    final c = context.canvas;
    final groove = RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));
    final tone = night ? Colors.white : accentOf(false);
    if (sliding) {
      c.drawRRect(
          groove,
          Paint()
            ..shader = LinearGradient(colors: [
              tone.withValues(alpha: night ? 0.20 : 0.20),
              tone.withValues(alpha: night ? 0.10 : 0.08),
              tone.withValues(alpha: night ? 0.22 : 0.24),
            ], stops: const [0, 0.55, 1])
                .createShader(rect));
    } else {
      c.drawRRect(groove, Paint()..color = tone.withValues(alpha: night ? 0.16 : 0.22));
    }
  }
}

/// The open mushaf (two pages side by side): a turn goes on by a pair of pages and rests on a pair,
/// with the same quick hand as the single page.
class _SpreadPhysics extends ScrollPhysics {
  const _SpreadPhysics({super.parent});
  @override
  _SpreadPhysics applyTo(ScrollPhysics? ancestor) => _SpreadPhysics(parent: buildParent(ancestor));
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.4, stiffness: 420, ratio: 1.0);
  @override
  double get minFlingVelocity => 60;
  @override
  double get dragStartDistanceMotionThreshold => 2;
  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) || (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tol = toleranceFor(position);
    final span = position.viewportDimension;
    if (span <= 0) return null;
    var at = position.pixels / span;
    if (velocity < -tol.velocity) {
      at -= 0.5;
    } else if (velocity > tol.velocity) {
      at += 0.5;
    }
    final target = (at.roundToDouble() * span).clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if (target != position.pixels) return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tol);
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}
