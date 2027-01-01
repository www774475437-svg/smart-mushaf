import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../demo.dart' show Demo;
import '../services/mic_once.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/umrah_pts.dart';
import '../services/use_time.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/hifz_store.dart';
import '../services/mistake_clips.dart';
import '../services/offline_asr.dart';
import '../services/mutashabih.dart';
import '../services/promo.dart' show PromoStore;
import '../services/recite_matcher.dart';
import '../services/rate_ask.dart';
import '../services/store.dart';
import 'browse_kit.dart' show brownOf, softInk;
import 'common.dart';
import 'hints.dart';
import 'max_gate.dart';
import 'hifz_extras.dart';
import 'memorize.dart';
import 'mushaf_lines.dart';
import 'page_flick.dart';
import 'reader.dart' show PaperEdge;
import 'tasmee_modes.dart';
import 'tasmee_result.dart';
import 'voice_kit.dart';

typedef _W = MWord;

/// Recite inside the mushaf page: words are hidden and appear as you read them.
class TasmeeScreen extends StatefulWidget implements WholePage, TurnsPages {
  /// For the pictures taken of the app's pages only: the page as it stands while he recites.
  static bool peekOn = false;

  /// With it, for the tests only: what the microphone would have heard, as if it was said.
  static void Function(String)? peekHear;

  /// With it, for the pictures only: how many words of the page he has read, those read wrong and those he was told.
  static (int, Set<int>, Set<int>)? peekRead;

  final int page;

  /// Reading along: the page stays visible, the words turn green as they are read aloud,
  /// and the next page opens by itself. Nothing is counted as a mistake.
  final bool follow;

  /// Reciting a whole surah or juz: from this ayah to that one, page after page.
  final int? fromG, toG;
  final String? rangeName;
  /// Begins listening as soon as the page opens (he pressed the reciting button to come here).
  final bool autoStart;

  /// Shows the two tabs at the head («الصفحة كاملة» and «آية آية»): he came from «الحفظ والتسميع», where
  /// the whole page is the first way and reciting ayah by ayah is one press away.
  final bool verseTabs;

  /// This one page is what was asked (the arena's page of the day, the page the sheikh set): it ends at its end, and
  /// the next page does not open by itself.
  final bool onePage;

  /// Opened from the mushaf's own page: leaving it, the mushaf stands at the page he ended at.
  final bool fromMushaf;

  /// Found by his voice (VoiceFindScreen): he is already reciting, the microphone is open, and this is the run of
  /// words that told where he is. The page opens with them read, and goes on hearing him.
  final LocHit? found;
  const TasmeeScreen(
      {super.key, required this.page, this.follow = false, this.fromG, this.toG, this.rangeName, this.autoStart = false, this.verseTabs = false, this.fromMushaf = false, this.onePage = false, this.found});

  /// The page he ended at, told to the mushaf under this one as he leaves.
  static final ValueNotifier<int?> left = ValueNotifier<int?>(null);

  /// What the last finished recitation came to (right words, the others, when), for the pages that send him here to be examined.
  static (int, int, int)? lastResult;

  /// How many words the page of the last result has (a page left in the middle is judged by all of them).
  static int lastWords = 0;

  /// Whether the last recitation reached the last word of what was asked.
  static bool lastDone = false;
  @override
  State<TasmeeScreen> createState() => _TasmeeScreenState();
}

class _TasmeeScreenState extends State<TasmeeScreen> {
  final SpeechToText _stt = SpeechToText();
  late int page;
  List<_W> words = [];
  final Map<String, int> state = {};

  /// What was heard in the place of a word marked wrong, kept to be shown when he taps that word.
  final Map<String, String> _said = {};

  /// «لا تنتقل حتى أصحّح الخطأ»: how many times he was stopped at each word (three at most: the
  /// phone may mishear, and he is never shut in at a word), and the word he is stopped at now.
  final Map<String, int> _holds = {};
  String? _held;
  bool get _holding => AppSettings.I.tasHold && !widget.follow;
  int idx = 0;
  bool ready = false;
  bool on = false; // the user wants listening

  /// The word expected when the microphone last opened: the listener loses the beginning of the first word it
  /// hears, and that word is not blamed for it (see the matcher).
  String? _leadKey;

  // The bars over the page, as in the mushaf: a touch anywhere on the page shows them and hides them, and once
  // he begins to recite they rest in sight for the mushaf's own time, then leave him the whole page.
  bool _bars = true, _wasOn = false;
  Timer? _barsT;

  void _armBars() {
    _barsT?.cancel();
    if (!on || _tour >= 0) return;
    _barsT = Timer(kBarsRest, () {
      if (mounted && on && _bars) setState(() => _bars = false);
    });
  }

  void _flipBars() {
    setState(() => _bars = !_bars);
    if (_bars) _armBars();
  }

  // ---- the pages turn under the finger, to the right and to the left, as the mushaf's do
  late final PageController _pc = PageController(initialPage: widget.page.clamp(1, 604) - 1);
  final PageAim _aim = PageAim();
  final Set<int> _aimOn = {};
  int _aimFirst = -1;

  void _aimDown(PointerDownEvent e) {
    final first = _aimOn.isEmpty;
    _aimOn.add(e.pointer);
    if (!first) return;
    _aimFirst = e.pointer;
    _aim.downAt = e.timeStamp;
    _aim.held = null;
    if (!_pc.hasClients) return;
    final pos = _pc.position;
    final span = pos.viewportDimension;
    if (!pos.hasPixels || span <= 0) return;
    final cur = pos.pixels / span, near = cur.roundToDouble();
    final resting = (cur - near).abs() < 0.02;
    final t = _aim.target;
    _aim.from = cur;
    _aim.base = resting || t == null || (t - cur).abs() > 3.05 ? near : t;
    if (resting) _aim.target = null;
  }

  void _aimUp(PointerEvent e) {
    if (e is PointerUpEvent && e.pointer == _aimFirst) _aim.held = e.timeStamp - _aim.downAt;
    _aimOn.remove(e.pointer);
  }

  /// What the pages he turned away from hold: coming back to one, it is as he left it.
  final Map<int, _Kept> _kept = {};

  /// The pages came to rest on another one: he is there now, and goes on from it.
  void _rested(int p) {
    if (p == page || p < 1 || p > 604 || !mounted) return;
    if (idx > _first || _startKey != null) _kept[page] = _keepNow();
    final back = _kept.remove(p);
    final was = on;
    if (!_offline) _stt.cancel();
    setState(() {
      page = p;
      listening = false;
      _anchored = false;
      _build();
      if (back != null) _restore(back);
    });
    if (widget.fromMushaf) UserStore.I.setLastPage(p);
    if (was) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && on) _listen();
      });
    }
  }

  _Kept _keepNow() => _Kept(page, words, Map.of(state), Map.of(_said), Map.of(_holds), Map.of(_wpos), idx, _first, _skipped, _startKey);

  void _restore(_Kept k) {
    words = k.words;
    state
      ..clear()
      ..addAll(k.state);
    _said
      ..clear()
      ..addAll(k.said);
    _holds
      ..clear()
      ..addAll(k.holds);
    _wpos
      ..clear()
      ..addAll(k.wpos);
    idx = k.idx;
    _first = k.first;
    _skipped = k.skipped;
    _startKey = k.startKey;
    _redSeen = state.values.where((v) => v == 2).length;
    _rebase();
  }

  /// The pages he turned away from in the middle are counted with the rest when the sitting ends.
  void _foldKept() {
    if (_kept.isEmpty) return;
    final now = _keepNow();
    final here = page;
    for (final k in _kept.values.toList()) {
      page = k.page;
      _restore(k);
      _saveMistakes();
      _bank();
    }
    _kept.clear();
    page = here;
    _restore(now);
  }

  /// The page changed by itself (the next one after a page is finished, or where he recites from): the pages
  /// follow it there.
  void _bring({bool near = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pc.hasClients) return;
      final at = _pc.page?.round() ?? page - 1;
      if (at == page - 1) return;
      _aim.target = null;
      if (near && (at - (page - 1)).abs() == 1) {
        _pc.animateToPage(page - 1, duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
      } else {
        _pc.jumpToPage(page - 1);
      }
    });
  }

  // two fingers bring the page closer, as in the mushaf (and by the same measure, kept with it)
  final Map<int, Offset> _fingers = {};
  double _pinchDist = 0;
  int _pinchFrom = 100;

  void _pinchDown(PointerDownEvent e) {
    _fingers[e.pointer] = e.position;
    if (_fingers.length == 2) {
      final p = _fingers.values.toList();
      _pinchDist = (p[0] - p[1]).distance;
      _pinchFrom = AppSettings.I.numOf('zoom', 100).clamp(100, 240).toInt();
      if (!_pinching) setState(() => _pinching = true);
    }
  }

  bool _pinching = false;
  void _pinchUp(PointerEvent e) {
    _fingers.remove(e.pointer);
    if (_pinching && _fingers.length < 2) setState(() => _pinching = false);
  }

  void _pinchMove(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.position;
    if (_fingers.length != 2 || _pinchDist < 20) return;
    final p = _fingers.values.toList();
    final want = (_pinchFrom * (p[0] - p[1]).distance / _pinchDist).clamp(100.0, 240.0);
    final step = (want / 6).round() * 6;
    final int z = step < 106 ? 100 : step.clamp(100, 240).toInt();
    if (z != AppSettings.I.numOf('zoom', 100)) {
      if (z == 100 || AppSettings.I.numOf('zoom', 100) == 100) HapticFeedback.selectionClick();
      AppSettings.I.setNum('zoom', z);
      if (mounted) setState(() {});
    }
  }
  bool listening = false;
  int _from = 0, _lastLen = 0, _baseIdx = 0;
  Map<String, int> _baseState = {};
  DateTime _junkAt = DateTime.now(); // when stray letters last came: old ones explain nothing
  int _autoAt = -1; // where the prompter last read by itself: not again until he goes on
  int _junk = 0, _peak = 0; // stray letters heard since the last progress (settled / in a guess)
  final Map<String, int> _seen = {}; // how many guesses heard each word well
  bool _jumped = false; // what he is reciting now belongs to another place on the page
  final List<String> _stray = []; // the words said lately that landed nowhere on the page
  int _leapTried = -1; // the length of the transcript last looked for in the whole Quran
  final Map<String, int> _wpos = {}; // word key -> its place inside its ayah
  int _wordAt = -1; // where the first word was last shown by itself after a silence
  static QuranLocator? _loc;
  String heard = '';
  String? err;
  bool peekAll = false;
  int _rangeWrong = 0, _redSeen = 0;
  // a word said wrong and then said again rightly is not a mistake
  final SelfFix _fix = SelfFix();
  Timer? _buzz;

  // the whole session, over all its pages, for the summary at the end
  int _sOk = 0, _sRed = 0, _sHint = 0, _sTk = 0, _sPages = 0;

  /// Pages said right (half or more of each) one after another in this sitting, for the Umrah contest.
  int _goodRun = 0;
  final Map<int, List<String>> _sWords = {}; // ayah -> the words that went wrong
  final Map<int, int> _slips = {}; // ayah he was in -> the look-alike ayah he went on with
  int? _slipTo; // shown under the page while he is still there
  String? _startKey; // the word he began at, when it is not the first asked for
  int _first = 0; // the first word asked for on this page

  /// He has begun reciting a place in this sitting (some of its words came right, one after another):
  /// from then on he is in that place, page after page, and no other place of the Quran is looked for
  /// until he stops. Finding where he reads is for the beginning only.
  bool _anchored = false;
  bool _begun = false; // his first word since he pressed «ابدأ» was heard: until then a talker near him is not followed
  int _skipped = 0; // ayahs he jumped over on this page, shown under it
  int _sSkip = 0;
  int _tour = AppSettings.I.tasTourSeen ? -1 : 0; // which first-time tip is showing
  bool _prompting = false; // the reciter is reading the ayah he stopped at
  DateTime _began = DateTime.now();

  /// The sound of the stretches in which a word went wrong, for each ayah, until the page is counted.
  final Map<int, Uint8List> _wrongAt = {};

  /// «أول حرف»: the letter the next word begins with, shown for a moment.
  String? _letter;
  Timer? _letterT;

  final Set<int> _slipsTold = {};
  void _newSession() {
    _kept.clear();
    _slipsTold.clear();
    _sOk = _sRed = _sHint = _sTk = _sPages = _sSkip = 0;
    _sWords.clear();
    _slips.clear();
    _slipTo = null;
    _began = DateTime.now();
    _sAll.clear();
    _sAt.clear();
    OfflineAsr.I.tapeDrop();
  }

  // every word of this session in its order (its ayah, its text, what became of it), and where each ayah begins
  // in the recording of his voice: for the page of the result
  final List<(int, String, int)> _sAll = [];
  final Map<int, int> _sAt = {};
  bool _resOpen = false;

  /// Where in the recording each ayah begins, noted as he reaches it (the hearing comes a little after the voice).
  void _markAt(int from, int wasPage) {
    final ms = OfflineAsr.I.tapeMs;
    if (ms <= 0 || page != wasPage) return;
    for (var k = from; k < idx && k < words.length; k++) {
      _sAt.putIfAbsent(words[k].g, () => math.max(0, ms - 3500));
    }
    if (idx < words.length) _sAt.putIfAbsent(words[idx].g, () => math.max(0, ms - 1200));
  }

  // recognition inside the phone, with no internet
  final Set<String> _have = {}; // the models that are on the phone
  bool get _model => _have.isNotEmpty;
  String get _kind => _have.contains(AppSettings.I.tasModel) ? AppSettings.I.tasModel : (_have.contains('ctc') || _have.isEmpty ? 'ctc' : _have.first);
  bool get _offline => _model && AppSettings.I.tasOffline;
  String? _dlKind;
  String _mName(String k) => k == 'ctc' ? 'الفوري' : k == 'max' ? OfflineAsr.I.maxName : k == 'pro' ? 'العادي' : (k == 'fc' ? 'القوي' : (k == 'tiny' ? 'المدقِّق السريع' : 'المدقِّق الدقيق'));
  bool _askedModel = false;
  bool _gate = true; // the page of the strongest model may still come before the first word

  /// It begins listening as it opens, with its sound, from wherever it is opened and not from the mushaf alone (asked
  /// 2026-12-30); but not where he follows the page without being heard, or is first asked for the way he wants.
  bool get _begins => widget.autoStart || (!widget.follow && !widget.verseTabs);
  String _done = ''; // what was written down for good in this listening session
  bool _quiet = false; // a guess made while the words are still being said
  Timer? _tick;
  DateTime _lastProg = DateTime.now();
  double? _dl; // download progress

  @override
  void initState() {
    super.initState();
    if (TasmeeScreen.peekOn) {
      on = true;
      TasmeeScreen.peekHear = (t) {
        if (mounted) _consume([for (final w in t.split(' ')) if (normalizeAr(w).isNotEmpty) normalizeAr(w)]);
      };
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tour < 0) _tip();
    });
    keepBarAway(context);
    page = widget.page.clamp(1, 604);
    _build();
    if (TasmeeScreen.peekRead case (final n, final wrong, final told)?) {
      idx = n.clamp(0, words.length);
      for (var k = 0; k < idx; k++) {
        state[words[k].key] = wrong.contains(k) ? 2 : (told.contains(k) ? 3 : 1);
      }
      heard = [for (final w in words.sublist((idx - 6).clamp(0, idx), idx)) w.norm].join(' ');
    }
    final hit = widget.found;
    if (hit != null) _standAt(hit);
    // «الفوري برو»: whether our site lists it yet is asked quietly, and the row in the options follows
    OfflineAsr.I.askMax().then((_) {
      if (mounted) setState(() {});
    });
    for (final k in const ['ctc', 'max', 'pro', 'fc', 'base', 'tiny']) {
      OfflineAsr.I.installed(k).then((v) {
        if (mounted && v) setState(() => _have.add(k));
        // the model that comes with the app is ready: begin, unless the first-time tips are showing
        if (mounted && v && k == 'ctc' && hit == null && _begins && !on && _tour < 0 && _offline && !_gate) _toggle();
      });
    }
    // the strongest model is brought before the first recitation (asked 2027-01-01); then it begins as it would have
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final got = widget.follow || hit != null ? false : await MaxGate.pass(context);
      if (!mounted) return;
      _gate = false;
      if (got) setState(() => _have.add('max'));
      if (hit == null && _begins && !on && _tour < 0 && _offline && _have.contains('ctc')) _toggle();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!on || widget.follow || !mounted || idx >= words.length || _prompting) return;
      // only once he has begun: before that the silence is his own
      if (idx <= _first && _startKey == null) return;
      final quiet = DateTime.now().difference(_lastProg).inSeconds;
      // first the word alone, written; then, if he is still silent, the reciter's voice
      final n = AppSettings.I.tasWordSecs;
      if (n > 0 && quiet >= n && idx != _wordAt && idx != _autoAt) {
        _hint(keepClock: true);
        _wordAt = idx;
        return;
      }
      if (AppSettings.I.tasPrompter && idx != _autoAt && quiet >= AppSettings.I.tasPromptSecs) _prompt(auto: true);
    });
  }

  /// Stands where his voice was found, with the words that told it already read, and goes on hearing him.
  void _standAt(LocHit hit) {
    var e = _wordOf(hit.endG, hit.endPos);
    if (e < 0) e = words.length;
    var s = _wordOf(hit.g, hit.pos);
    if (s < 0 || s > e || !words.any((w) => w.g == hit.g)) s = 0;
    for (var k = 0; k < e; k++) {
      state[words[k].key] = k < s ? 5 : 1;
    }
    idx = e;
    _first = s;
    if (s < words.length) _startKey = words[s].key;
    _begun = true;
    _rebase();
    _have.add(OfflineAsr.I.kind);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_tour >= 0) {
        // he is in the middle of reciting: the first tips are for another time
        setState(() => _tour = -1);
      }
      UserStore.I.setLastPage(page);
      if (idx >= words.length && words.isNotEmpty) {
        on = true;
        _pageDone();
      } else {
        _listen();
      }
    });
  }

  /// [join]: the model comes as the second listener, and the one he recites with stays as he chose it.
  Future<void> _getModel(String k, {bool join = false}) async {
    if (_dl != null) return;
    setState(() {
      _dl = 0;
      _dlKind = k;
    });
    try {
      await OfflineAsr.I.download(k, (p) {
        if (mounted) setState(() => _dl = p);
      });
      if (mounted) {
        setState(() => _have.add(k));
        if (!join) AppSettings.I.tasModel = k;
        toast(context, tr(join ? 'صار نموذجان يسمعانك معًا' : 'صار التسميع يعمل بلا إنترنت'));
      }
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر التحميل، تأكد من الإنترنت وأعد المحاولة (يكمل من حيث توقف)'));
    }
    if (mounted) setState(() => _dl = null);
  }

  @override
  void dispose() {
    _barsT?.cancel();
    Hints.drop('tasmee_modes');
    // left while he was being heard: the sound of the end is heard here too
    final heardTillNow = on && listening && AppSettings.I.tasChime;
    on = false;
    _tick?.cancel();
    _buzz?.cancel();
    _letterT?.cancel();
    _pc.dispose();
    _stt.cancel();
    OfflineAsr.I.tapeDrop();
    OfflineAsr.I.close().then((_) {
      if (heardTillNow) AudioCtl.I.chime('stop');
    });
    super.dispose();
  }

  /// The tip about the two buttons at the head: over the panes at the foot, and after the first-time tips, not with them.
  void _tip() => _telling ? null : Hints.show(context, 'tasmee_modes', tr('زر «أوضاع الحفظ والتسميع» في الأعلى يختار طريقة التسميع، وزر الخيارات بجانبه يضبطها كما تحب.'),
      icon: Sf.tune_rounded, over: 162);

  /// «آية آية»: the same passage (or the ayahs of this page) one ayah at a time, in this page's place.
  void _toVerses() {
    final pa = QuranData.I.pageAyahs[page];
    if (pa.isEmpty && widget.fromG == null) return;
    final a = widget.fromG ?? pa.first, b = widget.toG ?? pa.last;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => VoiceTestScreen(fromG: a, toG: b, pageTabs: true, rangeName: widget.rangeName)));
  }

  void _build() {
    words = [];
    state.clear();
    _said.clear();
    _holds.clear();
    _held = null;
    idx = 0;
    _from = 0;
    _lastLen = 0;
    _baseIdx = 0;
    _baseState = {};
    _junk = 0;
    _peak = 0;
    _seen.clear();
    heard = '';
    peekAll = false;
    _redSeen = 0;
    _fix.reset();
    _buzz?.cancel();
    _stray.clear();
    _leapTried = -1;
    _wpos.clear();
    _wordAt = -1;
    _startKey = null;
    _skipped = 0;
    _first = 0;
    if (!MushafLayout.I.ready) return;
    final q = QuranData.I;
    final lines = MushafLayout.I.pages[page - 1];
    // the place of every word inside its ayah, to pair it with the plain spelling
    final pos = <int, int>{};
    final firstOnPage = <int, int>{};
    for (final l in lines) {
      for (final w in l.words) {
        if (!w.end) firstOnPage.putIfAbsent(w.g, () => 0);
      }
    }
    // words of an ayah that started on the previous page
    for (final g in firstOnPage.keys) {
      if (page > 1) {
        var before = 0;
        for (final l in MushafLayout.I.pages[page - 2]) {
          for (final w in l.words) {
            if (w.g == g && !w.end) before++;
          }
        }
        pos[g] = before;
      } else {
        pos[g] = 0;
      }
    }
    final total = <int, int>{};
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      for (var k = 0; k < l.words.length; k++) {
        final w = l.words[k];
        if (w.end) continue;
        final p = pos[w.g] ?? 0;
        pos[w.g] = p + 1;
        final clean = q.cleanWords(w.g);
        total[w.g] ??= _ayahWordCount(w.g);
        final norm = (clean.length == total[w.g] && p < clean.length) ? clean[p] : normalizeAr(w.t);
        if (widget.toG != null && w.g > widget.toG!) continue; // past the end of the surah or juz
        _wpos['$i:$k'] = p;
        words.add(_W('$i:$k', w.g, norm, w.t));
      }
    }
    // what comes before the start of the surah or juz is not asked for
    if (widget.fromG != null) {
      while (idx < words.length && words[idx].g < widget.fromG!) {
        state[words[idx].key] = 1;
        idx++;
      }
    }
    _first = idx;
  }

  int _ayahWordCount(int g) {
    var n = 0;
    final p = QuranData.I.ayahs[g].page;
    for (final pg in [p - 1, p, p + 1]) {
      if (pg < 1 || pg > 604) continue;
      for (final l in MushafLayout.I.pages[pg - 1]) {
        for (final w in l.words) {
          if (w.g == g && !w.end) n++;
        }
      }
    }
    return n;
  }

  /// A small word before he begins, the first two times and no more, to the new and to whoever has recited here
  /// before: this is the tasmee's first trial version, which model is the strongest now, and that it will grow.
  bool _told = false, _telling = false;
  static const _grows = 'نستمر في تطوير النماذج كلها حتى تكون أقوى وأدقّ وبلا أخطاء إن شاء الله تعالى.';
  Future<void> _firstWord() async {
    final seen = AppSettings.I.numOf('tasWord1', 0);
    if (_told || seen >= 2 || widget.follow || AppSettings.shots || Demo.on) return;
    _told = _telling = true;
    // the tip at the foot waits, so that nothing lies over the window
    Hints.drop('tasmee_modes');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: false,
        child: GlassDialog(
          title: Text(tr('مبروك، التسميع بين يديك')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('هذه النسخة الأولى التجريبية، والتسميع يتطوّر مع الأيام. فقد لا تجد الآن كل ما تريده.'), style: const TextStyle(fontSize: 14.5, height: 1.7)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Pills.green(c).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Pills.green(c).withValues(alpha: 0.45)),
              ),
              child: Row(children: [
                Icon(Sf.check_circle_rounded, size: 20, color: Pills.green(c)),
                const SizedBox(width: 9),
                Expanded(child: Text(tr(_have.contains('max') || OfflineAsr.I.maxThere ? '«الفوري برو» هو الأقوى والموصى به الآن' : '«الفوري» هو الأقوى والموصى به الآن'), style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w800, color: Pills.green(c)))),
              ]),
            ),
            const SizedBox(height: 12),
            Text(tr(_grows), style: const TextStyle(fontSize: 14.5, height: 1.7, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(tr(seen == 0 ? 'يظهر هذا التنبيه مرتين فقط.' : 'هذه آخر مرة يظهر فيها هذا التنبيه.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: softInk(c))),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('موافق')))],
        ),
      ),
    );
    AppSettings.I.setNum('tasWord1', seen + 1);
    _telling = false;
    if (mounted) _tip();
  }

  Future<void> _toggle() async {
    if (_telling) return;
    if (!on) {
      await _firstWord();
      if (!mounted) return;
    }
    if (on) {
      on = false;
      _anchored = false;
      if (_offline) {
        await OfflineAsr.I.pause();
      } else {
        await _stt.stop();
      }
      _saveMistakes();
      if (mounted) setState(() => listening = false);
      if (AppSettings.I.tasChime) AudioCtl.I.chime('stop');
      if (!mounted) return;
      _summary();
      return;
    }
    _begun = false;
    if (_offline) {
      on = true;
      setState(() => err = null);
      if (AppSettings.I.tasChime) await AudioCtl.I.chime('start'); // before the microphone opens, so it is not heard as recitation
      if (!mounted || !on) return;
      _listen();
      return;
    }
    // The phone's own recognizer hears everyday Arabic, not recitation, and stops at every pause:
    // offer the Quran model before falling back to it.
    if (OfflineAsr.supported && !_askedModel && _dl == null) {
      _askedModel = true;
      final pick = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_model ? tr('التسميع بنموذج القرآن أدق') : 'حمّل نموذج القرآن للتسميع المتقن',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text(
                    'التسميع بالإنترنت يستعمل تعرّف الجوال على الكلام العادي: يخطئ في التلاوة ويتوقف عند كل وقفة.\n'
                    'نموذج القرآن مدرَّب على التلاوة، يعمل بلا إنترنت، لا يتوقف عند الوقف، ويدقق التشكيل.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, height: 1.7)),
                const SizedBox(height: 14),
                if (_model)
                  FilledButton(onPressed: () => Navigator.pop(c, 'use'), child: Text(tr('استعمل نموذج القرآن')))
                else ...[
                  FilledButton(onPressed: () => Navigator.pop(c, 'ctc'), child: Text(tr('حمّل النموذج الفوري (19 م.ب)'))),
                ],
                TextButton(onPressed: () => Navigator.pop(c, 'online'), child: Text(tr('أكمل بالإنترنت'))),
              ],
            ),
          ),
        ),
      );
      if (!mounted) return;
      if (pick == 'use') {
        AppSettings.I.tasOffline = true;
        on = true;
        setState(() => err = null);
        _listen();
        return;
      }
      if (pick == 'ctc') {
        AppSettings.I.tasOffline = true;
        _getModel(pick!);
        return;
      }
      if (pick == null) return;
    }
    if (!ready) {
      ready = await _stt.ready(
        onError: (e) {
          if (mounted) setState(() => listening = false);
          _relisten();
        },
        onStatus: (s) {
          if (s == 'done' || s == 'notListening') {
            if (mounted) setState(() => listening = false);
            _relisten();
          }
        },
      );
    }
    // the page may have been left while the microphone was being made ready
    if (!mounted) return;
    if (!ready) {
      setState(() => err = 'التعرّف على الصوت غير متاح هنا. جرّب تطبيق الأندرويد، واسمح له باستخدام الميكروفون.');
      return;
    }
    on = true;
    setState(() => err = null);
    _listen();
  }

  void _relisten() {
    if (!on || !mounted || _prompting) return;
    Future.delayed(const Duration(milliseconds: 350), () {
      if (on && mounted && !_stt.isListening && !_prompting) _listen();
    });
  }

  Future<void> _listen() async {
    on = true;
    _from = 0;
    _lastLen = 0;
    _rebase();
    _lastProg = DateTime.now();
    if (mounted) setState(() => listening = true);
    if (_offline) {
      // his voice is kept on the phone for the page of the result (never where he only follows the page)
      if (!widget.follow && !OfflineAsr.I.taping) {
        OfflineAsr.I.tapeBegin();
        _sAt.clear();
      }
      if (!widget.follow && idx < words.length) _sAt.putIfAbsent(words[idx].g, () => OfflineAsr.I.tapeMs);
      heard = '';
      _done = '';
      void hear(String t, bool fin, bool faint) {
        if (!mounted || !on) return;
        // no voice in it: a whisper counts when its words are the very words expected; the room's own sound
        // never does, and nothing of it is shown
        if (faint && (widget.follow || !whisperFits(words, [for (final w in t.split(' ')) if (normalizeAr(w).isNotEmpty) normalizeAr(w)], idx))) {
          if (heard != _done) setState(() => heard = _done);
          return;
        }
        heard = '$_done $t'.trim();
        if (fin) _done = heard;
        _quiet = !fin;
        final raw = heard.split(' ').where((w) => normalizeAr(w).isNotEmpty).toList();
        // what the second listener wrote of the stretch that has just ended, and its sound
        _second = fin ? OfflineAsr.I.second : null;
        _pcm = fin ? OfflineAsr.I.pcm : null;
        final b = idx, wasPage = page;
        _consume(raw.map(normalizeAr).toList(), raw);
        _markAt(b, wasPage);
        _second = null;
        _pcm = null;
        _quiet = false;
      }

      if (OfflineAsr.I.running) {
        // the microphone is already open: go on with the new page
        OfflineAsr.I.handTo(hear);
        return;
      }
      _leadKey = idx < words.length ? words[idx].key : null;
      await OfflineAsr.I.use(_kind);
      var e = await OfflineAsr.I.start(hear);
      if (e != null && _kind == 'max' && _have.contains('ctc')) {
        // the stronger model did not open on this phone: the one inside the app hears him, and stays his model
        AppSettings.I.tasModel = 'ctc';
        await OfflineAsr.I.use('ctc');
        e = await OfflineAsr.I.start(hear);
      }
      if (e != null && mounted) {
        on = false;
        setState(() {
          err = e;
          listening = false;
        });
      }
      return;
    }
    _leadKey = idx < words.length ? words[idx].key : null;
    try {
      await _stt.listen(
        onResult: (r) {
          if (!mounted) return;
          heard = r.recognizedWords;
          _consume(normalizeAr(heard).split(' ').where((w) => w.isNotEmpty).toList());
        },
        localeId: 'ar_SA',
        listenFor: const Duration(minutes: 5),
        pauseFor: const Duration(seconds: 6),
      );
    } catch (_) {
      if (mounted) setState(() => listening = false);
    }
  }

  /// Follows the recitation. The whole transcript of this listening session is matched
  /// again on every result, so a word the engine corrects later is corrected here too.
  /// A tap on a word that carries a mark says what the mark is: how the word is written, and what
  /// was heard in its place. Any other word is the page: a touch shows the bars or hides them.
  void _wordTap(String key) {
    final v = state[key] ?? 0;
    if (v != 2 && v != 3 && v != 4 && v != 6) {
      _flipBars();
      return;
    }
    final w = words.where((x) => x.key == key).firstOrNull;
    if (w == null) return;
    HapticFeedback.selectionClick();
    final said = (_said[key] ?? '').trim();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: MistakeBody(
          title: switch (v) {
            2 => tr('كلمة لم تُقرأ كما هي'),
            4 => tr('قُرئت بتشكيل مختلف'),
            3 => tr('كلمة لُقِّنتَها'),
            _ => tr('من آية تجاوزتَها'),
          },
          right: w.text,
          heard: v == 2 || v == 4 ? (said.isEmpty ? tr('لم تُسمع هذه الكلمة') : said) : null,
          onClose: () => Navigator.pop(c),
        ),
      ),
    );
  }

  String? _second;
  Uint8List? _pcm;

  void _consume(List<String> heardWords, [List<String>? raw]) {
    if (heardWords.length < _from) {
      // the engine started a new transcript
      _fix.restart();
      _from = 0;
      _rebase();
    }
    _lastLen = heardWords.length;
    // what has settled is not matched again: the next words are followed from here
    final settle = !_quiet && (raw != null || heardWords.length - _from > 30);
    if (!widget.follow && idx < words.length && heardWords.length > _from) {
      final fresh = idx == _first && _startKey == null;
      if (fresh) {
        // he may begin at any ayah of the page: what is above it is not asked for
        final p = findStart(words, heardWords.sublist(_from), idx, minLetters: settle ? 8 : 14);
        if (p != null) {
          for (var k = idx; k < p; k++) {
            state[words[k].key] = 5;
          }
          idx = p;
          _startKey = words[p].key;
          _leadKey = _startKey;
          _begun = true;
          _lastProg = DateTime.now();
          _rebase();
        }
      } else if (settle && _jumped && !_holding) {
        // after he began, going on from a later ayah leaves the ayahs in between unread: a mistake
        final p = findStart(words, heardWords.sublist(_from), idx, need: 0.8, minLetters: 10);
        if (p != null) {
          final gs = <int>{};
          for (var k = idx; k < p; k++) {
            state[words[k].key] = 6;
            gs.add(words[k].g);
          }
          _skipped += gs.length;
          idx = p;
          _jumped = false;
          _lastProg = DateTime.now();
          if (AppSettings.I.tasVibrate) HapticFeedback.heavyImpact();
          _rebase();
        }
      }
    }
    if (DateTime.now().difference(_junkAt).inSeconds > 12) _junk = _peak = 0;
    // the isti'adha and the basmala said before going on (a new surah in the middle of the page)
    // are not laid on the page: the ayah after them is followed at once
    final open = idx < words.length && words[idx].norm != 'بسم' && words[idx].norm != 'اعوذ' ? openerLen(heardWords, _from) : 0;
    var out = matchRecitation(
      words: words,
      heard: heardWords,
      raw: raw,
      from: _from + open,
      baseIdx: _baseIdx,
      baseState: _baseState,
      quiet: _quiet,
      strict: AppSettings.I.tasStrict,
      tashkeel: AppSettings.I.tasTashkeel && !widget.follow,
      junk: settle && _peak > _junk ? _peak : _junk,
      seen: _seen,
      fresh: !_begun && !widget.follow,
      lead: _leadKey,
    );
    final two = _second;
    if (settle && !widget.follow && two != null && two.trim().isNotEmpty) {
      final r2 = two.split(' ').where((w) => normalizeAr(w).isNotEmpty).toList();
      final h2 = r2.map(normalizeAr).toList();
      out = secondOpinion(
          out,
          matchRecitation(
            words: words,
            heard: h2,
            raw: r2,
            from: open == 0 ? 0 : openerLen(h2, 0),
            baseIdx: _baseIdx,
            baseState: _baseState,
            strict: AppSettings.I.tasStrict,
            tashkeel: AppSettings.I.tasTashkeel,
            junk: _peak > _junk ? _peak : _junk,
            seen: _seen,
            fresh: !_begun,
            lead: _leadKey,
          ),
          _baseIdx,
          words);
    }
    final i = out.idx;
    final st = out.state;
    if (out.said.isNotEmpty) _said.addAll(out.said);
    if (settle && i <= idx && AppSettings.I.tasPrompter && !widget.follow && idx < words.length) {
      // «تبيان» or «اقرأ» said alone asks the prompter for the ayah at once
      final said = heardWords.sublist(_from);
      if (said.isNotEmpty && said.length <= 2 && said.any((w) => (sameWord(w, 'تبيان') || sameWord(w, 'اقرا')) && !sameWord(w, words[idx].norm))) {
        _from = heardWords.length;
        _rebase();
        _prompt();
        return;
      }
    }
    if (settle && !widget.follow && i <= idx && idx >= 2 && idx < words.length && heardWords.length - _from >= 2) {
      // no progress on a settled stretch: did he go on with a look-alike ayah?
      final to = Mutashabih.I.find(
        g: words[idx].g,
        before1: words[idx - 2].norm,
        before2: words[idx - 1].norm,
        expected: [for (var k = idx; k < words.length && k < idx + 8; k++) words[k].norm],
        heard: heardWords.sublist(_from),
      );
      if (to != null && to != words[idx].g) {
        _slips[words[idx].g] = to;
        if (_slipTo != to) {
          if (AppSettings.I.tasVibrate) HapticFeedback.mediumImpact();
          setState(() => _slipTo = to);
        }
      }
    }
    if (settle) {
      if (_jumped != out.jumped) {
        _jumped = out.jumped;
        if (_jumped && !widget.follow && AppSettings.I.tasVibrate) HapticFeedback.mediumImpact();
        setState(() {});
      }
      if (out.junk > _junk) _junkAt = DateTime.now();
      _junk = out.junk;
      _peak = 0;
    } else if (i == _baseIdx) {
      if (out.junk > _peak) _peak = out.junk;
    } else if (i >= idx) {
      st.forEach((k, v) {
        if (v == 1) _seen[k] = (_seen[k] ?? 0) + 1;
      });
    }
    // what he says lands nowhere on this page: is it another place of the Quran? Looked for as
    // the words come, without waiting for him to pause: after his first three or four words when
    // he has only just begun here; later, only when nothing has fitted for some seconds.
    // Only another page is opened this way.
    final early = idx - _first <= 3;
    final stuck = DateTime.now().difference(_lastProg).inSeconds >= 5;
    final least = early ? 3 : 5;
    if (!settle && i <= idx && idx < words.length && (early || stuck) && heardWords.length - _from >= least && heardWords.length != _leapTried) {
      _leapTried = heardWords.length;
      if (_leap(heardWords.length, said: [..._stray, ...heardWords.sublist(_from)], least: least, otherPage: true)) return;
    }
    if (settle && heardWords.length > _from) {
      if (i > idx) {
        _stray.clear();
      } else {
        _stray.addAll(heardWords.sublist(_from));
        if (_stray.length > 24) _stray.removeRange(0, _stray.length - 24);
        if (_leap(heardWords.length)) return;
      }
    }
    if (i < idx) {
      // never step back
      if (settle) {
        _from = heardWords.length;
        _rebase();
      }
      return;
    }
    if (i > idx) {
      _lastProg = DateTime.now();
      _begun = true;
      _jumped = false;
      _slipTo = null;
    }
    idx = i;
    if (!widget.follow && idx - _first > 3) _anchored = true;
    state
      ..clear()
      ..addAll(st);
    if (!widget.follow && AppSettings.I.tasSelfFix) _fix.apply(words, state, heardWords, idx);
    if (_holding && settle) {
      _held = null;
      // the first word of this stretch read wrong: the following goes back to it and waits there
      for (var k = _baseIdx; k < idx; k++) {
        final key = words[k].key;
        if (state[key] != 2 || (_holds[key] ?? 0) >= 3) continue;
        _holds[key] = (_holds[key] ?? 0) + 1;
        for (var j = k + 1; j < idx; j++) {
          state.remove(words[j].key);
        }
        idx = k;
        _held = key;
        break;
      }
    }
    final snd = _pcm;
    if (settle && snd != null && !widget.follow) {
      // the words that went wrong in this very stretch: its sound is kept with their ayah
      for (var k = (_baseIdx - 14).clamp(0, idx); k < idx; k++) {
        final v = state[words[k].key];
        if ((v == 2 || v == 4) && _baseState[words[k].key] != v) _wrongAt[words[k].g] = snd;
      }
    }
    final red = state.values.where((v) => v == 2).length;
    if (!_quiet) {
      // the phone shakes only for a mistake that stays: he is given a moment to mend it himself
      if (red > _redSeen && !widget.follow && AppSettings.I.tasVibrate) {
        _buzz?.cancel();
        final was = _redSeen;
        _buzz = Timer(const Duration(milliseconds: 1800), () {
          if (!mounted) return;
          if (state.values.where((v) => v == 2).length > was) HapticFeedback.heavyImpact();
        });
      }
      _redSeen = red;
    }
    if (settle) {
      _from = heardWords.length;
      _rebase();
    }
    setState(() {});
    // while a word of the last stretch is still wrong the page is not closed before that settles
    final open2 = _holding && !settle && [for (var k = _baseIdx; k < idx; k++) words[k].key].any((k) => state[k] == 2 && (_holds[k] ?? 0) < 3);
    if (idx >= words.length && words.isNotEmpty && !open2) _pageDone();
  }

  void _rebase() {
    _baseIdx = idx;
    _baseState = Map<String, int>.of(state);
  }

  /// The word of the open page that is the [pos]-th of the ayah [g], or -1.
  int _wordOf(int g, int pos) {
    for (var k = 0; k < words.length; k++) {
      if (words[k].g == g && (_wpos[words[k].key] ?? 0) >= pos) return k;
      if (words[k].g > g) return k;
    }
    return -1;
  }

  /// He is reciting from another place of the Quran: when the words he said lately fit one
  /// place alone, the page moves there and the following goes on from it. True when it moved.
  bool _leap(int heardLen, {List<String>? said, int least = 4, bool otherPage = false}) {
    if (!AppSettings.I.tasLeap || widget.toG != null || widget.fromG != null || _prompting) return false;
    // once he has begun reciting a place he stays in it until he stops: another page is never opened
    // under him (reading along is different: there the page follows him wherever he reads)
    final stay = !widget.follow && _anchored;
    if (stay && otherPage) return false;
    final sd = said ?? _stray;
    if (sd.length < least || idx >= words.length) return false;
    final q = QuranData.I;
    final loc = _loc ??= QuranLocator([for (var g = 0; g < q.ayahs.length; g++) q.cleanWords(g)]);
    final hit = loc.find(sd, minWords: least);
    if (hit == null) return false;
    final here = q.ayahs[hit.g].page == page && q.ayahs[hit.endG].page == page;
    if (otherPage && here) return false;
    // his own place explains the words as well: he repeated, or the engine garbled them
    final tail = sd.sublist(sd.length - (hit.n < sd.length ? hit.n : sd.length));
    for (var off = idx - tail.length - 2; off <= idx + 3; off++) {
      var m = 0;
      for (var k = 0; k < tail.length; k++) {
        final x = off + k;
        if (x >= 0 && x < words.length && sameWord(tail[k], words[x].norm)) m++;
      }
      if (m / tail.length >= 0.6) return false;
    }
    // the open page before any other: it is the page he opened, so the likelier place he means. When
    // the same words stand anywhere on it they are not taken for another page; where he began on this
    // page is found by the page's own search
    if (!here) {
      for (var off = 0; off + tail.length <= words.length; off++) {
        var m = 0;
        for (var k = 0; k < tail.length; k++) {
          if (sameWord(tail[k], words[off + k].norm)) m++;
        }
        if (m / tail.length >= 0.75) return false;
      }
    }
    final e0 = _wordOf(hit.endG, hit.endPos);
    if (e0 >= 0 && words[e0].g == hit.endG) {
      // another place of this same page
      final e = e0;
      var s = _wordOf(hit.g, hit.pos);
      if (s < 0 || s > e) s = 0;
      if (e == idx) return false;
      if (e < idx && !widget.follow) return false; // going back while reciting from memory: he is repeating
      if (e > idx && !widget.follow) {
        final gs = <int>{};
        for (var k = idx; k < s; k++) {
          state[words[k].key] = 6;
          gs.add(words[k].g);
        }
        _skipped += gs.length;
      }
      for (var k = s < idx && !widget.follow ? idx : s; k < e; k++) {
        state[words[k].key] = 1;
      }
      idx = e;
    } else {
      if (stay) return false;
      // another page: what was recited here is kept, then the page of his recitation opens
      if (!widget.follow && idx > _first) {
        _saveMistakes();
        _bank();
      }
      var p = q.ayahs[hit.endG].page;
      page = p;
      _build();
      var e = _wordOf(hit.endG, hit.endPos);
      if ((e < 0 || words[e].g != hit.endG) && p < 604 && q.ayahs[hit.endG].page == p && hit.endPos > 0) {
        // the ayah goes on over the page, and he is past its turn
        final was = e;
        page = p + 1;
        _build();
        e = _wordOf(hit.endG, hit.endPos);
        if (e < 0) {
          page = p;
          _build();
          e = was;
        }
      }
      if (e < 0) e = 0;
      var s = _wordOf(hit.g, hit.pos);
      if (s < 0 || s > e || !{for (final w in words) w.g}.contains(hit.g)) s = 0;
      for (var k = 0; k < e; k++) {
        state[words[k].key] = k < s ? (widget.follow ? 0 : 5) : 1;
      }
      if (widget.follow) state.removeWhere((k, v) => v == 0);
      idx = e;
      if (idx < words.length) _startKey = words[s].key;
      UserStore.I.setLastPage(page);
      final ay = q.ayahs[hit.endG];
      toast(context, 'انتقلتُ إلى موضع قراءتك: سورة ${surahName(ay.s)} • صفحة ${ar(page)}');
      _kept.remove(page);
      _bring();
    }
    _stray.clear();
    _jumped = false;
    _slipTo = null;
    _junk = _peak = 0;
    _lastProg = DateTime.now();
    _from = heardLen;
    _lastLen = heardLen;
    _rebase();
    setState(() {});
    if (idx >= words.length && words.isNotEmpty) _pageDone();
    return true;
  }

  /// The prompter: the chosen reciter reads the ayah he stopped at; it is counted as reminded.
  Future<void> _prompt({bool auto = false}) async {
    if (_prompting || idx >= words.length || widget.follow) return;
    final g = words[idx].g;
    final r = Reciters.I.byId(AppSettings.I.tasPromptReciter) ?? Reciters.I.perAyah.first;
    setState(() => _prompting = true);
    await _stt.cancel();
    if (_offline) await OfflineAsr.I.pause(); // the microphone must not hear the reciter
    final ok = await AudioCtl.I.promptAyah(r, g);
    await AudioCtl.I.stop();
    if (!mounted) return;
    _prompting = false;
    if (!ok) {
      toast(context, tr('تعذّر تشغيل صوت القارئ، تأكد من الإنترنت'));
    } else {
      while (idx < words.length && words[idx].g == g) {
        state[words[idx].key] = 3;
        idx++;
      }
    }
    _lastProg = DateTime.now();
    _junk = _peak = 0;
    // it reads one ayah by itself, then waits for him: it must not walk through the page alone
    _autoAt = auto ? idx : -1;
    _rebase();
    setState(() {});
    if (idx >= words.length) {
      _pageDone();
    } else if (on) {
      _listen();
    }
  }

  /// A side action: icon above its name, in a soft tile.
  Widget _tile(IconData icon, String label, Color c, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: 54,
          height: 52,
          decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: isDark(context) ? Colors.white : const Color(0xFF1C1810), fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  void _pickPrompter() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Center(child: Text(tr('صوت الملقّن'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
            for (final r in Reciters.I.perAyah)
              ListTile(
                dense: true,
                title: Text(r.name),
                trailing: r.id == AppSettings.I.tasPromptReciter ? const Icon(Sf.check_rounded, color: kGoldDeep) : null,
                onTap: () {
                  AppSettings.I.tasPromptReciter = r.id;
                  Navigator.pop(c);
                  setState(() {});
                },
              ),
          ],
        ),
      ),
    );
  }

  void _hint({bool keepClock = false}) {
    if (idx >= words.length) return;
    setState(() {
      state[words[idx].key] = 3;
      idx++;
    });
    if (!keepClock) _lastProg = DateTime.now();
    _from = _lastLen;
    _rebase();
    if (idx >= words.length) _pageDone();
  }

  /// «أول حرف»: the letter the next word begins with, and no more of it. It is not counted against him.
  void _firstLetter() {
    if (idx >= words.length) return;
    final w = words[idx].text;
    final m = RegExp('[\u0621-\u064A\u0671]').firstMatch(w);
    if (m == null) return _hint();
    _letterT?.cancel();
    setState(() => _letter = m[0] == 'ٱ' ? 'ا' : m[0]);
    _lastProg = DateTime.now();
    _letterT = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _letter = null);
    });
  }

  /// «تخطَّ الآية»: what is left of the ayah he is at is left, coloured as jumped over, and he goes on from the next.
  void _skipAyah() {
    if (idx >= words.length) return;
    final g = words[idx].g;
    HapticFeedback.selectionClick();
    setState(() {
      while (idx < words.length && words[idx].g == g) {
        state[words[idx].key] = 6;
        idx++;
      }
      _skipped++;
      _held = null;
      _jumped = false;
    });
    _lastProg = DateTime.now();
    _from = _lastLen;
    _junk = _peak = 0;
    _rebase();
    if (idx >= words.length) _pageDone();
  }

  /// «تخطَّها»: stopped at a word he cannot bring, he is shown it and goes on.
  void _passHeld() {
    final key = _held;
    setState(() => _held = null);
    if (key != null && idx < words.length && words[idx].key == key) _hint();
  }

  void _saveMistakes() {
    if (widget.follow) return;
    final by = <int, List<String>>{};
    final kinds = <int, int>{};
    for (final w in words) {
      final st = state[w.key];
      if (st == 2 || st == 3 || st == 4 || st == 6) {
        (by[w.g] ??= []).add(w.norm);
        kinds[w.g] = (kinds[w.g] ?? 0) | (st == 2 ? 1 : (st == 3 ? 2 : (st == 4 ? 4 : 8)));
      }
    }
    for (final g in _slips.keys) {
      if (!_slipsTold.add(g)) continue; // counted once in a sitting, not again with every page after it
      by[g] ??= [];
      kinds[g] = (kinds[g] ?? 0) | 16;
    }
    by.forEach((g, l) => UserStore.I.addMistake(g, l, kinds: kinds[g] ?? 0));
    for (final e in _wrongAt.entries) {
      if (by.containsKey(e.key)) MistakeClips.I.keep(e.key, e.value);
    }
    _wrongAt.clear();
  }

  void _pageDone() {
    if (widget.follow) {
      UserStore.I.setLastPage(page);
      if (page >= 604) return;
      _go(1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listen();
      });
      return;
    }
    final wrong = state.values.where((v) => v == 2 || v == 3 || v == 4 || v == 6).length;
    _saveMistakes();
    _bank();
    // a page said mostly right counts in the round of review of «حفظي»
    if (words.where((w) => state[w.key] == 1 || state[w.key] == 4).length * 2 >= words.length) HifzStore.I.reviewed(page);
    UserStore.I.setPageStatus(page, wrong == 0 ? 1 : (wrong <= 3 ? 2 : 3));
    UserStore.I.logTasmee(wrong);
    _rangeWrong += wrong;
    if (wrong == 0) SystemSound.play(SystemSoundType.click);
    if (widget.toG != null) {
      final more = page < 604 && QuranData.I.pageAyahs[page + 1].isNotEmpty && QuranData.I.pageAyahs[page + 1].first <= widget.toG!;
      if (more) {
        _go(1);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _listen();
        });
        return;
      }
      _stopAll();
      _summary(done: true);
      return;
    }
    if (_nextByItself && on && page < 604) {
      if (AppSettings.I.tasNextSecs > 0) {
        // the next page opens under the summary and is listened to at once, so that no word of it is lost while the
        // summary is before him; the summary goes by itself when its time is over and he has gone on reciting
        final was = page;
        _go(1);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _listen();
          _summary(done: true, onward: was);
        });
        return;
      }
      toast(context, wrong == 0 ? 'أحسنت! أتممت الصفحة بلا أخطاء' : 'أتممت الصفحة • ${ar(wrong)} كلمة تحتاج مراجعة');
      _go(1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listen();
      });
      return;
    }
    _stopAll();
    _summary(done: true);
  }

  BuildContext? _sumCtx; // the summary that stands open now

  bool get _nextByItself => AppSettings.I.tasAutoNext && !widget.onePage;

  /// The microphone closes, with what waits on it, and nothing else changes.
  Future<void> _hush() async {
    if (!on) return;
    on = false;
    _anchored = false;
    if (_offline) {
      await OfflineAsr.I.pause();
    } else {
      await _stt.stop();
    }
    if (mounted) setState(() => listening = false);
  }

  /// Adds the page as it stands to the session's totals (once: the page is left right after).
  void _bank() {
    _sPages++;
    // the Umrah contest: a day in which half a page or more was said right from memory, and a day in
    // which ten pages were said so one after another
    if (!widget.follow && words.isNotEmpty) {
      if (words.where((w) => state[w.key] == 1).length * 2 >= words.length) {
        UmrahPts.earn(recited: true);
        if (++_goodRun >= 10) UmrahPts.earn(tenInRow: true);
      } else {
        _goodRun = 0;
      }
    }
    for (final w in words) {
      final st = state[w.key];
      if (st == 1) _sOk++;
      if (st == 2) _sRed++;
      if (st == 3) _sHint++;
      if (st == 4) _sTk++;
      if (st == 6) _sSkip++;
      if (st == 2 || st == 3 || st == 4 || st == 6) (_sWords[w.g] ??= []).add(w.text);
      if (st != 5 && (widget.fromG == null || w.g >= widget.fromG!)) _sAll.add((w.g, w.text, st ?? 0));
    }
  }

  /// What happened in this session: how much was right, what went wrong and where.
  ///
  /// [onward]: the page he has just finished, while the next one is already open and heard under the summary.
  void _summary({bool done = false, int? onward}) {
    if (widget.follow || !mounted) return;
    // one summary at a time: one left open from the page before goes before the next comes
    final open = _sumCtx;
    if (open != null && open.mounted) Navigator.of(open).pop();
    _sumCtx = null;
    _foldKept();
    var ok = _sOk, red = _sRed, hint = _sHint, tk = _sTk, skip = _sSkip;
    final by = <int, List<String>>{for (final e in _sWords.entries) e.key: List.of(e.value)};
    final said = List<(int, String, int)>.of(_sAll);
    var mid = false; // he stopped in the middle of a page
    if (!done) {
      // the page he stopped in the middle of
      for (final w in words) {
        final st = state[w.key];
        if (widget.fromG != null && w.g < widget.fromG!) continue;
        if (st != 5) said.add((w.g, w.text, st ?? 0));
        if (st != null && st != 5) mid = true;
        if (st == 1) ok++;
        if (st == 2) red++;
        if (st == 3) hint++;
        if (st == 4) tk++;
        if (st == 6) skip++;
        if (st == 2 || st == 3 || st == 4 || st == 6) (by[w.g] ??= []).add(w.text);
      }
    }
    final all = ok + red + hint + tk + skip;
    TasmeeScreen.lastResult = (ok, all - ok, DateTime.now().millisecondsSinceEpoch);
    TasmeeScreen.lastWords = words.length;
    TasmeeScreen.lastDone = done;
    if (all >= 3) UseTime.I.recited();
    // a few words are not a recitation to be judged: no verdict and no percentage on them (asked 2027-01-01)
    if (all < 3 || (!done && all < 8)) return;
    final pct = (100 * ok / all).round();
    final q = QuranData.I;
    final mins = DateTime.now().difference(_began).inMinutes;
    final pages = _sPages, slips = Map<int, int>.of(_slips);
    final at = Map<int, int>.of(_sAt);
    // his recitation as a file to hear, taken before the session is let go of
    final tape = onward == null && !_resOpen ? OfflineAsr.I.tapeSnap() : Future<(String, int)?>.value(null);
    // what comes next is a new session, unless he is going on: then it is the same one, and its last summary has it all
    if (done && onward == null) _newSession();
    if (onward == null) {
      // a page of its own, not a sheet over the mushaf (asked 2027-01-01)
      if (_resOpen) return;
      _resOpen = true;
      final next = done && widget.toG == null && page < 604;
      Navigator.of(context)
          .push<String>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => TasResultPage(TasResult(
          title: widget.rangeName ?? '${tr('صفحة')} ${ar(page)}',
          pages: pages,
          mins: mins,
          done: done || !mid,
          said: said,
          slips: slips,
          at: at,
          tape: tape,
          next: next,
        )),
      ))
          .then((v) {
        _resOpen = false;
        if (!mounted) return;
        if (v == 'again') {
          _newSession();
          setState(_build);
        } else if (v == 'next' && next) {
          _go(1);
        } else if (v == 'review') {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemorizeScreen(tab: 2)));
        } else if (v == 'fix' && by.isNotEmpty) {
          final gs = by.keys.toList()..sort();
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => TasmeeScreen(page: q.ayahs[gs.first].page, fromG: gs.first, toG: gs.last, rangeName: tr('مواضع الخطأ'), autoStart: true)));
        } else if (done && pct >= 90) {
          // a recitation finished well, once he has read its count and closed it
          RateAsk.joy();
        }
      });
      return;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF1B1B1D);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) {
        _sumCtx = c;
        Widget tile(String n, String label, Color color, IconData icon) => Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Column(children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(height: 4),
                  Text(n, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
                  Text(label, style: TextStyle(fontSize: 11.5, color: ink.withValues(alpha: 0.75))),
                ]),
              ),
            );
        Widget head(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Row(children: [
                Container(width: 4, height: 18, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
            );
        final again = {for (final m in UserStore.I.mistakes) m.g: m.count};
        final verdict = pct >= 98
            ? 'حفظ متقن'
            : pct >= 90
            ? 'حفظ جيد يحتاج تثبيتًا'
            : pct >= 75
            ? 'يحتاج مراجعة'
            : 'يحتاج إعادة حفظ';
        final vColor = pct >= 98 ? kEmerald : (pct >= 90 ? kGoldDeep : (pct >= 75 ? Colors.orange.shade800 : Colors.red.shade700));
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.88),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 10),
              children: [
                Center(child: Text(tr('ملخص التسميع'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink))),
                Center(
                  child: Text(
                    '${widget.rangeName ?? 'صفحة ${ar(onward ?? page)}'}${pages > 1 ? ' • ${ar(pages)} صفحات' : ''}${mins > 0 ? ' • ${ar(mins)} دقيقة' : ''}',
                    style: const TextStyle(fontSize: 12.5, color: kGoldDeep),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox(
                          width: 72,
                          height: 72,
                          child: CircularProgressIndicator(value: pct / 100, strokeWidth: 7, color: vColor, backgroundColor: vColor.withValues(alpha: 0.15)),
                        ),
                        Text('${ar(pct)}٪', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: vColor)),
                      ]),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(verdict, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: vColor)),
                        const SizedBox(height: 4),
                        Text('قرأت ${ar(all)} كلمة، منها ${ar(ok)} صحيحة${done ? '' : ' • لم تُكمل الصفحة'}', style: TextStyle(fontSize: 13, color: ink.withValues(alpha: 0.8))),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                // three results, each by itself: what he remembers, how he says it, and how freely
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    for (final t in [
                      ('الحفظ', 100 - ((red + skip) * 100 / all).ceil(), const Color(0xFF6A4BC4)),
                      ('التشكيل', 100 - (tk * 100 / math.max(1, ok + tk)).ceil(), Colors.blue.shade700),
                      ('بلا تذكير', 100 - (hint * 100 / all).ceil(), Colors.orange.shade800),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(tr(t.$1), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.75))))),
                              const SizedBox(width: 4),
                              Text('${ar(t.$2.clamp(0, 100))}٪', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: t.$3)),
                            ]),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(value: t.$2.clamp(0, 100) / 100, minHeight: 5, color: t.$3, backgroundColor: t.$3.withValues(alpha: 0.15)),
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    tile(ar(red), 'ترك أو تبديل', Colors.red.shade700, Sf.close_rounded),
                    tile(ar(skip), 'تخطٍّ', const Color(0xFF6A4BC4), Sf.redo_rounded),
                    tile(ar(hint), 'تذكير', Colors.orange.shade800, Sf.lightbulb_outline_rounded),
                    tile(ar(tk), 'تشكيل', Colors.blue.shade700, Sf.text_fields_rounded),
                    tile(ar(slips.length), 'متشابه', Colors.teal.shade700, Sf.compare_arrows_rounded),
                  ]),
                ),
                if (by.isNotEmpty) ...[
                  head('مواضع الخطأ'),
                  // one tight line for each ayah: its number, then the words
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: ink.withValues(alpha: 0.12))),
                    child: Column(children: [
                      for (final (n, g) in (by.keys.toList()..sort()).indexed)
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 3, 10, 3),
                          decoration: BoxDecoration(border: n == 0 ? null : Border(top: BorderSide(color: ink.withValues(alpha: 0.08)))),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              margin: const EdgeInsets.only(top: 7, left: 8),
                              constraints: const BoxConstraints(minWidth: 30),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(color: kGold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
                              child: Text(ar(q.ayahs[g].a), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: kGoldDeep, fontWeight: FontWeight.w800)),
                            ),
                            Expanded(
                              child: by[g]!.length >= 4 && by[g]!.length >= q.cleanWords(g).length
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 6, bottom: 5),
                                      child: Text('الآية كلها (${ar(by[g]!.length)} كلمات)', style: TextStyle(fontSize: 13, color: Colors.red.shade700, fontWeight: FontWeight.w700)),
                                    )
                                  : Text(by[g]!.join('  '), style: TextStyle(fontFamily: MushafLayout.I.textFamily, fontSize: 17, height: 1.7, color: Colors.red.shade700)),
                            ),
                            // a place he has slipped at before: it needs more than one look
                            if ((again[g] ?? 0) >= 2)
                              Container(
                                margin: const EdgeInsets.only(top: 7, right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
                                child: Text('تكرّر ${ar(again[g]!)}', style: TextStyle(fontSize: 11, color: Colors.orange.shade900, fontWeight: FontWeight.w800)),
                              ),
                          ]),
                          // his own voice at it, and the ayah by the reciter to compare with (the microphone is closed then)
                          if (onward == null)
                            ListenableBuilder(
                              listenable: MistakeClips.I,
                              builder: (context, _) => !MistakeClips.I.has(g)
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(children: [
                                        Expanded(child: ClipBar(g)),
                                        IconButton(
                                            tooltip: tr('استمع للآية'),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () => hearAyah(context, g),
                                            icon: Icon(Sf.volume_up_rounded, size: 21, color: brownOf(context))),
                                      ]),
                                    ),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                ],
                if (slips.isNotEmpty) ...[
                  head('انتقال إلى متشابه'),
                  for (final e in slips.entries)
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.purple.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.purple.withValues(alpha: 0.25)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('موضعك: ${q.ayahs[e.key].ref}', style: const TextStyle(fontSize: 12, color: kGoldDeep, fontWeight: FontWeight.w700)),
                        Text(q.ayahs[e.key].text, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 19, height: 1.9, color: ink)),
                        const Divider(height: 14),
                        Text('ذهبت إلى: ${q.ayahs[e.value].ref}', style: TextStyle(fontSize: 12, color: Colors.purple.shade600, fontWeight: FontWeight.w700)),
                        Text(q.ayahs[e.value].text, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 19, height: 1.9, color: ink)),
                      ]),
                    ),
                ],
                if (by.isEmpty && slips.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Text(tr('لم يُسجَّل خطأ في هذا التسميع. بارك الله في حفظك.'), textAlign: TextAlign.center, style: TextStyle(color: kEmerald, fontWeight: FontWeight.w700)),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Text(tr('الحكم آلي وقد يخطئ، فراجع ما لوّنه التطبيق قبل أن تعتمد عليه.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Colors.grey)),
                ),
              ],
            ),
              ),
                if (by.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(c);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemorizeScreen(tab: 2)));
                    },
                    icon: const Icon(Sf.rule_rounded, size: 19),
                    label: Text(tr('راجع أخطائي الآن'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                if (onward != null)
                  _Onward(
                    secs: AppSettings.I.tasNextSecs,
                    // two words of the next page heard right (or he went to another place himself): he is going on
                    going: () => mounted && on && (page != onward + 1 || state.values.where((v) => v == 1).length >= 2),
                    leave: () {
                      if (c.mounted) Navigator.pop(c);
                    },
                    // a minute with nothing recited: the microphone is not left open, and the summary stays
                    quiet: _hush,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)),
                        onPressed: () {
                          Navigator.pop(c);
                          // the page may have gone while its summary stood open over another (seen on 2026.12.100)
                          if (!mounted) return;
                          _newSession();
                          if (onward != null) {
                            // the next page was already open under this one: back to the page he asked for
                            _hush();
                            _go(onward - page);
                            _kept.clear();
                            return;
                          }
                          setState(_build);
                        },
                        icon: const Icon(Sf.restart_alt_rounded, size: 20),
                        label: Text(tr('أعد الصفحة')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)),
                        onPressed: () {
                          Navigator.pop(c);
                          if (done && widget.toG == null && onward == null) _go(1);
                        },
                        icon: Icon(done && widget.toG == null ? Sf.chevron_left_rounded : Sf.check_rounded, size: 20),
                        label: Text(done && widget.toG == null ? tr('الصفحة التالية') : 'تم'),
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
        );
      },
    ).then((_) {
      if (_sumCtx?.mounted != true) _sumCtx = null;
      // a recitation finished well, once he has read its count and closed it (and never while he is still reciting)
      if (done && pct >= 90 && onward == null) RateAsk.joy();
    });
  }

  Widget _dlRow(Color green) => _dl != null
      ? Column(
          children: [
            Text('تحميل النموذج ${_mName(_dlKind ?? 'ctc')} ${ar((_dl! * 100).round())}٪', style: TextStyle(fontSize: 12, color: green)),
            const SizedBox(height: 4),
            LinearProgressIndicator(value: _dl, minHeight: 4, color: green),
          ],
        )
      : TextButton.icon(
          onPressed: () => _getModel('ctc'),
          icon: Icon(Sf.download_for_offline_rounded, size: 18, color: green),
          label: Text(tr('حمّل نموذج القرآن للتسميع بلا إنترنت (19 م.ب)'), style: TextStyle(color: green, fontSize: 12.5)),
        );

  Future<void> _stopAll() async {
    on = false;
    _anchored = false;
    await _stt.stop();
    await OfflineAsr.I.pause();
    if (mounted) setState(() => listening = false);
  }

  void _options() {
    final a = AppSettings.I;
    // the same pane of glass as the reading options of the mushaf: it opens out of its button at the top,
    // the same size, the same heads, switches and choices
    showGlassPanel<void>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          Widget head(String t) => Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700))),
              );
          Widget chips(List<String> names, int sel, void Function(int) pick, {int? advised}) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Pills<int>(
                    values: [for (var i = 0; i < names.length; i++) i],
                    selected: sel,
                    advised: advised,
                    label: (i) => names[i],
                    onChanged: (i) => set(() => pick(i)),
                  ),
                ),
              );
          const hints = [0, 3, 5, 7];
          const voice = [7, 10, 15, 20];
          return SingleChildScrollView(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.rangeName == null && !widget.follow)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Sf.grid_view_rounded),
                          title: Text(tr('أوضاع الحفظ والتسميع'), style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(tr('طريقة الحفظ، المراجعة الذكية، ربط الصفحات، المتشابهات، اختبار الجزء'), style: const TextStyle(fontSize: 12)),
                          trailing: const FwdIcon(),
                          onTap: () {
                            Navigator.pop(c);
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TasmeeModesScreen()));
                          },
                        ),
                      ),
                    ),
                  head('دقة الحساب'),
                  chips(const ['متسامح', 'متوسط', 'دقيق'], a.tasStrict, (i) => a.tasStrict = i),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(const ['لا يحسب خطأً إلا الواضح جدًا · قلّما يخطّئك وأنت مصيب', 'الموازنة بين التقاط الخطأ وعدم تخطئة الصواب', 'يلتقط أكثر الأخطاء · قد يخطّئك أحيانًا وأنت مصيب'][a.tasStrict],
                          style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ),
                  ),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('ألوان التجويد في الصفحة')),
                      subtitle: Text(tr('الكلمة التي تقرؤها صحيحة تظهر بألوان أحكامها • تُجلب الصفحة الملوّنة من الشبكة أول مرة ثم تبقى'), style: const TextStyle(fontSize: 11.5)),
                      value: a.tasTaj,
                      onChanged: (v) {
                        set(() => a.tasTaj = v);
                        setState(() {});
                      }),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('احفظ صوتي عند الخطأ')),
                      subtitle: Text(tr('مقطع قصير تسمعه في «أخطائي» • يبقى في هاتفك وحده ولا يُرسل • إيقافه يحذف المقاطع المحفوظة'), style: const TextStyle(fontSize: 11.5)),
                      value: a.tasClips,
                      onChanged: (v) {
                        set(() => a.tasClips = v);
                        // turned off: what was kept of his voice goes with it
                        if (!v) MistakeClips.I.clear();
                      }),
                  head('إظهار أول كلمة مكتوبة عند التوقف'),
                  chips([for (final h in hints) h == 0 ? 'بدون' : 'بعد ${ar(h)} ثوانٍ'], hints.indexOf(a.tasWordSecs).clamp(0, hints.length - 1), (i) => a.tasWordSecs = hints[i]),
                  head('الملقّن'),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('يقرأ لي القارئ الآية إذا توقفت')),
                      value: a.tasPrompter,
                      onChanged: (v) {
                        set(() => a.tasPrompter = v);
                        setState(() {});
                      }),
                  chips([for (final h in voice) 'بعد ${ar(h)} ثانية'], voice.indexOf(a.tasPromptSecs).clamp(0, 3), (i) {
                    a.tasPromptSecs = voice[i];
                    setState(() {});
                  }),
                  ListTile(
                    dense: true,
                    leading: const Icon(Sf.record_voice_over_rounded, color: kGoldDeep),
                    title: Text('صوت الملقّن: ${Reciters.I.byId(a.tasPromptReciter)?.name ?? ''}'),
                    trailing: const FwdIcon(),
                    onTap: () {
                      Navigator.pop(c);
                      _pickPrompter();
                    },
                  ),
                  head('أثناء القراءة'),
                  SwitchListTile(dense: true, title: Text(tr('صوت عند بدء التسميع وإيقافه')), value: a.tasChime, onChanged: (v) => set(() => a.tasChime = v)),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('تدقيق التشكيل (تجريبي)')),
                      subtitle: Text(tr('الكلمة التي نُطقت بحركة مخالفة تظهر بالأزرق • مع النموذج القوي'), style: TextStyle(fontSize: 11.5)),
                      value: a.tasTashkeel,
                      onChanged: (v) => set(() => a.tasTashkeel = v)),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('تلميح المتشابهات')),
                      subtitle: Text(tr('تنبيه خفيف تحت الصفحة إذا كانت الآية التي أنت فيها لها متشابه'), style: TextStyle(fontSize: 11.5)),
                      value: a.tasMutHint,
                      onChanged: (v) {
                        set(() => a.tasMutHint = v);
                        setState(() {});
                      }),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('لا تحسب ما صحّحتُه بنفسي')),
                      subtitle: Text(tr('كلمة أخطأتَ فيها ثم أعدتَها صحيحة مع التي بعدها'), style: TextStyle(fontSize: 11.5)),
                      value: a.tasSelfFix,
                      onChanged: (v) => set(() => a.tasSelfFix = v)),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('الانتقال إلى موضع قراءتي')),
                      subtitle: Text(tr('إذا قرأتَ من سورة أو صفحة أخرى انتقل التطبيق إليها وحده وتابعك'), style: TextStyle(fontSize: 11.5)),
                      value: a.tasLeap,
                      onChanged: (v) => set(() => a.tasLeap = v)),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('لا تنتقل حتى أصحّح الخطأ')),
                      subtitle: Text(tr('يقف عند الكلمة الخطأ حتى تعيدها صحيحة • وبعد 3 محاولات يكمل معك'), style: TextStyle(fontSize: 11.5)),
                      value: a.tasHold,
                      onChanged: (v) {
                        set(() => a.tasHold = v);
                        setState(() => _held = null);
                      }),
                  SwitchListTile(dense: true, title: Text(tr('الاهتزاز عند الخطأ')), value: a.tasVibrate, onChanged: (v) => set(() => a.tasVibrate = v)),
                  SwitchListTile(
                      dense: true,
                      title: Text(tr('الانتقال للصفحة التالية تلقائيًا')),
                      subtitle: Text(tr('إذا أتممتَ الصفحة ظهر ملخصها مع عدّ تنازلي. فإن واصلتَ القراءة اختفى وحده وتابعك في الصفحة التالية بلا لمس، وإن توقفتَ بقي أمامك.'),
                          style: const TextStyle(fontSize: 11.5)),
                      value: a.tasAutoNext,
                      onChanged: (v) => set(() => a.tasAutoNext = v)),
                  if (a.tasAutoNext)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('مدة ظهور الملخص'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          for (final n in const [3, 10, 15, 0])
                            ChoiceChip(
                              label: Text(n == 0 ? tr('بلا ملخص') : (n == 3 ? tr('3 ثوانٍ') : (n == 10 ? tr('10 ثوانٍ') : tr('15 ثانية'))), style: const TextStyle(fontSize: 12.5)),
                              selected: a.tasNextSecs == n,
                              onSelected: (_) => set(() => a.tasNextSecs = n),
                            ),
                        ]),
                      ]),
                    ),
                  SwitchListTile(dense: true, title: Text(tr('إظهار ما يسمعه التطبيق')), value: a.tasShowHeard, onChanged: (v) {
                    set(() => a.tasShowHeard = v);
                    setState(() {});
                  }),
                  SwitchListTile(dense: true, title: Text(tr('إبقاء الشاشة مضاءة')), value: a.keepAwake, onChanged: (v) => set(() => a.keepAwake = v)),
                  ListTile(
                    dense: true,
                    leading: const Icon(Sf.format_list_numbered_rtl_rounded),
                    title: Text(tr('سمِّع سورة أو مقطعًا محددًا')),
                    trailing: const FwdIcon(),
                    onTap: () {
                      Navigator.pop(c);
                      showTasmeeRangeSheet(context);
                    },
                  ),
                  head('طريقة التعرّف على الصوت'),
                  if (!OfflineAsr.supported)
                    Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text(tr('بالإنترنت (التسميع بلا إنترنت في التطبيق، لا في الموقع)'), style: TextStyle(fontSize: 13)))
                  else if (!_model)
                    Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text(tr('بالإنترنت • اختر نموذجًا من الأسفل ليعمل بلا إنترنت'), style: TextStyle(fontSize: 13)))
                  else
                    chips(const ['بلا إنترنت (نموذج القرآن)', 'بالإنترنت'], a.tasOffline ? 0 : 1, (i) {
                      _stopAll();
                      a.tasOffline = i == 0;
                      setState(() {});
                    }),
                  if (OfflineAsr.supported && a.tasOffline) ...[
                    head('نموذجان يسمعانك معًا'),
                    SwitchListTile(
                        dense: true,
                        title: Text(tr('لا تُحسب الكلمة خطأً حتى يتفق النموذجان')),
                        subtitle: Text(
                            tr(_have.contains('pro')
                                ? '«الفوري» و«العادي» يسمعانك معًا، فتقلّ الأخطاء التي لم تقع منك'
                                : 'يحتاج تنزيل «العادي» مرة واحدة (19 م.ب)، ثم يعمل بلا إنترنت'),
                            style: const TextStyle(fontSize: 11.5)),
                        value: a.tasDuo && _have.contains('pro'),
                        onChanged: (v) {
                          set(() => a.tasDuo = v);
                          _stopAll();
                          if (v && !_have.contains('pro')) {
                            Navigator.pop(c);
                            _getModel('pro', join: true);
                          }
                        }),
                    head('نموذج الصوت'),
                    // the two older checking models are offered only to those who already have them
                    () {
                      // «بلس» is only announced (asked 2027-01-01): its makers have not given their leave yet, so nothing is
                      // brought by it, and the developer hides it for everyone from his box
                      final plus = !PromoStore.I.hidden.contains('asrPlus');
                      final ks = ['ctc', 'max', if (plus) 'plus', 'pro', 'fc', for (final k in const ['tiny', 'base']) if (_have.contains(k)) k];
                      final maxMb = (OfflineAsr.I.maxBytes / 1000000).round();
                      return chips([
                        'الفوري (داخل التطبيق)',
                        _have.contains('max')
                            ? 'الفوري برو'
                            : OfflineAsr.I.maxThere
                            ? 'الفوري برو (تحميل ${ar(maxMb)} م.ب)'
                            : tr('الفوري برو (يتوفر قريبًا)'),
                        if (plus) tr('بلس • الأقوى (يتوفر قريبًا إن شاء الله)'),
                        _have.contains('pro') ? 'العادي (بالتشكيل)' : 'العادي بالتشكيل (تحميل 19 م.ب)',
                        _have.contains('fc') ? 'القوي (بالتشكيل)' : 'القوي بالتشكيل (تحميل 174 م.ب)',
                        for (final k in ks.skip(plus ? 5 : 4)) _mName(k),
                      ], ks.indexOf(_kind), (i) {
                        final k = ks[i];
                        if (k == 'plus') {
                          toast(context, tr('«بلس» يتوفر قريبًا إن شاء الله. والأقوى المتاح الآن «الفوري برو»'));
                          return;
                        }
                        // not on our site yet: nothing to bring, and nothing changes
                        if (k == 'max' && !_have.contains('max') && !OfflineAsr.I.maxThere) {
                          toast(context, tr('«الفوري برو» يتوفر قريبًا بإذن الله، ويظهر عندك وحده بلا تحديث'));
                          return;
                        }
                        _stopAll();
                        if (_have.contains(k)) {
                          a.tasModel = k;
                          setState(() {});
                        } else {
                          Navigator.pop(c);
                          _getModel(k);
                        }
                        // «الفوري برو» is the one advised from the day it is there (asked 2027-01-01); until then «الفوري»
                      }, advised: _have.contains('max') || OfflineAsr.I.maxThere ? 1 : 0);
                    }(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(18, 2, 18, 0),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(tr('الفوري خفيف وسريع ولا يرى التشكيل، وهو الأثبت في الصفحات الطويلة. الفوري برو أقوى منه في السمع وأكبر حجمًا. العادي بخفة الفوري ويدقق التشكيل. القوي يدقق التشكيل ويناسب القراءة الواضحة المتقنة، وقد يتوقف أكثر مع الصوت غير الواضح.'),
                            style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ),
                    ),
                    // one plain line under them all, not under each
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(tr(_grows), style: TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w800, color: Pills.green(c))),
                      ),
                    ),
                  ],
                  for (final k in _have.where((k) => k != 'ctc').toList())
                    ListTile(
                      dense: true,
                      leading: const Icon(Sf.delete_outline_rounded),
                      title: Text('حذف النموذج ${_mName(k)} من الجوال'),
                      onTap: () async {
                        Navigator.pop(c);
                        await _stopAll();
                        await OfflineAsr.I.remove(k);
                        if (mounted) setState(() => _have.remove(k));
                      },
                    ),
                  const SizedBox(height: 8),
                ],
              ),
          );
        },
      ),
    );
  }

  void _go(int d) {
    final n = page + d;
    if (n < 1 || n > 604) return;
    _stt.cancel();
    final auto = _offline && on && (widget.follow || widget.toG != null || _nextByItself);
    if (_offline && !auto) OfflineAsr.I.pause();
    on = auto;
    setState(() {
      // the page he finished keeps its words while it slides away
      _gone = (page, Map.of(state));
      page = n;
      _kept.remove(n);
      listening = false;
      _build();
    });
    _bring(near: true);
  }

  (int, Map<String, int>)? _gone;

  // the mushaf reads from right to left in every language of the interface
  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: TextDirection.rtl,
      // the page is the mushaf's, in the mushaf's own day or night: the bars over it follow the page,
      // as they do in the mushaf, and not the app's colours
      child: Theme(data: buildTheme(AppSettings.I.theme == ReadTheme.night), child: Builder(builder: _page)));

  Widget _page(BuildContext context) {
    final q = QuranData.I;
    final col = pageColors(AppSettings.I.theme);
    final green = AppSettings.I.theme == ReadTheme.night ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24);
    final okN = state.values.where((v) => v == 1).length;
    final badN = state.values.where((v) => v == 2 || v == 3 || v == 6).length;
    final tkN = state.values.where((v) => v == 4).length;
    if (!MushafLayout.I.ready) {
      return Scaffold(appBar: GlassAppBar(title: Text(tr('التسميع'))), body: Center(child: Text(tr('صفحات المصحف غير متوفرة'))));
    }
    // the app's own grey under everything, the page as a white card on it, and every control of glass
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = softInk(context);
    // when he begins or stops the bars are there; while he recites they keep the mushaf's own time
    if (on != _wasOn) {
      _wasOn = on;
      _bars = true;
      _armBars();
    }
    final shown = _bars;
    final screen = MediaQuery.of(context);
    final under = Color.lerp(col.bg, col.text, dark ? 0.05 : 0.10)!;
    return PopScope(
      onPopInvokedWithResult: (did, _) {
        if (did && widget.fromMushaf) TasmeeScreen.left.value = page;
      },
      child: Scaffold(
      backgroundColor: col.bg,
      body: Stack(children: [
        // the very pages of the mushaf, with their frame, their heads and their plates, on the whole screen: they
        // turn under the finger as in the mushaf, and a touch anywhere on them shows the bars or hides them
        Positioned.fill(
          child: MediaQuery(
            data: screen,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (e) {
                _pinchDown(e);
                _aimDown(e);
              },
              onPointerMove: _pinchMove,
              onPointerUp: (e) {
                _aimUp(e);
                _pinchUp(e);
              },
              onPointerCancel: (e) {
                _aimUp(e);
                _pinchUp(e);
              },
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (n) {
                  if (n.depth != 0 || n.metrics.axis != Axis.horizontal || n.metrics.viewportDimension <= 0) return false;
                  final at = n.metrics.pixels / n.metrics.viewportDimension;
                  if ((at - at.round()).abs() > 0.02) return false;
                  if (_gone != null && at.round() + 1 == page) _gone = null;
                  _rested(at.round() + 1);
                  return false;
                },
                child: PageView.builder(
                  controller: _pc,
                  itemCount: 604,
                  allowImplicitScrolling: true,
                  pageSnapping: false,
                  physics: _pinching ? const NeverScrollableScrollPhysics() : QuickPagePhysics(aim: _aim),
                  itemBuilder: (_, i) => _leaf(i + 1),
                ),
              ),
            ),
          ),
        ),
        _topBar(col, dark, ink, soft, okN, badN, tkN, shown, under),
        if (widget.verseTabs && !widget.follow && shown && !on)
          Positioned(
            left: 18,
            right: 18,
            top: screen.padding.top + kTopH + 14,
            child: LensTabs(
              selected: 0,
              onChanged: (i) {
                if (i == 1) _toVerses();
              },
              items: [(null, tr('الصفحة كاملة')), (null, tr('آية آية'))],
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _armBars(),
            // on a tablet the bars keep the width they have on a phone, in the middle
            child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // what is said to him while he recites keeps a quiet ground of the page's own colour under it
          DecoratedBox(
            decoration: BoxDecoration(color: col.bg.withValues(alpha: 0.94), borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (err != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ),
          if (_held != null && on && _slipTo == null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFFC62828).withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Sf.mic_rounded, size: 18, color: Color(0xFFC62828)),
                const SizedBox(width: 8),
                Flexible(child: Text(tr('أعد القراءة من الكلمة الحمراء'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                const SizedBox(width: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _passHeld,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(tr('تخطَّ الكلمة'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFC62828))),
                  ),
                ),
              ]),
            ),
          if (_letter != null && on)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xFFFF9500).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(tr('الكلمة التالية تبدأ بحرف'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Text(_letter!, style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 24, height: 1.5, color: Color(0xFFB26A00))),
              ]),
            ),
          if (_jumped && on && _slipTo == null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Sf.wrong_location_outlined, size: 18, color: Colors.deepOrange),
                SizedBox(width: 8),
                Flexible(child: Text(tr('ما تقرؤه الآن ليس موضعك · عُد إلى الكلمة التي توقّف عندها التلوين'), style: TextStyle(fontSize: 13))),
              ]),
            ),
          if (AppSettings.I.tasMutHint && on && !widget.follow && _slipTo == null && idx < words.length && (q.similar[words[idx].g]?.isNotEmpty ?? false))
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Sf.compare_arrows_rounded, size: 18, color: Colors.teal.shade700),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('انتبه: هذه الآية لها متشابه في ${q.ayahs[q.similar[words[idx].g]!.first].ref}${q.similar[words[idx].g]!.length > 1 ? ' وغيرها' : ''}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                ),
              ]),
            ),
          if (_skipped > 0 && on && !_jumped)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF6A4BC4).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Sf.redo_rounded, size: 18, color: Color(0xFF6A4BC4)),
                const SizedBox(width: 8),
                Flexible(child: Text(_skipped == 1 ? tr('تخطّيت آية · حُسبت خطأً ولُوّنت بالبنفسجي') : 'تخطّيت ${ar(_skipped)} آيات · حُسبت خطأً ولُوّنت بالبنفسجي', style: const TextStyle(fontSize: 13))),
              ]),
            ),
          if (_slipTo != null && on)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.purple.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Sf.compare_arrows_rounded, size: 18, color: Colors.purple.shade600),
                const SizedBox(width: 8),
                Flexible(child: Text('متشابه: انتقلت إلى ${q.ayahs[_slipTo!].ref}', style: const TextStyle(fontSize: 13))),
              ]),
            ),
          // the bars are down: what is heard shows small at the very foot (with the bars it is in their own line)
          if (!shown && heard.isNotEmpty && on && AppSettings.I.tasShowHeard)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _heardLine(soft)),
          if (!on && !widget.follow && _tour < 0)
            Builder(builder: (_) {
              // the ayahs of this page he slipped at more than once before
              final gs = {for (final w in words) w.g};
              final old = [for (final m in UserStore.I.mistakes) if (m.count >= 2 && gs.contains(m.g)) m.g]..sort();
              if (old.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Sf.history_rounded, size: 18, color: Colors.orange.shade900),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text('تكرّر خطؤك في هذه الصفحة عند ${old.length == 1 ? 'الآية' : 'الآيات'} ${old.take(6).map((g) => ar(q.ayahs[g].a)).join('، ')} · انتبه لها',
                        style: const TextStyle(fontSize: 12.5)),
                  ),
                ]),
              );
            }),
            ]),
          ),
          // the bars: they go down together and leave the page whole
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !shown
                ? const SizedBox(width: double.infinity)
                : Column(mainAxisSize: MainAxisSize.min, children: [
          if (_tour >= 0 && !widget.follow)
            Builder(builder: (_) {
              final ours = _have.contains('ctc');
              final tips = [
                if (OfflineAsr.supported)
                  [
                    Sf.offline_bolt_rounded,
                    'النموذج الأقوى للتسميع',
                    ours
                        ? 'نموذج «الفوري» المدرَّب على تلاوة القرآن جاهز في جوالك: يسمعك بلا إنترنت، ويُظهر الكلمات وأنت تقرأ.'
                        : 'نزّل نموذج «الفوري» المدرَّب على تلاوة القرآن: هو الأقوى، يسمعك بلا إنترنت ويُظهر الكلمات وأنت تقرأ (19 م.ب).'
                  ],
                [Sf.mic_rounded, 'ابدأ التسميع', 'اضغط الزر العريض في الأسفل واقرأ من حفظك. الآيات مخفية، وكل كلمة تقرؤها تظهر. ابدأ من أول الصفحة أو من أي آية فيها.'],
                [Sf.lightbulb_outline_rounded, 'ذكّرني', 'إذا نسيت كلمة اضغط «ذكّرني» فتظهر لك وحدها، وتُحسب تذكيرًا باللون الأصفر.'],
                [Sf.record_voice_over_rounded, 'الملقّن', 'الملقّن مغلق من الأصل، فسكوتك لا يُحسب عليك. إن أردته فشغّل الزر الذهبي: إذا سكتَّ عشر ثوانٍ قرأ لك القارئ الآية ثم ينتظرك. أو قل «تبيان».'],
                [Sf.tune_rounded, 'الخيارات والملخص', 'من أعلى الصفحة تختار مستوى الدقة والنموذج. وعند الإيقاف يظهر ملخص بأخطائك ومواضعها.'],
              ];
              final t = tips[_tour.clamp(0, tips.length - 1)];
              void close() {
                setState(() {
                  _tour = -1;
                  AppSettings.I.tasTourSeen = true;
                });
                _tip();
              }

              final dark = isDark(context);
              final tone = Theme.of(context).colorScheme.primary;
              final face = Theme.of(context).colorScheme.surface;
              final last = _tour >= tips.length - 1;
              // the model is offered once, before anything else: this step has no way round it but the X
              final needModel = OfflineAsr.supported && _tour == 0 && !ours;
              // a light card of the app's own colour, with the step marked by small dots
              return Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [Color.alphaBlend(tone.withValues(alpha: dark ? 0.26 : 0.14), face), face],
                  ),
                  border: Border.all(color: tone.withValues(alpha: dark ? 0.30 : 0.22)),
                  boxShadow: dark ? null : const [BoxShadow(color: Color(0x1A000000), blurRadius: 18, offset: Offset(0, 6))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(14)),
                      child: Icon(t[0] as IconData, color: dark ? Colors.black : Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t[1] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, height: 1.5)),
                        const SizedBox(height: 2),
                        Text(t[2] as String, style: TextStyle(fontSize: 13.5, height: 1.75, color: dark ? Colors.white70 : const Color(0xFF4A443A))),
                      ]),
                    ),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: close,
                      child: Padding(padding: const EdgeInsets.all(6), child: Icon(Sf.close_rounded, color: dark ? Colors.white60 : Colors.black45, size: 22)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    const SizedBox(width: 4),
                    for (var i = 0; i < tips.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        width: i == _tour ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(color: i == _tour ? tone : tone.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(4)),
                      ),
                    const Spacer(),
                    if (!last && !needModel) TextButton(onPressed: close, child: Text(tr('تخطٍّ'), style: TextStyle(color: dark ? Colors.white60 : Colors.black54))),
                    const SizedBox(width: 4),
                    FilledButton(
                      onPressed: needModel
                          ? (_dl != null ? null : () => _getModel('ctc'))
                          : () => last ? close() : setState(() => _tour++),
                      style: FilledButton.styleFrom(
                          backgroundColor: tone,
                          foregroundColor: dark ? Colors.black : Colors.white,
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 22)),
                      child: Text(needModel ? (_dl != null ? 'جارٍ التنزيل ${ar((_dl! * 100).round())}٪' : tr('نزّل النموذج')) : last ? tr('تم') : tr('التالي')),
                    ),
                    const SizedBox(width: 4),
                  ]),
                ]),
              );
            }),
          // while he recites: the helps, each one press away; before that, the prompter and how it works
          if (!widget.follow && on)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
              child: Glass(
                radius: 22,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                  child: Row(children: [
                    for (final h in <(IconData, String, VoidCallback?)>[
                      (Sf.text_fields_rounded, 'أول حرف', _firstLetter),
                      (Sf.record_voice_over_rounded, 'لقّنّي الآية', _prompting ? null : () => _prompt()),
                      (Sf.redo_rounded, 'تخطَّ الآية', _skipAyah),
                    ])
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: h.$3,
                          child: SizedBox(
                            height: 38,
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(h.$1, size: 17, color: brownOf(context)),
                              const SizedBox(width: 5),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(tr(h.$2), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink.withValues(alpha: h.$3 == null ? 0.4 : 1))),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          if (!widget.follow && !on)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
              child: Glass(
                radius: 22,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
                  child: Row(children: [
                Material(
                  color: AppSettings.I.tasPrompter ? brownOf(context) : Colors.transparent,
                  shape: StadiumBorder(side: BorderSide(color: brownOf(context), width: 1.4)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() {
                      AppSettings.I.tasPrompter = !AppSettings.I.tasPrompter;
                      _lastProg = DateTime.now();
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Sf.record_voice_over_rounded, size: 18, color: AppSettings.I.tasPrompter ? (dark ? Colors.black : Colors.white) : brownOf(context)),
                        const SizedBox(width: 6),
                        Text(tr('الملقّن'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppSettings.I.tasPrompter ? (dark ? Colors.black : Colors.white) : brownOf(context))),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: _pickPrompter,
                    child: Text(
                      _prompting
                          ? tr('يقرأ لك الآن…')
                          : AppSettings.I.tasPrompter
                          ? 'بعد ${ar(AppSettings.I.tasPromptSecs)} ثوانٍ من الصمت، أو قل «تبيان» • ${Reciters.I.byId(AppSettings.I.tasPromptReciter)?.name ?? ''} ▾'
                          : 'يقرأ لك القارئ الآية إذا توقفت',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: soft),
                    ),
                  ),
                ),
                if (AppSettings.I.tasPrompter)
                  TextButton(
                    onPressed: _prompting ? null : _prompt,
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFF007AFF), padding: const EdgeInsets.symmetric(horizontal: 10), minimumSize: const Size(0, 34)),
                    child: Text(tr('لقّنّي الآن'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
              ]),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
            child: Glass(
              radius: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                // the line of his voice, while he is heard
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: on && (_offline || TasmeeScreen.peekOn)
                      ? const Padding(padding: EdgeInsets.fromLTRB(12, 4, 12, 8), child: VoiceLine(color: Color(0xFF2E9E5B), height: 34))
                      : const SizedBox(width: double.infinity),
                ),
                Row(
                  children: [
                    _tile(Sf.restart_alt_rounded, 'إعادة', const Color(0xFF007AFF), () => setState(() {
                          _stt.cancel();
                          if (_offline) OfflineAsr.I.pause();
                          on = false;
                          listening = false;
                          _newSession();
                          _build();
                        })),
                    const SizedBox(width: 6),
                    // the one main action: a wide bar, not one more circle
                    Expanded(
                      child: Material(
                        color: on ? Colors.red.shade600 : (isDark(context) ? const Color(0xFFF2F2F2) : const Color(0xFF1F1B14)),
                        borderRadius: BorderRadius.circular(26),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(26),
                          onTap: _toggle,
                          child: SizedBox(
                            height: 52,
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(on ? Sf.stop_rounded : Sf.mic_rounded, color: on || !isDark(context) ? Colors.white : Colors.black, size: 24),
                              const SizedBox(width: 8),
                              if (on && _offline) ...[const VoiceWave(color: Colors.white), const SizedBox(width: 8)],
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(on ? (listening ? 'أسمعك… إيقاف' : 'إيقاف') : 'ابدأ التسميع',
                                      maxLines: 1, style: TextStyle(color: on || !isDark(context) ? Colors.white : Colors.black, fontWeight: FontWeight.w800, fontSize: 15)),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _tile(Sf.lightbulb_outline_rounded, 'ذكّرني', const Color(0xFFFF9500), _hint),
                  ],
                ),
                // right under the button, in the same pane: the model that listens, and while he recites what it
                // hears
                SizedBox(
                  height: 34,
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Center(child: _modelLine(green, soft))),
                ),
                ]),
              ),
            ),
          ),
          SizedBox(height: screen.padding.bottom + 6),
                  ]),
          ),
        ],
      ),
            ),
            ),
          ),
        ),
      ]),
    ),
    );
  }

  /// One page of the mushaf in its place among the others: the one he is at with what he has read of it, the one
  /// he has just finished as he left it, and every other covered.
  /// The pages beside the open one, ready for his finger: each stays the very same drawing while nothing of it
  /// changes, so a word heard on the open page does not draw the other two again (2026-12-30).
  final Map<int, (Object?, Object?, bool, Widget)> _beside = {};

  Widget _leaf(int p) {
    if (p == page) {
      _beside.remove(p);
      return _leafOf(p);
    }
    final gone = _gone != null && _gone!.$1 == p ? _gone!.$2 : null;
    final was = _kept[p];
    final b = _beside[p];
    if (b != null && identical(b.$1, gone) && identical(b.$2, was) && b.$3 == peekAll) return b.$4;
    if (_beside.length > 6) _beside.clear();
    final w = _leafOf(p);
    _beside[p] = (gone, was, peekAll, w);
    return w;
  }

  Widget _leafOf(int p) {
    final here = p == page;
    final gone = _gone;
    final was = _kept[p];
    final st = here ? state : (gone != null && gone.$1 == p ? gone.$2 : (was?.state ?? const <String, int>{}));
    return PaperEdge(
      page: p,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _flipBars,
        child: MushafLinesPage(
          key: ValueKey('t$p'),
          page: p,
          recite: peekAll ? null : st,
          reciteOpen: widget.follow,
          reciteStart: here ? _startKey : was?.startKey,
          onLongPress: (_) {},
          onWordTap: peekAll || !here ? null : (key, _) => _wordTap(key),
        ),
      ),
    );
  }

  Widget _heardLine(Color soft) => Text(heard.length > 70 ? '…${heard.substring(heard.length - 70)}' : heard,
      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.4));

  Widget _modelLine(Color green, Color soft) {
    if (!OfflineAsr.supported) return const SizedBox.shrink();
    if (!_model) return _dlRow(green);
    if (on && heard.isNotEmpty && AppSettings.I.tasShowHeard && !widget.follow) return _heardLine(soft);
    if (!_offline) return Text(tr('التسميع بالإنترنت'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, fontWeight: FontWeight.w600));
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Sf.offline_bolt_rounded, size: 20, color: Color(0xFF34C759)),
        const SizedBox(width: 6),
        Text('بلا إنترنت • النموذج ${_mName(_kind)} • تظهر الكلمات وأنت تقرأ', style: TextStyle(fontSize: 13, color: soft, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  /// The head: three panes of glass, of the size and in the place of the mushaf's own, and nothing behind them, so
  /// the page's first line is not covered.
  Widget _topBar(PageColors col, bool dark, Color ink, Color soft, int okN, int badN, int tkN, bool shown, Color under) {
    final cs = MediaQuery.sizeOf(context).width < 380 ? 40.0 : kTopH;
    Widget mark(IconData icon, String tip, VoidCallback onTap) => Tooltip(
          message: tip,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: SizedBox(width: cs - 2, height: cs, child: Center(child: Icon(icon, color: ink, size: cs < kTopH ? cs * 0.5 : kTopIcon))),
          ),
        );
    Widget group(List<Widget> marks) => Pulse(
          low: 0.94,
          child: Glass(
            dark: dark,
            radius: cs / 2,
            child: Padding(padding: EdgeInsets.symmetric(horizontal: marks.length == 1 ? 1 : 4), child: Row(mainAxisSize: MainAxisSize.min, children: marks)),
          ),
        );
    final name = widget.follow ? 'القراءة بالمتابعة • صفحة ${ar(page)}' : widget.rangeName != null ? 'تسميع ${widget.rangeName} • صفحة ${ar(page)}' : 'تسميع صفحة ${ar(page)}';
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: GlassFade(
        show: shown,
        from: const Offset(0, -0.35),
        under: under,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: Row(children: [
              TopMorph(side: 'lead', child: group([mark(Sf.close_rounded, tr('خروج'), () => Navigator.maybePop(context))])),
              const SizedBox(width: 8),
              Expanded(
                child: Center(
                  child: Glass(
                    dark: dark,
                    radius: cs / 2,
                    child: Container(
                      height: cs,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(name, maxLines: 1, style: TextStyle(fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w700, color: ink)),
                          Text.rich(
                            TextSpan(style: TextStyle(fontSize: 11.5, height: 1.35, color: soft, fontWeight: FontWeight.w600), children: [
                              TextSpan(text: 'سورة ${surahName(QuranData.I.surahOfPage(page))}'),
                              if (widget.follow)
                                TextSpan(text: ' • قرأت ${ar(okN + badN)} كلمة')
                              else ...[
                                const TextSpan(text: ' • '),
                                TextSpan(text: 'صحيح ${ar(okN)}', style: const TextStyle(color: Color(0xFF2FA84F))),
                                const TextSpan(text: ' • '),
                                TextSpan(text: 'خطأ ${ar(badN)}', style: const TextStyle(color: Color(0xFFE5392F))),
                                if (tkN > 0) TextSpan(text: ' • تشكيل ${ar(tkN)}', style: const TextStyle(color: Color(0xFFE08600))),
                              ],
                            ]),
                            maxLines: 1,
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TopMorph(
                side: 'trail',
                child: group([
                  // the other ways of reciting, when he did not come from one of them
                  if (widget.rangeName == null && !widget.follow)
                    mark(Sf.dashboard_customize_outlined, tr('أوضاع الحفظ والتسميع'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TasmeeModesScreen()))),
                  mark(Sf.tune_rounded, tr('خيارات التسميع'), _options),
                  mark(peekAll ? Sf.visibility_off_outlined : Sf.visibility_outlined, tr('إظهار الصفحة'), () => setState(() => peekAll = !peekAll)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A page he turned away from in the middle of it, as he left it.
class _Kept {
  final int page, idx, first, skipped;
  final List<_W> words;
  final Map<String, int> state, holds, wpos;
  final Map<String, String> said;
  final String? startKey;
  const _Kept(this.page, this.words, this.state, this.said, this.holds, this.wpos, this.idx, this.first, this.skipped, this.startKey);
}

/// What a marked word's sheet says: the word as the mushaf writes it, and under it what was heard in
/// its place.
class MistakeBody extends StatelessWidget {
  final String title, right;
  final String? heard;
  final VoidCallback? onClose;
  const MistakeBody({super.key, required this.title, required this.right, this.heard, this.onClose});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final soft = softInk(context);
    const green = Color(0xFF2E7D5B), red = Color(0xFFC62828);
    Widget row(String label, Widget what, Color tone, IconData icon) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: tone.withValues(alpha: dark ? 0.16 : 0.07), borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, size: 17, color: tone),
              const SizedBox(width: 7),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: tone)),
            ]),
            const SizedBox(height: 4),
            what,
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(title: title, onClose: onClose),
        row(
          tr('الصواب'),
          Text(right, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 30, height: 1.7)),
          green,
          Sf.check_circle_rounded,
        ),
        if (heard != null)
          row(
            tr('ما سُمع منك'),
            Text(heard!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.6)),
            red,
            Sf.mic_rounded,
          ),
        Text(tr('اضغط أي كلمة ملوّنة في الصفحة لترى ما فيها'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: soft)),
      ]),
    );
  }
}

/// The count under the summary of a finished page: the seconds left, then the summary goes by itself if he is reciting
/// the next page. If he is not, it stays, and goes as soon as he begins. A touch on it keeps it before him.
class _Onward extends StatefulWidget {
  final int secs;
  final bool Function() going;
  final VoidCallback leave;
  final Future<void> Function() quiet;
  const _Onward({required this.secs, required this.going, required this.leave, required this.quiet});
  @override
  State<_Onward> createState() => _OnwardState();
}

class _OnwardState extends State<_Onward> {
  Timer? _t;
  int _ms = 0;
  bool _stay = false, _still = false, _left = false;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) => _beat());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _beat() {
    if (!mounted || _left || _stay) return;
    final before = _n;
    _ms += 250;
    if (_n > 0) {
      if (_n != before) setState(() {});
      return;
    }
    if (widget.going()) {
      _left = true;
      _t?.cancel();
      widget.leave();
      return;
    }
    if (before > 0) setState(() {});
    if (!_still && _ms > widget.secs * 1000 + 60000) {
      setState(() => _still = true);
      widget.quiet();
    }
  }

  int get _n => math.max(0, ((widget.secs * 1000 - _ms) / 1000).ceil());

  @override
  Widget build(BuildContext context) {
    final b = brownOf(context), soft = softInk(context);
    final n = _n;
    final String line = _stay
        ? 'توقف العدّ، والملخص باقٍ أمامك'
        : (n > 0 ? 'ننتقل إلى الصفحة التالية إن واصلتَ القراءة' : (_still ? 'توقف الاستماع لأنك لم تقرأ' : 'أكمل القراءة من الصفحة التالية ليختفي الملخص'));
    return InkWell(
      onTap: _stay ? null : () => setState(() => _stay = true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Row(children: [
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: _stay || n == 0 ? 1 : 1 - (_ms / (widget.secs * 1000)).clamp(0.0, 1.0),
                  strokeWidth: 3.5,
                  color: b,
                  backgroundColor: b.withValues(alpha: 0.15),
                ),
              ),
              if (!_stay && n > 0)
                Text(ar(n), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: b))
              else
                Icon(_stay ? Sf.pause_rounded : Sf.mic_rounded, size: 20, color: b),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(line), style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w700)),
              Text(tr('يمكنك تغييرها أو إيقافها من الإعدادات'), style: TextStyle(fontSize: 12, height: 1.6, color: soft)),
            ]),
          ),
        ]),
      ),
    );
  }
}
