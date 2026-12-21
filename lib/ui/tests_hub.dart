import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'extras.dart';
import 'quiz.dart';

/// «الاختبارات» on the browse page, right under «التسميع» and of the same build: the whole page of
/// tests in one press, or one of the three most used at once.
class TestsCard extends StatelessWidget {
  const TestsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget act(IconData icon, String text, VoidCallback f, [Color? tone]) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: f,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(color: (tone ?? brown).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Icon(icon, color: tone ?? brown, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr(text), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isDark(context) ? Colors.white : const Color(0xFF1C1810))),
                ),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 13),
        onTap: () => go(const TestsScreen()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(children: [
              TintSquare(Sf.school_rounded, const Color(0xFF007AFF), size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('الاختبارات'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(tr('اختبر حفظك بأسئلة، بلا ميكروفون ولا إنترنت'),
                      maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                ]),
              ),
              FwdIcon(color: softInk(context)),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            act(Sf.school_rounded, 'اختبار الحفظ', () => go(const QuizScreen(kind: 2)), const Color(0xFF34C759)),
            act(Sf.difference_rounded, 'المتشابهات', () => go(const QuizScreen(kind: 1)), const Color(0xFF5856D6)),
            act(Sf.format_quote_rounded, 'أول الآية', () => go(const FirstWordsScreen()), const Color(0xFF30B0C7)),
          ]),
        ]),
      ),
    );
  }
}

/// The page of tests: every test in one tidy list, then what he got wrong.
class TestsScreen extends StatelessWidget {
  const TestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الاختبارات'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final wrong = UserStore.I.mistakes.length;
          return ListView(
            padding: EdgeInsets.only(bottom: barRoom(context)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                child: SoftCard(
                  tint: brown,
                  radius: 26,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  onTap: () => go(const QuizScreen(kind: 2)),
                  child: Row(children: [
                    TintSquare(Sf.school_rounded, brown, size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('اختبار الحفظ'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr('ثمانية أنواع: التالية والسابقة والكلمة الناقصة والترتيب وغيرها'),
                            style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                      ]),
                    ),
                    FwdIcon(color: softInk(context)),
                  ]),
                ),
              ),
              GroupCard(title: 'اختبارات أخرى', children: [
                GroupTile(
                    icon: Sf.difference_rounded,
                    color: brown,
                    title: tr('اختبار المتشابهات'),
                    subtitle: tr('الآيات التي يشتبه بعضها ببعض'),
                    onTap: () => go(const QuizScreen(kind: 1))),
                GroupTile(
                    icon: Sf.format_quote_rounded,
                    color: brown,
                    title: tr('اختبار أول الآية'),
                    subtitle: tr('يظهر أول الآية وتكملها من حفظك'),
                    onTap: () => go(const FirstWordsScreen())),
                GroupTile(
                    icon: Sf.quiz_rounded,
                    color: brown,
                    title: tr('اختبار أكمل الآية'),
                    subtitle: tr('اختر تكملة الآية أو الآية التي بعدها'),
                    onTap: () => go(const QuizScreen(kind: 0))),
              ]),
              GroupCard(title: 'المراجعة', children: [
                GroupTile(
                    icon: Sf.fact_check_rounded,
                    color: brown,
                    title: tr('أسئلة أخطائي'),
                    subtitle: wrong > 0 ? 'بقي ${ar(wrong)} موضعًا أخطأت فيه' : tr('ما أخطأت فيه يعود أسئلةً حتى تتقنه'),
                    onTap: () => go(const QuizScreen(kind: 3))),
              ]),
            ],
          );
        },
      ),
    );
  }
}
