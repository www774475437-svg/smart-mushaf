import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/cloud.dart';
import 'package:smart_mushaf/services/durar_store.dart';
import 'package:smart_mushaf/services/promo.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/arena.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/durar.dart';
import 'package:smart_mushaf/ui/durar_how.dart';
import 'package:smart_mushaf/ui/harvest.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/promo_strip.dart';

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
        body: ListView(padding: const EdgeInsets.only(top: 60), children: [for (var k = 0; k < 7; k++) PromoStrip(onTab: (_) {}, still: k)]),
      );
    }, high: 1300);
    await snap('strip_cards');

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

    await show(() => const ArenaScreen(), high: 1900);
    await snap('strip_arena');

    await show(() => const StripDevScreen());
    await snap('strip_dev');
    await show(() => StripAdScreen(ad: PromoStore.I.ads.first), high: 1250);
    await snap('strip_ad');

    await show(() => const DurarHowScreen());
    await snap('strip_how');
    Cloud.peekTop = null;
  });
}
