// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:async';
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
import 'package:smart_mushaf/services/ask_books.dart';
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
  testWidgets('it answers from the books and the dictionary, shows its steps, and keeps what is sent meanwhile', (t) async {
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
          Directory('peek/books').createSync(recursive: true);
          File('peek/books/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null) fail('$e');
      }
    }

    final a = AskStore.I;
    const root = String.fromEnvironment('Q', defaultValue: '/home/claude/newbooks/out/q');
    var asked = 0;
    Completer<void>? gate;
    AskBooks.testGet = (f) async {
      asked++;
      // held back while the test looks at what waits behind an answer on its way
      if (gate != null) await gate!.future;
      final x = File('$root/$f');
      return x.existsSync() ? x.readAsBytesSync() : null;
    };
    await t.runAsync(AskIdeas.load);

    // ---- what a question asks of the books
    expect(AskBooks.askedOf('ماذا قال ابن القيم عن الصبر؟'), ('q', 'الصبر'));
    expect(AskBooks.askedOf('كلام ابن القيم رحمه الله في محبة الله'), ('q', 'محبه'));
    expect(AskBooks.askedOf('أعطني حديثا عن بر الوالدين'), ('h', 'بر الوالدين'));
    expect(AskBooks.askedOf('ما تفسير آية الكرسي'), isNull);
    expect(AskBooks.askedOf('من هو ابن القيم'), isNull);
    expect(AskBooks.notHere('ماذا قال ابن عثيمين عن الصبر'), 'الشيخ ابن عثيمين');
    expect(AskBooks.notHere('ما قول ابن تيمية في كذا'), 'شيخ الإسلام ابن تيمية');
    expect(AskBooks.notHere('ما تفسير سورة الفاتحة'), isNull);
    expect(AskBooks.askedWord('ما معنى البرهان في اللغة؟'), 'البرهان');
    expect(AskBooks.askedWord('معنى كلمة خسر في المعجم'), 'خسر');
    expect(AskBooks.askedWord('كيف أغير لغة التطبيق'), isNull);
    expect(AskBooks.askedWord('ما معنى الصمد'), isNull);

    // ---- the books themselves, by a few small parts
    late List<BookHit> hits;
    await t.runAsync(() async => hits = await AskBooks.I.find('الصبر', kinds: 'q'));
    expect(hits, isNotEmpty);
    expect(hits.every((h) => h.id.startsWith('qayyim_')), isTrue);
    expect(hits.first.words, contains('صبر'));
    // ignore: avoid_print
    print('parts asked: $asked\n${[for (final h in hits) '${h.source} [${h.page}] ${h.score.toStringAsFixed(1)}\n${h.words}'].join('\n--\n')}');
    expect(asked, lessThan(12), reason: 'a question brings a few parts, not the books');
    await t.runAsync(() async => hits = await AskBooks.I.find('بر الوالدين', kinds: 'h'));
    expect(hits, isNotEmpty);
    expect(hits.every((h) => const {'bukhari', 'muslim2', 'riyad2'}.contains(h.id)), isTrue);
    expect(hits.every((h) => h.words.length > 120), isTrue, reason: 'a hadith, not the name of its chapter alone');
    // ignore: avoid_print
    print([for (final h in hits) '${h.source}\n${h.words}'].join('\n--\n'));
    await t.runAsync(() async => hits = await AskBooks.I.find('زقفطرنج البلعوط', kinds: 'q'));
    expect(hits, isEmpty, reason: 'what is not in the books gives nothing');
    (String, String)? e;
    await t.runAsync(() async => e = await AskBooks.I.word('البرهان'));
    expect(e!.$1, 'ب ر هـ ن');
    expect(normalizeAr(e!.$2), contains('الحجه'));
    await t.runAsync(() async => e = await AskBooks.I.word('خسر'));
    expect(e!.$1, 'خ س ر');
    await t.runAsync(() async => e = await AskBooks.I.word('زقفطرنج'));
    expect(e, isNull);
    // the words of a page about what was asked are the page's own, whole where it is short
    final (w, near) = AskBooks.about2('قال الله تعالى ﴿إنما يوفى الصابرون أجرهم بغير حساب﴾ والصبر نصف الإيمان.', AskBooks.termsOf('الصبر'));
    expect(w, 'قال الله تعالى ﴿إنما يوفى الصابرون أجرهم بغير حساب﴾ والصبر نصف الإيمان.');
    expect(near, 1);

    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: const Directionality(textDirection: TextDirection.rtl, child: AskScreen())),
    ));
    await go(600);
    Future<String> ask(String q, {int wait = 1600}) async {
      a.send(q);
      for (var i = 0; i < 60; i++) {
        await go(wait ~/ 4);
        if (!a.busy && a.writing == null && !a.msgs.last.mine) break;
      }
      a.wrote();
      await go(80);
      return a.msgs.last.text;
    }

    // ---- asked in the talk: the book's words, its name and page, and the button that opens it there
    a.send('ماذا قال ابن القيم عن الصبر؟');
    await go(700);
    expect(a.busy, isTrue);
    expect(a.step, isNotEmpty);
    await shot('working');
    for (var i = 0; i < 60 && (a.busy || a.msgs.last.mine); i++) {
      await go(200);
    }
    a.wrote();
    await go(2600);
    var r = a.msgs.last.text;
    expect(r, contains('ابن القيم، «'));
    expect(r, contains('بلفظه'));
    expect(a.msgs.last.act.startsWith('book|qayyim_'), isTrue, reason: a.msgs.last.act);
    expect(a.msgs.last.own, isFalse);
    await shot('qayyim');
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
    await go(700);
    await shot('qayyim_foot');
    r = await ask('ما معنى البرهان في اللغة؟');
    expect(r, contains('«مختار الصحاح» للرازي، مادة (ب ر هـ ن)'));
    await go(2600);
    await shot('word');
    r = await ask('ماذا قال ابن عثيمين عن الصبر؟');
    expect(r, contains('ليست في التطبيق'));
    expect(a.msgs.last.own, isTrue);
    r = await ask('ماذا قال ابن القيم عن زقفطرنج؟');
    expect(r, contains('لم أجد'));
    r = await ask('أعطني حديثا عن بر الوالدين');
    expect(r, contains('كتب الحديث'));
    expect(a.msgs.last.act.startsWith('book|'), isTrue);

    // ---- sent while an answer is on its way: it waits, may be taken back or sent at once, and goes in its turn
    a.newTalk();
    await go(200);
    gate = Completer<void>();
    a.send('ماذا قال ابن القيم عن الشكر؟');
    await go(300);
    expect(a.busy, isTrue);
    await t.enterText(find.byType(TextField), 'ما معنى الحمد في اللغة؟');
    await go(100);
    expect(find.byIcon(Sf.arrow_upward_rounded).hitTestable(), findsOneWidget, reason: 'with words written the button sends, it does not stop');
    await t.tap(find.byIcon(Sf.arrow_upward_rounded).hitTestable());
    await go(100);
    expect(a.waiting, ['ما معنى الحمد في اللغة؟']);
    expect(a.busy, isTrue, reason: 'the answer on its way goes on');
    a.queue('سؤال ثان ينتظر');
    await go(200);
    expect(find.text('رسالتان تنتظران'), findsOneWidget);
    await shot('waiting');
    await t.tap(find.text('سؤال ثان ينتظر'));
    await go(500);
    expect(find.text('تراجع عن الإرسال'), findsOneWidget);
    expect(find.text('أرسل الآن'), findsWidgets);
    expect(find.text('تعديل'), findsOneWidget);
    await shot('waiting_menu');
    await t.tap(find.text('تعديل'));
    await go(500);
    expect(a.waiting, ['ما معنى الحمد في اللغة؟']);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'سؤال ثان ينتظر');
    await t.enterText(find.byType(TextField), '');
    gate!.complete();
    gate = null;
    for (var i = 0; i < 80 && (a.waiting.isNotEmpty || a.busy || a.writing != null || a.msgs.last.mine); i++) {
      a.wrote();
      await go(200);
    }
    expect(a.waiting, isEmpty);
    final mine = [for (final m in a.msgs) if (m.mine) m.text];
    expect(mine, ['ماذا قال ابن القيم عن الشكر؟', 'ما معنى الحمد في اللغة؟'], reason: 'what waited was sent in its turn, once');
    expect(a.msgs.last.text, contains('مختار الصحاح'));
    // «أرسل الآن»: the answer on its way is left, and this one goes
    gate = Completer<void>();
    a.send('ماذا قال ابن القيم عن التوكل؟');
    await go(200);
    a.queue('ما معنى الشكر في اللغة؟');
    await go(100);
    expect(a.busy, isTrue);
    a.sendNow(0);
    gate!.complete();
    gate = null;
    await go(300);
    for (var i = 0; i < 80 && (a.busy || a.writing != null || a.msgs.last.mine); i++) {
      a.wrote();
      await go(200);
    }
    expect(a.msgs.any((m) => m.text == 'أوقفتَ الجواب.'), isTrue);
    expect(a.msgs.last.text, contains('مختار الصحاح'));
    expect(a.waiting, isEmpty);
  });
}
