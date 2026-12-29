import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/ui/readers_dev.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/ui/reader.dart';
import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/services/prayer_ctl.dart';
import 'package:smart_mushaf/ui/adhkar.dart';
import 'package:smart_mushaf/ui/prayer_screen.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/ask.dart';
import 'package:smart_mushaf/services/majlis_cloud.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/services/lesson_cloud.dart';
import 'package:smart_mushaf/ui/ask.dart';
import 'package:smart_mushaf/ui/majlis.dart' show askSure;
import 'package:smart_mushaf/ui/mukhtasar_audio.dart';
import 'package:smart_mushaf/ui/reciter_sheet.dart';
import 'package:smart_mushaf/ui/majlis_book.dart';
import 'package:smart_mushaf/ui/promo_dev.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/site_gate.dart';
import 'package:smart_mushaf/ui/listen_way.dart';
import 'package:smart_mushaf/ui/library.dart';
import 'package:smart_mushaf/services/durar_store.dart';
import 'package:smart_mushaf/ui/search.dart';
import 'package:smart_mushaf/ui/qibla.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/services/umrah_pts.dart';
import 'package:smart_mushaf/ui/majlis_family.dart';
import 'package:smart_mushaf/ui/majlis_intro.dart';
import 'package:smart_mushaf/ui/majlis_lesson.dart';
import 'package:smart_mushaf/ui/majlis_live.dart';
import 'package:smart_mushaf/ui/stats.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/weekly_goals.dart';

/// Draws the booking sheet (the circle, and a time alone) and the sheikh's bookings page, with example
/// bookings, to be looked at before they go out.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('booking at a sheikh', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      try {
        await _font('Scheherazade', ['assets/fonts/Scheherazade-Regular.ttf']);
      } catch (_) {}
      try {
        final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
        for (final p in cfg['packages'] as List) {
          if ((p as Map)['name'] == 'cupertino_icons') {
            final root = Uri.parse(p['rootUri'] as String).toFilePath();
            await _font('packages/cupertino_icons/CupertinoIcons', ['$root/assets/CupertinoIcons.ttf']);
          }
        }
      } catch (_) {}
    });
    await t.runAsync(() async {
      await QuranData.I.load();
      await MushafLayout.I.load();
      try {
        await MushafLayout.I.ensureFont(1);
      } catch (_) {}
    });
    final key = GlobalKey();
    Future<void> open(Widget page, {bool dark = false}) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark),
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
    }

    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    final now = DateTime(2026, 12, 23, 11).millisecondsSinceEpoch;
    const s = Sheikh('demoBook', {
      'name': 'الشيخ ياسر السدي',
      'branch': 0,
      'cap': 30,
      'used': 0,
      'solo': true,
      'trial': 3,
      'slots': ['السبت 8:00 مساءً', 'الأحد 6:30 صباحًا', 'الثلاثاء 9:00 مساءً', 'الخميس بعد الفجر'],
      'times': ['السبت والاثنين والأربعاء بعد العشاء', 'الجمعة بعد الفجر'],
    });
    MajlisCloud.demoTaken = ({MajlisCloud.slotKey('الأحد 6:30 صباحًا')}, 12);
    MajlisCloud.demoBookings = [
      Booking('u1', {'name': 'عبد الله بن سالم', 'kind': 's', 'slot': 'السبت 8:00 مساءً', 'key': 's_1', 'via': 'stripe', 'amt': 1499, 'at': now, 'state': 'wait'}),
      Booking('u2', {'name': 'محمد', 'kind': 'g', 'key': 'g_u2', 'via': 'stripe', 'amt': 600, 'at': now, 'state': 'wait'}),
      Booking('u3', {'name': 'أنس', 'kind': 'g', 'key': 'g_u3', 'via': 'invite', 'at': now, 'startAt': now, 'state': 'on'}),
      Booking('u4', {'name': 'يوسف', 'kind': 's', 'slot': 'الثلاثاء 9:00 مساءً', 'key': 's_2', 'via': 'stripe', 'amt': 1499, 'at': now, 'startAt': now, 'state': 'on'}),
    ];
    Widget sheet() => Scaffold(
          backgroundColor: Colors.black45,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              clipBehavior: Clip.antiAlias,
              child: bookSheetOf(s, free: true),
            ),
          ),
        );
    for (final dark in [false, true]) {
      final tag = dark ? '_dark' : '';
      await open(sheet(), dark: dark);
      await save('bk_sheet_group$tag');
      try {
        await t.tap(find.text('فردي').first);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('السبت 8:00 مساءً').first);
        await t.pump(const Duration(milliseconds: 400));
      } catch (e) {
        debugPrint('PEEK tap: $e');
      }
      await save('bk_sheet_solo$tag');
      await open(const BookingsScreen(s), dark: dark);
      await save('bk_list$tag');
    }

    await open(Scaffold(
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  SubCard(s: s, b: MajlisCloud.demoBookings[3]),
                  const SizedBox(height: 14),
                  SubCard(s: s, b: Booking('u9', {'name': 'خالد', 'kind': 'g', 'via': 'trial', 'days': 3, 'at': now, 'state': 'wait'})),
                ])))));
    await save('ls_card');
    await open(Scaffold(body: SafeArea(child: MajlisIntro(onDone: () {}))));
    await save('ls_intro');
    await open(Scaffold(body: Align(alignment: Alignment.center, child: FileRings([Lesson('a', {'level': 3, 'kind': 'here'}), Lesson('d', {'level': 4}), Lesson('e', {'level': 2}), Lesson('f', {'level': 1}), Lesson('b', {'level': 4}), Lesson('c', {'kind': 'away'})]))));
    await save('ls_rings');
    await open(Scaffold(
        body: RoomFeed(
            all: Stream.value([
              RoomEvent(uid: 'a', name: 'يوسف', kind: 'in', at: now),
              RoomEvent(uid: 'b', name: 'أنس', kind: 'in', at: now + 60000),
              RoomEvent(uid: 'a', name: 'يوسف', kind: 'msg', text: 'السلام عليكم ورحمة الله', at: now + 90000),
              RoomEvent(uid: 'b', name: 'أنس', kind: 'out', at: now + 120000),
            ]),
            mine: Stream.value([RoomEvent(uid: 'a', name: 'يوسف', kind: 'leave', text: 'عندي موعد', toSheikh: true, at: now + 100000)]))));
    await save('ls_feed');
    const t0 = Track(pos: 0), tb = Track(pos: 1207, amt: 2, dir: -1);
    expect((t0.page, t0.half, t0.next!.page, t0.next!.half), (1, 1, 1, 2));
    expect((tb.page, tb.lastPage, tb.half, tb.next!.page), (604, 604, 0, 603));
    expect(const Track(pos: 1207).next, null);
    expect((trackAyahs(t0), trackAyahs(t0.next!)), ((0, 3), (4, 6)));
    await open(Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: ListView(children: [TrackCard(s: s, b: Booking('u4', {'track': const Track(kind: 1, pos: 1054, amt: 1).map}), sheikh: true)]))));
    await save('ls_track');
    expect((juzDone(const Track()), juzDone(const Track(pos: 1206, amt: 2)), juzDone(const Track(pos: 1207, dir: -1))), (0, 30, 0));
    await open(Scaffold(body: WordsList([{'uid': 'a', 'name': 'الشيخ ياسر', 'x': 'أحسن اليوم، وليراجع صفحة 12', 'at': now}, {'uid': '', 'name': '', 'x': 'السلام عليكم، كيف ابني؟', 'at': now}])));
    await save('ls_words');
    MajlisCloud.demoBookings = [...MajlisCloud.demoBookings, Booking('u5', {'name': 'سعد', 'kind': 'g', 'key': 'g_u5', 'via': 'invite', 'at': now, 'state': 'wait'})];
    await open(BookingsScreen(Sheikh('demoBook', {...s.d, 'min': 20, 'meet': 'الخميس 8:00 مساءً'})));
    await save('ls_circle');
    expect(find.text('ابدأ الحلقة مع الجميع'), findsOneWidget);
    expect((s.min, Sheikh('x', {...s.d, 'min': 99}).min), (0, 30));
    await open(const CorrectScreen(s: s, uid: 'u4', name: 'يوسف'));
    await save('ls_correct');
    await open(Scaffold(
        body: LessonScreen(Lesson('x', {
      'at': now, 'level': 2, 'rep': 5, 'note': 'أحسنت، وانتبه للوقف.', 'next': 'صفحة 2',
      'pages': {'1': [{'g': 5, 'k': '4:0', 'w': 'ٱهْدِنَا', 't': 'مخرج الحرف', 'n': 'الهاء من أقصى الحلق'}, {'g': 2, 'k': '', 'w': '', 't': 'وقف خاطئ'}]},
    }))));
    await save('ls_lesson');
    expect(slotTime('السبت 8:00 مساءً'), (6, 1200));
    expect(slotTime('الأحد ٦:٣٠ صباحًا'), (7, 390));
    expect(slotTime('الخميس بعد الفجر'), null);
    await open(const Scaffold(body: SafeArea(child: WeeklyGoalsCard())));
    await save('wg_empty');
    AppSettings.I.weekGoals = '[{"s":18,"d":5,"m":540,"x":0},{"s":67,"d":${DateTime.now().weekday},"m":1260,"x":0}]';
    await open(const Scaffold(body: SafeArea(child: WeeklyGoalsCard())));
    await save('wg_list');

    // the sheet of a marked word in the recitation test: how it is written, and what was heard
    try {
      await t.runAsync(() => _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']));
    } catch (e) {
      debugPrint('PEEK font: $e');
    }
    for (final dark in [false, true]) {
      await open(
          Scaffold(
            backgroundColor: Colors.black45,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Material(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                clipBehavior: Clip.antiAlias,
                child: SafeArea(top: false, child: MistakeBody(title: 'كلمة لم تُقرأ كما هي', right: 'ٱلْمُسْتَقِيمَ', heard: 'المستقيم الذين', onClose: () {})),
              ),
            ),
          ),
          dark: dark);
      await save('bk_mistake${dark ? '_dark' : ''}');
    }

    // the statistics page with a month of example days: reading and the remembrances have days, and
    // reciting has none, so its inviting word is seen; then the three small numbers of «تصفح»
    {
      final st = UserStore.I;
      final today = DateTime.now();
      const pages = [4, 6, 0, 8, 5, 12, 7, 3, 0, 9, 10, 6, 2, 11, 5, 0, 7, 8, 4, 6, 9, 3, 12, 5, 7, 0, 6, 8, 10, 2];
      for (var i = 0; i < pages.length; i++) {
        final k = UserStore.dayKey(DateTime(today.year, today.month, today.day - i));
        if (pages[i] > 0) st.dayPages[k] = pages[i];
        if (i % 3 != 1) st.dayDhikr[k] = 30 + pages[i] * 9;
      }
      expect(statCount(0, 1), 'صفحة واحدة');
      expect(statCount(0, 2), 'صفحتان');
      expect(statCount(0, 5), '5 صفحات');
      expect(statCount(0, 23), '23 صفحةً');
      expect(statCount(2, 1), 'ذكر واحد');
      expect(daysCount(2), 'يومان');
      await open(const StatsScreen(kind: 0));
      await save('st_read');
      await t.drag(find.byType(ListView).first, const Offset(0, -560));
      await t.pump(const Duration(milliseconds: 600));
      await save('st_read_2');
      await open(const StatsScreen(kind: 1));
      await save('st_tasmee');
      await open(const StatsScreen(kind: 2), dark: true);
      await save('st_adhkar_dark');
    }

    // «اسأل تبيان»: the way in on «تصفح», and a talk with an answer that names an ayah
    {
      final a = AskStore.I;
      await t.runAsync(() => a.load());
      await open(const Scaffold(body: SafeArea(child: AskCard())));
      await save('ask_card');
      a.clear();
      a.setName('');
      a.welcome();
      await open(const AskScreen());
      await save('ask_empty');
      a.setName('أحمد');
      a.msgs
        ..clear()
        ..addAll([
          const AskMsg(false, 'السلام عليكم ورحمة الله يا أحمد.\nبماذا أعينك اليوم؟', 1, own: true),
          const AskMsg(true, 'أين أجد معنى كلمة في المصحف؟', 2),
          const AskMsg(false, 'اضغط على الكلمة **مرتين** في صفحة المصحف، فتظهر بطاقة «غريب القرآن» بمعناها.\n\n- للتفسير كاملًا: اضغط على الآية ضغطة مطوّلة.\n- ومن أعظم الآيات [[2:255]] فجرّب عليها.', 3),
        ]);
      expect(a.guideFor('كيف أبدأ ختمة؟').isNotEmpty, isTrue);
      // what the app answers by itself, at once
      {
        final keep = a.msgs.toList();
        final was = a.name;
        for (final (q, has) in const [
          ('بارك الله فيك', 'وفيك بارك الله'), ('ما اسمك', 'مساعد تبيان'), ('من طورك', 'الأثري'), ('كيف أبدأ ختمة؟', 'ختمة'), ('كم آيات سورة الكهف؟', '110'), ('السلام عليكم', 'وعليكم السلام'), ('كيف حالك', 'الحمد لله'),
        ]) {
          a.setName('');
          a.msgs.clear();
          a.welcome();
          await t.runAsync(() => a.send(q));
          if (!a.msgs.last.text.contains(has) || a.name.isNotEmpty) debugPrint('PEEK quick: $q => ${a.msgs.last.text} (${a.name})');
        }
        a.msgs.clear();
        a.welcome();
        a.setName(was);
        a.msgs
          ..clear()
          ..addAll(keep);
      }
      expect(a.ayahIn('ما معنى آية الكرسي'), QuranData.I.gOf(2, 255));
      expect(a.ayahIn('تفسير البقرة 7'), QuranData.I.gOf(2, 7));
      // «لم أفهم، أرني»: the words of a question choose the picture of its page, with no assistant
      expect(a.shotFor('كيف أسمّع حفظي؟')?.$1, 'tasmee');
      expect(a.shotFor('كيف أغيّر القارئ؟')?.$1, 'listen');
      expect(a.shotFor('ما حكم كذا؟'), isNull);
      // the picture is offered only where he asks the way to something in the app
      expect(AskStore.asksWay('كيف أفتح التفسير؟'), true);
      expect(AskStore.asksWay('أين أجد الأذكار'), true);
      expect(AskStore.asksWay('ما معنى يتخافتون'), false);
      expect(AskStore.asksWay('الله يحفظك'), false);
      expect(AskStore.asksWay('لماذا'), false);
      await open(const AskScreen());
      await save('ask_talk');
      await open(const AskScreen(), dark: true);
      await save('ask_talk_dark');
      // a question on an ayah: the ayah over it, and the book's own words under it
      try {
        final g = QuranData.I.gOf(2, 19);
        final keep = a.msgs.toList();
        a.msgs
          ..clear()
          ..addAll([
            AskMsg(true, 'ما معنى هذه الآية؟', 2, g: g),
            const AskMsg(false, 'أهلًا بك.\nمعنى الآية [[2:19]] من «التفسير الميسر»:\n\n(هنا نص التفسير كما هو في الكتاب، بلا زيادة ولا نقص.)\n\nهل تريد تفسيرها من كتاب آخر، كابن كثير أو الطبري؟', 3),
          ]);
        a.talks.add(AskTalk('t9', 1, [const AskMsg(true, 'كيف أبدأ ختمة؟', 1)], false, '', true));
        await open(const AskScreen());
        await save('ask_ayah');
        await open(Scaffold(body: SingleChildScrollView(child: AskPaper(ask: a.msgs[0], answer: a.msgs[1]))));
        await save('ask_paper');
        await open(Scaffold(body: Stack(children: [AskNotice(text: 'معنى الآية البقرة: 19 من «التفسير الميسر»: هنا بداية الجواب، ثم يُقطع الكلام ليضغط عليها فيرى بقيته كاملة في محادثتها', onOpen: () {}, onClose: () {})])));
        await save('ask_notice');
        await t.pump(const Duration(seconds: 8));
        await t.pump(const Duration(seconds: 1));
        a.talks.removeWhere((x) => x.id == 't9');
        a.msgs
          ..clear()
          ..addAll(keep);
      } catch (e) {
        debugPrint('PEEK ask ayah: $e');
      }
      // «محادثاتي»: his talks kept on the phone, opened from the head of the page
      a.talks.add(AskTalk('t2', 1, [const AskMsg(true, 'كيف أبدأ ختمة؟', 1)]));
      a.talks.add(AskTalk('t3', 2, [const AskMsg(true, 'ما معنى آية الكرسي؟', 2)], true));
      expect(a.past.length, 3);
      expect(a.pinned.length, 1);
      await open(const AskScreen());
      try {
        await t.tap(find.byTooltip('محادثاتي'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('ask_list');
      } catch (e) {
        debugPrint('PEEK ask list: $e');
      }
      a.talks.removeWhere((x) => x.id == 't2' || x.id == 't3');
      a.newTalk();
      expect(a.msgs.isEmpty, isTrue);
      expect(a.past.length, 1);
      a.removeTalk(a.past.first.id);
      expect(a.past.isEmpty, isTrue);
      await open(const PromoDevScreen());
      await save('promo_dev');
      // the Umrah contest behind the developer's card, and the dial of the qibla with its marks
      PromoStore.I
        ..on = true
        ..umrah = true
        ..title = 'عمرة لمن ينشر التطبيق'
        ..text = 'انشر «تبيان القرآن» برابطك، وسجّل اسمك، لعلك تكون ضيف الرحمن.'
        ..terms = 'الجائزة: عمرة واحدة.\nآخر يوم: 30 رمضان.\nيُختار الفائز ممن سجّلوا ونشروا.';
      PromoStore.I.ends = DateTime.now().add(const Duration(days: 20)).toIso8601String().substring(0, 10);
      await t.runAsync(() async {
        final sp = await SharedPreferences.getInstance();
        await sp.setString('umrahName', 'أحمد الزوكري');
        await sp.setString('refCode', 'k7m2x9qa');
      });
      UmrahPeople.peekCount = (120, 40);
      UmrahPeople.peekAll = 1240;
      UmrahPts.peek = 1300;
      PromoStore.I.drawAt = '2027-01-15 21:00';
      UmrahPeople.peek = const [('عبد الله الحاشدي', 'اليمن'), ('محمد العتيبي', 'السعودية'), ('يوسف بن علي', 'المغرب'), ('أنس الخطيب', 'مصر'), ('سالم الكثيري', 'عُمان'), ('خالد المطيري', 'الكويت'), ('إبراهيم بن صالح', 'تونس'), ('عمر الشهري', 'السعودية')];
      await open(const UmrahScreen());
      await t.runAsync(() => precacheImage(const AssetImage('assets/images/kaaba.webp'), t.element(find.byType(UmrahScreen))));
      await t.runAsync(() => precacheImage(const AssetImage('assets/images/kiswah.webp'), t.element(find.byType(UmrahScreen))));
      await t.pump(const Duration(seconds: 3));
      await save('umrah');
      try {
        await t.drag(find.byType(ListView).first, const Offset(0, -470));
        await t.pump(const Duration(milliseconds: 900));
        await save('umrah2');
        await t.drag(find.byType(ListView).first, const Offset(0, -520));
        await t.pump(const Duration(milliseconds: 900));
        await save('umrah3');
        await t.tap(find.text('الجوائز').first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 1200));
        await save('umrah4');
        await t.tap(find.text('المشاركون').first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 1200));
        await save('umrah5');
      } catch (e) {
        debugPrint('PEEK umrah2: $e');
      }
      // the contest's own conditions and days, as they stand until he writes his own
      final keptTerms = PromoStore.I.terms, keptEnds = PromoStore.I.ends, keptAt = PromoStore.I.drawAt;
      try {
        PromoStore.I
          ..terms = ''
          ..ends = kUmrahEnds
          ..drawAt = kUmrahDrawAt;
        await open(const UmrahScreen());
        await t.pump(const Duration(seconds: 2));
        await t.drag(find.byType(ListView).first, const Offset(0, -470));
        await t.pump(const Duration(milliseconds: 900));
        await t.tap(find.text('الجوائز').first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 1200));
        await t.drag(find.byType(ListView).first, const Offset(0, -2500));
        await t.pump(const Duration(milliseconds: 1200));
        await save('umrah_terms');
      } catch (e) {
        debugPrint('PEEK umrah terms: $e');
      }
      PromoStore.I
        ..terms = keptTerms
        ..ends = keptEnds
        ..drawAt = keptAt;
      await open(const UmrahScreen(), dark: true);
      await t.pump(const Duration(seconds: 2));
      await save('umrah_dark');
      // the developer's numbers of the contest
      UmrahPeople.peekStats = const UmrahStats(all: 1240, today: 86, week: 410, inDraw: 37, opens: 5230, joins: 1890, sharers: 312, unopened: 540, zero: 190, median: 1300, gate: 25, steps: [742, 268, 131, 62, 37], lands: [('اليمن', 402), ('السعودية', 288), ('مصر', 171), ('', 120), ('الجزائر', 96), ('المغرب', 74)]);
      await open(const UmrahStatsScreen());
      await t.pump(const Duration(milliseconds: 600));
      await save('umrah_stats');
      await open(const UmrahStatsScreen(), dark: true);
      await t.pump(const Duration(milliseconds: 600));
      await save('umrah_stats_dark');
      UmrahPeople.peekStats = null;
      // the winners told, his own name among them; then one who has not registered: the form, the lands, who invited him
      try {
        PromoStore.I
          ..winners = 'عمرة كاملة: أحمد الزوكري (اليمن)\nتأشيرة عمرة: محمد العتيبي (السعودية)\n100 دولار: يوسف بن علي (المغرب)\n100 دولار: أنس الخطيب (مصر)'
          ..drawAt = '2026-01-15 21:00';
        await open(const UmrahScreen());
        await t.pump(const Duration(seconds: 2));
        await t.drag(find.byType(ListView).first, const Offset(0, -520));
        await t.pump(const Duration(milliseconds: 900));
        await t.tap(find.text('الجوائز').first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 1200));
        await t.drag(find.byType(ListView).first, const Offset(0, -330));
        await t.pump(const Duration(milliseconds: 900));
        await save('umrah_win');
        PromoStore.I
          ..winners = ''
          ..drawAt = '2027-01-15 21:00';
        await t.runAsync(() async => (await SharedPreferences.getInstance()).remove('umrahName'));
        await open(const UmrahScreen());
        await t.pump(const Duration(seconds: 2));
        await t.drag(find.byType(ListView).first, const Offset(0, -640));
        await t.pump(const Duration(milliseconds: 900));
        await save('umrah_form');
        await t.tap(find.text('اختر بلدك إن شئت').first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 800));
        await save('umrah_land');
        await t.tapAt(const Offset(8, 40));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        UmrahPeople.peekBy = true;
        await open(const UmrahScreen());
        await t.pump(const Duration(seconds: 2));
        await save('umrah_by');
        UmrahPeople.peekBy = false;
        await t.tapAt(const Offset(8, 40));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      } catch (e) {
        debugPrint('PEEK umrah more: $e');
      }
      UmrahPeople.peekBy = false;
      await t.runAsync(() async => (await SharedPreferences.getInstance()).setString('umrahName', 'أحمد الزوكري'));
      UmrahPeople.peek = null;
      await open(Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(16), child: PromoFace(title: PromoStore.I.title, text: PromoStore.I.text, button: 'شارك الآن', kaaba: true, note: 'بقي 20 يومًا')))));
      await save('umrah_card');
      // the bar with the place of the prizes, and the card that shuts the website
      await open(Scaffold(body: Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.all(14), child: SizedBox(height: 74, child: NavPill(selected: kTabBrowse, onTap: (_) {}, onSearch: () {}))))));
      await t.pump(const Duration(milliseconds: 400));
      await save('bar');
      SiteGate.peek = true;
      await open(const SiteGate(child: Scaffold(body: Center(child: Text('تبيان القرآن')))));
      await t.runAsync(() => precacheImage(const AssetImage('assets/images/logo.png'), t.element(find.byType(SiteGate))));
      await t.pump(const Duration(milliseconds: 400));
      await save('site_gate');
      SiteGate.peek = false;
      PromoStore.I
        ..on = false
        ..umrah = false;
      try {
        await t.runAsync(() => DurarStore.I.load());
        await open(const Scaffold(body: SafeArea(child: LibraryHeadPeek())));
        await save('lib_head');
        await open(const Scaffold(body: SafeArea(child: LibraryHeadPeek())), dark: true);
        await save('lib_head_dark');
      } catch (e) {
        debugPrint('PEEK lib head: $e');
      }
      // the line round the player while the sound is waited for, and the two ways of listening
      try {
        Widget row(double? got, bool dark) => Padding(
              padding: const EdgeInsets.all(16),
              child: WaitRim(on: true, got: got, radius: 26, dark: dark, foot: dark, child: Glass(dark: dark, radius: 26, child: const SizedBox(height: 52, width: double.infinity))),
            );
        await open(Scaffold(body: SafeArea(child: Column(children: [row(null, false), row(0.62, false), const Padding(padding: EdgeInsets.all(20), child: KiswahCard(width: 330, name: 'أحمد الزوكري', code: 'K7M2X9QA'))]))));
        await t.pump(const Duration(milliseconds: 900));
        await save('wait_rim');
        await open(Scaffold(body: SafeArea(child: Column(children: [row(null, true), row(null, false)]))));
        await save('wait_once');
        await t.pump(const Duration(milliseconds: 700));
        await save('wait_after');
        await open(Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showListenWays(c, title: 'الشيخ يحيى الحجوري', sub: 'سورة البقرة', keepNote: 'تُنزَّل السورة ثم تبدأ وحدها', onNet: () {}, onKeep: () {}), child: const Text('x'))))));
        await t.tap(find.text('x'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('listen_ways');
        // the new window of the two ways, rising from the foot, and the line that fills as the surah comes
        Widget line(double? got, bool dark) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Glass(
                  dark: dark,
                  radius: 26,
                  child: SizedBox(
                      height: 52,
                      child: Stack(children: [
                        Center(child: Text(got == null ? 'جارٍ التحميل من الإنترنت…' : 'جارٍ التنزيل… ${(got * 100).round()}%', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                        Positioned(left: 24, right: 24, bottom: 3, child: LoadLine(ink: Colors.black, dark: dark, peek: got)),
                      ]))),
            );
        await open(Scaffold(
            body: Builder(
                builder: (c) => SafeArea(
                        child: Column(children: [
                      line(0.43, false),
                      line(null, false),
                      TextButton(onPressed: () => pickListenWay(c, 'ماهر المعيقلي • سورة الكهف', way: 1), child: const Text('y')),
                    ])))));
        await t.tap(find.text('y'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('listen_window');
      } catch (e) {
        debugPrint('PEEK rim: $e');
      }
      try {
        qiblaStill = true;
        PrayerCtl.I.setPlace(42.39, -83.05, 'هامترامك');
        for (final i in const [0, 2, 3, 5]) {
          PrayerCtl.I.alert[i] = true;
        }
        PrayerCtl.I.alert[4] = false;
        AppSettings.I.setText('notifOk', '1');
        await open(const PrayerScreen());
        await save('prayer');
      } catch (e) {
        debugPrint('PEEK prayer: $e');
      }
      try {
        await t.runAsync(() => AdhkarData.I.load());
        await t.runAsync(() => FiqhBook.I.load());
        await open(DhikrScreen(cat: AdhkarData.I.cats[0]));
        await save('dhikr');
        await open(DhikrScreen(cat: AdhkarData.I.cats.firstWhere((c) => c.items.length == 1)));
        await save('dhikr_one');
      } catch (e) {
        debugPrint('PEEK dhikr: $e');
      }
      try {
        AppSettings.I.showPageFrame = true;
        await open(Scaffold(body: SafeArea(child: MushafPage(page: 1, expand: true, onLongPress: (_) {}))));
        await save('paper');
        AppSettings.I.showPageFrame = false;
      } catch (e) {
        debugPrint('PEEK paper: $e');
      }
      try {
        final d = arenaDay();
        ReadersSum.peek = const ReadersSum(all: 3820, today: 412, known: 96, yesterday: 388, days: [120, 134, 150, 148, 190, 210, 260, 240, 295, 310, 342, 360, 388, 412], now: [2310, 1845, 128], before: [2205, 1760, 119]);
        ReadersSum.peekList = [
          for (final (i, n) in const ['أحمد', '', 'أم سلمة', '', '', 'خالد', ''].indexed)
            ReaderUse(id: 'abcdefghij012345678$i', uid: n.isEmpty ? '' : 'u$i', name: n, os: 'ios', phone: 'iPhone16,2 • iOS 26.1', ver: '2026.12.46', first: d - 20 + i, last: d, at: DateTime.now().millisecondsSinceEpoch - i * 5400000, days: 14 - i, read: 640 - i * 71, listen: 312 - i * 28, recite: 22 - i, lately: {for (var k = 0; k < 14; k++) d - k: [30 + (k * 7) % 40, 12 + (k * 5) % 25, 1]}),
        ];
        await open(const ReadersScreen());
        await save('readers');
        await t.tap(find.text('أحمد'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('readers_one');
      } catch (e) {
        debugPrint('PEEK readers: $e');
      }
      await open(const Scaffold(body: Center(child: SprigMark(size: 260))));
      await save('sprig');
      await open(const Scaffold(body: Column(mainAxisAlignment: MainAxisAlignment.center, children: [KaabaGlyph(size: 150, color: Color(0xFF1F1B14)), SizedBox(height: 40), KaabaGlyph(size: 28, color: Color(0xFF82602E))])));
      await save('kaaba_mark');
      await open(const Scaffold(body: QiblaPeek()));
      await save('qibla_dial');
      // the search: the assistant's row, the ayah named outright, the surahs and the ayahs
      try {
        await open(const SearchScreen());
        await t.enterText(find.byType(TextField).first, 'الكهف');
        await t.pump(const Duration(milliseconds: 450));
        await t.pump(const Duration(milliseconds: 300));
        await save('search');
      } catch (e) {
        debugPrint('PEEK search: $e');
      }
      // the app's own window of glass, in place of the old one, wherever a question is asked
      try {
        await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => askSure(c, 'حذف هذه المحادثة؟', body: 'تُمحى من هاتفك ولا تعود.', ok: 'احذف'), child: const Text('اسأل'))))));
        await t.tap(find.text('اسأل'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('glass_dialog');
      } catch (e) {
        debugPrint('PEEK glass dialog: $e');
      }
      // «اختيار التلاوة»: on the app's glass, in its own colours
      try {
        await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => showReciterSheet(c, page: 3), child: const Text('التلاوة'))))));
        await t.tap(find.text('التلاوة'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        await save('reciter_sheet');
        // «المزيد» of the other languages opens what is folded under it
        if (find.text('المزيد').evaluate().isNotEmpty) {
          await t.tap(find.text('المزيد').last, warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 400));
          await save('reciter_sheet_more');
        }
        await open(const SizedBox.shrink());
        // what the sheet asked the network for, and gave a time to, is let run out
        await t.pump(const Duration(minutes: 20));
      } catch (e) {
        debugPrint('PEEK reciter sheet: $e');
      }
      // the recorded tafsir, as a reciter's page stands
      try {
        await open(const MukhtasarAudioScreen());
        await save('page_mukhtasar');
      } catch (e) {
        debugPrint('PEEK mukhtasar: $e');
      }
    }

    t.takeException();
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
