import 'package:flutter/material.dart';

import '../services/settings.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'asma.dart';
import 'extras.dart';
import 'fiqh_book.dart';
import 'tools.dart';
import 'common.dart';
import 'hajuri.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'khatma.dart';
import 'memorize.dart';
import 'quiz.dart';
import 'report.dart';
import 'prayer_screen.dart';
import 'reciters_screen.dart';
import 'search.dart';
import 'smart_tafsir.dart';
import 'tasmee.dart';

/// Everything that is not on the home page, in tidy groups.
class MoreScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const MoreScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    void tab(int i) {
      Navigator.pop(context);
      onTab(i);
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr('المزيد'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          GroupCard(title: tr('الحفظ'), children: [
            GroupTile(
                icon: Icons.grid_view_rounded,
                color: const Color(0xFF2E7D32),
                title: tr('خريطة الحفظ'),
                subtitle: tr('صفحات المصحف كلها ملوّنة بحسب حفظك'),
                onTap: () => go(const HifzMapScreen())),
            GroupTile(
                icon: Icons.flag_rounded,
                color: const Color(0xFF1565C0),
                title: tr('خطة الحفظ اليومية'),
                subtitle: tr('ورد كل يوم مع تذكير'),
                onTap: () => go(const HifzPlanScreen())),
            GroupTile(
                icon: Icons.mic_rounded,
                color: const Color(0xFFC62828),
                title: tr('سمِّع داخل المصحف'),
                onTap: () => go(TasmeeScreen(page: UserStore.I.lastPage))),
            GroupTile(
                icon: Icons.spatial_audio_off_rounded,
                color: const Color(0xFFAD1457),
                title: tr('تسميع سورة أو جزء كامل'),
                subtitle: tr('من أول آية إلى آخرها والصفحات تنتقل وحدها'),
                onTap: () => showTasmeeRangeSheet(context)),
            GroupTile(
                icon: Icons.hearing_rounded,
                color: const Color(0xFF00838F),
                title: tr('القراءة بالمتابعة'),
                subtitle: tr('اقرأ بصوتك والتظليل يتبعك ويقلّب الصفحة'),
                onTap: () => go(TasmeeScreen(page: UserStore.I.lastPage, follow: true))),
            GroupTile(icon: Icons.record_voice_over_rounded, color: kEmerald, title: tr('الحفظ والتسميع والمراجعة'), onTap: () => go(const MemorizeScreen())),
            if (kMajlisOn) GroupTile(icon: Icons.groups_rounded, color: kEmeraldDark, title: tr('مجلس الحفاظ'), onTap: () => tab(2)),
          ]),
          GroupCard(title: tr('الاختبارات والمتابعة'), children: [
            GroupTile(
                icon: Icons.school_rounded,
                color: kEmerald,
                title: tr('اختبار الحفظ'),
                subtitle: tr('ثمانية أنواع: التالية والسابقة والكلمة الناقصة والترتيب وغيرها'),
                onTap: () => go(const QuizScreen(kind: 2))),
            GroupTile(
                icon: Icons.fact_check_rounded,
                color: const Color(0xFFC62828),
                title: tr('أسئلة أخطائي'),
                subtitle: tr('ما أخطأت فيه يعود أسئلةً حتى تتقنه'),
                onTap: () => go(const QuizScreen(kind: 3))),
            GroupTile(
                icon: Icons.format_quote_rounded,
                color: const Color(0xFF00695C),
                title: tr('اختبار أول الآية'),
                subtitle: tr('يظهر أول الآية وتكملها من حفظك'),
                onTap: () => go(const FirstWordsScreen())),
            GroupTile(
                icon: Icons.quiz_rounded,
                color: const Color(0xFF6A4C93),
                title: tr('اختبار أكمل الآية'),
                subtitle: tr('اختر تكملة الآية أو الآية التي بعدها'),
                onTap: () => go(const QuizScreen(kind: 0))),
            GroupTile(
                icon: Icons.compare_arrows_rounded,
                color: const Color(0xFF00838F),
                title: tr('اختبار المتشابهات'),
                subtitle: tr('الآيات التي يشتبه بعضها ببعض'),
                onTap: () => go(const QuizScreen(kind: 1))),
            GroupTile(
                icon: Icons.insights_rounded,
                color: kGoldDeep,
                title: tr('التقرير الأسبوعي'),
                subtitle: tr('ما قرأته وسمّعته في سبعة أيام'),
                onTap: () => go(const WeeklyReportScreen())),
            GroupTile(
                icon: Icons.workspace_premium_rounded,
                color: const Color(0xFFB8860B),
                title: tr('الأهداف والأوسمة'),
                subtitle: tr('ما أنجزته وما بقي لك'),
                onTap: () => go(const AchievementsScreen())),
            GroupTile(
                icon: Icons.backup_rounded,
                color: const Color(0xFF455A64),
                title: tr('النسخ الاحتياطي'),
                subtitle: tr('احفظ بياناتك واسترجعها'),
                onTap: () => go(const BackupScreen())),
          ]),
          GroupCard(title: tr('القراءة والاستماع'), children: [
            GroupTile(
                icon: Icons.sticky_note_2_rounded,
                color: const Color(0xFFB8860B),
                title: tr('ملاحظاتي'),
                subtitle: tr('ما كتبته على الآيات، مع البحث فيه'),
                onTap: () => go(const NotesScreen())),
            GroupTile(
                icon: Icons.timer_rounded,
                color: const Color(0xFF5D4037),
                title: tr('مؤقّت القراءة'),
                subtitle: tr('حدّد مدة الجلسة ويرنّ عند نهايتها'),
                onTap: () => showReadTimer(context)),
            GroupTile(icon: Icons.mic_external_on_rounded, color: const Color(0xFF6A4C93), title: tr('القرّاء'), onTap: () => go(const RecitersScreen())),
            GroupTile(icon: Icons.event_available_rounded, color: const Color(0xFF1565C0), title: tr('الختمة'), onTap: () => go(const KhatmaScreen())),
            GroupTile(icon: Icons.search_rounded, color: const Color(0xFF00838F), title: tr('البحث'), onTap: () => go(const SearchScreen())),
          ]),
          GroupCard(title: tr('التدبّر'), children: [
            GroupTile(icon: Icons.lightbulb_rounded, color: kGoldDeep, title: tr('التفسير الذكي'), onTap: () => go(const SmartTafsirScreen())),
            GroupTile(
                icon: Icons.headphones_rounded,
                color: const Color(0xFF2E7D32),
                title: tr('تفسير ابن كثير بصوت الحجوري'),
                subtitle: tr('دروس مسجَّلة مرتبة على السور'),
                onTap: () => go(const HajuriTafsirScreen())),
            if (kUnfinishedOn || QuranData.I.asbab.isNotEmpty)
              GroupTile(icon: Icons.history_edu_rounded, color: const Color(0xFF6D4C41), title: tr('أسباب النزول'), onTap: () => go(const AsbabScreen())),
          ]),
          GroupCard(title: tr('العبادة'), children: [
            GroupTile(icon: Icons.wb_sunny_rounded, color: kGoldDeep, title: tr('الأذكار'), subtitle: tr('الصباح والمساء والنوم وسائر الأحوال'), onTap: () => go(const AdhkarScreen())),
            GroupTile(icon: Icons.volunteer_activism_rounded, color: kEmerald, title: tr('الأدعية من القرآن والسنة'), onTap: () => go(const DuaScreen())),
            GroupTile(icon: Icons.auto_stories_rounded, color: kGoldDeep, title: tr('فقه الأدعية والأذكار'), subtitle: tr('كتاب عبد الرزاق البدر'), onTap: () => go(const FiqhBookScreen())),
            GroupTile(icon: Icons.menu_book_rounded, color: kEmerald, title: tr('شرح أسماء الله الحسنى'), onTap: () => go(const AsmaScreen())),
            GroupTile(icon: Icons.grain_rounded, color: kEmerald, title: tr('المسبحة'), onTap: () => go(const TasbihScreen())),
            GroupTile(icon: Icons.calendar_month_rounded, color: kEmerald, title: tr('التقويم الهجري'), onTap: () => go(const HijriScreen())),
            GroupTile(icon: Icons.access_time_filled_rounded, color: const Color(0xFF6D4C41), title: tr('أوقات الصلاة والقبلة'), onTap: () => go(const PrayerScreen())),
          ]),
        ],
      ),
    );
  }
}

/// The whole mushaf as 604 small squares coloured by how well each page is memorized.
class HifzMapScreen extends StatelessWidget {
  const HifzMapScreen({super.key});

  static const colors = {1: Color(0xFF43A047), 2: Color(0xFFF2C037), 3: Color(0xFFE05252)};

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: AppBar(title: Text(tr('خريطة الحفظ'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final ps = UserStore.I.pageStatus;
          final g = ps.values.where((v) => v == 1).length;
          final y = ps.values.where((v) => v == 2).length;
          final r = ps.values.where((v) => v == 3).length;
          Widget legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 6),
                Text(t, style: const TextStyle(fontSize: 12.5)),
              ]);
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 6,
                children: [
                  legend(colors[1]!, 'متقن ${ar(g)}'),
                  legend(colors[2]!, 'يحتاج مراجعة ${ar(y)}'),
                  legend(colors[3]!, 'فيه أخطاء ${ar(r)}'),
                  legend(Colors.grey.withValues(alpha: 0.25), 'لم يُسمَّع ${ar(604 - g - y - r)}'),
                ],
              ),
              const SizedBox(height: 6),
              Text(tr('اللون يتحدّث بعد كل تسميع للصفحة. اضغط على أي صفحة لتسمّعها.'),
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 12),
              for (var j = 1; j <= 30; j++) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                  child: Text('الجزء ${ar(j)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var p = q.juzPage(j); p < (j < 30 ? q.juzPage(j + 1) : 605); p++)
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: p))),
                        onLongPress: () {
                          UserStore.I.setPageStatus(p, null);
                          toast(context, 'أُزيل لون الصفحة ${ar(p)}');
                        },
                        child: Tooltip(
                          message: 'صفحة $p • ${surahName(q.surahOfPage(p))}',
                          child: Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors[ps[p]] ?? Colors.grey.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('$p',
                                style: TextStyle(fontSize: 8.5, color: ps[p] == null ? Colors.grey : Colors.white, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
