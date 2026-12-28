import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';

/// «وضع الأطفال»: a road of small stages, from the letters to memorising the short surahs.
///
/// It is only in the builds he tries himself on the iPhone (TestFlight). A build made for the stores
/// (--dart-define=STORE=1) carries no door to it, and neither does Android until he says it is complete.
/// The version sent to App Review must therefore be a store build.
const bool _storeBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');
bool get kKidsOn => KidsStore.debugOn || (!_storeBuild && defaultTargetPlatform == TargetPlatform.iOS);

/// A letter of the alphabet: its shape and its name.
class KidLetter {
  final String ch, name;

  /// Joins to the letter after it (all but ا د ذ ر ز و).
  final bool joins;
  const KidLetter(this.ch, this.name, {this.joins = true});
}

const List<KidLetter> kKidLetters = [
  KidLetter('ا', 'أَلِف', joins: false),
  KidLetter('ب', 'بَاء'),
  KidLetter('ت', 'تَاء'),
  KidLetter('ث', 'ثَاء'),
  KidLetter('ج', 'جِيم'),
  KidLetter('ح', 'حَاء'),
  KidLetter('خ', 'خَاء'),
  KidLetter('د', 'دَال', joins: false),
  KidLetter('ذ', 'ذَال', joins: false),
  KidLetter('ر', 'رَاء', joins: false),
  KidLetter('ز', 'زَاي', joins: false),
  KidLetter('س', 'سِين'),
  KidLetter('ش', 'شِين'),
  KidLetter('ص', 'صَاد'),
  KidLetter('ض', 'ضَاد'),
  KidLetter('ط', 'طَاء'),
  KidLetter('ظ', 'ظَاء'),
  KidLetter('ع', 'عَيْن'),
  KidLetter('غ', 'غَيْن'),
  KidLetter('ف', 'فَاء'),
  KidLetter('ق', 'قَاف'),
  KidLetter('ك', 'كَاف'),
  KidLetter('ل', 'لَام'),
  KidLetter('م', 'مِيم'),
  KidLetter('ن', 'نُون'),
  KidLetter('ه', 'هَاء'),
  KidLetter('و', 'وَاو', joins: false),
  KidLetter('ي', 'يَاء'),
];

/// What a stage teaches.
enum KidKind { letter, sound, ayah, rule, pair, word }

/// The words a child first puts together, each of three letters with a short vowel on every one, so that
/// nothing in it is new to him. Its first two letters are the lesson of two letters that comes before it.
const List<String> kKidWords = [
  'كَتَبَ', 'ذَهَبَ', 'خَلَقَ', 'جَعَلَ', 'رَزَقَ', 'سَجَدَ', 'عَبَدَ',
  'نَصَرَ', 'شَكَرَ', 'صَبَرَ', 'دَخَلَ', 'وَجَدَ', 'أَكَلَ', 'أَمَرَ',
  'سَمِعَ', 'عَلِمَ', 'حَمِدَ', 'شَرِبَ', 'عَمِلَ', 'رَحِمَ', 'فَرِحَ',
  'حَفِظَ', 'خُلِقَ', 'كُتِبَ', 'جُمِعَ', 'نُصِرَ', 'رُزِقَ', 'ضُرِبَ',
];

/// A written word cut into its letters, each with its vowel.
List<String> kidPieces(String w) => [for (final m in RegExp('[\u0621-\u064A][\u064B-\u0652]*').allMatches(w)) m.group(0)!];
String kidPair(int i) => kidPieces(kKidWords[i]).take(2).join();

/// The lessons of the sounds, in the order they are taught: its name, and how a letter is written in it
/// (one or more pieces to read).
class KidSound {
  final String id, title, note;
  final List<String> Function(String base) forms;
  const KidSound(this.id, this.title, this.note, this.forms);
}

String _b(String ch) => ch == 'ا' ? 'أ' : ch;

final List<KidSound> kKidSounds = [
  KidSound('fatha', 'الفتحة', 'خطّ صغير فوق الحرف', (c) => ['${_b(c)}\u064E']),
  KidSound('damma', 'الضمة', 'واو صغيرة فوق الحرف', (c) => ['${_b(c)}\u064F']),
  KidSound('kasra', 'الكسرة', 'خطّ صغير تحت الحرف', (c) => ['${_b(c)}\u0650']),
  KidSound('three', 'الحركات الثلاث', 'الفتحة ثم الضمة ثم الكسرة', (c) => ['${_b(c)}\u064E', '${_b(c)}\u064F', '${_b(c)}\u0650']),
  KidSound('sukun', 'السكون', 'الحرف الساكن يُنطق بعد حرف متحرك', (c) => ['أَ${_b(c)}\u0652', 'أُ${_b(c)}\u0652', 'إِ${_b(c)}\u0652']),
  KidSound('tanwin', 'التنوين', 'نون ساكنة تُنطق ولا تُكتب', (c) => ['${_b(c)}\u064B${c == 'ا' ? '' : 'ا'}', '${_b(c)}\u064C', '${_b(c)}\u064D']),
  KidSound('madd', 'المد', 'نُطيل الصوت بالألف والواو والياء', (c) => ['${_b(c)}\u064Eا', '${_b(c)}\u064Fو', '${_b(c)}\u0650ي']),
  KidSound('shadda', 'الشدة', 'الحرف المشدّد حرفان: ساكن ثم متحرك', (c) => ['أَ${_b(c)}\u0651\u064E', 'أَ${_b(c)}\u0651\u064F', 'أَ${_b(c)}\u0651\u0650']),
];

/// A rule of tajweed: its name, what it says, the mark its stage carries on the road, and words of the
/// Quran in which it is heard. No example of a rule holds another rule of this list, so a question
/// about an example has one right answer.
class KidRule {
  final String title, note, mark;
  final List<String> examples;
  const KidRule(this.title, this.mark, this.note, this.examples);
}

const List<KidRule> kKidRules = [
  KidRule('الإظهار', 'نْ', 'تُنطق النون الساكنة أو التنوين واضحة بلا غنّة إذا جاء بعدها حرف من حروف الحلق الستة: ء هـ ع ح غ خ.', ['مِنْ خَوْفٍ', 'مَنْ آمَنَ', 'عَلِيمٌ حَكِيمٌ']),
  KidRule('الإدغام', 'نْ', 'تدخل النون الساكنة أو التنوين في الحرف الذي بعدها إذا كان من حروف «يرملون»: بغنّة في الياء والنون والميم والواو، وبلا غنّة في اللام والراء.', ['مَن يَقُولُ', 'مِن رَّبِّهِمْ', 'خَيْرًا يَرَهُ']),
  KidRule('الإقلاب', 'نْ', 'تُقلب النون الساكنة أو التنوين ميمًا مخفاة مع غنّة إذا جاء بعدها حرف الباء.', ['مِنۢ بَعْدِ', 'سَمِيعٌۢ بَصِيرٌ']),
  KidRule('الإخفاء', 'نْ', 'تُنطق النون الساكنة أو التنوين بين الإظهار والإدغام مع غنّة عند بقية الحروف، وهي خمسة عشر حرفًا.', ['مِن شَرِّ', 'أَنتُمْ', 'مَن كَانَ']),
  KidRule('الإخفاء الشفوي', 'مْ', 'تُخفى الميم الساكنة مع غنّة إذا جاء بعدها حرف الباء.', ['تَرْمِيهِم بِحِجَارَةٍ', 'رَبَّهُم بِهِمْ']),
  KidRule('إدغام المثلين', 'مْ', 'تدخل الميم الساكنة في الميم التي بعدها، فتصيران ميمًا واحدة مشدّدة مع غنّة.', ['لَهُم مَّا', 'أَطْعَمَهُم مِّن']),
  KidRule('الإظهار الشفوي', 'مْ', 'تُنطق الميم الساكنة واضحة بلا غنّة عند كل الحروف غير الباء والميم.', ['لَكُمْ دِينُكُمْ', 'أَلَمْ تَرَ', 'هُمْ فِيهَا']),
  KidRule('الغنّة', 'نّ', 'صوت يخرج من الأنف في النون والميم المشدّدتين، ومقداره حركتان.', ['إِنَّ', 'ثُمَّ', 'عَمَّ']),
  KidRule('القلقلة', 'قْ', 'اهتزاز الحرف عند نطقه ساكنًا، وحروفها خمسة مجموعة في قولك «قطب جد».', ['يَدْخُلُونَ', 'الْأَبْتَرُ', 'يَقْطَعُونَ']),
  KidRule('المد المتصل', 'آ', 'أن يأتي الهمز بعد حرف المد في كلمة واحدة، فيُمدّ أربع حركات أو خمسًا.', ['جَاءَ', 'السَّمَاءِ', 'سُوءَ']),
  KidRule('المد المنفصل', 'آ', 'أن يكون حرف المد في آخر الكلمة والهمز في أول الكلمة التي بعدها، فيُمدّ عند حفص أربع حركات أو خمسًا.', ['يَا أَيُّهَا', 'مَا أَغْنَى']),
  KidRule('لام اسم الله', 'لّ', 'تُفخَّم اللام في اسم «الله» إذا كان قبلها فتح أو ضم، وتُرقَّق إذا كان قبلها كسر.', ['قَالَ اللَّهُ', 'نَصْرُ اللَّهِ', 'بِسْمِ اللَّهِ']),
];

/// One stage of the road.
class KidStage {
  final int index;
  final KidKind kind;

  /// The letter (0..27) of a letter or sound stage.
  final int letter;

  /// The lesson of sounds (index in [kKidSounds]) of a sound stage.
  final int sound;

  /// The ayah of an ayah stage.
  final int g;

  /// The word (index in [kKidWords]) of a stage of two letters or of a word.
  final int word;

  /// The rule (index in [kKidRules]) of a tajweed stage.
  final int rule;

  /// The first stage of a group shows the group's name on the road.
  final String? group;

  /// The last stage of a group: finishing it gives a gift.
  final bool gift;
  const KidStage(this.index, this.kind, {this.letter = 0, this.sound = 0, this.g = 0, this.rule = 0, this.word = 0, this.group, this.gift = false});

  String get title => switch (kind) {
        KidKind.letter => 'حرف ${kKidLetters[letter].name}',
        KidKind.sound => '${kKidLetters[letter].ch}  ${kKidSounds[sound].title}',
        KidKind.ayah => '${surahName(QuranData.I.ayahs[g].s)} ${QuranData.I.ayahs[g].a}',
        KidKind.rule => kKidRules[rule].title,
        KidKind.pair => 'حرفان: ${kidPair(word)}',
        KidKind.word => 'كلمة: ${kKidWords[word]}',
      };

  /// What the round mark of the stage shows on the road.
  String get mark => switch (kind) {
        KidKind.letter => kKidLetters[letter].ch,
        KidKind.sound => kKidSounds[sound].forms(kKidLetters[letter].ch).first,
        KidKind.ayah => '${QuranData.I.ayahs[g].a}',
        KidKind.rule => kKidRules[rule].mark,
        KidKind.pair => kidPair(word),
        KidKind.word => kKidWords[word],
      };
}

/// The road itself. The letters come first, seven at a time; then their sounds seven at a time (and
/// after the three short vowels, two letters together and then short words), and
/// after every seven of those a short surah is memorised, so that the child is never long on one kind of
/// lesson; then the rest of جزء عمّ and جزء تبارك, ayah by ayah.
List<KidStage> buildKidRoad() {
  final q = QuranData.I;
  final out = <KidStage>[];
  // the short surahs in the order children learn them: الفاتحة, then from الناس upward
  final surahs = <int>[1, for (var s = 114; s >= 67; s--) s];
  var si = 0;
  void surah() {
    if (si >= surahs.length) return;
    final s = surahs[si++];
    final n = (s == 114 ? q.ayahs.length : q.surahStart[s + 1]) - q.surahStart[s];
    for (var a = 1; a <= n; a++) {
      out.add(KidStage(out.length, KidKind.ayah, g: q.gOf(s, a), group: a == 1 ? 'سورة ${surahName(s)}' : null, gift: a == n));
    }
  }

  void seven(KidKind kind, int sound, int from, String name) {
    for (var l = from; l < from + 7; l++) {
      out.add(KidStage(out.length, kind, letter: l, sound: sound, group: l == from ? name : null, gift: l == from + 6));
    }
    // the beginning is kept easy: the twenty-eight letters come one after another, and memorising a
    // surah begins only once the child reads the letters with their sounds
    if (kind != KidKind.letter) surah();
  }

  for (var f = 0; f < 28; f += 7) {
    seven(KidKind.letter, 0, f, 'الحروف ${f ~/ 7 + 1}');
  }
  void build(KidKind kind, String name) {
    for (var w = 0; w < kKidWords.length; w++) {
      out.add(KidStage(out.length, kind, word: w, group: w % 7 == 0 ? '$name ${w ~/ 7 + 1}' : null, gift: w % 7 == 6));
    }
  }

  for (var k = 0; k < kKidSounds.length; k++) {
    // the three short vowels are known: two letters are read together, then a word of three
    if (k == 3) {
      build(KidKind.pair, 'حرفان');
      build(KidKind.word, 'كلمات');
    }
    for (var f = 0; f < 28; f += 7) {
      seven(KidKind.sound, k, f, '${kKidSounds[k].title} ${f ~/ 7 + 1}');
    }
  }
  // the rules of tajweed, six at a time, each six followed by a surah like the rest
  for (var f = 0; f < kKidRules.length; f += 6) {
    final to = (f + 6).clamp(0, kKidRules.length);
    for (var r = f; r < to; r++) {
      out.add(KidStage(out.length, KidKind.rule, rule: r, group: r == f ? 'التجويد ${f ~/ 6 + 1}' : null, gift: r == to - 1));
    }
    surah();
  }
  while (si < surahs.length) {
    surah();
  }
  return out;
}

/// What the child has done, and what the parent set: kept on the phone.
class KidsStore extends ChangeNotifier {
  KidsStore._();
  static final KidsStore I = KidsStore._();

  /// For the picture tests: the door shows on any phone.
  static bool debugOn = false;

  SharedPreferences? _p;
  List<KidStage>? _road;
  List<KidStage> get road => _road ??= buildKidRoad();

  /// Stars of each finished stage (1..3), by its place on the road.
  final Map<int, int> stars = {};

  /// Seconds spent and stages finished, day by day ('2026-12-27' -> [seconds, stages]).
  final Map<String, List<int>> days = {};
  String code = '';
  String owner = '';
  bool locked = false;
  bool introSeen = false;
  String childName = '';

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      final m = jsonDecode(p.getString('kids_stars') ?? '{}') as Map<String, dynamic>;
      stars
        ..clear()
        ..addAll({for (final e in m.entries) int.parse(e.key): (e.value as num).toInt()});
      final d = jsonDecode(p.getString('kids_days') ?? '{}') as Map<String, dynamic>;
      days
        ..clear()
        ..addAll({for (final e in d.entries) e.key: [for (final v in (e.value as List)) (v as num).toInt()]});
    } catch (_) {}
    code = p.getString('kids_code') ?? '';
    owner = p.getString('kids_owner') ?? '';
    locked = p.getBool('kids_locked') ?? false;
    introSeen = p.getBool('kids_intro') ?? false;
    childName = p.getString('kids_name') ?? '';
    notifyListeners();
  }

  /// The stage the child stands at: the first one not finished.
  int get current {
    var i = 0;
    while (stars.containsKey(i)) {
      i++;
    }
    return i.clamp(0, road.length - 1);
  }

  bool open(int i) => i <= current;
  int get done => stars.length;
  int get starsAll => stars.values.fold(0, (a, b) => a + b);
  int get gifts => stars.keys.where((i) => i < road.length && road[i].gift).length;

  static String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _saveDays() => _p?.setString('kids_days', jsonEncode(days));

  /// Time the child spent learning is counted while a lesson is open.
  void spent(int seconds) {
    if (seconds <= 0) return;
    final d = days.putIfAbsent(dayKey(DateTime.now()), () => [0, 0]);
    d[0] += seconds;
    _saveDays();
  }

  /// A stage finished with so many stars; the best result of a stage is the one kept.
  void finish(int index, int got) {
    final first = !stars.containsKey(index);
    if (got > (stars[index] ?? 0)) stars[index] = got.clamp(1, 3);
    if (first) {
      final d = days.putIfAbsent(dayKey(DateTime.now()), () => [0, 0]);
      d[1] += 1;
      _saveDays();
    }
    _p?.setString('kids_stars', jsonEncode({for (final e in stars.entries) '${e.key}': e.value}));
    notifyListeners();
  }

  /// Days in a row with a lesson, counting back from today (or from yesterday when today has none yet).
  int get streak {
    var d = DateTime.now();
    if ((days[dayKey(d)]?[1] ?? 0) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while ((days[dayKey(d)]?[1] ?? 0) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  void setIntroSeen() {
    introSeen = true;
    _p?.setBool('kids_intro', true);
  }

  void setName(String v) {
    childName = v.trim();
    _p?.setString('kids_name', childName);
    notifyListeners();
  }

  /// The parent's code (four digits), and the account that may set a new one when it is forgotten.
  void setCode(String v, {String account = ''}) {
    code = v;
    owner = account;
    _p?.setString('kids_code', v);
    _p?.setString('kids_owner', account);
    if (v.isEmpty) setLocked(false);
    notifyListeners();
  }

  void setLocked(bool v) {
    locked = v && code.isNotEmpty;
    _p?.setBool('kids_locked', locked);
    notifyListeners();
  }
}
