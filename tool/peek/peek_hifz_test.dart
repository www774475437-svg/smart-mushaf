// ignore_for_file: invalid_use_of_visible_for_testing_member
// The section of memorizing: its page before and after he says what he memorizes, the pages under it, the bar with
// six and with seven marks, and the tests. Nothing overflows on a narrow phone, in light or in dark, in either tongue.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/hifz_store.dart';
import 'package:smart_mushaf/ui/hifz_method.dart';
import 'package:smart_mushaf/services/day_store.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/hifz.dart';
import 'package:smart_mushaf/ui/hifz_plan.dart';
import 'package:smart_mushaf/ui/hifz_voice.dart';
import 'package:smart_mushaf/ui/memorize.dart';
import 'package:smart_mushaf/ui/quiz.dart';
import 'package:smart_mushaf/ui/search.dart';
import 'package:smart_mushaf/ui/voice_kit.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/tasmee_modes.dart';

void main() {
  testWidgets('the section of memorizing', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await HifzStore.I.load();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await AppFonts.init();
      if (File('assets/fonts/AmiriQuran.ttf').existsSync()) await font('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
      final mi = File('/home/claude/sdk/flutter/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf');
      if (mi.existsSync()) await font('MaterialIcons', [mi.path]);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });

    final bad = <String>[];
    void must(bool ok, String what) {
      if (!ok) bad.add(what);
    }

    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').take(2).join(' '));
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/hifz').createSync(recursive: true);
          File('peek/hifz/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> show(String name, Widget w, Size size, {bool dark = false}) async {
      t.view.physicalSize = size * 2;
      await t.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: w))));
      for (var i = 0; i < 16; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 60));
      }
      await shot(name);
    }

    Widget bar() => Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.only(bottom: 20), child: NavPill(selected: kTabHifz, onTap: (_) {}, onSearch: () {}))));

    Widget folded() => Scaffold(
        body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(padding: const EdgeInsets.only(bottom: 20), child: NavPill(selected: kTabHifz, collapsed: true, onSub: (i) => hifzTab.value = i, onTap: (_) {}, onSearch: () {}))));

    // 1. the first time: the question, and the page under it
    await show('first', HifzScreen(onTab: (_) {}), const Size(393, 2700));
    await show('first_small_dark', HifzScreen(onTab: (_) {}), const Size(320, 2900), dark: true);
    await show('pick', const HifzPickScreen(), const Size(393, 852));

    // 2. he memorizes the last three juz and two surahs; some pages were recited today; a few mistakes wait
    final h = HifzStore.I, q = QuranData.I;
    h.choose({for (var j = 28; j <= 30; j++) ...HifzStore.quartersOfJuz(j)}, {18, 36});
    must(h.pool().length > 60, 'pool ${h.pool().length}');
    must(h.today.isNotEmpty, 'today');
    final per = h.today.length;
    must(per <= (h.pool().length / h.cycle).ceil() + 1, 'share $per');
    h.reviewed(h.today.first);
    must(h.left.length == per - 1, 'left ${h.left.length} of $per');
    must(h.streak == 1, 'streak ${h.streak}');
    final runs = h.runs();
    must(runs.isNotEmpty, 'runs');
    must({for (final r in runs) ...r.pages}.containsAll(h.today) && h.today.toSet().containsAll({for (final r in runs) ...r.pages}), 'runs cover today');
    for (final g in [q.surahStart[67] + 3, q.surahStart[78] + 8, q.surahStart[36] + 11]) {
      UserStore.I.addMistake(g, [q.cleanWords(g).first]);
    }
    UserStore.I.mistakeAnswered(q.surahStart[67] + 3, true);
    must(UserStore.I.mistakes.any((m) => m.g == q.surahStart[67] + 3 && m.right == 1), 'one right');
    h.testDone(8, 10);
    await show('home', HifzScreen(onTab: (_) {}), const Size(393, 2000));
    await show('home_dark', HifzScreen(onTab: (_) {}), const Size(393, 2000), dark: true);
    await show('home_small', HifzScreen(onTab: (_) {}), const Size(320, 2200));
    await show('home_top', HifzScreen(onTab: (_) {}), const Size(393, 852));
    // the four pages of the section, each as a phone shows it, in light and in dark, and on a narrow phone
    for (var k = 1; k < 3; k++) {
      hifzTab.value = k;
      final n = const ['recite', 'tests', 'wrong'][k];
      await show('tab_$n', HifzScreen(onTab: (_) {}), const Size(393, 1500));
      await show('tab_${n}_small_dark', HifzScreen(onTab: (_) {}), const Size(320, 1700), dark: true);
    }
    // the section's own bar between the two circles: every place open in turn
    for (var k = 0; k < 3; k++) {
      hifzTab.value = k;
      await show('sub_$k', folded(), const Size(393, 160));
      await show('sub_${k}_small_dark', folded(), const Size(320, 160), dark: true);
    }
    // a press on a place opens its page
    hifzTab.value = 0;
    await show('sub_press', folded(), const Size(393, 160));
    await t.tap(find.text('اختبار'));
    await t.pump(const Duration(milliseconds: 500));
    must(hifzTab.value == 1, 'a press on «اختبار» opens it: ${hifzTab.value}');
    await t.tap(find.text('أخطائي'));
    await t.pump(const Duration(milliseconds: 500));
    must(hifzTab.value == 2, 'a press on «أخطائي» opens it: ${hifzTab.value}');
    hifzTab.value = 0;
    // «كرّره من حفظك»: the page of reciting itself; with the text hidden its words are covered in their places
    final g526 = q.pageAyahs[526].first, e526 = q.pageAyahs[526].last;
    DayStore.I.hifz = {'page': 526, 'from': g526, 'to': e526, 'step': 4, 'reps': 6, 'repT': 20, 'listens': 2, 'reads': 1};
    await show('method_repeat', const HifzMethodScreen(), const Size(393, 1100));
    await t.tap(find.byType(Switch).first);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 80));
    }
    await shot('method_repeat_hidden');
    await show('method_repeat_small_dark', const HifzMethodScreen(), const Size(320, 1000), dark: true);
    DayStore.I.hifz = null;
    // reciting: the line of his voice over the buttons
    TasmeeScreen.peekOn = true;
    VoiceLine.peek = true;
    TasmeeScreen.peekRead = (14, {9}, <int>{});
    await show('tasmee_wave', const TasmeeScreen(page: 526), const Size(393, 852));
    await show('tasmee_wave_dark', const TasmeeScreen(page: 526), const Size(393, 852), dark: true);
    TasmeeScreen.peekOn = false;
    VoiceLine.peek = false;
    TasmeeScreen.peekRead = null;
    // the look-alikes read side by side: the gathered ones first
    await show('alike', const AlikeScreen(), const Size(393, 1400));
    await show('alike_small_dark', const AlikeScreen(), const Size(320, 1400), dark: true);
    await show('review', const HifzReviewScreen(), const Size(393, 1500));
    await show('review_small_dark', const HifzReviewScreen(), const Size(320, 1700), dark: true);
    await show('pick_mine', const HifzPickScreen(), const Size(393, 1900));
    await show('mistakes', const MemorizeScreen(tab: 2), const Size(393, 1500));
    await show('quiz_day', const QuizScreen(kind: 2, limit: 10, daily: true), const Size(393, 1100));
    await show('voice_quiz', const VoiceQuizScreen(), const Size(393, 852));
    await show('voice_quiz_mistakes', VoiceQuizScreen(mistakes: [for (final m in UserStore.I.mistakes) m.g]), const Size(393, 852), dark: true);
    await show('voice_find', const VoiceFindScreen(), const Size(393, 852));
    await show('voice_any', const VoiceFindScreen(toTasmee: true), const Size(320, 700), dark: true);

    // searching by voice lives in the search page itself
    SearchScreen.peek = 1;
    await show('search_listen', const SearchScreen(), const Size(393, 852));
    SearchScreen.peek = 2;
    await show('search_found', const SearchScreen(), const Size(393, 1100));
    await show('search_found_small_dark', const SearchScreen(), const Size(320, 1100), dark: true);
    SearchScreen.peek = 0;

    // 3. the bar: the prizes and «المقرأة» come and go
    await show('bar_dev', const BarDevScreen(), const Size(393, 852));
    for (final (name, m, p) in [('bar_5', false, false), ('bar_6', false, true), ('bar_7', true, true)]) {
      barExtra.value = (m, p);
      await show(name, bar(), const Size(393, 160));
      await show('${name}_small', bar(), const Size(320, 160), dark: true);
    }
    barExtra.value = (false, true);

    // 4. three right answers in a row take a mistake away, a wrong one begins the count again
    final g0 = q.surahStart[78] + 8;
    UserStore.I.mistakeAnswered(g0, true);
    UserStore.I.mistakeAnswered(g0, true);
    UserStore.I.mistakeAnswered(g0, false);
    must(UserStore.I.mistakes.any((m) => m.g == g0 && m.right == 0), 'a wrong answer begins the count again: ${[for (final m in UserStore.I.mistakes) (m.g, m.right)]}');
    for (var i = 0; i < 3; i++) {
      UserStore.I.mistakeAnswered(g0, true);
    }
    must(!UserStore.I.mistakes.any((m) => m.g == g0), 'three right answers take it away');

    // 5. what he memorizes and his round go with the backup and come back with it
    final saved = jsonDecode(UserStore.I.exportJson()) as Map;
    must('${saved['hifz'] ?? ''}'.isNotEmpty, 'the backup holds it: ${saved.keys.toList()}');
    final was = (h.pool().length, h.cycle, h.quarters.length);
    h.choose({}, {});
    must(h.pool().isEmpty, 'emptied: ${h.pool().length}');
    await t.runAsync(() => h.bring('${saved['hifz'] ?? ''}'));
    must(h.quarters.length == was.$3 && h.cycle == was.$2, 'came back: ${h.quarters.length} of ${was.$3}');

    // the page of the daily plan: its numbers, the days to come, and the amount changed in its place
    UserStore.I.setPlan(startPage: 582, per: 2);
    await show('plan', const HifzPlanScreen(), const Size(393, 1500));
    for (final x in ['صفحة باقية', 'يومًا باقيًا', 'تختم الخطة', 'الأيام القادمة', 'استمع إلى الورد', 'المقدار اليومي']) {
      must(find.text(x).evaluate().isNotEmpty, 'the plan shows «$x»');
    }
    must(find.text('23').evaluate().isNotEmpty, '23 pages are left from page 582');
    must(find.textContaining('الأندرويد').evaluate().isEmpty, 'no word of Android on the plan');
    await t.tap(find.text('صفحتان'));
    await t.pump(const Duration(milliseconds: 400));
    must(UserStore.I.planPer == 4 && UserStore.I.planFromPage == 582, 'the amount changes and the place stays: ${UserStore.I.planPer} ${UserStore.I.planFromPage}');
    await show('plan_small_dark', const HifzPlanScreen(), const Size(320, 1600), dark: true);
    UserStore.I.stopPlan();
    AppSettings.I.lang = 'en';
    await show('home_en', HifzScreen(onTab: (_) {}), const Size(360, 2400));
    for (var k = 1; k < 3; k++) {
      hifzTab.value = k;
      await show('tab_${k}_en', HifzScreen(onTab: (_) {}), const Size(360, 1800));
    }
    await show('sub_en', folded(), const Size(360, 160));
    hifzTab.value = 0;
    await show('review_en', const HifzReviewScreen(), const Size(360, 1700));
    AppSettings.I.lang = 'ar';

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.toSet().take(6).join(' | '));
    expect(bad, isEmpty, reason: bad.join(' | '));
  });
}
