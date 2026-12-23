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
              TintSquare(Sf.school_rounded, const Color(0xFF007AFF), size: 46, full: true),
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

/// The page of tests: the full test of the memorised at its head with the kinds of its questions,
/// then the other tests two by two, each in its own colour and mark so that none is taken for another.
class TestsScreen extends StatelessWidget {
  const TestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final soft = softInk(context);
    final dark = isDark(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الاختبارات'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final wrong = UserStore.I.mistakes.length;
          final tone = kLookHifz.tone;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context)),
            children: [
              SoftCard(
                tint: tone,
                radius: 26,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                onTap: () => go(const QuizScreen(kind: 2)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    TintSquare(kLookHifz.icon, tone, size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('اختبار الحفظ'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr('أسئلة من محفوظك، بلا ميكروفون ولا إنترنت'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  // the kinds of its questions, so he knows what he will be asked
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in kQuizTypes.skip(1))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: tone.withValues(alpha: dark ? 0.22 : 0.12), borderRadius: BorderRadius.circular(20)),
                        child: Text(tr(t), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? Colors.white : Color.lerp(tone, Colors.black, 0.35))),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(23)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Sf.play_arrow_rounded, size: 20, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(tr('ابدأ الاختبار'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _TestTile(look: kLookAlike, onTap: () => go(const QuizScreen(kind: 1)))),
                  const SizedBox(width: 12),
                  Expanded(child: _TestTile(look: kLookFirst, onTap: () => go(const FirstWordsScreen()))),
                ]),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _TestTile(look: kLookComplete, onTap: () => go(const QuizScreen(kind: 0)))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TestTile(
                        look: kLookMistakes,
                        count: wrong,
                        line: wrong > 0 ? 'بقي ${ar(wrong)} موضعًا أخطأت فيه' : null,
                        onTap: () => go(const QuizScreen(kind: 3))),
                  ),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One test among the others: its mark in its own colour, its name, a line about it, and the way in.
class _TestTile extends StatelessWidget {
  final TestLook look;
  final String? line;
  final int count;
  final VoidCallback onTap;
  const _TestTile({required this.look, required this.onTap, this.line, this.count = 0});
  @override
  Widget build(BuildContext context) {
    final name = tr(look.name);
    return SoftCard(
      tint: look.tone,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          TintSquare(look.icon, look.tone, size: 44),
          const Spacer(),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: look.tone, borderRadius: BorderRadius.circular(20)),
              child: Text(ar(count), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
        ]),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(name, maxLines: 1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
        ),
        const SizedBox(height: 2),
        Text(line ?? tr(look.line), maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
        const Spacer(),
        const SizedBox(height: 10),
        Row(children: [
          Text(tr('ابدأ'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: isDark(context) ? Color.lerp(look.tone, Colors.white, 0.35) : look.tone)),
          const SizedBox(width: 2),
          FwdIcon(color: isDark(context) ? Color.lerp(look.tone, Colors.white, 0.35)! : look.tone, size: 18),
        ]),
      ]),
    );
  }
}
