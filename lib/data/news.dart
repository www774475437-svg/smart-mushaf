/// One thing added to the app, as its notice tells it: its short name, a line of what it is, and where a press leads
/// («go:<place>» is one of the places «اسأل تبيان» opens, lib/ui/ask_acts.dart; else what the strip's cards open;
/// empty: nowhere).
class NewsItem {
  final int level;
  final String key, title, text, to;
  const NewsItem(this.level, this.key, this.title, this.text, [this.to = '']);
}

/// What each update added, in the order it was added (asked 2027-01-01: the notice of an update is not the same
/// words every time; it carries the version's number and what that version added, and a press on a thing goes to
/// its place). A phone keeps the level it has seen, and is told of what came after it.
///
/// WITH EVERY UPLOAD TO THE STORES THAT ADDS SOMETHING: raise [kNewsLevel] by one and add its lines here with that
/// level. An upload of fixes alone adds nothing here, and its notice says so.
const int kNewsLevel = 5;
const List<NewsItem> kNews = [
  NewsItem(1, 'ayahnums', 'أرقام الآيات كما تحب', 'اختر ١٢٣ كما في المصحف أو 123، من الإعدادات ثم القراءة.', 'go:set:read'),
  NewsItem(1, 'saadi', 'تفسير السعدي بلا إنترنت', 'صار داخل التطبيق مع «الميسّر».', 'go:set:tafsir'),
  NewsItem(2, 'reciters3', 'القرّاء في ثلاثة تبويبات', 'القرّاء، والجودة، والروايات. والضغط المطوّل على القارئ يُظهر جودة تلاوته.', 'go:reciters'),
  NewsItem(2, 'maxin', '«الفوري برو» داخل التطبيق', 'تسميع أقوى من أول دخول، بلا تنزيل ولا إنترنت.', 'go:tasmee'),
  NewsItem(2, 'askdo', '«اسأل تبيان» يتحكم في التطبيق', 'قل له: اعرض أخطائي، أريد أن أراجع، أين أغيّر أرقام الآيات.', 'ask'),
  NewsItem(2, 'askfilm', 'تصميم بالطلب', 'اكتب في «اسأل تبيان»: تصميم لسورة كذا بصوت فلان.', 'ask'),
  NewsItem(3, 'askbooks', '«اسأل تبيان» ينقل من الكتب', 'ماذا قال ابن القيم عن الصبر؟ حديث عن بر الوالدين. بلفظ الكتاب وصفحته.', 'ask'),
  NewsItem(3, 'qayyim', 'كتب ابن القيم و«مختار الصحاح»', 'ثمانية كتب لابن القيم ومعجم، تجدها في المكتبة.', 'library'),
  NewsItem(4, 'vernotes', 'لكل تحديث إشعاره', 'برقم الإصدار وما أضيف فيه، وتبقى إشعارات التحديثات السابقة.'),
  NewsItem(5, 'majlisin', '«المقرأة» صفحة في «سمّع»', 'تنتقل إليها من شريط «سمّع» كأخواتها، وأزرارها داخل الصفحة.', 'majlis'),
  NewsItem(5, 'fixes0102', 'إصلاح أعطال', 'الميدان، وطريق الأطفال، وصوت التلاوة على بعض الهواتف، وفتح الكتب الطويلة.'),
];

NewsItem? newsOf(String key) {
  for (final n in kNews) {
    if (n.key == key) return n;
  }
  return null;
}
