import 'package:flutter/material.dart';

import '../services/settings.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/store.dart';
import 'common.dart';
import 'reader.dart';

class KhatmaScreen extends StatelessWidget {
  const KhatmaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('الختمة'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          if (!st.hasKhatma) return const _NewKhatma();
          final q = QuranData.I;
          final today = st.khatmaToday;
          final cs = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 16, offset: const Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${tr('ورد اليوم')} ${ar(today)}', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('ختمة في ${ar(st.khatmaDays)} يومًا • ${ar(st.pagesPerDay)} صفحة في اليوم', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                        ]),
                      ),
                      // how far the khatma has gone, in a ring
                      SizedBox(
                        width: 58,
                        height: 58,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox(
                            width: 58,
                            height: 58,
                            child: CircularProgressIndicator(
                                value: st.khatmaDone.length / st.khatmaDays, strokeWidth: 5, strokeCap: StrokeCap.round, backgroundColor: kGoldDeep.withValues(alpha: 0.14), color: kGoldDeep),
                          ),
                          Text('${ar((st.khatmaDone.length * 100 / st.khatmaDays).round())}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                        ]),
                      ),
                    ]),
                    const Divider(height: 26),
                    Row(children: [
                      const Icon(Icons.menu_book_rounded, color: kGoldDeep, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            'من صفحة ${ar(st.khatmaFrom(today))} (سورة ${surahName(q.surahOfPage(st.khatmaFrom(today)))}) إلى صفحة ${ar(st.khatmaTo(today))}',
                            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('أتممت ${ar(st.khatmaDone.length)} من ${ar(st.khatmaDays)} وردًا', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SoftButton(label: tr('اقرأ ورد اليوم'), icon: Icons.play_arrow_rounded, onTap: () => MushafScreen.open(context, st.khatmaFrom(today))),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SoftButton(
                              label: st.khatmaDone.contains(today) ? tr('تمّ') : tr('أتممت الورد'),
                              icon: st.khatmaDone.contains(today) ? Icons.check_circle_rounded : Icons.check_rounded,
                              soft: true,
                              onTap: () => st.toggleKhatmaDay(today)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(tr('الأيام'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var d = 1; d <= st.khatmaDays; d++)
                    GestureDetector(
                      onTap: () => MushafScreen.open(context, st.khatmaFrom(d)),
                      onLongPress: () => st.toggleKhatmaDay(d),
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: st.khatmaDone.contains(d)
                              ? kEmerald
                              : d == today
                                  ? kGoldDeep.withValues(alpha: 0.14)
                                  : cs.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: d == today ? kGoldDeep : cs.outlineVariant.withValues(alpha: 0.5), width: d == today ? 1.5 : 1),
                        ),
                        child: Text(ar(d),
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: st.khatmaDone.contains(d) ? Colors.white : null)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(tr('اضغط على اليوم لقراءته، واضغط مطولاً لتعليمه.'), style: TextStyle(fontSize: 12.5)),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      content: Text(tr('إنهاء هذه الختمة والبدء من جديد؟')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('لا'))),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('نعم'))),
                      ],
                    ),
                  );
                  if (ok == true) st.stopKhatma();
                },
                icon: const Icon(Icons.restart_alt_rounded),
                label: Text(tr('ختمة جديدة')),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NewKhatma extends StatefulWidget {
  const _NewKhatma();
  @override
  State<_NewKhatma> createState() => _NewKhatmaState();
}

class _NewKhatmaState extends State<_NewKhatma> {
  int days = 30;
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.event_available_rounded, size: 64, color: kGoldDeep),
        const SizedBox(height: 10),
        Text(tr('ابدأ ختمة جديدة'), textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('اختر عدد الأيام، ويقسم التطبيق المصحف إلى ورد يومي.'), textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Center(
          child: Pills<int>(
            values: const [3, 7, 10, 15, 20, 30, 40, 60, 90],
            selected: days,
            label: (d) => '${ar(d)} يومًا',
            onChanged: (d) => setState(() => days = d),
          ),
        ),
        const SizedBox(height: 16),
        Text('الورد اليومي: ${ar((604 / days).ceil())} صفحة تقريبًا', textAlign: TextAlign.center),
        const SizedBox(height: 20),
        SoftButton(label: tr('ابدأ الختمة'), icon: Icons.play_arrow_rounded, onTap: () => UserStore.I.startKhatma(days)),
      ],
    );
  }
}
