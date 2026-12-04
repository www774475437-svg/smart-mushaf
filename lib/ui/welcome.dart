import 'package:flutter/material.dart';

import '../services/settings.dart';
import 'books.dart';
import 'common.dart';

/// What came with the latest update. Raise [kNewsId] whenever the list changes, and it shows once.
const int kNewsId = 1;

List<(IconData, Color, String, String)> newsItems() => [
      (Icons.menu_book_rounded, const Color(0xFF8A5E24), 'كتب أهل العلم', 'كتب الحديث وفضائل القرآن والتجويد في المكتبة: تُحمَّل عند الحاجة، وتُقرأ بلا إنترنت، مع النسخ والملاحظات.'),
      (Icons.swipe_vertical_rounded, const Color(0xFF1565C0), 'المتابعة التلقائية', 'في الوضع العمودي تمشي الصفحة مع القارئ آية آية بسلاسة.'),
      (Icons.today_rounded, kEmerald, 'اليوم', 'وردك وما أنجزته اليوم في بطاقة واحدة أعلى «تصفح».'),
      (Icons.school_rounded, const Color(0xFF00796B), 'طريقة الحفظ', 'حفظ الصفحة خطوة بخطوة: تكرار وربط وتسميع.'),
      (Icons.mic_rounded, kGoldDeep, 'أوضاع التسميع', 'المراجعة الذكية، وربط الصفحات، والمتشابهات، واختبار الجزء.'),
      if (kDurarOn) (Icons.auto_stories_outlined, const Color(0xFF8A5E24), 'درر', 'اقتبس من الكتب ما أعجبك واحفظه في صفحتك.'),
      (Icons.playlist_play_rounded, const Color(0xFF607D8B), 'ترتيب السور عند الاستماع', 'بعد كل سورة تأتي التي تليها بلا تخطٍّ.'),
    ];

Future<void> showNews(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 34, height: 4, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 10),
              Text(tr('ما الجديد'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final n in newsItems())
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        IconSquare(n.$1, n.$2, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr(n.$3), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            Text(tr(n.$4), style: TextStyle(fontSize: 13, height: 1.6, color: Theme.of(ctx).hintColor)),
                          ]),
                        ),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kEmerald, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(tr('حسنًا')),
                ),
              ),
            ]),
          ),
        ),
      ),
    );

/// Shown once after an update, to someone who already knew the app.
void maybeShowNews(BuildContext context) {
  if (AppSettings.I.seenNew >= kNewsId) return;
  AppSettings.I.seenNew = kNewsId;
  showNews(context);
}

/// The first thing a new user sees: his language, then what is in the app, section by section, then in.
class WelcomeScreen extends StatefulWidget {
  final VoidCallback onDone;
  const WelcomeScreen({super.key, required this.onDone});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _pc = PageController();
  int _i = 0;
  int get _n => kDurarOn ? 8 : 7;

  void _done() {
    AppSettings.I.seenWelcome = true;
    AppSettings.I.seenNew = kNewsId;
    widget.onDone();
  }

  void _next() {
    if (_i >= _n - 1) {
      _done();
    } else {
      _pc.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    }
  }

  void _language() => showLanguagePicker(context).then((_) {
        if (mounted) setState(() {});
      });

  Widget _word(String w, [Color? c]) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: c?.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
        child: Text(w, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 25, height: 1.8, color: c ?? const Color(0xFF1C1810))),
      );

  Widget _hidden(double w) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 9),
        width: w,
        height: 26,
        decoration: BoxDecoration(color: const Color(0x14000000), borderRadius: BorderRadius.circular(6)),
      );

  Widget _legend(Color c, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.5))),
        ]),
      );

  Widget _feature(IconData icon, Color c, String title, String sub) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconSquare(icon, c, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              Text(sub, style: const TextStyle(fontSize: 13, height: 1.5, color: Colors.black54)),
            ]),
          ),
        ]),
      );

  Widget _panel(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x14000000)),
        ),
        child: child,
      );

  Widget _page(String title, String sub, Widget body) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Center(child: SingleChildScrollView(child: body))),
          Container(width: 34, height: 4, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: kEmeraldDark, height: 1.4)),
          const SizedBox(height: 6),
          Text(sub, style: const TextStyle(fontSize: 14.5, height: 1.7, color: Colors.black54)),
          const SizedBox(height: 18),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final red = Colors.red.shade700;
    Widget feats(List<(IconData, Color, String, String)> l) => _panel(Column(children: [for (final f in l) _feature(f.$1, f.$2, tr(f.$3), tr(f.$4))]));
    return Scaffold(
      backgroundColor: const Color(0xFFF6F3EA),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 14, 0),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/images/logo.png', width: 38, height: 38)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('تبيان القرآن'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kEmeraldDark))),
              OutlinedButton.icon(
                onPressed: _language,
                icon: const Icon(Icons.language_rounded, size: 18),
                label: Text(tr('العربية')),
                style: OutlinedButton.styleFrom(foregroundColor: kEmeraldDark, padding: const EdgeInsets.symmetric(horizontal: 12)),
              ),
            ]),
          ),
          Expanded(
            child: PageView(
              controller: _pc,
              onPageChanged: (i) => setState(() => _i = i),
              children: [
                _page(
                  tr('مصحف وتفسير وحفظ وعلم'),
                  tr('اختر لغتك أولًا، ثم تعرّف على ما في التطبيق في صفحات قليلة.'),
                  Column(children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                      decoration: BoxDecoration(color: kEmerald, borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        Text(tr('وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا'), style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 30, color: Colors.white, height: 1.8)),
                        Text(tr('سورة المزمل: ٤'), style: TextStyle(color: kGold, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _language,
                      child: _panel(Row(children: [
                        IconSquare(Icons.language_rounded, kEmeraldDark, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr('لغة التطبيق'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                            Text(tr('العربية'), style: const TextStyle(fontSize: 13, color: Colors.black54)),
                          ]),
                        ),
                        Text(tr('تغيير'), style: const TextStyle(fontWeight: FontWeight.w700, color: kEmeraldDark)),
                      ])),
                    ),
                  ]),
                ),
                _page(
                  tr('المصحف والتفسير'),
                  tr('اقرأ كما تحب، وافهم الآية من مكانها.'),
                  feats([
                    (Icons.menu_book_rounded, kEmerald, 'القراءة', 'بصفحات المصحف أو بالتمرير العمودي، مع الوضع الليلي وتكبير الخط.'),
                    (Icons.chrome_reader_mode_outlined, const Color(0xFF8A5E24), 'التفاسير', 'اضغط على الآية فيظهر تفسيرها، وغريب ألفاظها، وسبب نزولها.'),
                    (Icons.search_rounded, const Color(0xFF1565C0), 'البحث والفهرس', 'ابحث في القرآن، وانتقل بالسور والأجزاء والعلامات.'),
                  ]),
                ),
                _page(
                  tr('الاستماع'),
                  tr('اختر قارئك، والصفحة تمشي معه.'),
                  feats([
                    (Icons.headphones_rounded, const Color(0xFF1565C0), 'القرّاء', 'قرّاء كثيرون، وتغيير القارئ من اسمه فوق الشريط.'),
                    (Icons.swipe_vertical_rounded, kEmerald, 'التقليب التلقائي', 'الصفحة تتابع التلاوة آية آية، والسور تتوالى بترتيبها.'),
                    (Icons.download_rounded, const Color(0xFF607D8B), 'بلا إنترنت', 'حمّل السور واستمع إليها في أي مكان.'),
                  ]),
                ),
                _page(
                  tr('حفظ القرآن'),
                  tr('طريقة واضحة للحفظ، ومراجعة لا تُنسيك ما حفظت.'),
                  feats([
                    (Icons.school_rounded, const Color(0xFF00796B), 'طريقة الحفظ', 'حفظ الصفحة خطوة بخطوة: تكرار وربط واستماع ثم تسميع.'),
                    (Icons.event_repeat_rounded, kGoldDeep, 'خطة الحفظ والمراجعة', 'ورد يومي، ومراجعة ذكية لما ضعف من حفظك.'),
                    (Icons.compare_arrows_rounded, const Color(0xFF6A4BC4), 'المتشابهات واختبار الجزء', 'تدرّب على الآيات المتشابهة، واختبر نفسك في الجزء.'),
                  ]),
                ),
                _page(
                  tr('سمِّع والكلمات تظهر وأنت تقرأ'),
                  tr('الآيات مخفية، وكل كلمة تقرؤها تظهر في مكانها، بلا إنترنت. وإذا توقفت لقّنك، وإذا انتهيت لخّص لك أخطاءك.'),
                  _panel(Column(children: [
                    Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, children: [
                      _word('قُلْ'), _word('هُوَ'), _word('ٱللَّهُ'), _word('أَحَدٌ'),
                      _word('ٱللَّهُ'), _word('ٱلصَّمَدُ', red), _hidden(48), _hidden(40), _hidden(56), _hidden(44),
                    ]),
                    const Divider(height: 26),
                    _legend(const Color(0xFF1C1810), tr('قرأتها صحيحة')),
                    _legend(red, tr('تركتها أو بدّلتها')),
                    _legend(const Color(0xFFB07A00), tr('احتجت فيها إلى تذكير')),
                    _legend(const Color(0xFF6A4BC4), tr('آية تخطّيتها')),
                  ])),
                ),
                _page(
                  tr('يومك مع القرآن والذكر'),
                  tr('وردك وأذكارك وصلاتك في مكان واحد.'),
                  feats([
                    (Icons.today_rounded, kEmerald, 'اليوم والختمة', 'وردك اليومي، وختمتك، وما أنجزته.'),
                    (Icons.spa_outlined, const Color(0xFF00796B), 'الأذكار', 'أذكار من القرآن والسنة: الصباح والمساء وغيرها.'),
                    (Icons.access_time_rounded, const Color(0xFF1565C0), 'أوقات الصلاة', 'المواقيت حسب مكانك، مع التنبيه.'),
                  ]),
                ),
                if (kDurarOn)
                  _page(
                    tr('درر'),
                    tr('ما أعجبك من كلام أهل العلم، محفوظ بمصدره.'),
                    feats([
                      (Icons.format_quote_rounded, const Color(0xFF8A5E24), 'اقتبس من الكتاب', 'ظلّل النص في صفحة الكتاب، ثم اضغط علامة «درر».'),
                      (Icons.bookmark_border_rounded, kGoldDeep, 'صفحتك', 'دررك ومحفوظاتك وما أعجبك، مرتبة في صفحتك.'),
                      (Icons.chrome_reader_mode_outlined, kEmerald, 'المصدر', 'اضغط على اسم الكتاب فتُفتح الصفحة نفسها.'),
                    ]),
                  ),
                _page(
                  tr('مكتبة طالب العلم'),
                  tr('كتب أهل العلم بين يديك، تقرؤها وتكتب فوائدك عليها.'),
                  Column(children: [
                    feats([
                      (Icons.library_books_rounded, const Color(0xFF8A5E24), 'كتب أهل العلم', 'كتب الحديث وفضائل القرآن والتجويد، تُحمَّل عند الحاجة وتُقرأ بلا إنترنت.'),
                      (Icons.sticky_note_2_outlined, kGoldDeep, 'الملاحظات', 'اكتب فوائدك على الآيات وعلى صفحات الكتب، وتجدها في صفحة واحدة.'),
                    ]),
                  ]),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: Row(children: [
              for (var k = 0; k < _n; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(left: 5),
                  width: k == _i ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(color: k == _i ? kEmerald : const Color(0x26000000), borderRadius: BorderRadius.circular(4)),
                ),
              const Spacer(),
              if (_i < _n - 1) TextButton(onPressed: _done, child: Text(tr('تخطٍّ'), style: const TextStyle(color: Colors.black45))),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(backgroundColor: kEmerald, padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13)),
                child: Text(_i < _n - 1 ? tr('التالي') : tr('ابدأ الآن')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
