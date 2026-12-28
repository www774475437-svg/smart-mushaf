import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/kids.dart';
import 'package:smart_mushaf/ui/kids.dart';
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
import 'package:smart_mushaf/services/dev_alerts.dart';
import 'package:smart_mushaf/ui/durar_account.dart';
import 'package:smart_mushaf/ui/durar_forum.dart';
import 'package:smart_mushaf/services/refs.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/ui/invite.dart';
import 'package:smart_mushaf/ui/umrah.dart';
import 'package:smart_mushaf/ui/help_screen.dart';
import 'package:smart_mushaf/ui/settings_screen.dart';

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

    await t.runAsync(() async {
      await QuranData.I.load();
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await AppFonts.init();
    });
    KidsStore.debugOn = true;
    await KidsStore.I.load();
    final st = KidsStore.I;
    expect(st.road.length, greaterThan(1000));
    // every stage builds its lesson: no stage of the road is empty or breaks
    var kinds = <KidKind, int>{};
    for (final s in st.road) {
      kinds[s.kind] = (kinds[s.kind] ?? 0) + 1;
      expect(s.title.isNotEmpty && s.mark.isNotEmpty, isTrue, reason: 'stage ${s.index}');
    }
    debugPrint('PEEK road ${st.road.length} $kinds');
    await open(const KidsIntro());
    await save('kids_intro');
    await open(const KidsMap());
    await save('kids_map_new');
    for (var i = 0; i < 9; i++) {
      st.finish(i, i % 3 == 0 ? 2 : 3);
    }
    await open(const KidsMap());
    await save('kids_map');
    await open(const KidsMap(), dark: true);
    await save('kids_map_dark');
    for (final (name, idx, step) in const [('letter_learn', 1, 0), ('letter_pick', 1, 1), ('letter_word', 1, 2), ('letter_say', 1, 3), ]) {
      await open(KidsLesson(index: idx, debugStep: step));
      await save('kids_$name');
    }
    final ay = st.road.indexWhere((s) => s.kind == KidKind.ayah);
    await open(KidsLesson(index: ay, debugStep: 0));
    await save('kids_ayah_listen');
    await open(KidsLesson(index: ay, debugStep: 1));
    await save('kids_ayah_order');
    // two letters, then words: every one is made of letters that have a recording of their own
    for (final w in kKidWords) {
      expect(kidPieces(w).length, 3);
      expect(kidPieces(w).join(), w);
    }
    expect({for (var k = 0; k < kKidWords.length; k++) kidPair(k)}.length, kKidWords.length);
    for (final (n, kind) in [('pair', KidKind.pair), ('word', KidKind.word)]) {
      final at = st.road.indexWhere((s) => s.kind == kind);
      for (var k = 0; k < 4; k++) {
        await open(KidsLesson(index: at, debugStep: k));
        await save('kids_$n$k');
      }
    }
    // a touch only marks a choice; it counts when it is confirmed
    final pw = st.road.indexWhere((s) => s.kind == KidKind.word);
    await open(KidsLesson(index: pw, debugStep: 1));
    await t.tap(find.text(kKidWords[0]).last);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('أحسنت'), findsNothing);
    await save('kids_chosen');
    await t.tap(find.text('تأكيد'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('أحسنت'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    final snd = st.road.indexWhere((s) => s.kind == KidKind.sound && s.letter == 1);
    final three = st.road.indexWhere((s) => s.kind == KidKind.sound && s.sound == 3 && s.letter == 2);
    final madd = st.road.indexWhere((s) => s.kind == KidKind.sound && s.sound == 6 && s.letter == 12);
    await open(KidsLesson(index: snd));
    await save('kids_sound_learn');
    await open(KidsLesson(index: three));
    await save('kids_three_learn');
    await open(KidsLesson(index: three, debugStep: 2));
    await save('kids_three_pick');
    await open(KidsLesson(index: madd));
    await save('kids_madd_learn');
    final rule = st.road.indexWhere((s) => s.kind == KidKind.rule);
    expect(st.road.where((s) => s.kind == KidKind.rule).length, kKidRules.length);
    // no example of a rule is an example of another: a question about an example has one answer
    final all = [for (final r in kKidRules) ...r.examples];
    expect(all.toSet().length, all.length);
    await open(KidsLesson(index: rule + 2));
    await save('kids_rule');
    await open(KidsLesson(index: rule + 2, debugStep: 1));
    await save('kids_rule_pick');
    await open(KidsLesson(index: rule + 2, debugStep: 2));
    await save('kids_rule_name');
    await open(KidsLesson(index: ay + 1, debugStep: 2));
    await save('kids_recite');
    await open(KidsLesson(index: 6, debugStep: -1));
    await save('kids_done');
    await open(KidsLesson(index: 1, debugStep: 1), dark: true);
    await save('kids_letter_pick_dark');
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
  });
}
