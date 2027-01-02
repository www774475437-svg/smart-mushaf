import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/kids.dart' show kKidsOn;
import 'package:smart_mushaf/services/cloud.dart';
import 'package:smart_mushaf/services/durar_store.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/arena.dart';
import 'package:smart_mushaf/ui/common.dart' hide Icon;
import 'package:smart_mushaf/ui/sf.dart' as sfi show Icon;
import 'package:smart_mushaf/ui/durar.dart';
import 'package:smart_mushaf/ui/durar_how.dart';
import 'package:smart_mushaf/ui/harvest.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/promo_strip.dart';
import 'package:smart_mushaf/ui/smart_tafsir.dart';
import 'package:smart_mushaf/ui/fiqh_book.dart';
import 'package:smart_mushaf/ui/adhkar.dart';
import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/umrah_one.dart';
import 'package:smart_mushaf/services/readers.dart' show ReaderUse;

/// The strip of cards at the head of «تصفح», the page of «درر» with its head that goes up with the
/// quotes, the arena's hundred after the three, and the developer's cards.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the strip, durar and the arena', (t) async {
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
      await QuranData.I.load();
      await MushafLayout.I.load();
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await _font('Scheherazade', ['assets/fonts/Scheherazade-Regular.ttf']);
      await _font('Ruqaa', ['assets/ruqaa/ArefRuqaa-Regular.ttf', 'assets/ruqaa/ArefRuqaa-Bold.ttf']);
      for (final a in ['assets/images/kiswah.webp', 'assets/images/book.png', 'assets/kalima/title_a.png', 'assets/kalima/title_b.png']) {
        await rootBundle.load(a);
      }
    });
    final st = AppSettings.I;
    final key = GlobalKey();
    Future<void> snap(String name) async {
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
      expect(t.takeException(), isNull, reason: name);
    }

    Future<void> show(Widget Function() make, {double high = 852}) async {
      t.view.physicalSize = Size(393, high) * 3;
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: make())),
        ),
      ));
    }

    await t.runAsync(() => DurarStore.I.load());
    final q = QuranData.I;
    final g1 = q.gOf(33, 25), g2 = q.gOf(33, 11);
    final now = DateTime.now().millisecondsSinceEpoch;
    List<Durra> quotes() => [
          Durra(id: 'a1', text: '{ وَكَانَ اللَّهُ قَوِيًّا عَزِيزًا } لا يغالبه أحد إلا غُلِبَ، ولا يستنصره أحد إلا غَلَبَ، ولا يعجزه أمر أراده.', book: 'saadi', title: 'تفسير السعدي', author: 'السعدي', cite: 'سورة الأحزاب: 25', by: 'قارئ أول', page: 421, at: now - 5 * 3600000, ayah: q.clean[g1], g: g1, mine: false)
            ..likes = 3
            ..views = 27,
          Durra(id: 'a2', text: 'في ذلك الموقف العصيب اختبر إيمان المؤمنين ومحص القوم، وعرف المؤمن من المنافق.', book: 'muyassar', title: 'التفسير الميسر', author: 'نخبة من العلماء', cite: 'سورة الأحزاب: 11', by: 'قارئ ثان', page: 419, at: now - 6 * 3600000, ayah: q.clean[g2], g: g2, mine: false),
        ];
    Cloud.peekTop = [
      for (var i = 0; i < 14; i++) {'u': 'u$i', 'n': ['أثر وارتقاء', 'Amjaad Abd', 'أبو عمر', 'محمد عيد', 'ملاك', 'السيدة زينب', 'ابو عمار', 'علي احمد', 'heba', 'يسرى هندي', 'ماجد', 'أم المنذر', 'أبو مالك', 'إياد'][i], 'p': 99 - i, 'a': 1 + i % 3, 't': now + i}
    ];
    PromoStore.I.ads = [const StripAd(id: 'a9', title: 'جديد: الوضع الفضّي للمصحف', text: 'صفحة هادئة بحبر أسود وزخرفة رمادية، من خيارات القراءة.', button: 'جرّبه', note: 'جديد', art: 'bell', to: 'mushaf')];

    // «حصادك مع القرآن»: nothing for one who has hardly begun; for the others its card and its page
    final us = UserStore.I;
    expect(Harvest.now().worth, isFalse);
    for (var k = 0; k < 24; k++) {
      final d = DateTime(2026, 12, 29 - k);
      if (k == 9 || k == 17) continue;
      us.dayPages[UserStore.dayKey(d)] = 4 + (k * 7) % 19;
      if (k.isEven) us.dayStats[UserStore.dayKey(d)] = [0, 0, 2 + k % 3, 1];
      us.dayDhikr[UserStore.dayKey(d)] = 30 + k;
    }
    us.memorized.addAll([114, 113, 112, 67]);
    await t.runAsync(() => UseTime.I.start());
    UseTime.I.ls = 12 * 3600 + 900;
    final hv = Harvest.now();
    expect((hv.pages, hv.days, hv.minutes, hv.surahs, hv.run, hv.since), (us.dayPages.values.fold<int>(0, (a, b) => a + b), 22, 735, 4, 9, DateTime(2026, 12, 6)));
    expect(hv.worth, isTrue);
    expect(PromoStore.I.stripIds().indexOf('harvest'), 1);
    PromoStore.I.order = ['main', 'arena', 'durra', 'kalima', 'majlis'];
    expect(PromoStore.I.stripIds().take(2), ['main', 'harvest']);
    PromoStore.I.order = [];
    Harvest.peek = true;
    await show(() => const HarvestScreen(), high: 1100);
    await snap('harvest_page');
    await show(() => Scaffold(body: ListView(padding: const EdgeInsets.only(top: 60), children: [for (var k = 0; k < 3; k++) PromoStrip(onTab: (_) {}, still: k)])), high: 640);
    await snap('harvest_card');

    // every card of the strip, one under another
    await show(() {
      DurarStore.I.all
        ..clear()
        ..addAll(quotes());
      return Scaffold(
        body: ListView(padding: const EdgeInsets.only(top: 60), children: [for (var k = 0; k < 8; k++) PromoStrip(onTab: (_) {}, still: k)]),
      );
    }, high: 1480);
    await snap('strip_cards');
    // the names over the stand: today's; and, while nobody has come today, yesterday's, said to be so
    expect(find.text('أثر'), findsOneWidget);
    final all = Cloud.peekTop;
    Cloud.peekTop = [];
    Cloud.peekLast = [for (final n in ['السيدة زينب', 'محمد عيد', 'عبد الرحمن الطويل']) {'u': n, 'n': n, 'p': 98, 'a': 1, 't': now}];
    await show(() => Scaffold(body: ListView(padding: const EdgeInsets.only(top: 60), children: [for (var k = 0; k < 8; k++) PromoStrip(onTab: (_) {}, still: k)])), high: 1480);
    await snap('strip_yesterday');
    expect(find.text('زينب'), findsOneWidget);
    expect(find.text('عبد الرحمن'), findsOneWidget);
    expect(find.text('متقنو أمس'), findsOneWidget);
    Cloud.peekTop = all;
    Cloud.peekLast = null;

    // the dots open every card, one under another: a reader finds no switch, the developer finds one for each, the
    // hidden card and the ended announcement among them
    await show(() => Scaffold(body: ListView(padding: const EdgeInsets.only(top: 60), children: [PromoStrip(onTab: (_) {}, still: 0)])));
    await t.pump(const Duration(milliseconds: 300));
    final dots = find.byKey(const ValueKey('stripDots'));
    debugPrint('dots at ${t.getRect(dots)}');
    await t.tap(dots);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(StripAllScreen), findsOneWidget);
    expect(find.descendant(of: find.byType(StripAllScreen), matching: find.byType(Switch)), findsNothing);
    PromoStore.I.hidden = ['kalima'];
    await show(() => const StripAllScreen(dev: false), high: 1700);
    await snap('all_cards');
    expect(find.byType(Switch), findsNothing);
    expect(find.text('كلمة في صورة'), findsNothing);
    final keep = PromoStore.I.ads;
    PromoStore.I.ads = [...keep, const StripAd(id: 'a3', title: 'إعلان انتهى', text: 'مضى يومه.', button: 'افتح', ends: '2026-01-01')];
    await show(() => const StripAllScreen(dev: true), high: 3200);
    await snap('all_cards_dev');
    // the children's card is there only where their mode is
    expect(find.byType(Switch).evaluate().length, PromoStore.I.stripIds().where((x) => x != 'kids' || kKidsOn).length);
    expect(find.text('مخفية عن الناس'), findsOneWidget);
    expect(find.text('انتهى يومه'), findsOneWidget);
    // the words of a card of the app's own are the developer's to change (asked 2027-01-02): «عدّل الكلام» under every
    // card of the app's own; his words stand in place of the app's, in the strip and in the list, and what he left
    // empty keeps the app's own
    expect(find.text('عدّل الكلام'), findsWidgets);
    PromoStore.I.words = {
      'samme': {'t': 'سمّع حفظك الآن', 'b': 'هيّا'}
    };
    await show(() => const StripAllScreen(dev: true), high: 3200);
    await snap('all_cards_words');
    expect(find.text('سمّع حفظك الآن'), findsOneWidget);
    expect(find.text('هيّا'), findsOneWidget);
    expect(find.text('ابدأ التسميع، واكتشف حفظك وأخطاءك.'), findsOneWidget, reason: 'the line he left empty keeps the app own word');
    expect(find.text('كلامك'), findsOneWidget);
    await show(() => const StripAllScreen(dev: false), high: 1700);
    expect(find.text('سمّع حفظك الآن'), findsOneWidget, reason: 'the readers see his words');
    expect(find.text('عدّل الكلام'), findsNothing);
    expect(find.text('كلامك'), findsNothing);
    await show(() => const StripWordsScreen(id: 'samme', title: 'سمّع', text: 'ابدأ التسميع، واكتشف حفظك وأخطاءك.', button: 'ابدأ', note: 'بلا إنترنت', art: StripArt('samme')), high: 1100);
    await snap('card_words');
    expect(find.text('سمّع حفظك الآن'), findsNWidgets(2), reason: 'in its field and on the card under it');
    expect(find.text('أعد كلام التطبيق'), findsOneWidget);
    // another tongue keeps the app's own words
    AppSettings.I.lang = 'en';
    await show(() => const StripAllScreen(dev: false), high: 1700);
    expect(find.text('سمّع حفظك الآن'), findsNothing);
    AppSettings.I.lang = 'ar';
    PromoStore.I.words = {};
    PromoStore.I.ads = keep;
    PromoStore.I.hidden = [];

    await show(() => const Scaffold(body: DurarScreen()));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 400));
    DurarStore.I.all
      ..clear()
      ..addAll(quotes());
    DurarHow.off.value = false;
    await t.pumpWidget(const SizedBox());
    await show(() => const Scaffold(body: DurarScreen()));
    await snap('strip_durar');
    // the forum is hidden at first: a reader finds no mark of it; for the developer the mark is there, and red;
    // once shown it is as the other marks
    Finder forum() => find.byWidgetPredicate((w) => w is IconButton && w.icon is sfi.Icon && (w.icon as sfi.Icon).icon == Sf.forum_outlined);
    expect(Cloud.I.forumHidden, isTrue);
    expect(forum(), findsNothing);
    DurarScreen.peekMod = true;
    await t.pumpWidget(const SizedBox());
    await show(() => const Scaffold(body: DurarScreen()));
    await snap('durar_dev');
    expect(((t.widget<IconButton>(forum()).icon) as sfi.Icon).color, const Color(0xFFC0392B));
    Cloud.I.config = {'forumOn': true};
    DurarScreen.peekMod = false;
    await t.pumpWidget(const SizedBox());
    await show(() => const Scaffold(body: DurarScreen()));
    await snap('durar_shown');
    expect(((t.widget<IconButton>(forum()).icon) as sfi.Icon).color, isNot(const Color(0xFFC0392B)));
    Cloud.I.config = {};
    DurarScreen.peekMod = null;

    // the participants: for the developer alone, when each of them registered
    int ago(int m) => DateTime.now().millisecondsSinceEpoch - m * 60000;
    expect(UmrahPeople.joined(DateTime(2026, 12, 29, 6, 5).millisecondsSinceEpoch, now: DateTime(2026, 12, 29, 23, 10)), 'سجّل قبل 17 ساعة • 29-12-2026، 6:05 ص');
    expect(UmrahPeople.joined(DateTime(2026, 12, 26, 12, 0).millisecondsSinceEpoch, now: DateTime(2026, 12, 29, 13, 0)), 'سجّل قبل 3 أيام • 26-12-2026، 12:00 م');
    UmrahPeople.peekCount = (120, 40);
    UmrahPeople.peekAll = 681;
    UmrahPeople.peek = const [('علي احمد الصماتي', 'اليمن'), ('طيبه محمد سعيد الضبياني', 'اليمن'), ('عبد المنعم منصور', 'مصر'), ('المشارك 629', ''), ('هند', 'سوريا'), ('رغد حامد', 'الإمارات')];
    MyGuests.peek = {'عبد المنعم منصور', 'هند'};
    for (final dev in [false, true]) {
      UmrahPeople.peekWhen = dev ? {'علي احمد الصماتي': ago(1), 'طيبه محمد سعيد الضبياني': ago(12), 'عبد المنعم منصور': ago(130), 'المشارك 629': ago(17 * 60), 'هند': ago(26 * 60), 'رغد حامد': ago(5 * 1440)} : null;
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() async {
        final sp = await SharedPreferences.getInstance();
        await sp.setString('umrahName', 'أحمد');
        await sp.setString('refCode', 'k7m2x9qa');
      });
      await show(() => const UmrahScreen(), high: 1100);
      await snap('people0');
      await t.drag(find.byType(ListView).first, const Offset(0, -420));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('المشاركون').hitTestable().first);
      await t.pump(const Duration(milliseconds: 600));
      await snap(dev ? 'people_dev' : 'people');
      expect(find.textContaining('سجّل قبل'), dev ? findsWidgets : findsNothing);
      if (dev) {
        // a press on a name opens where his points came from
        final d = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 86400000;
        Entrant.peek = Entrant(
          name: 'عبد المنعم منصور',
          land: 'مصر',
          id: 'x',
          at: ago(3 * 1440),
          joins: 6,
          opens: 31,
          pts: {'p': 2380, 'a': d, 's': 4, 'w': 0, 't': d - 1, 'l': d, 'q': 0, 'x': d - 5, 'z': d - 2},
          by: 'رابطك: مجموعة الحفاظ',
          guests: [('هند', 'سوريا', ago(300), 'a'), ('المشارك 629', '', ago(1500), 'b'), ('رغد حامد', 'الإمارات', ago(4000), 'c')],
          use: const ReaderUse(id: 'u', uid: 'x', name: 'عبد المنعم منصور', days: 9, read: 320),
        );
        await t.tap(find.text('عبد المنعم منصور').hitTestable().last);
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
        expect(find.text('من أين جاءت'), findsOneWidget);
        expect(find.text('11,380'), findsOneWidget);
        await snap('entrant');
        await t.drag(find.text('من أين جاءت'), const Offset(0, -900));
        await t.pump(const Duration(milliseconds: 500));
        await snap('entrant_low');
        Entrant.peek = null;
      }
    }
    UmrahPeople.peekWhen = null;

    // the slim cards of «فقه الأدعية والأذكار», in the colours of the app
    await t.runAsync(() async {
      await AdhkarData.I.load();
      await FiqhBook.I.load();
    });
    AppSettings.I.setNum('fiqhPage', 12);
    await t.pumpWidget(const SizedBox());
    await show(() => const AdhkarScreen());
    await snap('fiqh_card');
    await show(() => const FiqhBookScreen());
    await snap('fiqh_page');
    await show(() => const SmartTafsirScreen());
    await snap('smart_tafsir_head');
    UmrahPeople.peek = null;
    MyGuests.peek = null;
    await t.pumpWidget(const SizedBox());

    await show(() => const ArenaScreen(), high: 1900);
    await snap('strip_arena');

    await show(() => const StripDevScreen());
    await snap('strip_dev');
    await show(() => StripAdScreen(ad: PromoStore.I.ads.first), high: 1250);
    await snap('strip_ad');

    await show(() => const DurarHowScreen());
    await snap('strip_how');
    Cloud.peekTop = null;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 90));
  });
}
