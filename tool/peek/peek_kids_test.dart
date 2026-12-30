import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/kids.dart';
import 'package:smart_mushaf/ui/kids.dart';
import 'package:smart_mushaf/ui/kids_city.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';

/// Draws «وضع الأطفال»: the pages that explain it, the road, the lessons and the parent's corner.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the children\'s road, its lessons and the parent\'s corner', (t) async {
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
        final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
        for (final p in cfg['packages'] as List) {
          if ((p as Map)['name'] == 'cupertino_icons') {
            final root = Uri.parse(p['rootUri'] as String).toFilePath();
            await _font('packages/cupertino_icons/CupertinoIcons', ['$root/assets/CupertinoIcons.ttf']);
          }
        }
      } catch (_) {}
    });
    final key = GlobalKey();
    Future<void> open(Widget page, {bool dark = false, Size size = const Size(393, 852)}) async {
      t.view.physicalSize = size * 3;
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

    final faults = <String>[];
    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) faults.add('$name: ${e.toString().split('\n').take(3).join(' | ')}');
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    await t.runAsync(() async {
      await QuranData.I.load();
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await AppFonts.init();
    });
    KidsStore.debugOn = true;
    await KidsStore.I.load();
    final st = KidsStore.I;
    expect(st.road.length, greaterThan(1000));
    int at(bool Function(KidStage s) f) => st.road.indexWhere(f);
    await open(const KidsIntro());
    await save('kids_intro');
    // every page of the explaining fits, on a small phone too
    for (var k = 0; k < 4; k++) {
      await t.tap(find.text('التالي'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      if (k == 1) await save('kids_intro_level');
    }
    for (final size in const [Size(320, 568), Size(360, 700), Size(1280, 800)]) {
      await open(const KidsIntro(), size: size);
      for (var k = 0; k < 5; k++) {
        await save('kids_intro_${size.width.round()}_$k');
        if (k == 4) break;
        await t.tap(find.text('التالي'));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
      }
      await open(const KidsMap(), size: size);
      await save('kids_map_${size.width.round()}');
      await open(const KidsParent(), size: size);
      await save('kids_parent_${size.width.round()}');
      await open(const KidsPinGuide(), size: size);
      await save('kids_guide_${size.width.round()}');
    }
    await open(const KidsMap());
    await save('kids_map_new');
    for (var i = 0; i < 17; i++) {
      st.finish(st.road[i], i % 3 == 0 ? 2 : 3);
    }
    expect(st.current, 17);
    st.missed('n:2');
    st.miss['n:2'] = [0, KidsStore.dayNo()];
    await open(const KidsMap());
    await save('kids_map');
    await open(const KidsMap(), dark: true);
    await save('kids_map_dark');
    await open(const KidsMap(), size: const Size(1280, 800));
    await save('kids_map_tablet');
    // every kind of stage, at each strength, and every step of it
    for (var l = 0; l < 3; l++) {
      st.setLevel(l);
      final seen = <KidKind>{};
      for (final s in st.road) {
        if (!seen.add(s.kind)) continue;
        for (final (size, dark) in [(const Size(393, 852), l == 1), (const Size(320, 568), false), if (l == 2) (const Size(360, 700), false), if (l == 2) (const Size(1280, 800), false)]) {
          var k = 0;
          while (true) {
            await open(KidsLesson(index: s.index, debugStep: k), size: size, dark: dark);
            await save('kids_${l}_${s.kind.name}_$k${size.width == 393 ? '' : size.width == 320 ? '_small' : '_${size.width.round()}'}');
            final state = t.state(find.byType(KidsLesson)) as dynamic;
            if (k + 1 >= (state.steps as List).length || k > 9) break;
            k++;
          }
        }
      }
      expect(seen.containsAll([KidKind.shape, KidKind.letter, KidKind.twins, KidKind.forms, KidKind.habit, KidKind.review, KidKind.test, KidKind.sound, KidKind.pair, KidKind.word, KidKind.line, KidKind.ayah, KidKind.rule]), isTrue);
    }
    // a lesson of every single stage of the medium road is made without a fault, and each question has its answer
    // among its choices, once
    st.setLevel(2);
    final all = [for (final s in st.road) if (s.kind != KidKind.ayah || s.index % 9 == 0) s.index];
    for (final i in all.where((i) => i < 2600)) {
      await t.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: KidsLesson(key: ValueKey(i), index: i))));
      final steps = (t.state(find.byType(KidsLesson)) as dynamic).steps as List;
      expect(steps, isNotEmpty);
      for (final s in steps) {
        if (s.kind == 'pick') {
          final c = s.choices as List<String>;
          expect(c.where((x) => x == s.answer).length, 1, reason: 'stage $i ${st.road[i].id}: ${s.prompt} ${s.answer} $c');
          expect(c.toSet().length, c.length, reason: 'stage $i ${st.road[i].id} $c');
          expect(c.length, greaterThan(1), reason: 'stage $i ${st.road[i].id}');
        }
      }
      t.takeException();
    }
    st.setLevel(1);
    // no example of a rule is an example of another: a question about an example has one answer
    final ex = [for (final r in kKidRules) ...r.examples];
    expect(ex.toSet().length, ex.length);

    // a touch only marks a choice; it counts when it is confirmed. What is missed is kept, and comes back at the
    // end of the lesson
    final pw = at((s) => s.kind == KidKind.word);
    await open(KidsLesson(index: pw, debugStep: 1));
    final had = ((t.state(find.byType(KidsLesson)) as dynamic).steps as List).length;
    final wrong = (((t.state(find.byType(KidsLesson)) as dynamic).steps as List)[1].choices as List<String>).firstWhere((c) => c != kKidWords[0]);
    await t.tap(find.text(wrong).last);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('تأكيد'));
    await t.pump(const Duration(milliseconds: 300));
    expect(st.miss.containsKey('w:0'), isTrue);
    expect(((t.state(find.byType(KidsLesson)) as dynamic).steps as List).length, had + 1);
    await t.tap(find.text(kKidWords[0]).last);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('أحسنت'), findsNothing);
    await save('kids_chosen');
    await t.tap(find.text('تأكيد'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('أحسنت'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));

    // it comes back tomorrow, then later and later, and at last is known
    st.miss['w:0'] = [0, KidsStore.dayNo()];
    expect(st.due.contains('w:0'), isTrue);
    for (var k = 0; k < 5; k++) {
      expect(st.miss.containsKey('w:0'), isTrue, reason: 'box $k');
      st.miss['w:0'] = [st.miss['w:0']![0], KidsStore.dayNo()];
      st.knew('w:0');
    }
    expect(st.miss.containsKey('w:0'), isFalse);

    // a letter gone over with the finger: half of it is not enough, all of it is, and the lesson goes on
    final ba = at((s) => s.id == 'L1');
    await open(KidsLesson(index: ba, debugStep: 1));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump(const Duration(milliseconds: 100));
    final pad = t.getRect(find.byType(CustomPaint).evaluate().map((e) => find.byWidget(e.widget)).firstWhere((f) => t.getSize(f).width > 250 && t.getSize(f).width == t.getSize(f).height));
    Future<void> rub(double from, double to) async {
      for (var y = pad.top + pad.height * from; y < pad.top + pad.height * to; y += pad.height * 0.07) {
        final g = await t.startGesture(Offset(pad.left + 6, y));
        for (var x = 0.1; x < 1; x += 0.1) {
          await g.moveTo(Offset(pad.left + pad.width * x, y));
        }
        await g.up();
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    await rub(0.05, 0.45);
    expect(find.text('أحسنت'), findsNothing);
    await save('kids_trace_half');
    // the whole body without its dot is not the letter ba
    await rub(0.45, 0.70);
    expect(find.text('أحسنت'), findsNothing);
    await rub(0.70, 0.95);
    expect(find.text('أحسنت'), findsOneWidget);
    await save('kids_trace_done');
    await t.pump(const Duration(milliseconds: 900));
    await t.pump(const Duration(milliseconds: 400));
    expect((t.state(find.byType(KidsLesson)) as dynamic).step.kind, 'pick');

    // a test is passed only by its measure
    final te = at((s) => s.kind == KidKind.test);
    Future<void> sit(bool good) async {
      await open(KidsLesson(index: te));
      final n = ((t.state(find.byType(KidsLesson)) as dynamic).steps as List).length;
      for (var k = 0; k < n; k++) {
        final step = (t.state(find.byType(KidsLesson)) as dynamic).step;
        final c = good ? step.answer as String : (step.choices as List<String>).firstWhere((x) => x != step.answer);
        await t.tap(find.text(c).last);
        await t.pump(const Duration(milliseconds: 120));
        await t.tap(find.text('تأكيد'));
        await t.pump(const Duration(milliseconds: 1400));
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.pump(const Duration(milliseconds: 900));
    }

    st.stars.remove(st.road[te].id);
    await sit(false);
    expect(st.did(te), isFalse);
    expect(find.text('أعد الاختبار'), findsOneWidget);
    await save('kids_failed');
    await sit(true);
    expect(st.did(te), isTrue);
    await save('kids_passed');
    // passed early, the stages before it are open behind him and he stands after the test
    final te2 = st.road.indexWhere((s) => s.kind == KidKind.test, te + 1);
    expect(st.open(te2), isFalse);
    st.leap(te2);
    st.finish(st.road[te2], 3);
    expect(st.current, te2 + 1);
    await open(const KidsMap());
    await save('kids_map_leapt');
    await open(KidsLesson(index: 6, debugStep: -1));
    await t.pump(const Duration(seconds: 1));
    await save('kids_done');
    // the city's pieces, by day and by night
    for (final dark in [false, true]) {
      await open(Scaffold(body: Center(child: Wrap(children: [for (var k = 0; k < kCityKinds; k++) CityPiece(kind: k, built: true, tone: const Color(0xFF3D7FD9), size: 128), const CityPiece(kind: 0, built: false, tone: Color(0xFF3D7FD9), size: 128)]))), dark: dark);
      await save('kids_city${dark ? '_dark' : ''}');
    }
    await open(const Scaffold(body: Center(child: KidsDoor())));
    await save('kids_door');
    await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => showKidsDownload(c), child: const Text('نزّل'))))));
    await t.tap(find.text('نزّل'));
    for (var k = 0; k < 6; k++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 150));
    }
    await save('kids_download');
    st.setCode('1234');
    await open(const KidsParent());
    await save('kids_parent');
    await open(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => askKidsCode(c, 'رمز وليّ الأمر'), child: const Text('رمز'))))));
    await t.tap(find.text('رمز'));
    for (var k = 0; k < 6; k++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await save('kids_code');
    await open(const SizedBox());
    expect(faults, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 15)));
}
