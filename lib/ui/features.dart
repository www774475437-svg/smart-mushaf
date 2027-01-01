import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;

import '../data/quran.dart';
import '../services/kalima.dart' show kKalimaOn;
import '../services/offline_asr.dart';
import '../services/store.dart';
import '../services/tr.dart';
import 'adhkar.dart';
import 'arena.dart';
import 'asma.dart';
import 'ask.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
import 'common.dart';
import 'extras.dart';
import 'hajuri.dart';
import 'harvest.dart';
import 'help_screen.dart';
import 'hifz_extras.dart';
import 'hifz_method.dart';
import 'hifz_plan.dart';
import 'hifz_voice.dart';
import 'kalima.dart';
import 'khatma.dart';
import 'more_screen.dart' show HifzMapScreen;
import 'page_route.dart';
import 'prayer_screen.dart';
import 'quran_counts.dart';
import 'search.dart';
import 'smart_tafsir.dart';
import 'stats.dart';
import 'tasmee.dart';
import 'tasmee_modes.dart';
import 'tools.dart';

/// One thing the app does: its mark, its name, a line of what it is, and where a press leads inside the app.
class _F {
  final IconData icon;
  final String title, line;

  /// A page to open over this one.
  final Widget Function()? page;

  /// A main section to go to (this page is left), and for «سمّع» which of its own pages.
  final int? tab, sub;

  /// Anything else that is done with the page's own context.
  final void Function(BuildContext)? act;

  /// Added in the last update: it carries the mark «جديد» and stands in the first part as well.
  final bool fresh;

  /// Shown only where it is there (a section the developer may hide, or one the phone cannot do).
  final bool Function()? when;
  const _F(this.icon, this.title, this.line, {this.page, this.tab, this.sub, this.act, this.fresh = false, this.when});
  bool get opens => page != null || tab != null || act != null;
}

class _Part {
  final String id, title, line;
  final IconData icon;
  final Color tone;
  final List<_F> all;
  const _Part(this.id, this.title, this.line, this.icon, this.tone, this.all);
}

bool _asr() => OfflineAsr.supported;

/// Everything in the app, in the order of its sections (asked 2026-12-30 and 2027-01-01: a page inside the app like
/// the site's own, with every feature, the new and the old, in order, each opened from it, in the reader's language).
/// The names and lines are those of the site's page (tool/site/home.html), and what was added since stands first.
final List<_Part> _parts = [
  _Part('new', 'الجديد', 'ما أضيف في آخر تحديث', Sf.lightbulb_rounded, const Color(0xFFE08A2E), [
    _F(Sf.fact_check_rounded, 'نتيجة التسميع صفحة كاملة', 'بعد أن تنتهي: تسجيل تلاوتك كله، والآيات التي أخطأت فيها، وتسمع صوتك عند كل خطأ.', tab: kTabHifz, sub: 1, fresh: true, when: _asr),
    _F(Sf.mic_rounded, 'سماع أقوى لتلاوتك', 'نموذج أدقّ يُنزَّل مرة واحدة باختيارك، ثم يعمل بلا إنترنت.', tab: kTabHifz, sub: 0, fresh: true, when: _asr),
    _F(Sf.today_rounded, 'حلقة مراجعة اليوم', 'حول دائرة التسميع حلقة تمتلئ بقدر ما سمّعت من مراجعة يومك.', tab: kTabHifz, sub: 1, fresh: true),
    _F(Sf.tune_rounded, 'الاختبارات تُضبط من خارجها', 'تختار ما تُسأل منه وعدد الأسئلة مرة، وتبدأ أي اختبار بضغطة.', tab: kTabHifz, sub: 2, fresh: true),
    _F(Sf.cancel_rounded, 'أخطاؤك أمامك', 'أنواعها، وصوتك عند كل خطأ، وتسميعها من الصفحة نفسها.', tab: kTabHifz, sub: 3, fresh: true),
    _F(Sf.bar_chart_rounded, 'إحصائيات «سمّع»', 'التسميع والحفظ والأخطاء في بطاقات تقلّبها بإصبعك.', tab: kTabHifz, sub: 1, fresh: true),
  ]),
  _Part('samme', 'التسميع', 'اقرأ من حفظك، وما أخطأت فيه يحمرّ في مكانه', Sf.mic_rounded, const Color(0xFFFF2D55), [
    _F(Sf.mic_rounded, 'التسميع بالصوت', 'صفحة أو سورة أو جزءًا، والتطبيق يتابعك كلمة كلمة، بلا إنترنت.', tab: kTabHifz, sub: 1),
    _F(Sf.my_location_rounded, 'من أي مكان', 'اقرأ من أي موضع، فنعرفه ونتابعك.', page: () => const VoiceFindScreen(toTasmee: true), when: _asr),
    _F(Sf.manage_search_rounded, 'ابحث بصوتك', 'اقرأ آية، فنخبرك أين هي.', page: () => const VoiceFindScreen(), when: _asr),
    _F(Sf.volume_up_rounded, 'الملقّن', 'إذا توقفت قرأ لك القارئ الآية.', tab: kTabHifz, sub: 1),
    _F(Sf.cancel_rounded, 'أخطائي', 'كل كلمة أخطأت فيها محفوظة لتراجعها.', tab: kTabHifz, sub: 3),
    _F(Sf.school_rounded, 'طريقة الحفظ', 'خطوات مرتّبة: تنظر، وتسمع، وتكرّر، ثم تسمّع غيبًا.', page: () => const HifzMethodScreen()),
    _F(Sf.auto_graph_rounded, 'المراجعة الذكية', 'تبدأ بك من الصفحات التي تخطئ فيها أكثر.', page: () => const SmartReviewScreen()),
    _F(Sf.link_rounded, 'ربط الصفحات', 'آخر الصفحة مع أول التي بعدها، حيث يتعثّر الحافظ.', page: () => const PageLinkScreen()),
    _F(Sf.compare_arrows_rounded, 'المتشابهات', 'آيتان متشابهتان معًا، والفرق بينهما ملوّن.', page: () => const AlikeScreen()),
    _F(Sf.fact_check_rounded, 'الاختبارات', 'أكمل الآية، ورتّب الآيات، وأول الآية، واختبار الجزء.', tab: kTabHifz, sub: 2),
    _F(Sf.grid_view_rounded, 'خريطة الحفظ', 'صفحات المصحف كلها بألوان حفظك.', page: () => const HifzMapScreen()),
    _F(Sf.flag_rounded, 'خطة الحفظ', 'ورد كل يوم مع تذكير.', page: () => const HifzPlanScreen()),
    _F(Sf.emoji_events_rounded, 'ميدان الحفظ', 'صفحة واحدة كل يوم، يتنافس فيها القرّاء.', page: () => const ArenaScreen(), when: () => kDurarOn),
    _F(Sf.hearing_rounded, 'القراءة بالمتابعة', 'تقرأ بصوتك والتظليل يتبعك ويقلّب الصفحة.', page: () => TasmeeScreen(page: UserStore.I.lastPage.clamp(1, 604), follow: true)),
  ]),
  _Part('mushaf', 'المصحف', 'مصحف المدينة بخطّه وصفحاته كلها', Sf.menu_book_rounded, const Color(0xFF8A5E24), [
    _F(Sf.menu_book_rounded, 'مصحف المدينة كاملًا', 'تقلّبه بإصبعك كالورق، أو تنزل فيه سطرًا بعد سطر.', tab: kTabMushaf),
    _F(Sf.palette_rounded, 'التجويد الملوّن', 'عند التقريب، أو دائمًا، أو بلا ألوان.', tab: kTabMushaf),
    _F(Sf.library_books_rounded, 'سبع روايات أخرى', 'ورش وقالون وشعبة والدوري والسوسي والبزّي وقنبل.', tab: kTabMushaf),
    _F(Sf.touch_app_rounded, 'ضغطة مطوّلة على الآية', 'تفسيرها، وسماعها، ونسخها، ومشاركتها، ووضع فاصل عندها.', tab: kTabMushaf),
    _F(Sf.translate_rounded, 'معنى الكلمة', 'اضغط الكلمة مرتين يظهر لك معناها.', tab: kTabMushaf),
    _F(Sf.photo_library_outlined, 'كلمة في صورة', 'غريب القرآن موضَّحًا بالصور، سورةً سورة.', page: () => const KalimaScreen(), when: () => kKalimaOn),
    _F(Sf.search_rounded, 'بحث واحد', 'في السور والآيات والمعاني والتفسير والكتب والقرّاء.', page: () => const SearchScreen()),
    _F(Sf.lightbulb_outline_rounded, 'المصحف الموضوعي', 'لون هادئ خلف الآيات بحسب موضوعها.', tab: kTabMushaf),
    _F(Sf.history_edu_rounded, 'أسباب النزول', 'من «الصحيح المسند» للشيخ مقبل الوادعي.', page: () => const AsbabScreen(), when: () => kUnfinishedOn || QuranData.I.asbab.isNotEmpty),
    _F(Sf.pin_rounded, 'أعداد القرآن', 'كم وردت الكلمة، وأين.', page: () => const QuranCountsScreen()),
    _F(Sf.text_fields_rounded, 'التمرير التلقائي', 'يمرّر الصفحة وحده بالسرعة التي تختارها.', tab: kTabMushaf),
    _F(Sf.dark_mode_rounded, 'ليلي وفضّي', 'وأوضاع أخرى تراها قبل أن تختار.', tab: kTabMushaf),
    _F(Sf.share_rounded, 'الآية صورةً', 'بخط المصحف، بأشكال وخلفيات تختارها.', tab: kTabMushaf),
  ]),
  _Part('listen', 'الاستماع', 'اختر قارئك، والكلمة تضيء مع صوته', Sf.headphones_rounded, const Color(0xFF2F6C8A), [
    _F(Sf.headphones_rounded, 'مئات التلاوات', 'المعيقلي والمنشاوي والحصري وعبد الباسط والعفاسي والسديس والدوسري والحجوري وغيرهم.', tab: kTabListen),
    _F(Sf.cloud_done_rounded, 'بلا إنترنت', 'نزّل السورة أو التلاوة كلها، ثم اسمعها متى شئت.', tab: kTabListen),
    _F(Sf.event_repeat_rounded, 'تكرار للحفظ', 'تكرّر الآية أو المقطع بالعدد الذي تريد.', tab: kTabListen),
    _F(Sf.play_arrow_rounded, 'والشاشة مغلقة', 'تستمر التلاوة وأنت في غير التطبيق.', tab: kTabListen),
    _F(Sf.access_time_rounded, 'مؤقّت النوم', 'تقف التلاوة وحدها بعد الوقت الذي تختاره.', tab: kTabListen),
    _F(Sf.directions_car_rounded, 'وضع السيارة', 'أزرار كبيرة للاستماع وأنت تقود.', act: openCarMode),
    _F(Sf.movie_creation_rounded, 'المشاهدة ومشاركة السورة', 'الآيات على خلفية تختارها، ومشاركتها فيديو أو صوتًا أو صورة.', tab: kTabListen),
    _F(Sf.spatial_audio_off_rounded, 'التفسير الصوتي', 'تفسير ابن كثير بصوت الشيخ يحيى الحجوري، والمختصر.', page: () => const HajuriTafsirScreen()),
  ]),
  _Part('library', 'المكتبة', 'تفاسير وكتب بين يديك', Sf.library_books_rounded, const Color(0xFF6B4FA0), [
    _F(Sf.library_books_rounded, 'كتب التفسير', 'الميسّر والسعدي وابن كثير والطبري والبغوي وغيرها.', tab: kTabLibrary),
    _F(Sf.auto_stories_outlined, 'كتب الحديث', 'صحيح البخاري، وصحيح مسلم، ورياض الصالحين.', tab: kTabLibrary),
    _F(Sf.language_rounded, 'الترجمات', 'ترجمات لمعاني القرآن بلغات كثيرة.', tab: kTabLibrary),
    _F(Sf.translate_rounded, 'غريب القرآن والإعراب', 'معاني الكلمات وإعرابها.', tab: kTabLibrary),
    _F(Sf.lightbulb_rounded, 'التفسير الذكي', 'تفسير الصفحة والبحث فيه.', page: () => const SmartTafsirScreen()),
    _F(Sf.format_quote_rounded, 'تظليل واقتباس', 'ضغطة مطوّلة على الكلام، ثم تحدّد ما تريد.', tab: kTabLibrary),
    _F(Sf.format_quote_rounded, 'درر', 'فوائد يقتبسها القرّاء من الكتب، كل واحدة بمصدرها وصفحتها.', tab: kTabDurar, when: () => kDurarOn),
    _F(Sf.question_answer_rounded, 'اسأل تبيان', 'تجريبي: يدلّك على ما في التطبيق، وينقل لك من كتبه.', page: () => const AskScreen()),
  ]),
  _Part('prayer', 'الصلاة والأذكار', 'صلاتك وأذكارك في مكان واحد', Sf.mosque_rounded, const Color(0xFF2E9E6B), [
    _F(Sf.mosque_rounded, 'أوقات الصلاة', 'مع الأذان وتنبيه لكل صلاة على حدة.', page: () => const PrayerScreen()),
    _F(Sf.my_location_rounded, 'القبلة', 'اتجاهها على الخريطة، والمساجد القريبة.', page: () => const PrayerScreen()),
    _F(Sf.wb_twilight_rounded, 'الأذكار', 'من «حصن المسلم»، ولكل ذكر عدّاده.', page: () => const AdhkarScreen()),
    _F(Sf.auto_stories_outlined, 'شرح الأذكار', '«فقه الأدعية والأذكار» للشيخ عبد الرزاق البدر.', page: () => const AdhkarScreen()),
    _F(Sf.menu_book_rounded, 'الأدعية', 'من القرآن ومن السنة.', page: () => const DuaScreen()),
    _F(Sf.star_rounded, 'أسماء الله الحسنى', 'اضغط الاسم يظهر معناه.', page: () => const AsmaScreen()),
    _F(Sf.touch_app_rounded, 'المسبحة', 'تعدّ لك، وتحفظ المجموع.', page: () => const TasbihScreen()),
    _F(Sf.calendar_month_rounded, 'التقويم الهجري', 'التاريخ والمواسم وكم بقي عليها.', page: () => const HijriScreen()),
    _F(Sf.percent_rounded, 'حاسبة الزكاة', 'للنقود على نصاب الذهب.', page: () => const ZakatScreen()),
  ]),
  _Part('follow', 'وردك ومتابعتك', 'تعرف أين وصلت', Sf.bar_chart_rounded, const Color(0xFF3478C6), [
    _F(Sf.event_available_rounded, 'الختمة', 'تختار مدتها، ويظهر لك ورد كل يوم.', page: () => const KhatmaScreen()),
    _F(Sf.today_rounded, 'بطاقة «اليوم»', 'تجمع ما تداوم عليه: الورد والحفظ والأذكار.', tab: kTabBrowse),
    _F(Sf.bar_chart_rounded, 'الإحصائيات', 'القراءة والتسميع والأذكار، بالأسبوع والشهر والسنة.', page: () => const StatsScreen()),
    _F(Sf.emoji_events_rounded, 'الأوسمة', 'تنالها بالمداومة.', page: () => const AchievementsScreen()),
    _F(Sf.auto_graph_rounded, 'حصادك مع القرآن', 'ما قرأته وسمعته وحفظته منذ بدأت، تشاركه صورة إن شئت.', page: () => const HarvestScreen()),
    _F(Sf.help_outline_rounded, 'المساعدة', 'أسئلة وأجوبة، وتواصل معنا داخل التطبيق.', page: () => const HelpScreen()),
  ]),
  // what is being made, so he knows it is coming (asked 2027-01-01: «أضِفه وقل له: قريبًا إن شاء الله»)
  _Part('soon', 'قريبًا إن شاء الله', 'ما نعمل عليه الآن', Sf.access_time_rounded, const Color(0xFF7A5BC0), [
    _F(Sf.groups_rounded, 'حلقة المسجد', 'المعلّم يحدّد واجب طلابه، ويرى من سمّع منهم وأين أخطأ.'),
    _F(Sf.record_voice_over_rounded, 'مدرّب التجويد', 'درس لكل حكم، تقرأ مثاله والتطبيق يسمعك.'),
  ]),
];

/// «مميزات التطبيق»: everything the app does, part by part, found by a word, and opened from here.
class FeaturesScreen extends StatefulWidget {
  const FeaturesScreen({super.key});
  @override
  State<FeaturesScreen> createState() => _FeaturesScreenState();
}

class _FeaturesScreenState extends State<FeaturesScreen> {
  String _find = '';
  String _part = '';

  void _open(_F f) {
    if (f.tab != null) {
      // to a main section: this page gives way to it
      if (f.sub != null) hifzTab.value = f.sub!;
      Navigator.of(context).popUntil((r) => r.isFirst);
      navRequest.value = f.tab;
      return;
    }
    if (f.act != null) {
      f.act!(context);
      return;
    }
    if (f.page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => f.page!()));
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final find = normalizeAr(_find.trim());
    bool hit(_F f) => find.isEmpty || normalizeAr(tr(f.title)).contains(find) || normalizeAr(tr(f.line)).contains(find) || normalizeAr(f.title).contains(find) || normalizeAr(f.line).contains(find);
    final shown = <(_Part, List<_F>)>[];
    var count = 0;
    for (final p in _parts) {
      final l = [for (final f in p.all) if ((f.when == null || f.when!()) && hit(f)) f];
      if (p.id != 'new' && p.id != 'soon') count += [for (final f in p.all) if (f.when == null || f.when!()) f].length;
      if (l.isEmpty || (_part.isNotEmpty && _part != p.id)) continue;
      shown.add((p, l));
    }
    Widget chip(String id, String name, Color tone) {
      final on = _part == id;
      final ink = dark ? Color.lerp(tone, Colors.white, 0.4)! : tone;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 7),
        child: Material(
          color: on ? ink : ink.withValues(alpha: dark ? 0.22 : 0.11),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _part = id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Text(tr(name), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: on ? (dark ? Colors.black : Colors.white) : ink)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مميزات التطبيق'))),
      body: ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SoftCard(
            tint: const Color(0xFF8A5E24),
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/images/logo.png', width: 54, height: 54, errorBuilder: (_, __, ___) => const TintSquare(Sf.menu_book_rounded, Color(0xFF8A5E24), size: 54, full: true))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('تبيان القرآن'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.4)),
                  Text('${tr('كل ما في التطبيق في صفحة واحدة')} • ${ar(count)} ${tr('ميزة')}', style: TextStyle(fontSize: 12.5, color: soft, height: 1.6, fontWeight: FontWeight.w700)),
                  Text(tr('اضغط أي ميزة لتفتحها.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
          child: TextField(
            onChanged: (v) => setState(() => _find = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(hintText: tr('ابحث عن ميزة'), prefixIcon: const Icon(Sf.search_rounded)),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 9, 8), children: [
            chip('', 'الكل', const Color(0xFF8A5E24)),
            for (final p in _parts) chip(p.id, p.title, p.tone),
          ]),
        ),
        for (final (p, l) in shown) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Row(children: [
              TintSquare(p.icon, p.tone, size: 36, full: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(p.title), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.35)),
                  Text(tr(p.line), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.5)),
                ]),
              ),
              Text(ar(l.length), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: dark ? Color.lerp(p.tone, Colors.white, 0.4) : p.tone)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SoftCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (var i = 0; i < l.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, indent: 58, color: cs.onSurface.withValues(alpha: dark ? 0.10 : 0.07)),
                  InkWell(
                    onTap: l[i].opens ? () => _open(l[i]) : null,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 10, 10),
                      child: Row(children: [
                        TintSquare(l[i].icon, p.tone, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Flexible(child: Text(tr(l[i].title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5))),
                              if (l[i].fresh && p.id != 'new') ...[
                                const SizedBox(width: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                                  decoration: BoxDecoration(color: const Color(0xFFE08A2E).withValues(alpha: dark ? 0.28 : 0.15), borderRadius: BorderRadius.circular(8)),
                                  child: Text(tr('جديد'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: dark ? const Color(0xFFFFC27A) : const Color(0xFFB5651D))),
                                ),
                              ],
                            ]),
                            Text(tr(l[i].line), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                          ]),
                        ),
                        if (l[i].opens) ...[const SizedBox(width: 4), FwdIcon(color: soft, size: 20)],
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(34),
            child: Text(tr('لم نجد ميزة بهذا الاسم.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.8)),
          ),
      ]),
    );
  }
}
