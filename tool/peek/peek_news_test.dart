// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/ask.dart';
import 'package:smart_mushaf/data/news.dart';
import 'package:smart_mushaf/services/majlis_store.dart' show majlisVisible;
import 'package:smart_mushaf/services/notices.dart';
import 'package:smart_mushaf/ui/majlis.dart';
import 'package:smart_mushaf/ui/notices.dart';
import 'package:smart_mushaf/ui/page_route.dart' as pr;
import 'package:smart_mushaf/ui/reciters_screen.dart';
import 'package:smart_mushaf/services/ask_do.dart';
import 'package:smart_mushaf/services/ask_ideas.dart';
import 'package:smart_mushaf/services/ask_kept.dart';
import 'package:smart_mushaf/services/ask_teach.dart';
import 'package:smart_mushaf/services/stage_export.dart';
import 'package:smart_mushaf/services/support.dart';
import 'package:smart_mushaf/ui/ask_acts.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/ask.dart';
import 'package:smart_mushaf/ui/common.dart';

/// «اسأل تبيان»: the developer's place of teaching (his number never written, what he taught answered to everyone in his
/// words), the things it does in the app (mistakes, review, a setting, the support), the ready questions that change,
/// and the answers kept pressed on the phone.
void main() {
  testWidgets('every update keeps its own notice, and the bars mark their places', (t) async {
    SharedPreferences.setMockInitialValues({'askName': 'أحمد', 'lang': 'ar'});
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
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    var n = 0;
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/news').createSync(recursive: true);
          File('peek/news/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null) fail('$e');
      }
    }

    // ---------------- the notices of the updates
    final s = Notices.I;
    final prefs = await SharedPreferences.getInstance();
    // a phone new to the app: told of nothing as new
    await s.testVersion('2027.1.19', fresh: true);
    expect(s.list.where((n) => n.kind == 'ver' || n.id.startsWith('f:')), isEmpty);
    expect(prefs.getInt('notLevel'), kNewsLevel);
    // the next update of fixes alone: its own notice, with its number, and says so
    await s.testVersion('2027.1.20');
    var vers = [for (final n in s.list) if (n.kind == 'ver') n];
    expect(vers.single.title, 'الجديد في الإصدار 2027.1.20');
    expect(vers.single.text, 'إصلاحات وتحسينات.');
    expect(vers.single.to, '');
    expect(s.unread.value, 1);

    // a phone that comes from before these notes (as the ones on Google do now): told of what was added, by name
    await prefs.clear();
    await prefs.setString('notMine', '2027.1.14');
    await prefs.setInt('notSeen', DateTime.now().millisecondsSinceEpoch - 5000);
    await s.testVersion('2027.1.20');
    vers = [for (final n in s.list) if (n.kind == 'ver') n];
    expect(vers.single.title, 'الجديد في الإصدار 2027.1.20');
    expect(vers.single.text, isNot(contains('إصلاح لمعظم الأخطاء')));
    expect(vers.single.text, contains('«المقرأة» صفحة في «سمّع»'), reason: 'the newest three by name');
    expect(vers.single.to, 'ver:2027.1.20');
    var feats = [for (final n in s.list) if (n.id.startsWith('f:')) n];
    expect(feats.length, 6, reason: 'the newest six, each with its own notice');
    expect(feats.every((n) => n.at < vers.single.at), isTrue, reason: 'they stand under the notice of their version');
    expect(s.newsIn('2027.1.20').length, kNews.length);
    expect(s.unread.value, 1, reason: 'the bell counts one for the update');
    for (final n in kNews) {
      if (n.to.startsWith('go:')) expect(AskDo.nameOf(n.to.substring(3)), isNotEmpty, reason: n.to);
    }
    // the update after it: its notice stands above, and the one before it is still there
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await s.testVersion('2027.1.21');
    vers = [for (final n in s.list) if (n.kind == 'ver') n];
    expect([for (final n in vers) n.title], ['الجديد في الإصدار 2027.1.21', 'الجديد في الإصدار 2027.1.20']);
    expect(s.list.first.id, 'ver2027.1.21', reason: 'the newest above all');
    expect(vers.first.text, 'إصلاحات وتحسينات.');
    expect([for (final n in s.list) if (n.id.startsWith('f:')) n].length, 6, reason: 'nothing told twice');
    // the same version opened again adds nothing
    await s.testVersion('2027.1.21');
    expect([for (final n in s.list) if (n.kind == 'ver') n].length, 2);
    // an older copy put back on the phone: its notice keeps its place and what it added, and the bell is not rung again
    await s.testVersion('2027.1.20');
    vers = [for (final n in s.list) if (n.kind == 'ver') n];
    expect([for (final n in vers) n.title], ['الجديد في الإصدار 2027.1.21', 'الجديد في الإصدار 2027.1.20']);
    expect(s.newsIn('2027.1.20').length, kNews.length);
    await s.testVersion('2027.1.21');
    vers = [for (final n in s.list) if (n.kind == 'ver') n];
    expect(vers.length, 2);
    // one he took away stays away, and the other stays
    s.drop(vers.last);
    expect([for (final n in s.list) if (n.kind == 'ver') n.title], ['الجديد في الإصدار 2027.1.21']);
    s.undo(vers.last);

    Notices.peek = null;
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          // as in the app: the sheets stand right to left with the page
          builder: (_, c) => Directionality(textDirection: TextDirection.rtl, child: c!),
          home: const NoticesScreen()),
    ));
    await go(900);
    expect(find.text('الجديد في الإصدار 2027.1.21'), findsOneWidget);
    expect(find.text('الجديد في الإصدار 2027.1.20'), findsOneWidget);
    await shot('notices');
    await t.tap(find.text('الجديد في الإصدار 2027.1.20'));
    await go(900);
    expect(find.text('كتب ابن القيم و«مختار الصحاح»'), findsWidgets);
    await shot('version_sheet');
    // a press on a thing goes to its place
    // the sheet is longer with every update: the line is brought into sight first
    await t.ensureVisible(find.text('القرّاء في ثلاثة تبويبات').last);
    await go(400);
    await t.tap(find.text('القرّاء في ثلاثة تبويبات').last);
    await go(1200);
    expect(find.byType(RecitersScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await go(100);

    // ---------------- «المقرأة» from the bar of «سمّع»
    majlisVisible.value = true;
    expect(hifzPlaces, kHifzPages + 1);
    final nav = GlobalKey<NavigatorState>();
    var pushes = 0, pops = 0;
    final watch = _Count(() => pushes++, () => pops++);
    void onBar(int i) {
      final n = nav.currentState!;
      if (i >= kHifzPages) return toMajlisPage(n, () => pr.MaterialPageRoute<void>(builder: (_) => const MajlisScreen()));
      hifzTab.value = i;
      n.popUntil((r) => r.isFirst);
    }

    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(false),
        navigatorKey: nav,
        navigatorObservers: [watch],
        builder: (c, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(children: [
            child!,
            Positioned(left: 70, right: 70, bottom: 40, child: HifzBar(onTap: onBar)),
          ]),
        ),
        // as the app's own first page: the sections, with «المقرأة» kept among them out of sight
        home: const Scaffold(body: IndexedStack(index: 0, children: [Center(child: Text('صفحة سمّع')), MajlisScreen()])),
      ),
    ));
    await go(600);
    pushes = 0;
    double mark() {
      final p = t.widget<AnimatedPositionedDirectional>(find.descendant(of: find.byType(HifzBar), matching: find.byType(AnimatedPositionedDirectional)));
      return p.start! / p.width!;
    }

    expect(majlisOpen.value, isFalse, reason: 'the one kept among the sections is no opened page');
    expect(majlisRoute, isNull);
    hifzTab.value = 1;
    await go(500);
    expect(mark(), closeTo(1, 0.01));
    await t.tap(find.text('المقرأة'));
    await go(700);
    expect(pushes, 1);
    expect(majlisOpen.value, isTrue);
    expect(mark(), closeTo(3, 0.01), reason: 'its place is the marked one while it is open');
    await shot('majlis_marked');
    // pressed again and again while it is open: it stays as it is, nothing closes and nothing opens
    for (var k = 0; k < 6; k++) {
      await t.tap(find.text('المقرأة').last);
      await go(120);
    }
    await go(500);
    expect(pushes, 1);
    expect(pops, 0);
    // a page opened over it gives way to it
    nav.currentState!.push(pr.MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Center(child: Text('صفحة فوقها')))));
    await go(600);
    expect(pushes, 2);
    await t.tap(find.text('المقرأة').last);
    await go(700);
    expect(pops, 1);
    expect(find.text('صفحة فوقها'), findsNothing);
    expect(majlisOpen.value, isTrue);
    // another place of the bar: it goes, and the mark with it
    await t.tap(find.text('أخطائي'));
    await go(800);
    expect(majlisOpen.value, isFalse);
    expect(majlisRoute, isNull);
    expect(mark(), closeTo(2, 0.01));
    expect(find.text('صفحة سمّع'), findsOneWidget);
    // from a page opened over «سمّع»: it takes that page's place, and the way back is to the section
    nav.currentState!.push(pr.MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Center(child: Text('صفحة فوق سمّع')))));
    await go(600);
    await t.tap(find.text('المقرأة').last);
    await go(900);
    expect(majlisOpen.value, isTrue);
    expect(find.text('صفحة فوق سمّع'), findsNothing);
    nav.currentState!.pop();
    await go(700);
    expect(find.text('صفحة سمّع'), findsOneWidget);
    expect(majlisOpen.value, isFalse);

    // ---------------- the bar over «الجوائز» stands whole as it opens, whatever it was
    final b = BarRoutes.I;
    rootTab.value = kTabHifz;
    final plain = pr.MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('صفحة')));
    b.didPush(pr.MaterialPageRoute<void>(builder: (_) => const SizedBox()), null);
    b.didPush(plain, null);
    t.binding.scheduleFrame();
    await go(100);
    expect(b.show.value, isTrue);
    expect(b.small.value, isTrue, reason: 'over a page of «سمّع» the app\'s bar is folded beside the section\'s own');
    b.didPop(plain, null);
    t.binding.scheduleFrame();
    await go(400);
    final prizes = pr.MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('الجوائز')));
    b.wholeFor(prizes);
    b.didPush(prizes, null);
    t.binding.scheduleFrame();
    await go(100);
    expect(b.show.value, isTrue);
    expect(b.small.value, isFalse, reason: 'the prizes open with the bar whole');
    expect(b.topWhole, isTrue);
    b.didPop(prizes, null);
    await go(400);
    rootTab.value = kTabBrowse;
    // the page of the reciters keeps a timer of ten minutes for its list: let it pass
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
  });
}

class _Count extends NavigatorObserver {
  final VoidCallback onPush, onPop;
  _Count(this.onPush, this.onPop);
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => onPush();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => onPop();
}
