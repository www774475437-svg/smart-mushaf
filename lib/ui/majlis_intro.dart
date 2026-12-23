import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../services/lesson_cloud.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'majlis_lesson.dart' show markKeys;
import 'mushaf_lines.dart';

/// The first sight of «المقرأة», before signing in: a page as the sheikh corrects it, his words beside
/// it, and in three lines what he who joins finds.
class MajlisIntro extends StatelessWidget {
  final VoidCallback onDone;
  const MajlisIntro({super.key, required this.onDone});

  static const _marks = [
    LessonMark(g: 5, key: '4:0', word: '', type: 'مخرج الحرف'),
  ];

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), soft = softInk(context);
    final h = MediaQuery.sizeOf(context).height;
    Widget line(String a, String b) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 8), child: Container(width: 7, height: 7, decoration: BoxDecoration(color: brown, shape: BoxShape.circle))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(a), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(tr(b), style: TextStyle(fontSize: 13.5, height: 1.7, color: soft)),
              ]),
            ),
          ]),
        );
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(22, 6, 22, 10), children: [
          Text(tr('اقرأ على شيخ، وهو يتابع معك كل كلمة'), style: const TextStyle(fontSize: 26, height: 1.45, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          SizedBox(
            height: h * 0.40,
            child: DarkHead(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: IgnorePointer(child: MushafLinesPage(page: 1, showInfo: false, marks: markKeys(1, _marks), onLongPress: (_) {})),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
                  child: Text(tr('ملاحظة الشيخ: أخرج الهاء من أقصى الحلق'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: DarkHead.gold)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          line('حلقة أو درس لك وحدك', 'تختار شيخك، ومقعدًا في حلقته أو موعدًا بينك وبينه.'),
          line('ملاحظاتك تصلك وحدك', 'يعلّم الشيخ على الكلمة، وبعد أن تنتهي تصلك صفحتك بما فيها.'),
          line('تراجع ثم تُسمِّع', 'تعيد الصفحة بالعدد الذي يحدّده لك، وترى تقدّمك درسًا بعد درس.'),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.paddingOf(context).bottom + 12),
        child: SoftButton(label: tr('ادخل المقرأة'), icon: Sf.check_rounded, onTap: onDone),
      ),
    ]);
  }
}
