import 'package:flutter/material.dart';

import '../services/settings.dart';
import 'common.dart';

/// The first thing a new user sees: what the app is, how reciting to it works, then in.
class WelcomeScreen extends StatefulWidget {
  final VoidCallback onDone;
  const WelcomeScreen({super.key, required this.onDone});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _pc = PageController();
  int _i = 0;
  static const _n = 4;

  void _next() {
    if (_i >= _n - 1) {
      AppSettings.I.seenWelcome = true;
      widget.onDone();
    } else {
      _pc.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    }
  }

  void _language() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('لغة التطبيق', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          ListTile(title: const Text('العربية'), trailing: const Icon(Icons.check_rounded, color: kEmerald), onTap: () => Navigator.pop(c)),
          for (final l in const ['English', 'Français', 'اردو', 'Bahasa Indonesia', 'Türkçe'])
            ListTile(
              enabled: false,
              title: Text(l),
              trailing: const Text('قريبًا', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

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
    return Scaffold(
      backgroundColor: const Color(0xFFF6F3EA),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 14, 0),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/images/logo.png', width: 38, height: 38)),
              const SizedBox(width: 10),
              const Expanded(child: Text('المصحف الذكي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kEmeraldDark))),
              OutlinedButton.icon(
                onPressed: _language,
                icon: const Icon(Icons.language_rounded, size: 18),
                label: const Text('العربية'),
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
                  'مصحفك الذي يسمعك',
                  'اقرأ وسمِّع وراجع حفظك، والتطبيق يتابع صوتك كلمةً كلمة، بلا إنترنت.',
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
                    decoration: BoxDecoration(color: kEmerald, borderRadius: BorderRadius.circular(14)),
                    child: Column(children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kGold, width: 1.6)),
                        child: const Icon(Icons.auto_stories_rounded, color: kGold, size: 40),
                      ),
                      const SizedBox(height: 18),
                      const Text('وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا', style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 30, color: Colors.white, height: 1.8)),
                      const Text('سورة المزمل: ٤', style: TextStyle(color: kGold, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
                _page(
                  'سمِّع والكلمات تظهر وأنت تقرأ',
                  'الآيات مخفية، وكل كلمة تقرؤها تظهر في مكانها. ابدأ من أول الصفحة أو من أي آية فيها.',
                  _panel(Column(children: [
                    Wrap(alignment: WrapAlignment.center, textDirection: TextDirection.rtl, children: [
                      _word('قُلْ'), _word('هُوَ'), _word('ٱللَّهُ'), _word('أَحَدٌ'),
                      _word('ٱللَّهُ'), _word('ٱلصَّمَدُ', red), _hidden(48), _hidden(40), _hidden(56), _hidden(44),
                    ]),
                    const Divider(height: 26),
                    _legend(const Color(0xFF1C1810), 'قرأتها صحيحة'),
                    _legend(red, 'تركتها أو بدّلتها'),
                    _legend(const Color(0xFFB07A00), 'احتجت فيها إلى تذكير'),
                    _legend(const Color(0xFF6A4BC4), 'آية تخطّيتها'),
                  ])),
                ),
                _page(
                  'إذا توقفت لقّنك، وإذا انتهيت لخّص لك',
                  'كل ما تحتاجه الحافظ في مكان واحد، وأخطاؤك محفوظة لتراجعها.',
                  _panel(Column(children: [
                    _feature(Icons.record_voice_over_rounded, kGold, 'الملقّن', 'إذا سكتَّ عشر ثوانٍ قرأ لك القارئ الآية، أو قل «تبيان».'),
                    _feature(Icons.lightbulb_outline_rounded, const Color(0xFFB07A00), 'ذكّرني', 'يكشف لك الكلمة التالية فقط.'),
                    _feature(Icons.fact_check_outlined, kEmerald, 'ملخص التسميع', 'نسبة حفظك، وأنواع أخطائك ومواضعها.'),
                    _feature(Icons.compare_arrows_rounded, const Color(0xFF00796B), 'المتشابهات', 'ينبّهك إذا انتقلت إلى آية تشبه آيتك.'),
                  ])),
                ),
                _page(
                  'كل شيء جاهز',
                  'يفتح التطبيق على المصحف مباشرة. في منتصف الشريط السفلي زر «تسميع» المستدير، وفي أعلى الصفحة القائمة التي تأخذك إلى الرئيسية.',
                  _panel(Column(children: [
                    _feature(Icons.mic_rounded, kEmerald, 'زر تسميع', 'المستدير البارز في منتصف الشريط السفلي: اضغطه وابدأ القراءة.'),
                    _feature(Icons.play_arrow_rounded, const Color(0xFF1565C0), 'الاستماع', 'فوق الشريط اسم القارئ وزر التشغيل، اضغط الاسم لتغييره.'),
                    _feature(Icons.menu_rounded, kEmeraldDark, 'القائمة', 'في أعلى المصحف: الرئيسية والفهرس والحفظ.'),
                  ])),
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
              if (_i < _n - 1)
                TextButton(
                  onPressed: () {
                    AppSettings.I.seenWelcome = true;
                    widget.onDone();
                  },
                  child: const Text('تخطٍّ', style: TextStyle(color: Colors.black45)),
                ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(backgroundColor: kEmerald, padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13)),
                child: Text(_i < _n - 1 ? 'التالي' : 'ابدأ الآن'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
