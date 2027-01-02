import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import 'store.dart';
import 'support.dart';

/// A place in the app that «اسأل تبيان» can take him to: the words a question about it holds, and its name on the
/// button under the answer. How each is opened is in lib/ui/ask_acts.dart, by the same id.
const List<(String, List<String>, String)> kAskPlaces = [
  ('set:read', ['ارقام الايات', 'ارقام الايه', 'رقم الايه', 'ارقام انجليزيه', 'الارقام الانجليزيه', 'ارقام عربيه', 'طريقه القراءه', 'تقليب الصفحات', 'تمرير عمودي', 'الشاشه مضاءه', 'تنطفئ الشاشه'], 'القراءة في الإعدادات'),
  ('set:riwaya', ['اغير الروايه', 'تغيير الروايه', 'الروايه المختاره'], 'الرواية في الإعدادات'),
  ('set:look', ['لون التطبيق', 'لون الصفحه', 'خط المصحف', 'حجم الخط', 'اكبر الخط', 'تكبير الخط', 'ايقونه التطبيق', 'الوان التطبيق', 'الشريط السفلي', 'اطار الصفحه'], 'الألوان والخط'),
  ('set:audio', ['القارئ الافتراضي', 'السوره التاليه', 'اعدادات الصوت'], 'الصوت والتلاوة'),
  ('set:tafsir', ['التفسير الافتراضي', 'تحميل التفاسير', 'الترجمه الانجليزيه', 'اغير التفسير'], 'التفسير والترجمة'),
  ('set:lang', ['لغه التطبيق', 'اغير اللغه', 'تغيير اللغه', 'المصحف الموضوعي', 'لغه المعاني'], 'اللغة والمصحف الموضوعي'),
  ('notif', ['الاشعارات', 'اشعارات', 'التذكيرات', 'تذكير', 'التنبيهات', 'تنبيهات'], 'الإشعارات'),
  ('goals', ['اهدافي', 'هدف اسبوعي', 'سوره الكهف كل'], 'أهدافي الأسبوعية'),
  ('mistakes', ['اخطائي', 'اخطاءي', 'الاخطاء'], 'أخطائي'),
  ('review', ['المراجعه الذكيه', 'الصفحات الضعيفه', 'اضعف صفحه'], 'المراجعة الذكية'),
  ('due', ['مراجعه اليوم', 'مراجعتي'], 'مراجعة اليوم'),
  ('tests', ['الاختبارات', 'اختبار الحفظ', 'اختبار الاخفاء', 'اكمل الايه', 'اختبار الجزء'], 'الاختبارات'),
  ('tasmee', ['اسمع حفظي', 'التسميع', 'تسميع', 'اسمع الان'], 'سمّع'),
  ('method', ['طريقه الحفظ', 'حفظ جديد', 'احفظ سوره'], 'طريقة الحفظ'),
  ('plan', ['خطه الحفظ', 'خطه للحفظ'], 'خطة الحفظ'),
  ('map', ['خريطه الحفظ'], 'خريطة الحفظ'),
  ('khatma', ['ختمه', 'الختمه', 'اختم القران'], 'الختمة'),
  ('stats', ['الاحصائيات', 'احصائياتي', 'احصائيات'], 'الإحصائيات'),
  ('harvest', ['حصادي', 'حصادك'], 'حصادك مع القرآن'),
  ('medals', ['الاوسمه', 'اوسمتي'], 'الأوسمة'),
  ('prayer', ['اوقات الصلاه', 'مواقيت الصلاه', 'الاذان', 'القبله', 'اتجاه القبله'], 'أوقات الصلاة'),
  ('adhkar', ['الاذكار', 'اذكار الصباح', 'اذكار المساء', 'اذكار النوم'], 'الأذكار'),
  ('dua', ['الادعيه', 'ادعيه'], 'الأدعية'),
  ('tasbih', ['المسبحه', 'السبحه', 'التسبيح'], 'المسبحة'),
  ('hijri', ['التقويم الهجري', 'التاريخ الهجري'], 'التقويم الهجري'),
  ('zakat', ['الزكاه', 'حاسبه الزكاه'], 'حاسبة الزكاة'),
  ('asma', ['اسماء الله'], 'أسماء الله الحسنى'),
  ('search', ['ابحث في القران', 'البحث في القران', 'ابحث عن ايه', 'صفحه البحث'], 'البحث'),
  ('reciters', ['اغير القارئ', 'تغيير القارئ', 'القراء', 'قائمه القراء', 'جوده التلاوه', 'جوده الصوت'], 'القرّاء'),
  ('listen', ['استمع', 'الاستماع', 'التلاوات'], 'استمع'),
  ('library', ['المكتبه', 'كتب التفسير', 'صحيح البخاري', 'صحيح مسلم', 'رياض الصالحين'], 'المكتبة'),
  ('kalima', ['كلمه في صوره'], 'كلمة في صورة'),
  ('kids', ['وضع الاطفال', 'للاطفال'], 'وضع الأطفال'),
  ('car', ['وضع السياره', 'شاشه السياره'], 'وضع السيارة'),
  ('notes', ['ملاحظاتي', 'الملاحظات'], 'الملاحظات'),
  ('account', ['حسابي', 'النسخ الاحتياطي', 'نسخه احتياطيه', 'انقل بياناتي', 'تسجيل الدخول'], 'الحساب والنسخ'),
  ('features', ['مميزات التطبيق', 'ماذا في التطبيق', 'كل ما في التطبيق'], 'مميزات التطبيق'),
  ('help', ['تواصل معنا', 'اراسل المطور', 'ابلغ عن مشكله', 'المساعده'], 'المساعدة'),
  ('support', ['ادعم التطبيق', 'دعم التطبيق', 'اتبرع', 'التبرع'], 'ادعم التطبيق'),
  ('mushaf', ['افتح المصحف', 'اكمل القراءه', 'اين وصلت'], 'المصحف'),
];

/// What «اسأل تبيان» does in the app itself (asked 2027-01-01, 19:38: «يتحكم بالتطبيق كامل»): it shows him his
/// mistakes and where they gather, opens the review, takes him to a setting, and lays the support before him. All of
/// it by the app alone: no assistant, no internet, nothing counted.
class AskDo {
  AskDo._();

  static String _flat(String s) => normalizeAr(s.replaceAll(RegExp(r'[.،,!؟?~:؛«»"()]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();

  /// The place a question is about, by the words it holds; '' when none fits plainly.
  static String placeFor(String q) {
    final n = ' ${_flat(q)} ';
    var best = 0, next = 0;
    var id = '';
    for (final (pid, keys, _) in kAskPlaces) {
      var score = 0;
      for (final k in keys) {
        if (n.contains(normalizeAr(k))) score = score > k.length ? score : k.length;
      }
      if (score > best) {
        next = best;
        best = score;
        id = pid;
      } else if (score > next) {
        next = score;
      }
    }
    if (id == 'support' && !SupportStore.I.shown) return '';
    return best >= 4 && best > next ? id : '';
  }

  static final _wish = RegExp(r'^(لا اريد .{0,24} )?(افتح|افتحلي|اعرض|اعرضلي|ارني|وريني|اريد|ابي|ابغي|ابغى|ودي|خذني|ودني|انقلني|اذهب|هات|ممكن|هل يمكن|اين|وين|فين|كيف|من اين|دلني)');
  static final _sum = RegExp(r'(كم|عدد|اكثر|اعرض|ارني|وريني|ما هي|ماهي|ايش|وش) .{0,30}(اخطاء|اخطاي|اخطات|اخطي|اغلط|غلطات)|(اخطايي|اخطاءي)$|اكثر (سوره|صفحه|ايه|موضع)');
  static final _rev = RegExp(r'(اريد|ابي|ابغي|ابغى|ودي|خلني|يلا) (ان )?(اراجع|مراجعه|نراجع)|^(اراجع الان|راجعني|ماذا اراجع|ايش اراجع|وش اراجع|بماذا ابدا المراجعه)');
  static final _give = RegExp(r'(اريد|ابي|ابغي|ابغى|ودي|كيف|ممكن|احب) (ان )?(ادعم|اتبرع|اساهم|ادعمكم)|^(دعم التطبيق|ادعم التطبيق|التبرع للتطبيق)$');

  /// His mistakes in a few lines: how many, the surahs and the pages they gather in, and their kinds.
  static String mistakes() {
    final st = UserStore.I, q = QuranData.I;
    if (st.mistakes.isEmpty) return 'لا أخطاء محفوظة عندك الآن. سمِّع صفحة من حفظك، وما تخطئ فيه يُحفظ في «أخطائي» لتراجعه.';
    final bySurah = <int, int>{}, byPage = <int, int>{};
    var word = 0, told = 0, mark = 0, jump = 0, alike = 0, times = 0;
    for (final m in st.mistakes) {
      final a = q.ayahs[m.g];
      bySurah[a.s] = (bySurah[a.s] ?? 0) + m.count;
      byPage[a.page] = (byPage[a.page] ?? 0) + m.count;
      times += m.count;
      if (m.kinds & 1 != 0) word++;
      if (m.kinds & 2 != 0) told++;
      if (m.kinds & 4 != 0) mark++;
      if (m.kinds & 8 != 0) jump++;
      if (m.kinds & 16 != 0) alike++;
    }
    List<MapEntry<int, int>> top(Map<int, int> m) => (m.entries.toList()..sort((x, y) => y.value - x.value)).take(3).toList();
    final kinds = [
      if (word > 0) 'كلمة تُركت أو غُيّرت: $word',
      if (told > 0) 'احتجت فيها إلى تذكير: $told',
      if (mark > 0) 'تشكيل: $mark',
      if (jump > 0) 'آية تجاوزتها: $jump',
      if (alike > 0) 'انتقال إلى آية متشابهة: $alike',
    ];
    return 'عدد الآيات التي أخطأت فيها: ${st.mistakes.length}، ومجموع المرّات: $times.\n'
        'أكثر السور خطأً:\n${[for (final e in top(bySurah)) '- سورة ${surahName(e.key)}: ${e.value}'].join('\n')}\n'
        'وأكثر الصفحات:\n${[for (final e in top(byPage)) '- صفحة ${e.key} (${surahName(q.surahOfPage(e.key))}): ${e.value}'].join('\n')}'
        '${kinds.isEmpty ? '' : '\nأنواعها:\n${kinds.map((k) => '- $k').join('\n')}'}';
  }

  /// What is his to go over now.
  static String review() {
    final st = UserStore.I;
    final due = st.dueReviews;
    final weak = st.pageStatus.values.where((v) => v >= 2).length;
    final l = [
      if (due.isNotEmpty) 'مراجعة اليوم: ${due.take(4).map((s) => 'سورة ${surahName(s)}').join('، ')}${due.length > 4 ? ' وغيرها' : ''}.',
      if (weak > 0) 'صفحات ضعيفة في خريطة حفظك: $weak.',
      if (st.mistakes.isNotEmpty) 'آيات في «أخطائي»: ${st.mistakes.length}.',
    ];
    if (l.isEmpty) return 'لا شيء مستحقّ للمراجعة الآن. اختر ما تراجعه من «سمّع»، أو ابدأ بالمراجعة الذكية بعد أن تسمِّع بعض الصفحات.';
    return 'هذا ما ينتظرك:\n${l.map((x) => '- $x').join('\n')}\nاختر من أين تبدأ.';
  }

  static final _film = RegExp(r'(تصميم|فيديو|مقطع|كروما)');
  static final _make = RegExp(r'(اريد|ابي|ابغي|ودي|اعمل|اصنع|انشي|انشا|سو|صمم|اعطني|هات|ممكن)|^(تصميم|فيديو|مقطع)');
  static final _span = RegExp(r'من (?:الايه |ايه |الايات )?(\d{1,3}) (?:الي|حتي|ل|-) ?(?:الايه |ايه )?(\d{1,3})');
  static final _one = RegExp(r'(?:الايه|ايه) (?:رقم )?(\d{1,3})');

  /// «أريد تصميمًا لفارس عباد من سورة النجم من 1 إلى 18» (asked 2027-01-01, 19:44): the reciter, the surah and the
  /// ayahs are read out of his words, by the names the app knows and with no assistant. Nothing is guessed: what he
  /// did not name is the whole surah and his own reciter, both shown to him and his to change before it is made.
  static (String, String)? film(String q) {
    final n = ' ${_flat(q).replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')} ';
    if (!_film.hasMatch(n) || !_make.hasMatch(n.trim()) || n.trim().split(' ').length > 22) return null;
    final data = QuranData.I;
    if (!data.loaded) return null;
    var s = 0;
    final order = [for (var i = 1; i <= 114; i++) i]..sort((x, y) => kSurahNames[y - 1].length.compareTo(kSurahNames[x - 1].length));
    for (final i in order) {
      final name = normalizeAr(kSurahNames[i - 1]);
      if (n.contains('سوره $name ') || n.contains('سوره ال$name ') || (name.length > 3 && n.contains(' $name '))) {
        s = i;
        break;
      }
    }
    if (s == 0) return ('لأيّ سورة؟ اكتبها هكذا مثلًا:\n«تصميم لسورة النجم من 1 إلى 18 بصوت فارس عباد».', '');
    var a = 1, b = data.surahCount[s];
    final span = _span.firstMatch(n), one = _one.firstMatch(n);
    if (span != null) {
      a = int.parse(span[1]!);
      b = int.parse(span[2]!);
    } else if (one != null) {
      a = b = int.parse(one[1]!);
    }
    if (a > b) (a, b) = (b, a);
    b = b.clamp(1, data.surahCount[s]);
    a = a.clamp(1, b);
    // the reciter he named: the one whose name, or its last two words, is in what he wrote; ayah by ayah first
    Reciter? who;
    var best = 0;
    for (final r in [...Reciters.I.perAyah, ...Reciters.I.timed, ...Reciters.I.all]) {
      final w = normalizeAr(r.name).split(' ').where((x) => x.length > 1 && x != 'الشيخ').toList();
      if (w.isEmpty) continue;
      final tail = w.length >= 2 ? '${w[w.length - 2]} ${w.last}' : w.last;
      bool has(String x) => n.contains(' $x ') || n.contains(' ل$x ') || n.contains(' ب$x ') || n.contains(' لل$x ');
      final hit = has(w.join(' ')) ? w.join(' ').length + 2 : (w.length >= 2 && has(tail) ? tail.length : 0);
      if (hit > best) {
        best = hit;
        who = r;
      }
    }
    final named = who != null;
    who ??= Reciters.I.current;
    final whole = a == 1 && b == data.surahCount[s];
    return ('جهّزتُ التصميم بما طلبت: سورة ${surahName(s)}، ${whole ? 'كلها' : a == b ? 'الآية $a' : 'من الآية $a إلى $b'}.${named ? '' : '\nلم تسمِّ قارئًا، فوضعتُ قارئك الآن.'}\nراجِع الاختيارات وغيّر ما شئت.', 'video|${who.id}|$s|$a|$b');
  }

  /// A line that asks the app to do a thing or show a thing: the answer, and the buttons under it (their ids, by
  /// commas). Null: it is a question like any other.
  static (String, String)? hear(String q) {
    final n = _flat(q);
    if (n.isEmpty || n.split(' ').length > 16) return null;
    final f = film(q);
    if (f != null) return f;
    if (_give.hasMatch(n)) {
      if (!SupportStore.I.shown) return null;
      return ('جزاك الله خيرًا. اختر المبلغ من هنا، ويُدفع مرة واحدة من حسابك في متجر هاتفك.', 'support');
    }
    if (_sum.hasMatch(n)) return (mistakes(), UserStore.I.mistakes.isEmpty ? 'tasmee' : 'mistakes,review');
    if (_rev.hasMatch(n)) return (review(), 'due,review,mistakes');
    // «افتح كذا»، «خذني إلى كذا»: a plain asking for a place, with nothing else in it
    if (RegExp(r'^(افتح|افتحلي|خذني|ودني|انقلني|اذهب)').hasMatch(n)) {
      final id = placeFor(q);
      if (id.isNotEmpty) return ('تفضّل، اضغط الزر لتنتقل إلى «${nameOf(id)}».', id);
    }
    // where a setting is: the place is named, and the button goes there
    if (_wish.hasMatch(n)) {
      final id = placeFor(q);
      if (id.startsWith('set:') || id == 'notif' || id == 'goals') return ('${_where[id] ?? ''}\nاضغط الزر لتنتقل إليها.'.trim(), id);
    }
    return null;
  }

  static const _where = {
    'set:read': 'هذا في «الإعدادات» ثم «القراءة»: فيها «طريقة القراءة»، و«أرقام الآيات» (١٢٣ كما في المصحف أو 123)، وإبقاء الشاشة مضاءة.',
    'set:riwaya': 'هذا في «الإعدادات» ثم «القراءة» ثم «الرواية المختارة».',
    'set:look': 'هذا في «الإعدادات» ثم «الألوان والخط»: لون التطبيق، ولون الصفحة، وخط المصحف، والشكل.',
    'set:audio': 'هذا في «الإعدادات» ثم «الصوت والتلاوة».',
    'set:tafsir': 'هذا في «الإعدادات» ثم «التفسير والترجمة».',
    'set:lang': 'هذا في «الإعدادات» ثم «اللغة والمصحف الموضوعي».',
    'notif': 'هذا في «الإعدادات» ثم «الإشعارات»: الصلاة، والأذكار، والختمة، والحفظ والمراجعة.',
    'goals': 'هذا في «الإعدادات» ثم «أهدافي الأسبوعية».',
  };

  static String nameOf(String id) {
    for (final (pid, _, name) in kAskPlaces) {
      if (pid == id) return name;
    }
    return '';
  }
}
