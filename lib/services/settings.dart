import 'dart:ui' show PlatformDispatcher, Brightness;

import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';

export 'tr.dart';

enum ReadTheme { day, paper, night }

/// The letters the reader may choose for the tafsirs: the family, and its name as he sees it.
const List<(String, String)> kTafsirFonts = [('Tajawal', 'تجوال'), ('NotoNaskh', 'نسخ'), ('Scheherazade', 'شهرزاد'), ('Lateef', 'لطيف')];

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings I = AppSettings._();
  late SharedPreferences _p;

  /// Whether what is kept has been read.
  static bool ready = false;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    ready = true;
    // the recitation going on by itself from a surah to the next is turned on for all, once (2026-12-29);
    // whoever turns it off after this, off it stays
    if (numOf('contOn') == 0) {
      putNum('contOn', 1);
      if (_p.getBool('continueNext') == false) await _p.setBool('continueNext', true);
    }
  }

  void _set(String k, Object v) {
    if (v is bool) _p.setBool(k, v);
    if (v is int) _p.setInt(k, v);
    if (v is double) _p.setDouble(k, v);
    if (v is String) _p.setString(k, v);
    notifyListeners();
  }

  /// What he chose himself; [theme] is what is shown, which follows the phone when he asked for that.
  ReadTheme get themeSaved => ReadTheme.values[(_p.getInt('theme') ?? 0).clamp(0, 2)];
  bool get themeAuto => _p.getBool('themeAuto') ?? false;
  set themeAuto(bool v) => _set('themeAuto', v);
  ReadTheme get theme {
    final s = themeSaved;
    if (!themeAuto) return s;
    if (PlatformDispatcher.instance.platformBrightness == Brightness.dark) return ReadTheme.night;
    return s == ReadTheme.night ? ReadTheme.day : s;
  }

  /// «إخفاء العناوين عند التقريب»: a page brought closer shows its text alone (no juz, surah, ribbon or number),
  /// and a round button beside the reciting one brings them back. On unless he turns it off.
  bool get zoomBare => numOf('zoomBare', 1) == 1;

  /// «أرقام الآيات»: the number at an ayah's end written 1 2 3 in a ring, for who does not read ١ ٢ ٣ (asked by a reader
  /// in the store, 2027-01-01). Off unless he turns it on: the page is then as the printed mushaf.
  bool get plainNums => numOf('ayahNums', 0) == 1;

  /// The headings brought back by that button, and the automatic scrolling at work (it keeps its page as it
  /// always was). Neither is kept when the app is closed.
  bool headsOpen = false, autoRun = false;

  /// Whether a page brought closer hides its headings now.
  bool get bareNow => zoomBare && !headsOpen && !autoRun;

  /// «فضّي»: a face of the light page (its tone 2). White paper, black letters, and grey where the others
  /// have gold: the ornaments, the marks of the ayahs and the shade of the ayah being read.
  bool get silver => theme == ReadTheme.day && numOf('dayTone', 0) == 2;

  /// The faces of the page in one number, as their buttons stand: نهاري، أبيض، ورقي، ليلي، فضّي.
  int get face => switch (theme) {
        ReadTheme.day => const [0, 1, 4][numOf('dayTone', 0).clamp(0, 2)],
        ReadTheme.paper => 2,
        ReadTheme.night => 3,
      };
  set face(int i) {
    if (i == 0 || i == 1 || i == 4) setNum('dayTone', i == 4 ? 2 : i);
    theme = i == 2 ? ReadTheme.paper : (i == 3 ? ReadTheme.night : ReadTheme.day);
  }

  set theme(ReadTheme v) {
    _p.setBool('themeAuto', false);
    _set('theme', v.index);
  }

  /// The colour of the app's marks and buttons (an index into kAccents).
  int get accent => (_p.getInt('accent') ?? 0).clamp(0, 5);
  set accent(int v) => _set('accent', v);

  /// The phone went light or dark.
  void poke() => notifyListeners();

  // ---- tasmee ----
  bool get tasOffline => _p.getBool('tasOffline2') ?? true;
  set tasOffline(bool v) => _set('tasOffline2', v);

  /// 'max' is inside the app and is the rule; the others are brought by who wants them
  String get tasModel => _p.getString('tasModel2') ?? 'max';

  /// The one he chose himself; null while he has chosen none.
  String? get tasChosen => _p.getString('tasModel2');
  set tasModel(String v) => _set('tasModel2', v);

  bool get tasTashkeel => _p.getBool('tasTashkeel') ?? true;
  set tasTashkeel(bool v) => _set('tasTashkeel', v);

  /// The page he recites keeps the colours of tajweed (asked 2027-01-01: coloured from the start).
  bool get tasTaj => _p.getBool('tasTaj') ?? true;
  set tasTaj(bool v) => _set('tasTaj', v);

  /// Two listeners judge together, where both are on the phone.
  bool get tasDuo => _p.getBool('tasDuo') ?? true;
  set tasDuo(bool v) => _set('tasDuo', v);

  /// A mistake is kept with his own voice at it (on this phone alone).
  bool get tasClips => _p.getBool('tasClips') ?? true;
  set tasClips(bool v) => _set('tasClips', v);

  /// A whole surah recited goes on into the next one by itself.
  bool get tasSard => _p.getBool('tasSard') ?? false;
  set tasSard(bool v) => _set('tasSard', v);

  /// Stay at a mistaken word until it is read right (off unless he turns it on).
  bool get tasHold => _p.getBool('tasHold') ?? false;
  set tasHold(bool v) => _set('tasHold', v);

  /// The introduction of «المقرأة» was seen.
  bool get majIntro => _p.getBool('majIntro') ?? false;
  set majIntro(bool v) => _set('majIntro', v);

  /// The goals that return every week (weekly_goals.dart), as json.
  String get weekGoals => _p.getString('weekGoals') ?? '';
  set weekGoals(String v) => _set('weekGoals', v);

  bool get tasVibrate => _p.getBool('tasVibrate') ?? true;
  set tasVibrate(bool v) => _set('tasVibrate', v);

  bool get tasShowHeard => _p.getBool('tasShowHeard') ?? true;
  set tasShowHeard(bool v) => _set('tasShowHeard', v);

  /// 0 forgiving, 1 normal, 2 exact
  int get tasStrict => (_p.getInt('tasStrict') ?? 0).clamp(0, 2);
  set tasStrict(int v) => _set('tasStrict', v);

  /// seconds of silence before the next word is shown by itself; 0 = never
  int get tasAutoHint => _p.getInt('tasAutoHint') ?? 0;

  /// Seconds of silence before the first word is shown, written (0: never).
  int get tasWordSecs => _p.getInt('tasWordSecs') ?? 0;
  set tasWordSecs(int v) => _set('tasWordSecs', v);

  /// Reciting from another place of the Quran moves the page there by itself.
  bool get tasLeap => _p.getBool('tasLeap') ?? true;
  set tasLeap(bool v) => _set('tasLeap', v);
  set tasAutoHint(int v) => _set('tasAutoHint', v);

  /// A light note under the page when the ayah he is in has look-alikes elsewhere
  bool get tasMutHint => _p.getBool('tasMutHint') ?? false;
  set tasMutHint(bool v) => _set('tasMutHint', v);

  bool get seenWelcome => _p.getBool('seenWelcome') ?? false;
  set seenWelcome(bool v) => _set('seenWelcome', v);
  int get seenNew => _p.getInt('seenNew') ?? 0;
  set seenNew(int v) => _set('seenNew', v);
  bool get tasTourSeen => _p.getBool('tasTourSeen') ?? false;
  set tasTourSeen(bool v) => _set('tasTourSeen', v);

  /// The prompter: after ten silent seconds a reciter reads the ayah he stopped at
  bool get tasPrompter => _p.getBool('tasPrompter') ?? false;
  set tasPrompter(bool v) => _set('tasPrompter', v);
  int get tasPromptSecs => _p.getInt('tasPromptSecs') ?? 10;
  set tasPromptSecs(int v) => _set('tasPromptSecs', v);
  bool get tasChime => _p.getBool('tasChime') ?? true;
  set tasChime(bool v) => _set('tasChime', v);
  String get tasPromptReciter => _p.getString('tasPromptReciter') ?? 'ea:Maher_AlMuaiqly_64kbps';
  set tasPromptReciter(String v) => _set('tasPromptReciter', v);

  /// «الانتقال إلى الصفحة التالية وحده»: on from the start (asked 2026-12-31). The page's summary stands for
  /// [tasNextSecs] seconds before him, counting down, and goes by itself if he went on reciting. 0: at once and with no
  /// summary, which is what the older switch did, and so it stays for one who had turned that on.
  bool get tasAutoNext => _p.getBool('tasNext') ?? true;
  set tasAutoNext(bool v) => _set('tasNext', v);
  int get tasNextSecs => _p.getInt('tasNextSecs') ?? 0;
  set tasNextSecs(int v) => _set('tasNextSecs', v);

  /// What the tests of «سمّع» ask of, chosen on the page of the tests itself and not inside each one (asked
  /// 2027-01-01): [quizScope] -1 as each test chooses by itself, 0 what he memorizes, 1 a juz ([quizJuz]), 2 the
  /// whole Quran; [quizCount] how many questions before the result, 0 as long as he likes.
  int get quizScope => _p.getInt('quizScope') ?? -1;
  set quizScope(int v) => _set('quizScope', v);
  int get quizJuz => (_p.getInt('quizJuz') ?? 30).clamp(1, 30);
  set quizJuz(int v) => _set('quizJuz', v);
  int get quizCount => _p.getInt('quizCount') ?? 0;
  set quizCount(int v) => _set('quizCount', v);

  /// Open the mushaf at the last page as soon as the app starts.
  /// The bar folds into one circle while the page is scrolled down.
  bool get navShrink => _p.getBool('navShrink') ?? true;
  set navShrink(bool v) => _set('navShrink', v);

  bool get openMushaf => _p.getBool('openMushaf') ?? true;
  set openMushaf(bool v) => _set('openMushaf', v);

  bool get scrollMode => _p.getBool('scrollMode') ?? false;
  set scrollMode(bool v) => _set('scrollMode', v);

  double get fontSize => _p.getDouble('fontSize') ?? 23;
  set fontSize(double v) => _set('fontSize', v);

  int get autoSeconds => _p.getInt('autoSeconds') ?? 60;
  set autoSeconds(int v) => _set('autoSeconds', v);

  bool get keepAwake => _p.getBool('keepAwake') ?? true;
  set keepAwake(bool v) => _set('keepAwake', v);

  bool get followAudio => _p.getBool('followAudio') ?? true;
  set followAudio(bool v) => _set('followAudio', v);

  String get riwaya => _p.getString('riwaya') ?? 'hafs';
  set riwaya(String v) => _set('riwaya', v);

  double get speed {
    final v = _p.getDouble('speed') ?? 1.0;
    return (v == 1.25 || v == 1.5) ? v : 1.0;
  }
  set speed(double v) => _set('speed', v);

  int get repeatAyah => _p.getInt('repeatAyah') ?? 1;
  set repeatAyah(int v) => _set('repeatAyah', v);

  /// 0 means repeat without end.
  int get repeatRange => _p.getInt('repeatRange') ?? 1;
  set repeatRange(int v) => _set('repeatRange', v);

  bool get continueNext => _p.getBool('continueNext') ?? true;
  set continueNext(bool v) => _set('continueNext', v);

  String get tafsirId => _p.getString('tafsirId') ?? 'muyassar';
  set tafsirId(String v) => _set('tafsirId', v);

  bool get showTranslation => _p.getBool('showTranslation') ?? false;
  set showTranslation(bool v) => _set('showTranslation', v);

  bool get showPageFrame => _p.getBool('paperEdge') ?? false;
  set showPageFrame(bool v) => _set('paperEdge', v);

  String get quranFont => _p.getString('quranFont') ?? 'AmiriQuran';
  set quranFont(String v) => _set('quranFont', v);

  bool get smartReview => _p.getBool('smartReview') ?? true;
  set smartReview(bool v) => _set('smartReview', v);

  // ---- the book shown with the mushaf (empty: the mushaf page alone) ----
  List<String> get books => _p.getStringList('books') ?? const [];
  set books(List<String> v) {
    _p.setStringList('books', v);
    notifyListeners();
  }

  List<String> get bookPins => _p.getStringList('bookPins') ?? const [];
  set bookPins(List<String> v) {
    _p.setStringList('bookPins', v);
    notifyListeners();
  }

  /// A word said wrong then said again rightly is not counted.
  bool get tasSelfFix => _p.getBool('tasSelfFix') ?? true;
  set tasSelfFix(bool v) => _set('tasSelfFix', v);

  /// «المصحف الموضوعي»: the ayahs tinted by their subject.
  bool get topicColors => _p.getBool('topicColors') ?? false;
  set topicColors(bool v) => _set('topicColors', v);

  /// Asks the pages to draw again (data they wait for has arrived).
  void touch() => notifyListeners();

  /// The language he reads the meanings in ('ar': the mushaf alone).
  String get lang => _p.getString('lang') ?? 'ar';
  set lang(String v) => _set('lang', v);

  /// Whether a language was ever set (by him, or from his phone's language on the first opening).
  bool get langSet => _p.containsKey('lang');

  bool get bookMulti => _p.getBool('bookMulti') ?? false;
  set bookMulti(bool v) => _set('bookMulti', v);

  double get bookFont => _p.getDouble('bookFont') ?? 17;
  set bookFont(double v) => _set('bookFont', v);

  /// The letter the tafsirs and the translations are written in, wherever they are read. Its size is
  /// [bookFont]; both are chosen in the settings.
  String get tafsirFont {
    final f = _p.getString('tafsirFont') ?? 'Tajawal';
    return kTafsirFonts.any((e) => e.$1 == f) ? f : 'Tajawal';
  }

  set tafsirFont(String v) => _set('tafsirFont', v);

  /// Small values kept by the pages of «تصفح» (counters, last place in a book, and the like).
  int numOf(String k, [int d = 0]) => _p.getInt('x_$k') ?? d;
  void setNum(String k, int v) => _set('x_$k', v);
  /// Kept without waking the pages that listen (a counter pressed many times).
  void putNum(String k, int v) => _p.setInt('x_$k', v);
  String textOf(String k, [String d = '']) => _p.getString('x_$k') ?? d;
  void setText(String k, String v) => _set('x_$k', v);

  /// Tips shown once: the ones already closed.
  /// For the store pictures (--dart-define=SHOTS=1): no hints over the pages.
  static const bool shots = String.fromEnvironment('SHOTS') == '1';
  bool hintSeen(String id) => shots || hintsOff || (_p.getStringList('hintsSeen') ?? const []).contains(id);

  /// No tips at all: he held a finger on one and chose to stop them (asked 2027-01-01). «أعد التلميحات» in the
  /// settings brings them back.
  bool get hintsOff => _p.getBool('hintsOff') ?? false;
  set hintsOff(bool v) => _set('hintsOff', v);
  void resetHints() {
    _p.remove('hintsSeen');
    _p.remove('hintsOff');
    notifyListeners();
  }

  void closeHint(String id) {
    final l = [...(_p.getStringList('hintsSeen') ?? const <String>[])];
    if (!l.contains(id)) l.add(id);
    _p.setStringList('hintsSeen', l);
    notifyListeners();
  }

  double get ttsRate => _p.getDouble('ttsRate') ?? 0.45;
  set ttsRate(double v) => _set('ttsRate', v);
}
