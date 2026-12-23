import 'dart:convert';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../services/settings.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/store.dart';
import 'common.dart';
import 'tasmee.dart';

/// Choose a whole surah or a whole juz to recite from memory, page after page.
void showTasmeeRangeSheet(BuildContext context) {
  var bySurah = true;
  var surah = QuranData.I.surahOfPage(UserStore.I.lastPage);
  var juz = QuranData.I.juzOfPage(UserStore.I.lastPage);
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final q = QuranData.I;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('تسميع سورة أو جزء كامل'),
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              Center(
                child: Pills<bool>(
                  values: const [true, false],
                  selected: bySurah,
                  label: (v) => v ? 'سورة' : 'جزء',
                  onChanged: (v) => set(() => bySurah = v),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: bySurah
                    ? GlassPick<int>(
                        value: surah,
                        items: [for (var i = 1; i <= 114; i++) (i, '${ar(i)}. ${surahName(i)}')],
                        onChanged: (v) => set(() => surah = v),
                      )
                    : GlassPick<int>(
                        value: juz,
                        items: [for (var j = 1; j <= 30; j++) (j, 'الجزء ${ar(j)}')],
                        onChanged: (v) => set(() => juz = v),
                      ),
              ),
              const SizedBox(height: 6),
              Text(tr('تبدأ من أول آية، وتنتقل الصفحات وحدها حتى آخر آية، ثم يظهر لك مجموع الأخطاء.'),
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.7)),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () {
                  final from = bySurah ? q.surahStart[surah] : q.juzStartG[juz];
                  final to = bySurah ? q.surahEndG(surah) : (juz < 30 ? q.juzStartG[juz + 1] - 1 : q.ayahs.length - 1);
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TasmeeScreen(
                          page: q.ayahs[from].page,
                          fromG: from,
                          toG: to,
                          rangeName: bySurah ? 'سورة ${surahName(surah)}' : 'الجزء ${ar(juz)}')));
                },
                icon: const Icon(Sf.mic_rounded),
                label: Text(tr('ابدأ التسميع')),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Badge {
  final String name, how;
  final IconData icon;
  final int have, need;
  const _Badge(this.name, this.how, this.icon, this.have, this.need);
  bool get done => have >= need;
}

/// Goals and badges, counted from what the user really did in the app.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الأهداف والأوسمة'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          final strong = st.pageStatus.values.where((v) => v == 1).length;
          final read = st.dayPages.values.fold<int>(0, (a, b) => a + b);
          var qr = 0, tp = 0;
          for (final v in st.dayStats.values) {
            qr += v[0];
            tp += v[2];
          }
          final dhikr = st.dayDhikr.values.fold<int>(0, (a, b) => a + b);
          final surahs = st.memorized.length;
          // the last juz: the surahs from النبأ to الناس
          final amma = st.memorized.where((x) => x >= 78).length;
          final groups = <String, List<_Badge>>{
            'المداومة': [
              _Badge('ثلاثة أيام متتالية', 'اقرأ ثلاثة أيام بلا انقطاع', Sf.local_fire_department_rounded, st.streak, 3),
              _Badge('أسبوع متصل', 'سبعة أيام بلا انقطاع', Sf.local_fire_department_rounded, st.streak, 7),
              _Badge('شهر متصل', 'ثلاثون يومًا بلا انقطاع', Sf.local_fire_department_rounded, st.streak, 30),
              _Badge('مئة يوم متصلة', 'مئة يوم بلا انقطاع', Sf.local_fire_department_rounded, st.streak, 100),
              _Badge('عام مع القرآن', 'ثلاث مئة وخمسة وستون يومًا بلا انقطاع', Sf.local_fire_department_rounded, st.streak, 365),
              _Badge('خمسون يومًا', 'اقرأ في خمسين يومًا ولو متفرقة', Sf.event_available_rounded, st.totalDays, 50),
              _Badge('مئتا يوم', 'اقرأ في مئتي يوم ولو متفرقة', Sf.event_available_rounded, st.totalDays, 200),
            ],
            'القراءة': [
              _Badge('جزء كامل', 'اقرأ عشرين صفحة', Sf.menu_book_rounded, read, 20),
              _Badge('مئة صفحة', 'اقرأ مئة صفحة', Sf.menu_book_rounded, read, 100),
              _Badge('نصف المصحف', 'اقرأ ثلاث مئة وصفحتين', Sf.menu_book_rounded, read, 302),
              _Badge('ختمة', 'اقرأ ست مئة وأربع صفحات', Sf.auto_stories_rounded, read, 604),
              _Badge('ثلاث ختمات', 'اقرأ ألفًا وثماني مئة واثنتي عشرة صفحة', Sf.auto_stories_rounded, read, 1812),
              _Badge('عشر ختمات', 'اقرأ ستة آلاف وأربعين صفحة', Sf.auto_stories_rounded, read, 6040),
            ],
            'الحفظ والتسميع': [
              _Badge('أول صفحة متقنة', 'سمِّع صفحة بلا أخطاء', Sf.verified_rounded, strong, 1),
              _Badge('عشر صفحات متقنة', 'عشر صفحات بلا أخطاء', Sf.verified_rounded, strong, 10),
              _Badge('جزء متقن', 'عشرون صفحة بلا أخطاء', Sf.verified_rounded, strong, 20),
              _Badge('خمسة أجزاء', 'مئة صفحة بلا أخطاء', Sf.workspace_premium_rounded, strong, 100),
              _Badge('عشرة أجزاء', 'مئتا صفحة بلا أخطاء', Sf.workspace_premium_rounded, strong, 200),
              _Badge('نصف القرآن', 'ثلاث مئة وصفحتان بلا أخطاء', Sf.workspace_premium_rounded, strong, 302),
              _Badge('حافظ', 'المصحف كله بلا أخطاء', Sf.workspace_premium_rounded, strong, 604),
              _Badge('خمسون تسميعًا', 'سمِّع خمسين صفحة', Sf.mic_rounded, tp, 50),
              _Badge('مئتا تسميع', 'سمِّع مئتي صفحة', Sf.mic_rounded, tp, 200),
              _Badge('ألف تسميع', 'سمِّع ألف صفحة', Sf.mic_rounded, tp, 1000),
            ],
            'السور المحفوظة': [
              _Badge('أول سورة', 'علِّم سورة أتممت حفظها', Sf.bookmark_added_rounded, surahs, 1),
              _Badge('عشر سور', 'عشر سور أتممت حفظها', Sf.bookmark_added_rounded, surahs, 10),
              _Badge('جزء عمّ', 'سور الجزء الثلاثين كلها', Sf.military_tech_rounded, amma, 37),
              _Badge('خمسون سورة', 'خمسون سورة أتممت حفظها', Sf.military_tech_rounded, surahs, 50),
              _Badge('المصحف كله', 'السور المئة والأربع عشرة', Sf.military_tech_rounded, surahs, 114),
            ],
            'الاختبارات': [
              _Badge('خمسون جوابًا صحيحًا', 'في أي اختبار', Sf.quiz_rounded, qr, 50),
              _Badge('خمس مئة جواب صحيح', 'في أي اختبار', Sf.quiz_rounded, qr, 500),
              _Badge('ألفا جواب صحيح', 'في أي اختبار', Sf.quiz_rounded, qr, 2000),
              _Badge('بلا أخطاء', 'أجب عن كل «أسئلة أخطائي»', Sf.task_alt_rounded, st.mistakes.isEmpty && qr > 0 ? 1 : 0, 1),
            ],
            'الأذكار': [
              _Badge('مئة ذكر', 'اضغط عدّاد الأذكار مئة مرة', Sf.spa_outlined, dhikr, 100),
              _Badge('ألف ذكر', 'ألف ذكر في الأذكار', Sf.spa_outlined, dhikr, 1000),
              _Badge('عشرة آلاف ذكر', 'عشرة آلاف ذكر في الأذكار', Sf.spa_outlined, dhikr, 10000),
            ],
            'التدبر': [
              _Badge('أول ملاحظة', 'اكتب ملاحظة على آية', Sf.sticky_note_2_rounded, st.notes.length, 1),
              _Badge('عشرون ملاحظة', 'عشرون ملاحظة على الآيات', Sf.sticky_note_2_rounded, st.notes.length, 20),
              _Badge('عشر علامات', 'ضع عشر علامات في المصحف', Sf.bookmarks_rounded, st.bookmarks.length, 10),
              _Badge('خمسون آية ملوّنة', 'لوِّن خمسين آية', Sf.palette_rounded, st.highlights.length, 50),
            ],
          };
          final all = groups.values.expand((e) => e).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              // all he has done, in one place
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Row(children: [
                  for (final e in [
                    ('متقنة', strong, Sf.verified_rounded),
                    ('مقروءة', read, Sf.menu_book_rounded),
                    ('مسمَّعة', tp, Sf.mic_rounded),
                    ('أيام متتالية', st.streak, Sf.local_fire_department_rounded),
                  ])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.all(4),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(10)),
                        child: Column(children: [
                          Icon(e.$3, color: kGoldDeep, size: 20),
                          Text(ar(e.$2), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                          Text(tr(e.$1), style: const TextStyle(fontSize: 11.5)),
                        ]),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                child: Text('نلت ${ar(all.where((b) => b.done).length)} من ${ar(all.length)} وسامًا',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              for (final e in groups.entries)
                GroupCard(title: e.key, children: [
                  for (final b in e.value)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: b.done ? kGold.withValues(alpha: 0.25) : Colors.grey.withValues(alpha: 0.15),
                        child: Icon(b.icon, color: b.done ? kGoldDeep : Colors.grey),
                      ),
                      title: Text(b.name, style: TextStyle(fontWeight: FontWeight.w700, color: b.done ? null : cs.onSurface.withValues(alpha: 0.7))),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.how, style: const TextStyle(fontSize: 12.5)),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                                value: (b.have / b.need).clamp(0.0, 1.0),
                                minHeight: 5,
                                color: b.done ? kGoldDeep : kEmerald,
                                backgroundColor: Colors.grey.withValues(alpha: 0.2)),
                          ),
                        ],
                      ),
                      trailing: b.done
                          ? const Icon(Sf.check_circle_rounded, color: kGoldDeep)
                          : Text('${ar(b.have.clamp(0, b.need))}/${ar(b.need)}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }
}

/// A copy of the user's data kept outside the phone, and putting it back.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final text = UserStore.I.exportJson();
    try {
      final d = DateTime.now();
      await Share.shareXFiles([
        XFile.fromData(Uint8List.fromList(utf8.encode(text)),
            name: 'smart-mushaf-${d.year}-${d.month}-${d.day}.json', mimeType: 'application/json')
      ], text: tr('نسخة احتياطية من تبيان القرآن'));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) toast(context, tr('نُسخت النسخة الاحتياطية، ألصقها في مكان تحفظه'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('النسخ الاحتياطي'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.only(bottom: 30)),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 4),
            child: Text(
                tr('تحفظ النسخة: العلامات والتمييز والملاحظات، وخريطة الحفظ والأخطاء والمراجعة، والختمة وخطة الحفظ والإحصاءات.'),
                style: TextStyle(height: 1.8)),
          ),
          GroupCard(title: tr('حفظ نسخة'), children: [
            GroupTile(
                icon: Sf.ios_share_rounded,
                color: kEmerald,
                title: tr('حفظ ملف النسخة أو إرساله'),
                subtitle: tr('احفظه في ملفاتك أو أرسله إلى نفسك'),
                onTap: _share),
            GroupTile(
                icon: Sf.copy_rounded,
                color: const Color(0xFF1565C0),
                title: tr('نسخ النسخة نصًّا'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: UserStore.I.exportJson()));
                  if (context.mounted) toast(context, tr('نُسخت النسخة الاحتياطية'));
                }),
          ]),
          GroupCard(title: tr('استرجاع نسخة'), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: TextField(
                controller: _c,
                maxLines: 4,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                    hintText: tr('افتح ملف النسخة وانسخ ما فيه ثم ألصقه هنا'), border: OutlineInputBorder()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final d = await Clipboard.getData('text/plain');
                        if (d?.text != null) _c.text = d!.text!;
                      },
                      icon: const Icon(Sf.paste_rounded),
                      label: Text(tr('لصق')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(),
                      onPressed: () async {
                        if (_c.text.trim().isEmpty) return;
                        final ok = await UserStore.I.importJson(_c.text);
                        if (!context.mounted) return;
                        toast(context, ok ? 'استُرجعت بياناتك' : 'هذا النص ليس نسخة احتياطية من تبيان القرآن');
                        if (ok) _c.clear();
                      },
                      icon: const Icon(Sf.restore_rounded),
                      label: Text(tr('استرجاع')),
                    ),
                  ),
                ],
              ),
            ),
          ]),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(tr('الاسترجاع يضع بيانات النسخة مكان بياناتك الحالية في هذا الجهاز.'),
                style: TextStyle(color: Colors.red, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
