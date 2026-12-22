import 'package:flutter/material.dart' hide showModalBottomSheet;
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

/// The order in which the surahs came down, as in the Egyptian standard count: the surah numbers
/// from the first revealed (العلق) to the last (النصر).
const List<int> _revealOrder = [
  96, 68, 73, 74, 1, 111, 81, 87, 92, 89, 93, 94, 103, 100, 108, 102, 107, 109, 105, 113, 114, 112, 53, 80, 97, 91, //
  85, 95, 106, 101, 75, 104, 77, 50, 90, 86, 54, 38, 7, 72, 36, 25, 35, 19, 20, 56, 26, 27, 28, 17, 10, 11, 12, 15, 6, //
  37, 31, 34, 39, 40, 41, 42, 43, 44, 45, 46, 51, 88, 18, 16, 71, 14, 21, 23, 32, 52, 67, 69, 70, 78, 79, 82, 84, 30, //
  29, 83, 2, 8, 3, 33, 60, 4, 99, 57, 47, 13, 55, 76, 65, 98, 59, 24, 22, 63, 58, 49, 66, 64, 61, 62, 48, 5, 9, 110,
];

/// A card about one surah, opened by a long press on its name in the mushaf.
Future<void> showSurahCard(BuildContext context, int s) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SurahCard(s: s),
  );
}

class _SurahCard extends StatelessWidget {
  final int s;
  const _SurahCard({required this.s});

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final dark = isDark(context);
    final brown = brownOf(context);
    final from = q.surahStart[s], to = q.surahEndG(s);
    var words = 0;
    for (var g = from; g <= to; g++) {
      words += q.cleanWords(g).length;
    }
    final meccan = q.surahMeccan[s];
    final order = _revealOrder.indexOf(s) + 1;
    final p0 = q.surahPage(s), p1 = q.ayahs[to].page;
    final juz = q.ayahs[from].juz;
    // the reasons of revelation the app holds for this surah (from the book of al-Wadi‘i, when it is in the app)
    final reasons = [for (var g = from; g <= to; g++) if (q.asbab[g] != null) g];
    final bookHere = q.asbab.isNotEmpty;

    Widget cell(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: tintOf(context, brown, 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(children: [
              Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: brown)),
              const SizedBox(height: 2),
              Text(tr(label), style: TextStyle(fontSize: 11.5, color: softInk(context))),
            ]),
          ),
        );

    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      maxChildSize: 1.0,
      expand: false,
      minChildSize: 0.2,
      snap: true,
      snapSizes: const [0.5],
      snapAnimationDuration: const Duration(milliseconds: 260),
      builder: (_, ctl) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: ListView(
          controller: ctl,
          padding: EdgeInsets.fromLTRB(18, 10, 18, 24 + MediaQuery.of(context).padding.bottom),
          children: [
            Center(
              child: Container(
                  width: 42, height: 4, decoration: BoxDecoration(color: dark ? Colors.white24 : Colors.black12, borderRadius: BorderRadius.circular(3))),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text('سُورَةُ ${surahName(s)}',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.5)),
            ),
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 4, bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(color: tintOf(context, brown, 0.14), borderRadius: BorderRadius.circular(14)),
                child: Text(tr(meccan ? 'مكية' : 'مدنية'),
                    style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 14.5)),
              ),
            ),
            Row(textDirection: TextDirection.rtl, children: [
              cell('آية', ar(q.surahCount[s])),
              const SizedBox(width: 8),
              cell('كلمة', ar(words)),
              const SizedBox(width: 8),
              cell('الجزء', ar(juz)),
            ]),
            const SizedBox(height: 8),
            Row(textDirection: TextDirection.rtl, children: [
              cell('ترتيبها في المصحف', ar(s)),
              const SizedBox(width: 8),
              cell('ترتيبها في النزول', ar(order)),
              const SizedBox(width: 8),
              cell(p0 == p1 ? 'الصفحة' : 'الصفحات', p0 == p1 ? ar(p0) : '${ar(p0)}–${ar(p1)}'),
            ]),
            if (bookHere || kUnfinishedOn) ...[
            const SizedBox(height: 20),
            Text(tr('أسباب النزول'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(tr('من «الصحيح المسند من أسباب النزول» للوادعي'), style: TextStyle(fontSize: 12.5, color: softInk(context))),
            const SizedBox(height: 8),
            if (reasons.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: tintOf(context, brown, 0.06), borderRadius: BorderRadius.circular(16)),
                child: Text(
                  tr(bookHere
                      ? 'لم يذكر الكتاب لهذه السورة سببًا للنزول.'
                      : 'نص الكتاب لم يُضف إلى التطبيق بعد، فلا أسباب تظهر هنا الآن.'),
                  style: const TextStyle(height: 1.8),
                ),
              )
            else
              for (final g in reasons)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: tintOf(context, brown, 0.06), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${tr('الآية')} ${ar(q.ayahs[g].a)}', style: TextStyle(color: brown, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    SelectableText(q.asbab[g]!, style: const TextStyle(height: 1.9, fontSize: 16.5)),
                  ]),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
