import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/readers.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/services/use_time.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';
import 'package:smart_mushaf/ui/readers_dev.dart';

/// The page brought closer, with its headings and without them, in page turning and in the long scroll; and
/// «القرّاء» looked at day by day.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('closer pages, and the readers by day', (t) async {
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
      for (final p in [70, 71]) {
        await MushafLayout.I.ensureFont(p);
      }
    });
    final st = AppSettings.I;
    final key = GlobalKey();
    Future<void> snap(String name) async {
      for (var i = 0; i < 3; i++) {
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

    Future<void> show(Widget Function() make) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ListenableBuilder(
          listenable: st,
          builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: make())),
        ),
      ));
      await t.runAsync(() async {
        for (final n in ['frame/left', 'frame/mid', 'frame/crown', 'frame/right']) {
          await precacheImage(AssetImage('assets/images/$n.png'), key.currentContext!);
        }
      });
    }

    // ---- the closer page ----
    expect(st.zoomBare, isTrue);
    expect(st.bareNow, isTrue);
    st.setNum('zoom', 114);
    Widget leaf() => Material(child: MushafLinesPage(key: const ValueKey('leaf'), page: 70, headLink: true, onLongPress: (_) {}));
    await show(leaf);
    expect(find.text('آل عمران'), findsNothing, reason: 'the headings are hidden on a closer page');
    await snap('zoom_leaf_bare');
    // the page scrolls whole, under the head of the screen
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -420));
    await snap('zoom_leaf_bare_down');
    st.headsOpen = true;
    st.poke();
    await t.pump();
    expect(find.text('آل عمران'), findsOneWidget, reason: 'the button brings the headings back');
    await snap('zoom_leaf_heads');
    st.headsOpen = false;
    // the automatic turning keeps its page as it was
    st.autoRun = true;
    expect(st.bareNow, isFalse);
    st.autoRun = false;
    // turned off in the options: the headings stay
    st.setNum('zoomBare', 0);
    await t.pump();
    expect(find.text('آل عمران'), findsOneWidget);
    st.setNum('zoomBare', 1);
    // the long scroll: the pages follow one another as one text
    Widget strip() => Material(
          child: ListView(children: [
            for (final p in [70, 71]) MushafLinesPage(key: ValueKey('s$p'), page: p, headLink: true, compact: true, onLongPress: (_) {}),
          ]),
        );
    await show(strip);
    await snap('zoom_strip_bare');
    st.headsOpen = true;
    st.poke();
    await snap('zoom_strip_heads');
    st.headsOpen = false;
    // not closer: the page is as it always was
    st.setNum('zoom', 100);
    await show(leaf);
    expect(find.text('آل عمران'), findsOneWidget);
    await snap('zoom_leaf_plain');

    // ---- the readers, day by day ----
    final d = arenaDay();
    ReadersSum.peek = const ReadersSum(all: 898, today: 64, known: 5, yesterday: 748, days: [0, 0, 0, 0, 0, 4, 1, 2, 4, 20, 47, 139, 748, 64], now: [328, 199, 10], before: [3954, 2371, 671], ios: 7, android: 891, gone7: 12, gone30: 0);
    ReadersSum.peekList = [
      for (final (i, n) in const ['أحمد', '', 'أم سلمة', '', '', 'خالد', ''].indexed)
        ReaderUse(id: 'abcdefghij012345678$i', uid: n.isEmpty ? '' : 'u$i', name: n, os: 'android', phone: 'SM-A055F', ver: '2026.12.80', first: d - 6 + i % 3, last: d - i % 2, at: DateTime.now().millisecondsSinceEpoch - i * 5400000, days: 5 - i % 3, read: 640 - i * 71, listen: 312 - i * 28, recite: 22 - i, lately: {for (var k = i % 2; k < 5; k++) d - k: [30 + (k * 7 + i * 3) % 40, 12 + (k * 5) % 25, 1 + i % 2]}),
    ];
    DayUse.peek = {
      d - 1: DayUse(count: 748, fresh: 611, left: 520, read: 3954, listen: 2371, recite: 671, at: d),
      d - 2: DayUse(count: 139, fresh: 92, left: 31, read: 820, listen: 410, recite: 96, at: d),
      d - 20: DayUse(count: 3, fresh: 1, left: 0, read: 44, listen: 12, recite: 2, at: d - 8),
    };
    t.view.padding = FakeViewPadding.zero;
    await show(() => const ReadersScreen());
    await snap('day_today');
    expect(find.text('اليوم'), findsWidgets);
    await t.tap(find.byTooltip('اليوم السابق'));
    await snap('day_yesterday');
    expect(find.text('أمس'), findsWidgets);
    expect(find.text('748'), findsWidgets);
    expect(find.text('611'), findsOneWidget);
    await t.tap(find.byTooltip('اليوم السابق'));
    await snap('day_before');
    expect(find.text('قبل يومين'), findsOneWidget);
    // forward again, and back to today: the page is as it opened
    await t.tap(find.byTooltip('اليوم التالي'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byTooltip('اليوم التالي'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('استعملوه اليوم'), findsOneWidget);
    // a touch on a bar goes to its day
    await t.tap(find.text('139'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('قبل يومين'), findsOneWidget);
    // the calendar, and a day older than the server can tell: its kept numbers alone
    await t.tap(find.byIcon(Sf.calendar_month_rounded));
    await snap('day_calendar');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
