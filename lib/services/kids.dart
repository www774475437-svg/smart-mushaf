import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';

/// «وضع الأطفال»: a road of small stages, from shapes and letters to memorising the Quran.
///
/// Open on the phones, iPhone and Android, the stores' builds too (he said so on 2026-12-31; until then it was in
/// TestFlight alone). A parent opens it and locks it with his code; the app itself stays an app for adults.
const bool _storeBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');
bool get kKidsOn =>
    KidsStore.debugOn || (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android));

/// Whether the child's few numbers (stages, stars, minutes) go to the developer with the day's paper. Only in his own
/// trial builds: from the stores' builds nothing of a child's leaves the phone.
bool get kKidsSends => KidsStore.debugOn || !_storeBuild;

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
enum KidKind { letter, sound, ayah, rule, pair, word, shape, twins, alike, forms, opening, line, habit, review, test, link }

/// The words a child first puts together, each of three letters with a short vowel on every one, so that
/// nothing in it is new to him. Its first two letters are the lesson of two letters that comes before it.
const List<String> kKidWords = [
  'كَتَبَ', 'ذَهَبَ', 'خَلَقَ', 'جَعَلَ', 'رَزَقَ', 'سَجَدَ', 'عَبَدَ',
  'نَصَرَ', 'شَكَرَ', 'صَبَرَ', 'دَخَلَ', 'وَجَدَ', 'أَكَلَ', 'أَمَرَ',
  'سَمِعَ', 'عَلِمَ', 'حَمِدَ', 'شَرِبَ', 'عَمِلَ', 'رَحِمَ', 'فَرِحَ',
  'حَفِظَ', 'خُلِقَ', 'كُتِبَ', 'جُمِعَ', 'نُصِرَ', 'رُزِقَ', 'ضُرِبَ',
];

/// Words that come after the lengthening is learnt, then after the sukun, the tanwin and the shadda: nothing in
/// a word is ever ahead of what the child was taught.
const List<String> kKidMaddWords = [
  'قَالَ', 'كَانَ', 'صَامَ', 'قَامَ', 'تَابَ', 'نَامَ', 'زَارَ',
  'يَقُولُ', 'يَصُومُ', 'يَتُوبُ', 'يَزُورُ', 'يَنَامُ', 'كِتَابِي', 'صَلَاتِي',
];
const List<String> kKidSukunWords = [
  'أَنْتَ', 'نَحْنُ', 'قَلْبِي', 'بَيْتِي', 'أَكْتُبُ', 'أَذْهَبُ', 'يَلْعَبُ',
  'يَشْرَبُ', 'يَجْلِسُ', 'أَسْمَعُ', 'يَفْتَحُ', 'أَشْكُرُ', 'مَدْرَسَتِي', 'مَسْجِدِي',
];
const List<String> kKidTanwinWords = [
  'قَلَمٌ', 'وَلَدٌ', 'جَبَلٌ', 'قَمَرٌ', 'كِتَابٌ', 'بَابٌ', 'بَيْتٌ',
  'شَمْسٌ', 'نُورٌ', 'مَسْجِدٌ', 'عِلْمٌ', 'طَعَامٌ', 'كَرِيمٌ', 'رَسُولٌ',
];
const List<String> kKidShaddaWords = [
  'رَبِّي', 'نَبِيٌّ', 'جَنَّةٌ', 'سُنَّةٌ', 'حَجٌّ', 'حَقٌّ', 'كُلُّ',
  'عَلَّمَ', 'صَلَّى', 'مُحَمَّدٌ', 'مُعَلِّمٌ', 'السَّلَامُ', 'الصَّلَاةُ', 'التَّوْبَةُ',
];

/// All the words of the road in one list: a word is known by its place here.
final List<String> kKidAllWords = [...kKidWords, ...kKidMaddWords, ...kKidSukunWords, ...kKidTanwinWords, ...kKidShaddaWords];

/// Short sentences, read whole.
const List<String> kKidLines = [
  'اللَّهُ رَبِّي', 'الْإِسْلَامُ دِينِي', 'مُحَمَّدٌ ﷺ نَبِيِّي', 'الْقُرْآنُ كِتَابِي', 'الْكَعْبَةُ قِبْلَتِي', 'أُحِبُّ اللَّهَ وَرَسُولَهُ', 'أُحِبُّ أُمِّي وَأَبِي',
  'أُصَلِّي مَعَ أَبِي', 'أَذْهَبُ إِلَى الْمَسْجِدِ', 'أَقْرَأُ الْقُرْآنَ', 'أَحْفَظُ سُورَةً', 'أَغْسِلُ يَدَيَّ', 'آكُلُ بِيَمِينِي', 'أُسَاعِدُ أُمِّي',
  'أَصْدُقُ وَلَا أَكْذِبُ', 'أَنَامُ مُبَكِّرًا', 'أُسَلِّمُ عَلَى جَارِي', 'أَتَوَضَّأُ ثُمَّ أُصَلِّي', 'أُرَتِّبُ غُرْفَتِي', 'أُحِبُّ إِخْوَتِي', 'أَحْمَدُ اللَّهَ وَأَشْكُرُهُ',
];

/// A good habit of the Muslim child: what is asked, what is said or done, and where it comes from.
class KidHabit {
  final String title, ask, answer, from;

  /// The wrong answers offered beside it; empty to take the answers of other habits.
  final List<String> wrong;
  const KidHabit(this.title, this.ask, this.answer, this.from, [this.wrong = const []]);
}

const List<KidHabit> kKidHabits = [
  KidHabit('قبل الطعام', 'ماذا أقول قبل الطعام؟', 'بِاسْمِ اللَّهِ', 'متفق عليه'),
  KidHabit('باليمين', 'بأيّ يد آكل؟', 'بِيَدِي الْيُمْنَى', 'متفق عليه', ['بِيَدِي الْيُسْرَى']),
  KidHabit('بعد الطعام', 'ماذا أقول بعد الطعام؟', 'الْحَمْدُ لِلَّهِ', 'رواه مسلم'),
  KidHabit('السلام', 'ماذا أقول إذا لقيت مسلمًا؟', 'السَّلَامُ عَلَيْكُمْ', 'متفق عليه'),
  KidHabit('ردّ السلام', 'بماذا أردّ السلام؟', 'وَعَلَيْكُمُ السَّلَامُ وَرَحْمَةُ اللَّهِ', 'متفق عليه', ['يَرْحَمُكَ اللَّهُ', 'بِاسْمِ اللَّهِ']),
  KidHabit('العطاس', 'ماذا أقول إذا عطست؟', 'الْحَمْدُ لِلَّهِ', 'رواه البخاري'),
  KidHabit('من عطس', 'ماذا أقول لمن عطس وحمد الله؟', 'يَرْحَمُكَ اللَّهُ', 'رواه البخاري'),
  KidHabit('قبل النوم', 'ماذا أقول عند النوم؟', 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا', 'رواه البخاري'),
  KidHabit('عند الاستيقاظ', 'ماذا أقول إذا استيقظت؟', 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ', 'رواه البخاري'),
  KidHabit('دخول المسجد', 'ماذا أقول إذا دخلت المسجد؟', 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ', 'رواه مسلم'),
  KidHabit('الخروج من المسجد', 'ماذا أقول إذا خرجت من المسجد؟', 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ', 'رواه مسلم'),
  KidHabit('دخول الخلاء', 'ماذا أقول قبل دخول الخلاء؟', 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ', 'متفق عليه'),
  KidHabit('الشكر', 'ماذا أقول لمن أحسن إليّ؟', 'جَزَاكَ اللَّهُ خَيْرًا', 'رواه الترمذي'),
  KidHabit('إذا أخطأت', 'ماذا أقول إذا أخطأت؟', 'أَسْتَغْفِرُ اللَّهَ', 'من القرآن والسنة'),
];

/// The first things of all, before the letters: shapes, and where a dot stands and how many dots there are, for
/// that is what tells a letter from its sister. A shape is written '#circle' and drawn by the page.
const List<(String, String, String)> kKidShapes = [
  ('#circle', 'دَائِرَة', 'الدَّائِرَةُ'),
  ('#square', 'مُرَبَّعْ', 'الْمُرَبَّعُ'),
  ('#triangle', 'مُثَلَّثْ', 'الْمُثَلَّثُ'),
  ('#line', 'خَطّْ', 'الْخَطُّ'),
  ('#dot1', 'نُقْطَةٌ وَاحِدَةْ', 'النُّقْطَةُ الْوَاحِدَةُ'),
  ('#dot2', 'نُقْطَتَانْ', 'النُّقْطَتَانِ'),
  ('#dot3', 'ثَلَاثُ نِقَاطْ', 'النِّقَاطُ الثَّلَاثُ'),
  ('#above', 'نُقْطَةٌ فَوْقْ', 'النُّقْطَةُ الَّتِي فَوْقَ الْخَطِّ'),
  ('#below', 'نُقْطَةٌ تَحْتْ', 'النُّقْطَةُ الَّتِي تَحْتَ الْخَطِّ'),
];

/// The stages of the shapes: the title of each, and the shapes it teaches.
const List<(String, List<int>)> kKidShapeStages = [
  ('الدائرة', [0]),
  ('المربع', [1]),
  ('المثلث', [2]),
  ('الخط', [3]),
  ('كم نقطة؟', [4, 5, 6]),
  ('فوق وتحت', [7, 8]),
];

/// Letters of one drawing, told apart by their dots; and letters whose sounds are close.
const List<List<int>> kKidTwins = [[1, 2, 3], [1, 24, 27], [4, 5, 6], [7, 8], [9, 10], [11, 12], [13, 14], [15, 16], [17, 18], [19, 20]];
const List<List<int>> kKidAlikes = [[11, 13], [2, 15], [7, 14], [8, 16, 10], [3, 11], [5, 25], [21, 20], [0, 17]];

/// How many dots a letter carries.
const Map<int, int> kKidDots = {1: 1, 2: 2, 3: 3, 4: 1, 6: 1, 8: 1, 10: 1, 12: 3, 14: 1, 16: 1, 18: 1, 19: 1, 20: 2, 24: 1, 27: 2};

/// The letters a surah opens with, each a whole ayah: surah and ayah.
const List<(int, int)> kKidOpenings = [(2, 1), (20, 1), (36, 1), (40, 1), (26, 1), (42, 2), (7, 1), (19, 1)];

/// A written word cut into its letters, each with its vowel.
List<String> kidPieces(String w) => [for (final m in RegExp('[\u0621-\u064A][\u064B-\u0652]*').allMatches(w)) m.group(0)!];
String kidPair(int i) => kidPieces(kKidWords[i]).take(2).join();

/// A word cut into the parts a child sounds one after another: a letter with its vowel, and with it the letter
/// that lengthens it or the still letter that closes it.
List<String> kidParts(String w) {
  final out = <String>[];
  for (final p in kidPieces(w)) {
    final still = p.length == 1 || (p.length == 2 && p[1] == '\u0652');
    if (still && out.isNotEmpty) {
      out[out.length - 1] += p;
    } else {
      out.add(p);
    }
  }
  return out;
}

/// The lessons of the sounds, in the order they are taught: its name, and how a letter is written in it
/// (one or more pieces to read).
class KidSound {
  final String id, title, note;
  final List<String> Function(String base) forms;
  const KidSound(this.id, this.title, this.note, this.forms);
}

/// A letter with a mark on it. The alif carries a hamza, and it goes under the alif with a kasra.
String _on(String ch, String mark) => ch != 'ا' ? '$ch$mark' : (mark.contains(RegExp('[\u0650\u064D]')) ? 'إ$mark' : 'أ$mark');

final List<KidSound> kKidSounds = [
  KidSound('fatha', 'الفتحة', 'خطّ صغير فوق الحرف', (c) => [_on(c, '\u064E')]),
  KidSound('damma', 'الضمة', 'واو صغيرة فوق الحرف', (c) => [_on(c, '\u064F')]),
  KidSound('kasra', 'الكسرة', 'خطّ صغير تحت الحرف', (c) => [_on(c, '\u0650')]),
  KidSound('three', 'الحركات الثلاث', 'الفتحة ثم الضمة ثم الكسرة', (c) => [_on(c, '\u064E'), _on(c, '\u064F'), _on(c, '\u0650')]),
  KidSound('sukun', 'السكون', 'الحرف الساكن يُنطق بعد حرف متحرك', (c) => ['أَ${_on(c, '\u0652')}', 'أُ${_on(c, '\u0652')}', 'إِ${_on(c, '\u0652')}']),
  KidSound('tanwin', 'التنوين', 'نون ساكنة تُنطق ولا تُكتب', (c) => [c == 'ا' ? 'أً' : '$c\u064Bا', _on(c, '\u064C'), _on(c, '\u064D')]),
  KidSound('madd', 'المد', 'نُطيل الصوت بالألف والواو والياء', (c) => [c == 'ا' ? 'آ' : '$c\u064Eا', '${_on(c, '\u064F')}و', '${_on(c, '\u0650')}ي']),
  KidSound('shadda', 'الشدة', 'الحرف المشدّد حرفان: ساكن ثم متحرك', (c) => ['أَ${_on(c, '\u0651\u064E')}', 'أَ${_on(c, '\u0651\u064F')}', 'أَ${_on(c, '\u0651\u0650')}']),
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

/// How strong the road is, as the parent chooses: light for the very small, medium, and strong for one who takes
/// more. It changes how much is asked in a lesson, what a test wants, what is repeated of what was missed, and how
/// far the road goes (the strong one goes on to the whole Quran).
class KidLevel {
  final String name, note;

  /// Choices offered in a question; the questions of a sound, of a review and of a test.
  final int choices, asks, review, test;

  /// Out of a hundred: what a test must reach to be passed.
  final int pass;

  /// Stages a day that make the day's goal.
  final int goal;

  /// What was missed comes back at the end of the same lesson until it is answered right.
  final bool again;

  /// What is due of the old mistakes must be gone over before a new stage opens.
  final bool gate;

  /// How many times an ayah is heard before it is ordered and recited.
  final int hear;
  const KidLevel(this.name, this.note, {required this.choices, required this.asks, required this.review, required this.test, required this.pass, required this.goal, required this.again, required this.gate, required this.hear});
}

const List<KidLevel> kKidLevels = [
  KidLevel('خفيف', 'للصغير من ثلاث سنوات: سؤال أو سؤالان في المرحلة، وخيارات قليلة، ولا يتعبه شيء.', choices: 2, asks: 1, review: 4, test: 5, pass: 50, goal: 2, again: false, gate: false, hear: 3),
  KidLevel('متوسط', 'لمن يعرف بعض الحروف: أسئلة أكثر، وما أخطأ فيه يعود إليه، واختبار بعد كل مجموعة.', choices: 3, asks: 2, review: 6, test: 8, pass: 70, goal: 4, again: true, gate: false, hear: 3),
  KidLevel('قوي', 'لمن يريد الإتقان: خيارات متشابهة، ومراجعة يومية لما أخطأ فيه قبل كل جديد، واختبارات لا تُجتاز إلا بإتقان، وطريق يمتد إلى حفظ القرآن كاملًا.', choices: 4, asks: 3, review: 10, test: 15, pass: 85, goal: 7, again: true, gate: true, hear: 4),
];

/// One stage of the road.
class KidStage {
  final int index;
  final KidKind kind;

  /// What the stage is called in what is kept: it stays the same wherever the stage stands on the road, so a road
  /// made longer or put in another order never touches what the child has done.
  final String id;

  /// The letter (0..27) of a letter or sound stage.
  final int letter;

  /// The lesson of sounds (index in [kKidSounds]) of a sound stage.
  final int sound;

  /// The ayah of an ayah stage; the first ayah of a stage that links ayat.
  final int g;

  /// The word (index in [kKidAllWords]) of a stage of two letters or of a word.
  final int word;

  /// The rule (index in [kKidRules]) of a tajweed stage.
  final int rule;

  /// The place of the stage in the list of its own kind (shapes, families of letters, habits, sentences), and how
  /// many ayat a linking stage holds.
  final int n;

  /// What a review or a test asks about: keys of [KidItem].
  final List<String> pool;

  /// The name of a review or a test.
  final String name;

  /// The first stage of a group shows the group's name on the road.
  final String? group;

  /// The last stage of a group: finishing it gives a gift.
  final bool gift;
  const KidStage(this.index, this.kind, {this.id = '', this.letter = 0, this.sound = 0, this.g = 0, this.rule = 0, this.word = 0, this.n = 0, this.pool = const [], this.name = '', this.group, this.gift = false});

  String get title => switch (kind) {
        KidKind.letter => 'حرف ${kKidLetters[letter].name}',
        KidKind.sound => '${kKidLetters[letter].ch}  ${kKidSounds[sound].title}',
        KidKind.ayah || KidKind.opening => '${surahName(QuranData.I.ayahs[g].s)} ${QuranData.I.ayahs[g].a}',
        KidKind.rule => kKidRules[rule].title,
        KidKind.pair => 'حرفان: ${kidPair(word)}',
        KidKind.word => 'كلمة: ${kKidAllWords[word]}',
        KidKind.shape => kKidShapeStages[n].$1,
        KidKind.twins => [for (final l in kKidTwins[n]) kKidLetters[l].ch].join(' '),
        KidKind.alike => [for (final l in kKidAlikes[n]) kKidLetters[l].ch].join(' '),
        KidKind.forms => [for (var l = n * 4; l < n * 4 + 4; l++) kKidLetters[l].ch].join(' '),
        KidKind.line => 'جملة: ${kKidLines[n]}',
        KidKind.habit => kKidHabits[n].title,
        KidKind.review || KidKind.test => name,
        KidKind.link => 'وصل ${surahName(QuranData.I.ayahs[g].s)}',
      };

  /// What the round mark of the stage shows on the road.
  String get mark => switch (kind) {
        KidKind.letter => kKidLetters[letter].ch,
        KidKind.sound => kKidSounds[sound].forms(kKidLetters[letter].ch).first,
        KidKind.ayah => '${QuranData.I.ayahs[g].a}',
        KidKind.opening => _bareOpening(QuranData.I.ayahs[g].text),
        KidKind.rule => kKidRules[rule].mark,
        KidKind.pair => kidPair(word),
        KidKind.word => kKidAllWords[word],
        KidKind.shape => kKidShapes[kKidShapeStages[n].$2.first].$1,
        KidKind.twins || KidKind.alike || KidKind.forms => title.split(' ').take(3).join(),
        KidKind.line => kKidLines[n].split(' ').first,
        KidKind.habit || KidKind.review || KidKind.test || KidKind.link => '',
      };
}

/// The opening letters alone, without the marks of recitation.
String _bareOpening(String t) => t.replaceAll(RegExp('[^\u0621-\u064A]'), '');

/// Something a child is asked about: a letter's name, a letter with a sound, two letters, a word, a sentence, a
/// habit or a shape. It is known by a short key, so a mistake in it can be kept and brought back days later.
///   n:3  s:0:3:0  p:5  w:12  l:4  h:2  x:1
class KidItem {
  final String key, kind;
  final List<int> at;
  KidItem(this.key)
      : kind = key.split(':').first,
        at = [for (final x in key.split(':').skip(1)) int.parse(x)];

  /// As it is written on a choice.
  String get show => switch (kind) {
        'n' => kKidLetters[at[0]].ch,
        's' => kKidSounds[at[0]].forms(kKidLetters[at[1]].ch)[at[2]],
        'p' => kidPair(at[0]),
        'w' => kKidAllWords[at[0]],
        'l' => kKidLines[at[0]],
        'h' => kKidHabits[at[0]].answer,
        _ => kKidShapes[at[0]].$1,
      };

  /// The recording that says it.
  String get clip => switch (kind) {
        'n' => 'n${_two(at[0])}',
        's' => at[0] == 3 ? 's${at[2]}_${_two(at[1])}_0' : 's${at[0]}_${_two(at[1])}_${at[2]}',
        'p' => 'p${_two(at[0])}',
        'w' => 'w${at[0].toString().padLeft(3, '0')}',
        'l' => 'l${_two(at[0])}',
        'h' => 'h${_two(at[0])}',
        _ => 'x${at[0]}',
      };

  /// The recording that asks for it by name («أين حرف الباء؟»), where there is one.
  String? get askClip => switch (kind) { 'n' => 'an${_two(at[0])}', 'x' => 'ax${at[0]}', 'h' => 'ah${_two(at[0])}', _ => null };

  /// What the phone's own voice reads when the recording is not at hand.
  String get say => switch (kind) {
        'n' => kKidLetters[at[0]].name,
        'x' => kKidShapes[at[0]].$2,
        _ => show,
      };

  /// Others it may be mistaken for. The close ones come first when [near] is asked: letters of the same drawing
  /// or of a close sound, the same letter with another vowel, words of its own list.
  List<String> others(int n, math.Random rnd, {bool near = true}) {
    List<String> pick(Iterable<String> close, Iterable<String> far) {
      final a = close.where((k) => k != key).toSet().toList()..shuffle(rnd);
      final b = far.where((k) => k != key && !a.contains(k)).toSet().toList()..shuffle(rnd);
      final out = <String>[], seen = {show};
      for (final k in near ? [...a, ...b] : [...b, ...a]) {
        if (out.length >= n) break;
        if (seen.add(KidItem(k).show)) out.add(k);
      }
      return out;
    }

    switch (kind) {
      case 'n':
        return pick([for (final f in kKidTwins) if (f.contains(at[0])) for (final l in f) 'n:$l'], [for (var l = 0; l < 28; l++) 'n:$l']);
      case 's':
        final sister = [for (final f in [...kKidAlikes, ...kKidTwins]) if (f.contains(at[1])) for (final l in f) 's:${at[0]}:$l:${at[2]}'];
        final forms = kKidSounds[at[0]].forms(kKidLetters[at[1]].ch).length;
        final vowel = forms > 1 ? [for (var f = 0; f < forms; f++) 's:${at[0]}:${at[1]}:$f'] : [for (var s = 0; s < 3; s++) 's:$s:${at[1]}:0'];
        return pick([...vowel, ...sister], [for (var l = 0; l < 28; l++) 's:${at[0]}:$l:${at[2]}']);
      case 'p':
        return pick(const [], [for (var k = 0; k < kKidWords.length; k++) 'p:$k']);
      case 'w':
        final f = at[0] < 28 ? (at[0] ~/ 7 * 7, 7) : (28 + (at[0] - 28) ~/ 14 * 14, 14);
        return pick([for (var k = f.$1; k < f.$1 + f.$2; k++) 'w:$k'], [for (var k = 0; k < kKidAllWords.length; k++) 'w:$k']);
      case 'l':
        return pick(const [], [for (var k = 0; k < kKidLines.length; k++) 'l:$k']);
      case 'h':
        return pick(const [], [for (var k = 0; k < kKidHabits.length; k++) 'h:$k']);
      default:
        // a shape among shapes, a count of dots among counts
        final f = [for (final s in kKidShapeStages) if (s.$2.contains(at[0]) && s.$2.length > 1) ...s.$2];
        return pick([for (final k in f) 'x:$k'], [for (var k = 0; k < (at[0] < 4 ? 4 : kKidShapes.length); k++) 'x:$k']);
    }
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// The letter's name with «ال», as it stands after «حرف»: الْبَاءِ، الضَّادِ.
String kidTheLetter(int l) {
  final n = kKidLetters[l].name;
  const sun = 'تثدذرزسشصضطظلن';
  return sun.contains(n[0]) ? 'ال${n[0]}\u0651${n.substring(1)}\u0650' : 'الْ$n\u0650';
}

/// The words of the teacher between the lessons, each a recording of its own.
const Map<String, String> kKidTalk = {
  'good0': 'أَحْسَنْتَ!',
  'good1': 'مُمْتَازٌ!',
  'good2': 'مَا شَاءَ اللَّهُ!',
  'good3': 'أَحْسَنْتَ، بَارَكَ اللَّهُ فِيكَ.',
  'good4': 'إِجَابَةٌ صَحِيحَةٌ.',
  'again0': 'حَاوِلْ مَرَّةً أُخْرَى.',
  'again1': 'اسْمَعْ جَيِّدًا، ثُمَّ اخْتَرْ.',
  'done': 'أَحْسَنْتَ، أَكْمَلْتَ الْمَرْحَلَةَ!',
  'gift': 'هَذِهِ هَدِيَّةٌ لَكَ!',
  'pass': 'مَا شَاءَ اللَّهُ، نَجَحْتَ فِي الِاخْتِبَارِ!',
  'fail': 'رَاجِعْ مَا أَخْطَأْتَ فِيهِ، ثُمَّ أَعِدِ الِاخْتِبَارَ.',
  'listenpick': 'اسْمَعْ، ثُمَّ اخْتَرْ مَا سَمِعْتَ.',
  'trace': 'ارْسُمْ بِإِصْبَعِكَ فَوْقَ الْخَطِّ.',
  'sayit': 'الْآنَ قُلْ أَنْتَ.',
  'readit': 'اقْرَأْ.',
  'build': 'رَكِّبِ الْكَلِمَةَ مِنْ حُرُوفِهَا.',
  'buildline': 'رَتِّبِ الْكَلِمَاتِ.',
  'dots': 'كَمْ نُقْطَةً لِهَذَا الْحَرْفِ؟',
  'whichword': 'أَيُّ كَلِمَةٍ فِيهَا هَذَا الْحَرْفُ؟',
  'forms': 'هَكَذَا يُكْتَبُ الْحَرْفُ فِي الْكَلِمَةِ.',
  'listenayah': 'اسْتَمِعْ إِلَى الْآيَةِ، وَرَدِّدْ مَعَهَا.',
  'orderayah': 'رَتِّبْ كَلِمَاتِ الْآيَةِ.',
  'recite': 'اقْرَأِ الْآيَةَ مِنْ حِفْظِكَ.',
  'gap': 'مَا الْكَلِمَةُ النَّاقِصَةُ؟',
  'next': 'مَا الْآيَةُ الَّتِي بَعْدَهَا؟',
  'review': 'هَيَّا نُرَاجِعْ مَا تَعَلَّمْنَاهُ.',
  'test': 'حَانَ وَقْتُ الِاخْتِبَارِ، فَكِّرْ جَيِّدًا.',
  'hello': 'السَّلَامُ عَلَيْكُمْ، هَيَّا نَتَعَلَّمْ!',
  'goal': 'أَحْسَنْتَ، أَتْمَمْتَ هَدَفَ الْيَوْمِ!',
  'whichrule': 'مَا حُكْمُ التَّجْوِيدِ فِي هَذَا الْمِثَالِ؟',
  'whichex': 'أَيُّ مِثَالٍ فِيهِ هَذَا الْحُكْمُ؟',
};

/// The questions of the habits, the lessons of the sounds and the rules of tajweed, written with every vowel, as
/// the teacher says them.
const List<String> _askSaid = [
  'مَاذَا أَقُولُ قَبْلَ الطَّعَامِ؟', 'بِأَيِّ يَدٍ آكُلُ؟', 'مَاذَا أَقُولُ بَعْدَ الطَّعَامِ؟', 'مَاذَا أَقُولُ إِذَا لَقِيتُ مُسْلِمًا؟', 'بِمَاذَا أَرُدُّ السَّلَامَ؟',
  'مَاذَا أَقُولُ إِذَا عَطَسْتُ؟', 'مَاذَا أَقُولُ لِمَنْ عَطَسَ وَحَمِدَ اللَّهَ؟', 'مَاذَا أَقُولُ عِنْدَ النَّوْمِ؟', 'مَاذَا أَقُولُ إِذَا اسْتَيْقَظْتُ؟',
  'مَاذَا أَقُولُ إِذَا دَخَلْتُ الْمَسْجِدَ؟', 'مَاذَا أَقُولُ إِذَا خَرَجْتُ مِنَ الْمَسْجِدِ؟', 'مَاذَا أَقُولُ قَبْلَ دُخُولِ الْخَلَاءِ؟', 'مَاذَا أَقُولُ لِمَنْ أَحْسَنَ إِلَيَّ؟', 'مَاذَا أَقُولُ إِذَا أَخْطَأْتُ؟',
];
const List<String> _soundSaid = [
  'الْفَتْحَةُ: خَطٌّ صَغِيرٌ فَوْقَ الْحَرْفِ.', 'الضَّمَّةُ: وَاوٌ صَغِيرَةٌ فَوْقَ الْحَرْفِ.', 'الْكَسْرَةُ: خَطٌّ صَغِيرٌ تَحْتَ الْحَرْفِ.', 'الْحَرَكَاتُ الثَّلَاثُ: الْفَتْحَةُ، ثُمَّ الضَّمَّةُ، ثُمَّ الْكَسْرَةُ.',
  'السُّكُونُ: نَنْطِقُ الْحَرْفَ بِلَا حَرَكَةٍ.', 'التَّنْوِينُ: نُونٌ سَاكِنَةٌ نَنْطِقُهَا وَلَا نَكْتُبُهَا.', 'الْمَدُّ: نُطِيلُ الصَّوْتَ بِالْأَلِفِ وَالْوَاوِ وَالْيَاءِ.', 'الشَّدَّةُ: الْحَرْفُ الْمُشَدَّدُ حَرْفَانِ: سَاكِنٌ، ثُمَّ مُتَحَرِّكٌ.',
];
const List<String> _ruleSaid = [
  'الْإِظْهَارُ: تُنْطَقُ النُّونُ السَّاكِنَةُ أَوِ التَّنْوِينُ وَاضِحَةً بِلَا غُنَّةٍ، إِذَا جَاءَ بَعْدَهَا حَرْفٌ مِنْ حُرُوفِ الْحَلْقِ السِّتَّةِ.',
  'الْإِدْغَامُ: تَدْخُلُ النُّونُ السَّاكِنَةُ أَوِ التَّنْوِينُ فِي الْحَرْفِ الَّذِي بَعْدَهَا، إِذَا كَانَ مِنْ حُرُوفِ يَرْمُلُونَ.',
  'الْإِقْلَابُ: تُقْلَبُ النُّونُ السَّاكِنَةُ أَوِ التَّنْوِينُ مِيمًا مُخْفَاةً مَعَ غُنَّةٍ، إِذَا جَاءَ بَعْدَهَا حَرْفُ الْبَاءِ.',
  'الْإِخْفَاءُ: تُنْطَقُ النُّونُ السَّاكِنَةُ أَوِ التَّنْوِينُ بَيْنَ الْإِظْهَارِ وَالْإِدْغَامِ مَعَ غُنَّةٍ، عِنْدَ بَقِيَّةِ الْحُرُوفِ.',
  'الْإِخْفَاءُ الشَّفَوِيُّ: تُخْفَى الْمِيمُ السَّاكِنَةُ مَعَ غُنَّةٍ، إِذَا جَاءَ بَعْدَهَا حَرْفُ الْبَاءِ.',
  'إِدْغَامُ الْمِثْلَيْنِ: تَدْخُلُ الْمِيمُ السَّاكِنَةُ فِي الْمِيمِ الَّتِي بَعْدَهَا، فَتَصِيرَانِ مِيمًا وَاحِدَةً مُشَدَّدَةً مَعَ غُنَّةٍ.',
  'الْإِظْهَارُ الشَّفَوِيُّ: تُنْطَقُ الْمِيمُ السَّاكِنَةُ وَاضِحَةً بِلَا غُنَّةٍ، عِنْدَ كُلِّ الْحُرُوفِ غَيْرَ الْبَاءِ وَالْمِيمِ.',
  'الْغُنَّةُ: صَوْتٌ يَخْرُجُ مِنَ الْأَنْفِ، فِي النُّونِ وَالْمِيمِ الْمُشَدَّدَتَيْنِ، وَمِقْدَارُهُ حَرَكَتَانِ.',
  'الْقَلْقَلَةُ: اهْتِزَازُ الْحَرْفِ عِنْدَ نُطْقِهِ سَاكِنًا، وَحُرُوفُهَا خَمْسَةٌ، يَجْمَعُهَا قَوْلُكَ: قُطْبُ جَدٍ.',
  'الْمَدُّ الْمُتَّصِلُ: أَنْ يَأْتِيَ الْهَمْزُ بَعْدَ حَرْفِ الْمَدِّ فِي كَلِمَةٍ وَاحِدَةٍ، فَيُمَدُّ أَرْبَعَ حَرَكَاتٍ أَوْ خَمْسًا.',
  'الْمَدُّ الْمُنْفَصِلُ: أَنْ يَكُونَ حَرْفُ الْمَدِّ فِي آخِرِ الْكَلِمَةِ، وَالْهَمْزُ فِي أَوَّلِ الْكَلِمَةِ الَّتِي بَعْدَهَا، فَيُمَدُّ أَرْبَعَ حَرَكَاتٍ أَوْ خَمْسًا.',
  'لَامُ اسْمِ اللَّهِ: تُفَخَّمُ اللَّامُ إِذَا كَانَ قَبْلَهَا فَتْحٌ أَوْ ضَمٌّ، وَتُرَقَّقُ إِذَا كَانَ قَبْلَهَا كَسْرٌ.',
];

/// Every recording of the road: its name, and the words said in it. The voices are made from this list
/// (tool/kids), and the phone's own voice reads the same words where a recording has not come yet.
Map<String, String> kidClips() {
  final out = <String, String>{};
  void item(String key) {
    final it = KidItem(key);
    out[it.clip] ??= it.say;
  }

  for (var l = 0; l < 28; l++) {
    item('n:$l');
    out['tn${_two(l)}'] = 'هَذَا حَرْفُ ${kidTheLetter(l)}.';
    out['an${_two(l)}'] = 'أَيْنَ حَرْفُ ${kidTheLetter(l)}؟';
    for (var s = 0; s < kKidSounds.length; s++) {
      for (var f = 0; f < kKidSounds[s].forms(kKidLetters[l].ch).length; f++) {
        item('s:$s:$l:$f');
      }
    }
  }
  for (var k = 0; k < kKidShapes.length; k++) {
    item('x:$k');
    out['ax$k'] = 'أَيْنَ ${kKidShapes[k].$3}؟';
  }
  for (var k = 0; k < kKidWords.length; k++) {
    item('p:$k');
  }
  for (var k = 0; k < kKidAllWords.length; k++) {
    item('w:$k');
  }
  for (var k = 0; k < kKidLines.length; k++) {
    item('l:$k');
  }
  for (var k = 0; k < kKidHabits.length; k++) {
    item('h:$k');
    out['ah${_two(k)}'] = _askSaid[k];
  }
  for (var k = 0; k < kKidRules.length; k++) {
    out['r${_two(k)}'] = _ruleSaid[k];
  }
  for (var k = 0; k < kKidSounds.length; k++) {
    out['d$k'] = _soundSaid[k];
  }
  for (final e in kKidTalk.entries) {
    out['c_${e.key}'] = e.value;
  }
  return out;
}

/// The road itself, for a level (0 light, 1 medium, 2 strong).
///
/// It goes as a child is taught at school and in the old primers: shapes and dots first; the letters, seven at a
/// time; letters that look alike and letters that sound alike; the letter in its places in a word; the opening
/// letters of the surahs; the three short vowels, two letters together and short words; then the lengthening,
/// the sukun, the tanwin and the shadda, each with words that need nothing beyond it; short sentences; tajweed.
/// Once the child reads with vowels, every seven stages are followed by a short surah, ayah by ayah, and its ayat
/// are linked; after each group comes a review and a test, and a good habit to carry into the day.
List<KidStage> buildKidRoad([int level = 1]) {
  final q = QuranData.I;
  final out = <KidStage>[];
  final deep = level > 0;
  void add(KidKind kind, String id, {int letter = 0, int sound = 0, int g = 0, int rule = 0, int word = 0, int n = 0, List<String> pool = const [], String name = '', String? group, bool gift = false}) =>
      out.add(KidStage(out.length, kind, id: id, letter: letter, sound: sound, g: g, rule: rule, word: word, n: n, pool: pool, name: name, group: group, gift: gift));

  // the short surahs in the order children learn them: الفاتحة, then from الناس upward
  final surahs = <int>[1, for (var s = 114; s >= 67; s--) s, if (level == 2) for (var s = 66; s >= 2; s--) s];
  var si = 0, hi = 0;
  void habit() {
    if (hi >= kKidHabits.length) return;
    add(KidKind.habit, 'H$hi', n: hi, group: 'عادة طيبة');
    hi++;
  }

  void surah() {
    if (si >= surahs.length) return;
    final s = surahs[si++];
    final n = (s == 114 ? q.ayahs.length : q.surahStart[s + 1]) - q.surahStart[s];
    var from = 1;
    for (var a = 1; a <= n; a++) {
      add(KidKind.ayah, 'A${q.gOf(s, a)}', g: q.gOf(s, a), group: a == 1 ? 'سورة ${surahName(s)}' : null, gift: a == n && !deep);
      // the ayat are joined, ten at a time in the long surahs, so that each brings the next
      if (deep && n > 2 && (a == n || (a % 10 == 0 && n - a > 3))) {
        add(KidKind.link, 'Q$s.$from', g: q.gOf(s, from), n: a - from + 1, gift: a == n);
        from = a + 1;
      }
    }
  }

  void review(String id, String name, List<String> pool) => add(KidKind.review, 'V$id', pool: pool, name: name);
  void test(String id, String name, List<String> pool) => add(KidKind.test, 'T$id', pool: pool, name: name, gift: true);

  // shapes and dots
  for (var k = 0; k < kKidShapeStages.length; k++) {
    add(KidKind.shape, 'X$k', n: k, group: k == 0 ? 'الأشكال' : null, gift: k == kKidShapeStages.length - 1);
  }
  habit();
  // the letters, seven at a time
  for (var f = 0; f < 28; f += 7) {
    for (var l = f; l < f + 7; l++) {
      add(KidKind.letter, 'L$l', letter: l, group: l == f ? 'الحروف ${f ~/ 7 + 1}' : null);
    }
    final these = [for (var l = f; l < f + 7; l++) 'n:$l'];
    review('L$f', 'مراجعة الحروف ${f ~/ 7 + 1}', these);
    test('L$f', 'اختبار الحروف ${f ~/ 7 + 1}', [...these, if (deep) for (var l = 0; l < f; l++) 'n:$l']);
    habit();
  }
  // the ones alike to the eye, then alike to the ear
  for (var k = 0; k < kKidTwins.length; k++) {
    add(KidKind.twins, 'D$k', n: k, group: k == 0 ? 'حروف متشابهة' : null, gift: !deep && k == kKidTwins.length - 1);
  }
  if (deep) {
    for (var k = 0; k < kKidAlikes.length; k++) {
      add(KidKind.alike, 'E$k', n: k, group: k == 0 ? 'أصوات متقاربة' : null);
    }
    test('all', 'اختبار الحروف كلها', [for (var l = 0; l < 28; l++) 'n:$l']);
  }
  for (var k = 0; k < 7; k++) {
    add(KidKind.forms, 'F$k', n: k, group: k == 0 ? 'الحرف في الكلمة' : null, gift: k == 6);
  }
  habit();
  if (deep) {
    for (var k = 0; k < kKidOpenings.length; k++) {
      final (s, a) = kKidOpenings[k];
      add(KidKind.opening, 'O$k', g: q.gOf(s, a), n: k, group: k == 0 ? 'فواتح السور' : null, gift: k == kKidOpenings.length - 1);
    }
  }
  void pairs(KidKind kind, String name) {
    for (var w = 0; w < kKidWords.length; w++) {
      add(kind, '${kind == KidKind.pair ? 'P' : 'W'}$w', word: w, group: w % 7 == 0 ? '$name ${w ~/ 7 + 1}' : null, gift: w % 7 == 6);
    }
  }

  void words(int from, int n, String name) {
    for (var w = from; w < from + n; w++) {
      add(KidKind.word, 'W$w', word: w, group: w == from ? name : null);
    }
    test('W$from', 'اختبار الكلمات', [for (var w = deep ? 0 : from; w < from + n; w++) 'w:$w']);
  }

  // the sounds: every seven letters of a sound are followed by a surah, and every sound ends in a test
  for (final k in const [0, 1, 2, 3, 6, 4, 5, 7]) {
    if (k == 3) {
      pairs(KidKind.pair, 'حرفان');
      pairs(KidKind.word, 'كلمات');
      test('W0', 'اختبار الكلمات', [for (var w = 0; w < kKidWords.length; w++) 'w:$w', for (var w = 0; w < kKidWords.length; w++) 'p:$w']);
    }
    final snd = kKidSounds[k];
    List<String> of(int a, int b) => [for (var l = a; l < b; l++) for (var f = 0; f < snd.forms(kKidLetters[l].ch).length; f++) 's:$k:$l:$f'];
    for (var f = 0; f < 28; f += 7) {
      for (var l = f; l < f + 7; l++) {
        add(KidKind.sound, 'S$k.$l', letter: l, sound: k, group: l == f ? '${snd.title} ${f ~/ 7 + 1}' : null, gift: l == f + 6);
      }
      if (deep) review('S$k.$f', 'مراجعة ${snd.title}', of(0, f + 7));
      surah();
    }
    test('S$k', 'اختبار ${snd.title}', [...of(0, 28), if (deep && k > 0 && k < 3) for (var l = 0; l < 28; l++) 's:${k - 1}:$l:0']);
    switch (k) {
      case 6:
        words(28, 14, 'كلمات بالمد');
      case 4:
        words(42, 14, 'كلمات بالسكون');
      case 5:
        words(56, 14, 'كلمات بالتنوين');
      case 7:
        words(70, 14, 'كلمات بالشدة');
    }
    habit();
  }
  for (var k = 0; k < kKidLines.length; k++) {
    add(KidKind.line, 'N$k', n: k, group: k % 7 == 0 ? 'جمل ${k ~/ 7 + 1}' : null, gift: k % 7 == 6);
    if (k % 7 == 6) surah();
  }
  // the rules of tajweed, six at a time, each six followed by a surah like the rest
  for (var f = 0; f < kKidRules.length; f += 6) {
    final to = (f + 6).clamp(0, kKidRules.length);
    for (var r = f; r < to; r++) {
      add(KidKind.rule, 'R$r', rule: r, group: r == f ? 'التجويد ${f ~/ 6 + 1}' : null, gift: r == to - 1);
    }
    surah();
  }
  while (si < surahs.length) {
    surah();
  }
  return out;
}

/// The names of the stages of the first road, in its own order: what a child did on it was kept by place alone.
List<String> kidFirstRoad() {
  final q = QuranData.I;
  final out = <String>[];
  final surahs = <int>[1, for (var s = 114; s >= 67; s--) s];
  var si = 0;
  void surah() {
    if (si >= surahs.length) return;
    final s = surahs[si++];
    final n = (s == 114 ? q.ayahs.length : q.surahStart[s + 1]) - q.surahStart[s];
    out.addAll([for (var a = 1; a <= n; a++) 'A${q.gOf(s, a)}']);
  }

  out.addAll([for (var l = 0; l < 28; l++) 'L$l']);
  for (var k = 0; k < 8; k++) {
    if (k == 3) out.addAll([for (var w = 0; w < 28; w++) 'P$w', for (var w = 0; w < 28; w++) 'W$w']);
    for (var f = 0; f < 28; f += 7) {
      out.addAll([for (var l = f; l < f + 7; l++) 'S$k.$l']);
      surah();
    }
  }
  for (var f = 0; f < kKidRules.length; f += 6) {
    out.addAll([for (var r = f; r < f + 6 && r < kKidRules.length; r++) 'R$r']);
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
  final Map<int, List<KidStage>> _roads = {};
  List<KidStage> get road => _roads[level] ??= buildKidRoad(level);

  /// How strong the road is (index in [kKidLevels]); [levelSet] once the parent has chosen it.
  int level = 1;
  bool levelSet = false;
  KidLevel get lv => kKidLevels[level];

  /// Stars of each finished stage (1..3), by the stage's name.
  final Map<String, int> stars = {};

  /// Stages gone past by passing the test of their group.
  final Set<String> passed = {};

  /// What the child missed, and when it comes back: box (0..4) and the day it is due, by the key of the item.
  final Map<String, List<int>> miss = {};

  /// Seconds spent and stages finished, day by day ('2026-12-27' -> [seconds, stages]).
  final Map<String, List<int>> days = {};
  String code = '';
  String owner = '';
  bool locked = false;
  bool introSeen = false;
  String childName = '';

  /// The folder (EveryAyah) of the reciter the ayat are heard from.
  String reciter = kKidReciters.first.$1;

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      final d = jsonDecode(p.getString('kids_days') ?? '{}') as Map<String, dynamic>;
      days
        ..clear()
        ..addAll({for (final e in d.entries) e.key: [for (final v in (e.value as List)) (v as num).toInt()]});
    } catch (_) {}
    try {
      stars.clear();
      final now = p.getString('kids_done');
      if (now != null) {
        final m = jsonDecode(now) as Map<String, dynamic>;
        stars.addAll({for (final e in m.entries) e.key: (e.value as num).toInt()});
      } else {
        // what was done on the first road, kept by place, is put under the names of its stages; the old record
        // itself is left where it is
        final m = jsonDecode(p.getString('kids_stars') ?? '{}') as Map<String, dynamic>;
        if (m.isNotEmpty) {
          await QuranData.I.load();
          final names = kidFirstRoad();
          for (final e in m.entries) {
            final i = int.tryParse(e.key) ?? -1;
            if (i >= 0 && i < names.length) stars[names[i]] = (e.value as num).toInt();
          }
          _saveStars();
        }
      }
      passed
        ..clear()
        ..addAll(p.getStringList('kids_passed') ?? const []);
      final m = jsonDecode(p.getString('kids_miss') ?? '{}') as Map<String, dynamic>;
      miss
        ..clear()
        ..addAll({for (final e in m.entries) e.key: [for (final v in (e.value as List)) (v as num).toInt()]});
    } catch (_) {}
    levelSet = p.containsKey('kids_level');
    level = (p.getInt('kids_level') ?? 1).clamp(0, 2);
    reciter = p.getString('kids_reciter') ?? kKidReciters.first.$1;
    if (!kKidReciters.any((r) => r.$1 == reciter)) reciter = kKidReciters.first.$1;
    code = p.getString('kids_code') ?? '';
    owner = p.getString('kids_owner') ?? '';
    locked = p.getBool('kids_locked') ?? false;
    introSeen = p.getBool('kids_intro') ?? false;
    childName = p.getString('kids_name') ?? '';
    notifyListeners();
  }

  bool did(int i) => stars.containsKey(road[i].id);
  bool over(int i) => did(i) || passed.contains(road[i].id);

  /// The stage the child stands at: the first one not done after the furthest one done. A stage that was added
  /// behind him stays open to be gone back to, and does not turn him back.
  int get current {
    final r = road;
    if (_curFor == (level, stars.length, passed.length)) return _cur;
    var far = -1;
    for (var i = r.length - 1; i >= 0; i--) {
      if (over(i)) {
        far = i;
        break;
      }
    }
    _curFor = (level, stars.length, passed.length);
    return _cur = (far + 1).clamp(0, r.length - 1);
  }

  (int, int, int)? _curFor;
  int _cur = 0;

  bool open(int i) => i <= current;
  int get done => stars.length;
  int get starsAll => stars.values.fold(0, (a, b) => a + b);
  int get gifts => road.where((s) => s.gift && stars.containsKey(s.id)).length;

  static String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static int dayNo([DateTime? d]) {
    final t = d ?? DateTime.now();
    return DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;
  }

  void _saveDays() => _p?.setString('kids_days', jsonEncode(days));
  void _saveStars() => _p?.setString('kids_done', jsonEncode(stars));
  void _saveMiss() => _p?.setString('kids_miss', jsonEncode(miss));

  /// Time the child spent learning is counted while a lesson is open.
  void spent(int seconds) {
    if (seconds <= 0) return;
    final d = days.putIfAbsent(dayKey(DateTime.now()), () => [0, 0]);
    d[0] += seconds;
    _saveDays();
  }

  /// A stage finished with so many stars; the best result of a stage is the one kept. True when this very stage
  /// brought the day's goal to its end.
  bool finish(KidStage s, int got) {
    final first = !stars.containsKey(s.id);
    if (got > (stars[s.id] ?? 0)) stars[s.id] = got.clamp(1, 3);
    var goal = false;
    if (first) {
      final d = days.putIfAbsent(dayKey(DateTime.now()), () => [0, 0]);
      d[1] += 1;
      goal = d[1] == lv.goal;
      _saveDays();
    }
    _saveStars();
    notifyListeners();
    return goal;
  }

  /// The test of a group passed before its stages: they are left open behind him, and he goes on from the test.
  void leap(int test) {
    for (var i = current; i < test; i++) {
      if (!did(i)) passed.add(road[i].id);
    }
    _p?.setStringList('kids_passed', passed.toList());
  }

  int get today => days[dayKey(DateTime.now())]?[1] ?? 0;

  /// What of the children's mode goes on the paper of the app's use (readers.dart), in numbers alone: the stages done and
  /// their stars, the stage reached, the days and the minutes, the last day, whether the parent has set his code and
  /// whether it is locked now, and how strong the road is. Never the child's name, his voice or what he answered. Null
  /// when no child has begun.
  Map<String, int>? get paper {
    if (stars.isEmpty && days.isEmpty) return null;
    var secs = 0, last = 0;
    for (final e in days.entries) {
      secs += e.value.isEmpty ? 0 : e.value.first;
      final d = DateTime.tryParse(e.key);
      if (d != null) last = math.max(last, dayNo(d));
    }
    return {
      'n': done, 't': starsAll, 's': current + 1, 'd': days.length, 'm': secs ~/ 60, 'l': last, //
      'p': code.isEmpty ? 0 : 1, 'o': locked ? 1 : 0, 'v': level,
    };
  }

  // ── what was missed

  static const _boxes = [1, 2, 4, 8, 16];

  /// Missed: it comes back tomorrow, however well it was known before.
  void missed(String key) {
    miss[key] = [0, dayNo() + _boxes[0]];
    _saveMiss();
  }

  /// Answered right when it came back: it comes again later and later, and then it is known.
  void knew(String key) {
    final m = miss[key];
    if (m == null || m[1] > dayNo()) return;
    final box = m[0] + 1;
    if (box >= _boxes.length) {
      miss.remove(key);
    } else {
      miss[key] = [box, dayNo() + _boxes[box]];
    }
    _saveMiss();
  }

  /// What is due today of what was missed.
  List<String> get due {
    final d = dayNo();
    return [for (final e in miss.entries) if (e.value[1] <= d) e.key];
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

  void setLevel(int v) {
    level = v.clamp(0, 2);
    levelSet = true;
    _p?.setInt('kids_level', level);
    notifyListeners();
  }

  void setReciter(String v) {
    reciter = v;
    _p?.setString('kids_reciter', v);
    notifyListeners();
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

/// The reciters the ayat may be heard from in the children's lessons, ayah by ayah: folder and name.
const List<(String, String)> kKidReciters = [
  ('Minshawy_Murattal_128kbps', 'محمد صديق المنشاوي'),
  ('Husary_Muallim_128kbps', 'محمود خليل الحصري (المصحف المعلِّم)'),
  ('Ayman_Sowaid_64kbps', 'أيمن سويد (المصحف المعلِّم)'),
];

/// The parcel a recording comes in. The first is inside the app (the teacher's words, the letters and the shapes:
/// all the first stages need); each of the others is fetched once, when the child draws near it.
int kidPackOf(String clip) {
  final k = clip.replaceAll(RegExp(r'[0-9_].*$'), '');
  final n = int.tryParse(RegExp(r'\d+').firstMatch(clip)?.group(0) ?? '') ?? 0;
  if (clip.startsWith('c_')) return 0;
  return switch (k) {
    's' => switch (n) { 6 => 2, 4 => 3, 5 => 4, 7 => 5, _ => 1 },
    'p' => 1,
    'w' => n < 28 ? 1 : 2 + (n - 28) ~/ 14,
    'l' || 'r' => 6,
    'd' || 'h' || 'ah' => 1,
    _ => 0,
  };
}

const int kKidPacks = 7;

/// The parcel a stage needs beyond the first.
int kidPackFor(KidStage s) => switch (s.kind) {
      KidKind.sound => kidPackOf('s${s.sound == 3 ? 0 : s.sound}_'),
      KidKind.pair || KidKind.habit => 1,
      KidKind.word => kidPackOf('w${s.word.toString().padLeft(3, '0')}'),
      KidKind.line || KidKind.rule => 6,
      KidKind.review || KidKind.test => s.pool.map((k) => kidPackOf(KidItem(k).clip)).fold(0, math.max),
      _ => 0,
    };
