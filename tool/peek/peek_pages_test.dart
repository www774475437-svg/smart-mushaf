import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/kutub.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/extras.dart';
import 'package:smart_mushaf/ui/hifz_extras.dart';
import 'package:smart_mushaf/ui/kutub.dart';
import 'package:smart_mushaf/ui/memorize.dart';
import 'package:smart_mushaf/ui/quiz.dart';
import 'package:smart_mushaf/ui/smart_tafsir.dart';
import 'package:smart_mushaf/ui/tests_hub.dart';

/// Draws the pages that were given a new look, whole as the phone shows them, to be looked at before
/// they go out. A page that cannot be drawn here says why and the others go on.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the pages with a new look', (t) async {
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
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      // the app's marks are drawn from the icon set's own letters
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

    await open(const MemorizeScreen());
    await save('page_memorize');
    // the small crystal list, opened out of the choice of the surah
    final picks = find.byWidgetPredicate((w) => w is GlassPick<int>);
    if (picks.evaluate().isNotEmpty) {
      await t.tap(picks.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      await save('page_memorize_pick');
    }
    await open(const MemorizeScreen(tab: 1));
    await save('page_memorize_hide');
    await open(const TestsScreen());
    await save('page_tests');
    await open(const QuizScreen(kind: 2));
    await save('page_quiz_hifz');
    await open(const QuizScreen(kind: 1));
    await save('page_quiz_alike');
    await open(const QuizScreen(kind: 0), dark: true);
    await save('page_quiz_complete_dark');
    await open(const FirstWordsScreen());
    await save('page_first_words');
    await open(const AsbabScreen());
    await save('page_asbab');
    // the same narrations read as the book itself, opened from the head of the page
    await open(const KitabScreen(id: kAsbabBook));
    await t.pump(const Duration(milliseconds: 600));
    await save('page_asbab_book');
    try {
      final bk = await t.runAsync(() => Kutub.I.open(kAsbabBook));
      expect(bk, isNotNull);
      expect(bk!.pages.length, QuranData.I.asbab.length);
      expect(bk.heads.first.$1, 'سورة البقرة');
      await open(KitabPageScreen(id: kAsbabBook, book: bk, start: 0));
      await t.pump(const Duration(milliseconds: 600));
      await save('page_asbab_read');
    } catch (e) {
      debugPrint('PEEK asbab book: $e');
    }
    await open(const AchievementsScreen());
    await save('page_badges');
    t.takeException();
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
