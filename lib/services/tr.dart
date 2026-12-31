import 'package:flutter/widgets.dart';

import 'lang_pack.dart';
import 'settings.dart';
import 'tr_en.dart';

/// The languages written from right to left.
const _rtl = {'ar', 'ur', 'ku', 'fa', 'ps'};

/// Whether the interface runs from right to left in the chosen language.
bool get uiRtl => _rtl.contains(AppSettings.I.lang) || LangPack.rtl(AppSettings.I.lang);

/// The languages written in Arabic letters that Arabic itself does not have (ڕ ڵ ۆ ێ ە، ٹ ڈ ڑ ے…). The app's own
/// letters (Tajawal) lack most of them, so a word took some of its letters from another font and came out broken in
/// the middle: these languages are written whole in a font that has them all.
const kMoreLetters = {'ku', 'ckb', 'ur', 'fa', 'ps', 'ug', 'sd', 'dv'};
String fontFor(String lang, [String font = 'Tajawal']) => font == 'Tajawal' && kMoreLetters.contains(lang) ? 'NotoNaskh' : font;
String get uiFont => fontFor(AppSettings.I.lang);
TextDirection get uiDir => uiRtl ? TextDirection.rtl : TextDirection.ltr;

/// A text of the interface in the chosen language. The Arabic text is the key. Arabic and
/// English are inside the app; another language comes from its pack ([LangPack]), with the
/// few names written by hand below before it. A text with no translation yet is shown in
/// English, and failing that as it is.
String tr(String s) {
  final l = AppSettings.I.lang;
  if (l == 'ar') return s;
  if (l != 'en') {
    final own = _core[l]?[s] ?? LangPack.I.of(l, s);
    if (own != null) return own;
  }
  return _en[s] ?? kEnMore[s] ?? LangPack.I.of('en', s) ?? s;
}

/// The names seen first (the bar and the main headings) in the other languages.
const Map<String, Map<String, String>> _core = {
  'id': {
    'المصحف': 'Mushaf', 'تصفح': 'Jelajah', 'المقرأة': 'Majelis', 'تسميع': 'Setoran', 'استمع': 'Dengar', 'المكتبة': 'Pustaka',
    'البحث': 'Cari', 'إعدادات': 'Pengaturan', 'الإعدادات': 'Pengaturan', 'الأذكار': 'Dzikir', 'الأدعية': 'Doa',
    'أوقات الصلاة': 'Waktu Salat', 'القراءة': 'Bacaan', 'المزيد': 'Lainnya', 'التسميع': 'Setoran', 'استكشف': 'Jelajahi',
    'الفجر': 'Subuh', 'العشاء': 'Isya', 'متابعة القراءة': 'Lanjutkan membaca', 'اللغة': 'Bahasa',
  },
  'hi': {
    'المصحف': 'मुसहफ़', 'تصفح': 'ब्राउज़', 'المقرأة': 'मजलिस', 'تسميع': 'सुनाएँ', 'استمع': 'सुनें', 'المكتبة': 'पुस्तकालय',
    'البحث': 'खोज', 'إعدادات': 'सेटिंग्स', 'الإعدادات': 'सेटिंग्स', 'الأذكار': 'अज़कार', 'الأدعية': 'दुआएँ',
    'أوقات الصلاة': 'नमाज़ के समय', 'القراءة': 'पढ़ाई', 'المزيد': 'और', 'التسميع': 'सुनाना', 'استكشف': 'खोजें',
    'الفجر': 'फ़ज्र', 'العشاء': 'इशा', 'متابعة القراءة': 'पढ़ना जारी रखें', 'اللغة': 'भाषा',
  },
  'ur': {
    'المصحف': 'مصحف', 'تصفح': 'تلاش', 'المقرأة': 'مجلس', 'تسميع': 'سنائیں', 'استمع': 'سنیں', 'المكتبة': 'کتب خانہ',
    'البحث': 'تلاش', 'إعدادات': 'ترتیبات', 'الإعدادات': 'ترتیبات', 'الأذكار': 'اذکار', 'الأدعية': 'دعائیں',
    'أوقات الصلاة': 'نماز کے اوقات', 'القراءة': 'تلاوت', 'المزيد': 'مزید', 'التسميع': 'سنانا', 'استكشف': 'دریافت کریں',
    'الفجر': 'فجر', 'العشاء': 'عشاء', 'متابعة القراءة': 'پڑھنا جاری رکھیں', 'اللغة': 'زبان',
  },
  'tr': {
    'المصحف': 'Mushaf', 'تصفح': 'Keşfet', 'المقرأة': 'Meclis', 'تسميع': 'Ezber', 'استمع': 'Dinle', 'المكتبة': 'Kütüphane',
    'البحث': 'Ara', 'إعدادات': 'Ayarlar', 'الإعدادات': 'Ayarlar', 'الأذكار': 'Zikirler', 'الأدعية': 'Dualar',
    'أوقات الصلاة': 'Namaz Vakitleri', 'القراءة': 'Okuma', 'المزيد': 'Daha fazla', 'التسميع': 'Ezber dinletme', 'استكشف': 'Keşfet',
    'الفجر': 'İmsak', 'العشاء': 'Yatsı', 'متابعة القراءة': 'Okumaya devam et', 'اللغة': 'Dil',
  },
  'sq': {
    'المصحف': 'Mus\'hafi', 'تصفح': 'Shfleto', 'المقرأة': 'Mexhlisi', 'تسميع': 'Recito', 'استمع': 'Dëgjo', 'المكتبة': 'Biblioteka',
    'البحث': 'Kërko', 'إعدادات': 'Cilësimet', 'الإعدادات': 'Cilësimet', 'الأذكار': 'Dhikri', 'الأدعية': 'Lutjet',
    'أوقات الصلاة': 'Kohët e namazit', 'القراءة': 'Leximi', 'المزيد': 'Më shumë', 'التسميع': 'Recitimi', 'استكشف': 'Eksploro',
    'الفجر': 'Sabahu', 'العشاء': 'Jacia', 'متابعة القراءة': 'Vazhdo leximin', 'اللغة': 'Gjuha',
  },
  'fr': {
    'المصحف': 'Mushaf', 'تصفح': 'Explorer', 'المقرأة': 'Cercle', 'تسميع': 'Réciter', 'استمع': 'Écouter', 'المكتبة': 'Bibliothèque',
    'البحث': 'Recherche', 'إعدادات': 'Réglages', 'الإعدادات': 'Réglages', 'الأذكار': 'Invocations', 'الأدعية': 'Douas',
    'أوقات الصلاة': 'Heures de prière', 'القراءة': 'Lecture', 'المزيد': 'Plus', 'التسميع': 'Récitation', 'استكشف': 'Découvrir',
    'الفجر': 'Fajr', 'العشاء': 'Icha', 'متابعة القراءة': 'Reprendre la lecture', 'اللغة': 'Langue',
  },
  'de': {
    'المصحف': 'Mushaf', 'تصفح': 'Entdecken', 'المقرأة': 'Kreis', 'تسميع': 'Aufsagen', 'استمع': 'Hören', 'المكتبة': 'Bibliothek',
    'البحث': 'Suche', 'إعدادات': 'Einstellungen', 'الإعدادات': 'Einstellungen', 'الأذكار': 'Gedenken', 'الأدعية': 'Bittgebete',
    'أوقات الصلاة': 'Gebetszeiten', 'القراءة': 'Lesen', 'المزيد': 'Mehr', 'التسميع': 'Aufsagen', 'استكشف': 'Entdecken',
    'الفجر': 'Fadschr', 'العشاء': 'Ischa', 'متابعة القراءة': 'Weiterlesen', 'اللغة': 'Sprache',
  },
  'az': {
    'المصحف': 'Mushaf', 'تصفح': 'Kəşf et', 'المقرأة': 'Məclis', 'تسميع': 'Əzbər', 'استمع': 'Dinlə', 'المكتبة': 'Kitabxana',
    'البحث': 'Axtar', 'إعدادات': 'Ayarlar', 'الإعدادات': 'Ayarlar', 'الأذكار': 'Zikrlər', 'الأدعية': 'Dualar',
    'أوقات الصلاة': 'Namaz vaxtları', 'القراءة': 'Oxu', 'المزيد': 'Daha çox', 'التسميع': 'Əzbər dinlətmə', 'استكشف': 'Kəşf et',
    'الفجر': 'Sübh', 'العشاء': 'İşa', 'متابعة القراءة': 'Oxumağa davam et', 'اللغة': 'Dil',
  },
  'bn': {
    'المصحف': 'মুসহাফ', 'تصفح': 'ব্রাউজ', 'المقرأة': 'মজলিস', 'تسميع': 'শোনান', 'استمع': 'শুনুন', 'المكتبة': 'গ্রন্থাগার',
    'البحث': 'অনুসন্ধান', 'إعدادات': 'সেটিংস', 'الإعدادات': 'সেটিংস', 'الأذكار': 'যিকির', 'الأدعية': 'দোয়া',
    'أوقات الصلاة': 'নামাজের সময়', 'القراءة': 'পাঠ', 'المزيد': 'আরও', 'التسميع': 'মুখস্থ শোনানো', 'استكشف': 'অন্বেষণ',
    'الفجر': 'ফজর', 'العشاء': 'ইশা', 'متابعة القراءة': 'পড়া চালিয়ে যান', 'اللغة': 'ভাষা',
  },
  'ku': {
    'المصحف': 'موسحەف', 'تصفح': 'گەڕان', 'المقرأة': 'مەجلیس', 'تسميع': 'لەبەرخوێندن', 'استمع': 'گوێ بگرە', 'المكتبة': 'کتێبخانە',
    'البحث': 'گەڕان', 'إعدادات': 'ڕێکخستنەکان', 'الإعدادات': 'ڕێکخستنەکان', 'الأذكار': 'زیکرەکان', 'الأدعية': 'دوعاکان',
    'أوقات الصلاة': 'کاتەکانی نوێژ', 'القراءة': 'خوێندنەوە', 'المزيد': 'زیاتر', 'التسميع': 'لەبەرخوێندن', 'استكشف': 'بدۆزەرەوە',
    'الفجر': 'بەیانی', 'العشاء': 'خەوتنان', 'متابعة القراءة': 'بەردەوامبە لە خوێندنەوە', 'اللغة': 'زمان',
  },
};

const Map<String, String> _en = {
  'المصحف': 'Mushaf', 'تصفح': 'Browse', 'المقرأة': 'Maqra’ah', 'تسميع': 'Recite', 'استمع': 'Listen', 'المكتبة': 'Library',
  'البحث': 'Search', 'بحث': 'Search', 'الإعدادات': 'Settings', 'إعدادات': 'Settings', 'اللغة': 'Language',
  'الأذكار': 'Adhkar', 'الأدعية من القرآن والسنة': 'Duas from the Quran and Sunnah', 'الدعاء من القرآن': 'Duas from the Quran',
  'الدعاء من السنة': 'Duas from the Sunnah', 'شرح أسماء الله الحسنى': 'The Names of Allah explained',
  'تشغيل إلى': 'Play until', 'هذه الآية فقط': 'This ayah only', 'نهاية الصفحة': 'End of the page', 'نهاية السورة': 'End of the surah',
  'تشغيل مستمر': 'Continuous play', 'حذف': 'Delete', 'إلغاء': 'Cancel', 'حفظ': 'Save', 'مشاركة الآية كصورة': 'Share the ayah as an image',
  'اسأل الذكاء الاصطناعي': 'Ask AI', 'هذا التفسير يحتاج إلى الإنترنت.': 'This tafsir needs the internet.', 'أعد المحاولة': 'Try again',
  'اعرضها في الصفحة': 'Show in the page', 'حجم الخط': 'Text size', 'نسخ': 'Copy', 'تم النسخ': 'Copied', 'مشاركة': 'Share',
  'ملاحظاتي': 'My notes',
  'يظهر لك أول الآية، وتكملها أنت من حفظك، ثم تكشفها لتتأكد.': 'You see the start of an ayah, complete it from memory, then reveal it to check.',
  'عدد الأسئلة': 'Number of questions', 'ابدأ الاختبار': 'Start the test', 'لا آيات تكفي هنا للاختبار.': 'Not enough ayahs here for a test.',
  'اختر غيرها': 'Choose another', 'راجع هذه الآيات:': 'Review these ayahs:', 'اختبار جديد': 'New test', 'لم أعرفها': 'I did not know it',
  'اختبار أول الآية': 'First-words test', 'فقه الأدعية والأذكار': 'Fiqh of Duas and Adhkar',
  'تفسير ابن كثير — الحجوري': 'Tafsir Ibn Kathir — al-Hajuri', 'تسميع سورة أو جزء كامل': 'Recite a whole surah or juz',
  'تبدأ من أول آية، وتنتقل الصفحات وحدها حتى آخر آية، ثم يظهر لك مجموع الأخطاء.':
      'You start at the first ayah, the pages turn by themselves until the last one, then you see your mistakes.',
  'ابدأ التسميع': 'Start reciting', 'الأهداف والأوسمة': 'Goals and badges', 'النسخ الاحتياطي': 'Backup', 'لصق': 'Paste',
  'استرجاع': 'Restore', 'خطة الحفظ اليومية': 'Daily memorization plan', 'من سورة': 'From surah', 'ابدأ الخطة': 'Start the plan',
  'إشعار يومي بالورد': 'Daily reminder', 'يعمل في تطبيق الأندرويد': 'Works in the Android app',
  'زر «تسميع» في وسط الشريط السفلي يفتح التسميع على آخر صفحة قرأتها.':
      'The “Recite” button in the bottom bar opens recitation on the last page you read.',
  'اقرأ أذكار المساء': 'Read the evening adhkar', 'اقرأ أذكار الصباح': 'Read the morning adhkar',
  'الصباح والمساء والنوم وسائر الأحوال': 'Morning, evening, sleep and every occasion', 'الأدعية': 'Duas',
  'من القرآن والسنة': 'From the Quran and Sunnah', 'أدعية القرآن، والمأثور، وآداب الدعاء': 'Duas of the Quran, the Sunnah, and the manners of dua',
  'متابعة القراءة': 'Continue reading', 'يوم الجمعة': 'Friday', 'اقرأ سورة الكهف': 'Read Surah al-Kahf', 'صفحة اليوم': 'Pages today',
  'أيام متتالية': 'Days in a row', 'سورة محفوظة': 'Surahs memorized', 'أتممت ورد الحفظ اليوم': 'Today’s memorization is done',
  'ورد الحفظ اليوم': 'Today’s memorization', 'استكشف': 'Explore', 'المسبحة': 'Tasbih', 'التقويم الهجري': 'Hijri calendar',
  'أسماء الله الحسنى': 'Names of Allah', 'الأسماء وشرحها': 'The names and their meaning', 'الفهرس والعلامات': 'Index and bookmarks',
  'السور والأجزاء وعلاماتك': 'Surahs, juz and your bookmarks', 'الإنجازات': 'Achievements', 'الختمة': 'Khatmah',
  'ابدأ ختمة': 'Start a khatmah', 'الزكاة': 'Zakat', 'حاسبة الزكاة': 'Zakat calculator', 'قضاء رمضان': 'Ramadan make-up',
  'خريطة الحفظ': 'Memorization map', 'صفحات المصحف بألوان حفظك': 'The mushaf pages coloured by your memorization',
  'كتاب عبد الرزاق البدر': 'By Abd al-Razzaq al-Badr', 'الأجر بالنشر': 'Share the app', 'المزيد': 'More',
  'آخر العلامات': 'Latest bookmarks', 'التسميع': 'Recitation', 'سورة أو جزء': 'Surah or juz', 'أخطائي': 'My mistakes',
  'اثنين': 'Mon', 'ثلاثاء': 'Tue', 'أربعاء': 'Wed', 'خميس': 'Thu', 'جمعة': 'Fri', 'سبت': 'Sat', 'أحد': 'Sun',
  'القراءة': 'Reading', 'آخر سبعة أيام': 'Last seven days', 'آية اليوم': 'Ayah of the day', 'الفهرس': 'Index',
  'اقرأ ورد اليوم': 'Read today’s portion', 'الأيام': 'Days', 'إنهاء هذه الختمة والبدء من جديد؟': 'End this khatmah and start again?',
  'لا': 'No', 'نعم': 'Yes', 'ختمة جديدة': 'New khatmah', 'ابدأ ختمة جديدة': 'Start a new khatmah',
  'اختر عدد الأيام، ويقسم التطبيق المصحف إلى ورد يومي.': 'Choose the number of days, and the app divides the mushaf into daily portions.',
  'ابدأ الختمة': 'Start the khatmah', 'البحث في القرآن': 'Search the Quran', 'ابحث عن كتاب أو مؤلف': 'Search for a book or an author',
  'لا نتائج': 'No results', 'تقرأ الآن': 'Reading now', 'تغيير': 'Change', 'أبواب المكتبة': 'Sections',
  'كتب التفسير': 'Tafsir books', 'غريب القرآن والإعراب': 'Quran vocabulary and grammar', 'الترجمات': 'Translations',
  'الأذكار والدعاء والأسماء الحسنى': 'Adhkar, duas and the Names of Allah',
  'التفاسير والشروح الصوتية': 'Audio tafsirs and lessons', 'في خانة «استمع»': 'In the “Listen” tab',
  'الحفظ والمراجعة': 'Memorization and review', 'الحفظ والتسميع': 'Memorize and recite',
  'التسميع بالصوت، واختبار الإخفاء': 'Voice recitation and the hidden-text test', 'لا أخطاء محفوظة': 'No saved mistakes',
  'ورد كل يوم مع تذكير': 'A daily portion with a reminder', 'اختبار الحفظ': 'Memorization test',
  'ثمانية أنواع من الأسئلة': 'Eight kinds of questions', 'علاماتي': 'My bookmarks',
  'السور والأجزاء، وعلاماتك وتظليلاتك': 'Surahs, juz, your bookmarks and highlights', 'فهرس السور': 'Surah index',
  'السور والأجزاء، وقراءة السورة بالرواية المختارة': 'Surahs and juz, and reading in the chosen riwayah',
  'ما تكتبه على الآيات': 'What you write on the ayahs', 'الأذكار والدعاء': 'Adhkar and duas', 'حصن المسلم': 'Hisn al-Muslim',
  'آية بآية': 'Ayah by ayah', 'سورة كاملة': 'Whole surah', 'مجود': 'Mujawwad', 'معلم': 'Teaching', 'حفص': 'Hafs',
  'القارئ الحالي': 'Current reciter', 'السور': 'Surahs', 'تلاوات متصلة مع تظليل الآية': 'Continuous recitations with ayah highlighting',
  'آية بآية للحفظ والتكرار': 'Ayah by ayah, for memorizing and repeating',
  'تصلح لتكرار الآية الواحدة والمقطع أثناء الحفظ.': 'Good for repeating one ayah or a passage while memorizing.',
  'المختصر في التفسير': 'Al-Mukhtasar in Tafsir', 'شرح تفسير ابن كثير': 'Tafsir Ibn Kathir explained',
  'دروس الشيخ يحيى الحجوري، سورة سورة': 'Lessons of Shaykh Yahya al-Hajuri, surah by surah',
  'مصحف الحجوري المرتل': 'Al-Hajuri’s murattal mushaf', 'تلاوات تعليمية متأنية.': 'Slow teaching recitations.',
  'روايات أخرى غير حفص': 'Riwayat other than Hafs', 'معاني القرآن مسموعة بلغات أخرى': 'The meanings of the Quran read in other languages',
  'ابحث باسم القارئ واختر تلاوته': 'Search by the reciter’s name and choose a recitation', 'إضافة قارئ وصوته': 'Add a reciter',
  'أضف تلاوة من رابط تعرفه': 'Add a recitation from a link you know', 'ابحث عن قارئ': 'Search for a reciter',
  'إنشاء محفظة': 'Create a circle', 'إنشاء': 'Create', 'مقرأة الحفاظ': 'Huffaz Maqra’ah', 'ادخل الحلقة (نموذج)': 'Enter the circle (sample)',
  'إضافة موعد': 'Add an appointment', 'إضافة طالب برقمه': 'Add a student by number', 'افتح صفحة': 'Open a page', 'افتح': 'Open',
  'السورة': 'Surah', 'من الآية': 'From ayah', 'إلى الآية': 'To ayah', 'لا توجد أخطاء محفوظة': 'No saved mistakes',
  'مسح كل الأخطاء؟': 'Clear all mistakes?', 'مسح الكل': 'Clear all', 'أتقنتها': 'Mastered', 'استمع للآية': 'Listen to the ayah',
  'السابقة': 'Previous', 'التالية': 'Next', 'اختبار الإخفاء': 'Hidden-text test', 'إظهار': 'Show', 'أخطأت فيها': 'I got it wrong',
  'الحفظ': 'Memorize', 'من أول آية إلى آخرها والصفحات تنتقل وحدها': 'From the first ayah to the last, pages turning by themselves',
  'القراءة بالمتابعة': 'Read along', 'الحفظ والتسميع والمراجعة': 'Memorize, recite and review',
  'الاختبارات والمتابعة': 'Tests and follow-up',
  'ثمانية أنواع: التالية والسابقة والكلمة الناقصة والترتيب وغيرها': 'Eight kinds: next ayah, previous ayah, missing word, order and more',
  'أسئلة أخطائي': 'Questions on my mistakes', 'يظهر أول الآية وتكملها من حفظك': 'The start of the ayah shows and you complete it',
  'اختبار أكمل الآية': 'Complete-the-ayah test', 'اختر تكملة الآية أو الآية التي بعدها': 'Choose the rest of the ayah or the ayah after it',
  'اختبار المتشابهات': 'Look-alike ayahs test', 'الآيات التي يشتبه بعضها ببعض': 'Ayahs that resemble each other',
  'التقرير الأسبوعي': 'Weekly report', 'ما أنجزته وما بقي لك': 'What you did and what remains',
  'احفظ بياناتك واسترجعها': 'Save your data and restore it', 'القراءة والاستماع': 'Reading and listening',
  'ما كتبته على الآيات، مع البحث فيه': 'What you wrote on the ayahs, searchable', 'التفسير الذكي': 'Smart tafsir',
  'تفسير ابن كثير بصوت الحجوري': 'Tafsir Ibn Kathir in al-Hajuri’s voice', 'أسباب النزول': 'Reasons of revelation',
  'العبادة': 'Worship', 'أوقات الصلاة والقبلة': 'Prayer times and qiblah',
  'يناير': 'January', 'فبراير': 'February', 'مارس': 'March', 'أبريل': 'April', 'مايو': 'May', 'يونيو': 'June', 'يوليو': 'July',
  'أغسطس': 'August', 'سبتمبر': 'September', 'أكتوبر': 'October', 'نوفمبر': 'November', 'ديسمبر': 'December',
  'أوقات الصلاة': 'Prayer times', 'الصلاة القادمة': 'Next prayer', 'بعد': 'in', 'إعدادات أوقات الصلاة': 'Prayer time settings',
  'أو اكتب اسم مدينتك': 'Or type your city', 'موقعك المحفوظ': 'Your saved location', 'التنبيه متوقف': 'Alerts are off',
  'اضغط على الجرس بجانب الصلاة ليصلك تنبيه عند دخول وقتها.': 'Tap the bell beside a prayer to be alerted when its time begins.',
  'اتجاه القبلة': 'Qiblah direction', 'الرسم يفترض أن أعلى الجوال نحو الشمال.': 'The drawing assumes the top of the phone points north.',
  'اكتب اسم مدينتك': 'Type your city', 'مثال: مكة المكرمة': 'Example: Makkah', 'تم تحديد موقعك': 'Your location is set',
  'إدخال الإحداثيات': 'Enter coordinates', 'خط العرض (مثال: 42.39)': 'Latitude (e.g. 42.39)', 'خط الطول (مثال: -83.05)': 'Longitude (e.g. -83.05)',
  'الموقع': 'Location', 'تحديد تلقائي بحسب موقع الجوال': 'Automatic, from the phone’s location', 'موقع محفوظ بلا اسم': 'Saved location, unnamed',
  'إدخال اسم المدينة': 'Enter the city name', 'إدخال خط العرض والطول': 'Enter latitude and longitude',
  'التنبيه عند دخول الوقت': 'Alert at prayer time', 'صوت التنبيه': 'Alert sound', 'تصحيح الأوقات بالدقائق': 'Adjust times by minutes',
  'وقت العصر': 'Asr time', 'الشافعي والمالكي والحنبلي': 'Shafi‘i, Maliki and Hanbali', 'الحنفي': 'Hanafi',
  'طريقة الحساب': 'Calculation method', 'تلقائي': 'Automatic', 'زوايا مخصصة': 'Custom angles', 'الفجر': 'Fajr', 'العشاء': 'Isha',
  'خطوط العرض العليا': 'High latitudes', 'افتح في المصحف': 'Open in the mushaf', 'السؤال التالي': 'Next question', 'الوضع': 'Mode',
  'المصحف الموضوعي': 'Thematic mushaf', 'تلوين الآيات بحسب الموضوع': 'Colour the ayahs by subject', 'طريقة القراءة': 'Reading mode',
  'إطار الصفحة': 'Page frame', 'تقليب الصفحات مع التلاوة': 'Turn pages with the recitation',
  'تفسير ابن كثير — يحيى الحجوري': 'Tafsir Ibn Kathir — Yahya al-Hajuri', 'إضافة قارئ': 'Add a reciter', 'نوع الملفات': 'File type',
  'حفظ القارئ': 'Save the reciter', 'مشاركة التقرير': 'Share the report',
  'اللغة والمصحف الموضوعي': 'Language and thematic mushaf', 'لغة المعاني والصوت': 'App language', 'عام': 'General', 'اللون': 'Colour',
  'فتح المصحف مباشرة عند تشغيل التطبيق': 'Open the mushaf when the app starts',
  'يفتح على آخر صفحة قرأتها، واضغط على الصفحة لتظهر الأزرار': 'Opens on the last page you read; tap the page to show the buttons',
  'الشريط السفلي المتحرك': 'Moving bottom bar',
  'ينكمش إلى دائرة واحدة عند النزول في الصفحة، ويعود عند الصعود': 'Folds into one circle when you scroll down and returns when you scroll up',
  'تمرير عمودي': 'Vertical scroll', 'تقليب': 'Page turning', 'الصفحة في': 'A page in', 'صفحة كل': 'A page every',
  'إبقاء الشاشة مضاءة أثناء القراءة': 'Keep the screen on while reading', 'الرواية': 'Riwayah', 'الرواية المختارة': 'Chosen riwayah',
  'الصوت والتلاوة': 'Audio and recitation', 'القارئ': 'Reciter', 'سرعة التلاوة': 'Recitation speed', 'تكرار كل آية': 'Repeat each ayah',
  'مرة': 'time', 'مرات': 'times', 'تكرار المقطع': 'Repeat the passage', 'بلا توقف': 'Without stopping',
  'المتابعة إلى السورة التالية': 'Continue to the next surah', 'المراجعة الذكية': 'Smart review',
  'التفسير والترجمة': 'Tafsir and translation', 'التفسير الافتراضي': 'Default tafsir',
  'تحميل التفاسير بدون إنترنت': 'Download tafsirs for offline use', 'إظهار الترجمة الإنجليزية': 'Show the English translation',
  'سرعة قراءة التفسير': 'Tafsir reading speed', 'عن التطبيق': 'About', 'تيليجرام': 'Telegram', 'المصادر': 'Sources',
  'الروايات': 'Riwayat', 'جاهزة': 'Ready', 'تحتاج تحميل (مرة واحدة)': 'Needs a one-time download', 'داخل التطبيق': 'In the app',
  'اضغط للتحميل': 'Tap to download', 'يعمل بالإنترنت': 'Works online', 'تحميل': 'Download', 'المكتبة والتفاسير': 'Library and tafsirs',
  'تفاسير للتحميل': 'Tafsirs to download', 'التفسير بلغات أخرى': 'Tafsir in other languages', 'مشاركة كصورة': 'Share as an image',
  'الخلفية': 'Background', 'إظهار التفسير في الصورة': 'Show the tafsir in the image', 'مشاركة الصورة': 'Share the image',
  'اسأل عن الصفحة': 'Ask about the page', 'ابن عثيمين': 'Ibn Uthaymin', 'إغلاق البحث': 'Close search',
  'افتح الصفحة في المصحف': 'Open the page in the mushaf', 'استعمل نموذج القرآن': 'Use the Quran model',
  'أكمل بالإنترنت': 'Continue online', 'أعد الصفحة': 'Restart the page', 'تم': 'Done',
  'يقرأ لي القارئ الآية إذا توقفت': 'The reciter reads the ayah when I stop', 'صوت عند بدء التسميع وإيقافه': 'A sound when recitation starts and stops',
  'تدقيق التشكيل (تجريبي)': 'Check the vowels (experimental)', 'تلميح المتشابهات': 'Look-alike hint',
  'تنبيه خفيف تحت الصفحة إذا كانت الآية التي أنت فيها لها متشابه': 'A light note under the page when your ayah has a look-alike',
  'الاهتزاز عند الخطأ': 'Vibrate on a mistake', 'إظهار ما يسمعه التطبيق': 'Show what the app hears', 'إبقاء الشاشة مضاءة': 'Keep the screen on',
  'اكتب مقدار المال لتظهر زكاته.': 'Enter the amount to see its zakat.', 'المال لم يبلغ النصاب، فلا زكاة فيه.': 'The amount is below the nisab; no zakat is due.',
  'لون هادئ خلف كل آية في المصحف كله': 'A soft colour behind every ayah of the mushaf',
  'حدث خطأ في تحميل المصحف': 'The mushaf could not be loaded',
  'تظهر معاني الآيات بهذه اللغة تحت كل آية، ويقرؤها الصوت بها، وتتحول واجهة التطبيق إليها.':
      'The meanings appear in this language under every ayah, the voice reads them in it, and the app’s interface turns to it.',
};
