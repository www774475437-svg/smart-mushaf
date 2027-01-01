// ignore_for_file: invalid_use_of_visible_for_testing_member
// What was added on 2027-01-01: «من أي مكان» at the head of «تسميع» and the ring of today's share, the three cards of
// «سمّع» itself, the tests and the mistakes steered from outside, the numbers as lines, «مميزات التطبيق» and its card in
// the strip, the tips that can all be stopped, and the weekly reminder of «الكهف» in place of the Friday line.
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
import 'package:smart_mushaf/ui/hifz_voice.dart';
import 'package:smart_mushaf/ui/memorize.dart';
import 'package:smart_mushaf/ui/quiz.dart';
import 'package:smart_mushaf/ui/search.dart';
import 'package:smart_mushaf/ui/voice_kit.dart';
import 'package:smart_mushaf/services/notify.dart';
import 'package:smart_mushaf/services/offline_asr.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/ui/books.dart' show HintCard;
import 'package:smart_mushaf/ui/browse_kit.dart' show SoftCard;
import 'package:smart_mushaf/ui/features.dart';
import 'package:smart_mushaf/ui/home.dart';
import 'package:smart_mushaf/ui/more_screen.dart' show HifzMapScreen;
import 'package:smart_mushaf/ui/notifications_screen.dart';
import 'package:smart_mushaf/ui/promo_strip.dart';
import 'package:smart_mushaf/ui/stats.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/tasmee_modes.dart';

void main() {
  testWidgets('what was added on 2027-01-01', (t) async {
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
    var cur = '';
    FlutterError.onError = (d) {
      errs.add('[$cur] ${d.exceptionAsString().split('\n').take(2).join(' ')}');
      // ignore: avoid_print
      print('ERR at $cur\n${d.stack.toString().split('\n').where((l) => l.contains('smart_mushaf')).take(12).join('\n')}');
    };
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/new').createSync(recursive: true);
          File('peek/new/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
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


    final h = HifzStore.I, q = QuranData.I, st = UserStore.I;
    // as a phone shows the pages: what needs the microphone stands on them, and the models' folder is one of the test's own
    OfflineAsr.testDir = Directory.systemTemp.createTempSync('asr_new').path;
    OfflineAsr.testSupported = true;
    addTearDown(() {
      OfflineAsr.testSupported = null;
      OfflineAsr.testDir = null;
    });
    // ignore: avoid_print
    void step(String s) {
      cur = s;
      print('STEP $s');
    }
    h.choose({for (var j = 28; j <= 30; j++) ...HifzStore.quartersOfJuz(j)}, {18, 36});
    h.setAsked();
    must(h.today.length >= 3, 'a share of several pages: ${h.today.length}');
    h.reviewed(h.today.first);
    final per = h.today.length;
    st.addMistake(q.surahStart[67] + 3, [q.cleanWords(q.surahStart[67] + 3).first], kinds: 1);
    st.addMistake(q.surahStart[78] + 8, [q.cleanWords(q.surahStart[78] + 8).first], kinds: 4);
    st.addMistake(q.surahStart[36] + 11, [q.cleanWords(q.surahStart[36] + 11).first, q.cleanWords(q.surahStart[36] + 11).last], kinds: 2);
    st.addMistake(q.surahStart[18] + 20, [q.cleanWords(q.surahStart[18] + 20).first], kinds: 8);
    st.addMistake(q.surahStart[56] + 5, [q.cleanWords(q.surahStart[56] + 5).first], kinds: 1 | 16);
    st.addMistake(q.surahStart[55] + 30, [q.cleanWords(q.surahStart[55] + 30).first], kinds: 1);
    st.addMistake(q.surahStart[70] + 2, [q.cleanWords(q.surahStart[70] + 2).first], kinds: 4);
    st.mistakeAnswered(q.surahStart[67] + 3, true);
    h.testDone(8, 10);
    h.tests[UserStore.dayNumber() - 1] = [6, 10];
    h.tests[UserStore.dayNumber() - 3] = [10, 10];

    step('1');
    // 1. «تسميع»: the thin line first, the ring of today's share, the three cards of «سمّع» itself
    hifzTab.value = 0;
    await show('recite', HifzScreen(onTab: (_) {}), const Size(393, 1560));
    must(find.text('من أي مكان').evaluate().length == 1, '«من أي مكان» once: ${find.text('من أي مكان').evaluate().length}');
    must(t.getTopLeft(find.text('من أي مكان')).dy < t.getTopLeft(find.text('سمّع حفظك بصوتك')).dy, '«من أي مكان» stands above the card of reciting');
    must(t.getSize(find.ancestor(of: find.text('من أي مكان'), matching: find.byType(SoftCard)).first).height < 62, 'a thin line: ${t.getSize(find.ancestor(of: find.text('من أي مكان'), matching: find.byType(SoftCard)).first).height}');
    must(t.getTopLeft(find.text('ابحث بصوتك')).dy > t.getTopLeft(find.text('ربط الصفحات')).dy, '«ابحث بصوتك» stays at the foot');
    must(find.byType(ProgressRing).evaluate().isNotEmpty, 'the ring of today');
    must(find.textContaining('مراجعة اليوم').evaluate().isNotEmpty, 'the ring in words');
    must(find.byType(SammeCards).evaluate().length == 1 && find.byType(StatCards).evaluate().isEmpty, 'the cards of «سمّع» itself, not those of «تصفح»');
    must(find.text('القراءة').evaluate().isEmpty && find.text('الأذكار').evaluate().isEmpty, 'no reading nor remembrances here');
    must(find.text('الحفظ').evaluate().isNotEmpty, 'the second card shows at the side');
    await show('recite_small_dark', HifzScreen(onTab: (_) {}), const Size(320, 1700), dark: true);
    await show('recite_top', HifzScreen(onTab: (_) {}), const Size(393, 852));
    // the three cards, each in turn
    Widget cards() => Scaffold(body: Center(child: SizedBox(height: 290, child: const SammeCards())));
    await show('cards_1', cards(), const Size(393, 320));
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(1);
    await t.pump(const Duration(milliseconds: 400));
    await shot('cards_2');
    must(find.text('صفحات متقنة').evaluate().isNotEmpty, 'the card of memorizing');
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(2);
    await t.pump(const Duration(milliseconds: 400));
    await shot('cards_3');
    must(find.text('الأخطاء').evaluate().isNotEmpty, 'the card of mistakes');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('الأخطاء'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    must(hifzTab.value == 2, 'the card of mistakes leads to «أخطائي»: ${hifzTab.value}');
    await show('cards_dark', cards(), const Size(320, 320), dark: true);
    // the share done: the ring whole, with its mark and its word
    for (final p in [...h.today]) {
      h.reviewed(p);
    }
    must(h.left.isEmpty, 'all of today done');
    hifzTab.value = 0;
    await show('recite_done', HifzScreen(onTab: (_) {}), const Size(393, 620));
    // the word of a share done is said by the card of today's share under the circle now, not twice
    must(find.text('أتممت مراجعة اليوم').evaluate().isEmpty, 'the share done is not said twice');
    must(per == h.today.length, 'the share is as it was');

    step('2');
    // 2. «اختبار»: the week on the day's test, what is asked of and how many set once, and each test begun from outside
    hifzTab.value = 1;
    await show('tests', HifzScreen(onTab: (_) {}), const Size(393, 1900));
    must(find.text('إعداد الاختبارات').evaluate().isNotEmpty, 'the setting of the tests');
    await t.ensureVisible(find.text('القرآن كله'));
    await t.tap(find.text('القرآن كله'));
    await t.pump(const Duration(milliseconds: 400));
    must(AppSettings.I.quizScope == 2, 'the whole Quran chosen: ${AppSettings.I.quizScope}');
    await t.tap(find.text('جزء'));
    await t.pump(const Duration(milliseconds: 400));
    must(AppSettings.I.quizScope == 1, 'a juz chosen: ${AppSettings.I.quizScope}');
    await t.tap(find.text('10').last);
    await t.pump(const Duration(milliseconds: 400));
    must(AppSettings.I.quizCount == 10, 'ten questions: ${AppSettings.I.quizCount}');
    await shot('tests_juz');
    must(find.textContaining('الجزء 30').evaluate().isNotEmpty, 'the juz is told on the tests');
    // a kind pressed on the card begins the test in that kind
    await t.ensureVisible(find.text('الآية التالية'));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('الآية التالية'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(find.byType(QuizScreen).evaluate().isNotEmpty, 'the test opens from its kind');
    final qz = find.byType(QuizScreen).evaluate().isEmpty ? null : t.widget<QuizScreen>(find.byType(QuizScreen));
    must(qz != null && qz.type == 2 && qz.scope == 1 && qz.juz == 30 && qz.limit == 10, 'with what was chosen outside: ${qz?.type} ${qz?.scope} ${qz?.juz} ${qz?.limit}');
    await shot('tests_open_kind');
    AppSettings.I.quizScope = 0;
    AppSettings.I.quizCount = 0;
    await show('tests_small_dark', HifzScreen(onTab: (_) {}), const Size(320, 2200), dark: true);

    step('3');
    // 3. «أخطائي»: the kinds as parts of one line, each a press; the round microphone; each place and what is done with it
    hifzTab.value = 2;
    await show('wrong', HifzScreen(onTab: (_) {}), const Size(393, 2300));
    must(find.text('راجعها بصوتك').evaluate().isNotEmpty && find.byType(MicButton).evaluate().isNotEmpty, 'going over them by voice stands outside');
    must(find.textContaining('تشكيل').evaluate().isNotEmpty, 'the kinds');
    final before = find.text('سمّعها').evaluate().length;
    must(before == 5, 'five places shown: $before');
    must(find.textContaining('كل الأخطاء').evaluate().isNotEmpty, 'the way to the rest');
    await t.ensureVisible(find.text('تشكيل 2'));
    await t.tap(find.text('تشكيل 2'));
    await t.pump(const Duration(milliseconds: 400));
    must(find.text('سمّعها').evaluate().length == 2, 'the kind alone: ${find.text('سمّعها').evaluate().length}');
    await shot('wrong_kind');
    final n0 = st.mistakes.length;
    await t.ensureVisible(find.text('أتقنتها').first);
    await t.tap(find.text('أتقنتها').first);
    await t.pump(const Duration(milliseconds: 400));
    must(st.mistakes.length == n0 - 1, 'mastered from outside: ${st.mistakes.length} of $n0');
    await t.ensureVisible(find.text('سمّعها').first);
    await t.tap(find.text('سمّعها').first);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(find.byType(VoiceQuizScreen).evaluate().isNotEmpty, 'recited from outside');
    await show('wrong_small_dark', HifzScreen(onTab: (_) {}), const Size(320, 2600), dark: true);
    final keep = [...st.mistakes];
    st.clearMistakes();
    await show('wrong_none', HifzScreen(onTab: (_) {}), const Size(393, 700));
    must(find.text('لا أخطاء محفوظة').evaluate().isNotEmpty, 'none');
    for (final m in keep) {
      st.addMistake(m.g, m.missing, kinds: m.kinds);
    }

    step('4');
    // 4. the numbers as lines, in the three
    for (var k = 0; k < 3; k++) {
      await show('stats_$k', StatsScreen(kind: k), const Size(393, 1500));
    }
    must(find.byType(Divider).evaluate().length >= 5, 'lines, not squares');
    await show('stats_small_dark', const StatsScreen(kind: 1), const Size(320, 1600), dark: true);

    step('5');
    // 5. «مميزات التطبيق»: every part, found by a word, opened from here
    await show('features', const FeaturesScreen(), const Size(393, 6200));
    must(find.text('مميزات التطبيق').evaluate().isNotEmpty && find.text('قريبًا إن شاء الله').evaluate().isNotEmpty, 'all the parts');
    must(find.text('نتيجة التسميع صفحة كاملة').evaluate().isNotEmpty, 'what is new stands first');
    await show('features_top', const FeaturesScreen(), const Size(393, 852));
    await t.enterText(find.byType(TextField), 'القبلة');
    await t.pump(const Duration(milliseconds: 400));
    await shot('features_find');
    step('5 found');
    must(find.text('القبلة').evaluate().length >= 2 && find.text('المسبحة').evaluate().isEmpty, 'found by a word');
    await t.enterText(find.byType(TextField), '');
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('التسميع').first);
    await t.pump(const Duration(milliseconds: 400));
    must(find.text('ربط الصفحات').evaluate().isNotEmpty && find.text('التجويد الملوّن').evaluate().isEmpty, 'one part alone');
    step('5 part');
    await t.ensureVisible(find.text('خريطة الحفظ'));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('خريطة الحفظ'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(find.byType(HifzMapScreen).evaluate().isNotEmpty, 'a feature opens from the page');
    step('5 opened');
    await shot('features_open');
    step('5 shot');
    await show('features_small_dark', const FeaturesScreen(), const Size(320, 3000), dark: true);
    AppSettings.I.lang = 'en';
    await show('features_en', const FeaturesScreen(), const Size(360, 3000));
    hifzTab.value = 0;
    await show('recite_en', HifzScreen(onTab: (_) {}), const Size(360, 1700));
    hifzTab.value = 1;
    await show('tests_en', HifzScreen(onTab: (_) {}), const Size(360, 2300));
    hifzTab.value = 2;
    await show('wrong_en', HifzScreen(onTab: (_) {}), const Size(360, 2500));
    await show('stats_en', const StatsScreen(kind: 1), const Size(360, 1500));
    AppSettings.I.lang = 'ar';
    step('5b');
    // its card in the strip, after «سمّع»
    final ids = PromoStore.I.stripIds();
    must(ids.contains('features') && ids.indexOf('features') == ids.indexOf('samme') + 1, 'its card after «سمّع»: $ids');
    await show('strip_cards', Scaffold(body: ListView(padding: const EdgeInsets.only(top: 50), children: [for (var k = 0; k < 10; k++) PromoStrip(onTab: (_) {}, still: k)])), const Size(393, 2300));
    must(find.text('مميزات التطبيق').evaluate().isNotEmpty, 'the card of the features in the strip');

    step('6');
    // 6. a finger held on a tip stops all the tips; «أعد التلميحات» brings them back
    t.view.physicalSize = const Size(393, 500) * 2;
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            navigatorKey: BarRoutes.navKey,
            debugShowCheckedModeBanner: false,
            theme: buildTheme(false),
            home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(14), child: HintCard(id: 'x1', text: tr('الشريط في الأسفل ينقلك بين صفحات «سمّع»: اليوم، تسميع، اختبار، أخطائي.')))))))));
    await t.pump(const Duration(milliseconds: 300));
    await shot('tip');
    must(!AppSettings.I.hintSeen('x1') && !AppSettings.I.hintsOff, 'tips on at first');
    await t.longPress(find.byType(HintCard));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await shot('tip_stop');
    must(find.text('إيقاف كل التلميحات؟').evaluate().isNotEmpty, 'the question');
    await t.tap(find.text('إلغاء'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(!AppSettings.I.hintsOff, 'left as they were');
    await t.longPress(find.byType(HintCard));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.tap(find.text('أوقفها'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(AppSettings.I.hintsOff && AppSettings.I.hintSeen('x1') && AppSettings.I.hintSeen('any_other'), 'all the tips stopped');
    AppSettings.I.resetHints();
    must(!AppSettings.I.hintsOff && !AppSettings.I.hintSeen('any_other'), 'brought back');

    step('7');
    // 7. «الكهف»: on for everyone from the start on Friday at nine, at the time he likes, or off; the Friday line is gone
    must(Notify.kahfAt == DateTime.friday * 1440 + 540, 'Friday at nine from the start: ${Notify.kahfAt}');
    must(kahfWhen(Notify.kahfAt).contains('9:00'), 'told: ${kahfWhen(Notify.kahfAt)}');
    await show('notify', const NotificationsScreen(), const Size(393, 1500));
    must(find.text('سورة الكهف كل جمعة').evaluate().isNotEmpty, 'its row among the reminders');
    // the reminders that are on, together at the head of the page
    must(find.text('تذكيراتك الآن').evaluate().isNotEmpty, 'the reminders together');
    must(activeReminders().any((r) => r.$1 == 'سورة الكهف' && r.$2.contains('9:00')), 'الكهف among them: ${activeReminders()}');
    must(activeReminders().any((r) => r.$1 == 'أذكار الصباح'), 'the morning remembrances among them');
    final onNow = activeReminders().length;
    await t.tap(find.text('سورة الكهف كل جمعة'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await shot('kahf_pick');
    must(find.text('مساء الخميس').evaluate().isNotEmpty && find.text('وقت أحدده').evaluate().isNotEmpty, 'the times');
    await t.tap(find.text('مساء الخميس'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(Notify.kahfAt == DateTime.thursday * 1440 + 21 * 60, 'Thursday evening: ${Notify.kahfAt}');
    must(kahfWhen(Notify.kahfAt).startsWith('الخميس'), 'told: ${kahfWhen(Notify.kahfAt)}');
    await t.tap(find.text('سورة الكهف كل جمعة'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.tap(find.text('بلا تذكير').last);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    must(Notify.kahfAt < 0, 'off: ${Notify.kahfAt}');
    must(activeReminders().length == onNow - 1 && !activeReminders().any((r) => r.$1 == 'سورة الكهف'), 'off, it leaves the list: ${activeReminders().length} of $onNow');
    AppSettings.I.setNum('kahfAt', Notify.kahfDefault);
    must(!File('lib/ui/home.dart').readAsStringSync().contains("tr('اقرأ سورة الكهف')"), 'the Friday line left «تصفح»');

    hifzTab.value = 0;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.toSet().take(8).join(' | '));
    expect(bad, isEmpty, reason: bad.join(' | '));
  });
}
