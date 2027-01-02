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
  testWidgets('the developer teaches it, it does things in the app, and keeps answers', (t) async {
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
          Directory('peek/teach').createSync(recursive: true);
          File('peek/teach/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null) fail('$e');
      }
    }

    final a = AskStore.I, te = AskTeach.I;
    final put = <List<Taught>>[];
    te.testPut = (l) async => put.add(l);
    SupportPay.peek = {2: r'$1.99', 5: r'$4.99', 10: r'$9.99', 25: r'$24.99'};
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await t.runAsync(AskIdeas.load);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: const Directionality(textDirection: TextDirection.rtl, child: AskScreen())),
    ));
    await go(600);
    await shot('hero');
    Future<String> ask(String q, {int wait = 1400}) async {
      a.send(q);
      for (var i = 0; i < 40; i++) {
        await go(wait ~/ 4);
        if (!a.busy && a.writing == null && !a.msgs.last.mine) break;
      }
      a.wrote();
      await go(80);
      return a.msgs.last.text;
    }

    // ---- a reader asks to be the supervisor: a plain word, and nothing of how it is entered
    te.testDev = false;
    var r = await ask('أريد أن أكون مشرف');
    expect(r, contains('لصاحب التطبيق وحده'));
    expect(te.on, isFalse);
    expect(te.hidesNext, isFalse);
    await shot('not_his');

    // ---- the developer, the first time: he chooses his number, and it is never written
    te.testDev = true;
    r = await ask('أنا أبو عبد الرحمن أحمد الأثري أريد أن أكون مشرف');
    expect(r, contains('اختر رمزًا'));
    expect(te.hidesNext, isTrue);
    r = await ask('٨٢٤٦');
    expect(te.on, isTrue, reason: r);
    expect(a.msgs[a.msgs.length - 2].text, '••••');
    await shot('teach_open');
    final prefs = await SharedPreferences.getInstance();
    String all() => [for (final k in prefs.getKeys()) '$k=${prefs.get(k)}'].join('\n');
    expect(all().contains('8246'), isFalse, reason: 'the number is nowhere on the phone as it is');
    expect(all().contains('٨٢٤٦'), isFalse);
    expect(AppSettings.I.textOf('teachPin').length, 64);

    // ---- he asks, and corrects the answer: «قل كذا» is about the question before it
    r = await ask('كم سورة في القرآن');
    expect(r, contains('114'));
    r = await ask('قل: سور القرآن الكريم 114 سورة، أولها الفاتحة وآخرها الناس.');
    expect(r, contains('إذا سُئلتُ'));
    expect(r, contains('كم سورة في القرآن'));
    expect(put, isEmpty, reason: 'nothing is kept before his yes');
    await shot('teach_ask');
    r = await ask('نعم');
    expect(r, contains('حفظتُه'));
    expect(put.last.single.q, 'كم سورة في القرآن');
    expect(put.last.single.a, 'سور القرآن الكريم 114 سورة، أولها الفاتحة وآخرها الناس.');

    // ---- «عندما يسألك أحد كذا قل كذا», a thing to know, and a question to offer
    r = await ask('عندما يسألك أحد من هو شيخ المطور؟ قل لا أعرف ذلك، واسأله هو من «تواصل معنا».');
    expect(r, contains('من هو شيخ المطور'));
    await ask('نعم');
    expect(te.list.length, 2);
    expect(te.list[1].q, 'من هو شيخ المطور؟');
    r = await ask('تعلّم أن الدعم يذهب كله إلى الإعلان عن التطبيق ونشره');
    expect(r, contains('أعرف هذا'));
    await ask('لا');
    expect(te.list.length, 2, reason: 'his no keeps nothing');
    r = await ask('اقترح على الناس: ما فضل سورة الكهف؟');
    await ask('نعم');
    expect(te.offered, ['ما فضل سورة الكهف؟']);
    r = await ask('ماذا تعلمت؟');
    expect(r, contains('تعلّمتُ منك 3'));
    await shot('teach_list');
    // the same question taught again takes the place of the first
    await ask('عندما يسألك أحد من هو شيخ المطور قل اسأله هو من «تواصل معنا».');
    await ask('نعم');
    expect(te.list.length, 3);
    expect(te.list[1].a, 'اسأله هو من «تواصل معنا».');
    // forgetting one, with his yes
    r = await ask('احذف 3');
    expect(r, contains('أنسى هذا'));
    await ask('نعم');
    expect(te.list.length, 2);
    // an ordinary question still goes on as a question while he teaches
    r = await ask('السلام عليكم');
    expect(r, contains('وعليكم السلام'));
    r = await ask('خروج');
    expect(te.on, isFalse);
    await shot('teach_out');

    // ---- a reader asks what was taught: the developer's own words, whatever the order of his
    te.testDev = false;
    r = await ask('كم سورة في القرآن؟');
    expect(r, 'سور القرآن الكريم 114 سورة، أولها الفاتحة وآخرها الناس.');
    r = await ask('في القرآن كم سورة');
    expect(r, 'سور القرآن الكريم 114 سورة، أولها الفاتحة وآخرها الناس.');
    // a question near it and not it is not answered with it
    r = await ask('كم آية في القرآن');
    expect(r, contains('6236'));
    expect(te.about('من شيخ المطور'), contains('تواصل معنا'));
    // the reader cannot teach, and «قل كذا» from him teaches nothing
    final had = te.list.length;
    await ask('أريد أن أكون مشرف');
    expect(te.hidesNext, isFalse);
    expect(te.list.length, had);

    // ---- the developer again: a wrong number stays out, the right one goes in
    te.testDev = true;
    await ask('أريد أن أكون مشرف');
    expect(a.msgs.last.text, 'أرسل الرمز.');
    r = await ask('1111');
    expect(r, 'الرمز غير صحيح.');
    expect(te.on, isFalse);
    await ask('اريد ان اكون مشرفا');
    await ask('8246');
    expect(te.on, isTrue);
    a.teachOut();
    te.testDev = false;
    expect(jsonEncode([for (final m in a.msgs) m.toJson()]).contains('8246'), isFalse, reason: 'the number is not in the talk');

    // ---- what it does in the app
    a.newTalk();
    await go(200);
    final st = UserStore.I, q = QuranData.I;
    r = await ask('اعرض لي أخطائي');
    expect(r, contains('لا أخطاء محفوظة'));
    expect(a.msgs.last.act, 'tasmee');
    st.addMistake(q.gOf(2, 255), ['كرسيه'], kinds: 1);
    st.addMistake(q.gOf(2, 255), ['يؤوده'], kinds: 4);
    st.addMistake(q.gOf(2, 286), ['وسعها'], kinds: 2);
    st.addMistake(q.gOf(18, 10), ['رشدا'], kinds: 1);
    r = await ask('لا أريد أن أسمّع الآن، اعرض لي جميع أخطائي');
    expect(r, contains('أخطأت فيها: 3'));
    expect(r, contains('سورة البقرة: 3'));
    expect(a.msgs.last.act, 'mistakes,review');
    await go(2500);
    await shot('mistakes');
    r = await ask('ما أكثر سورة أخطأت فيها؟');
    expect(r, contains('سورة البقرة: 3'));
    r = await ask('أريد أن أراجع الآن');
    expect(a.msgs.last.act, 'due,review,mistakes');
    expect(r, contains('آيات في «أخطائي»: 3'));
    await go(2500);
    await shot('review');
    // where a setting is: the place is named, and the button goes there
    r = await ask('أين أجد لكي أغير أرقام الآيات إلى الإنجليزية؟');
    expect(r, contains('«أرقام الآيات»'));
    expect(a.msgs.last.act, 'set:read');
    await go(2500);
    await shot('setting');
    await t.tap(find.text('القراءة في الإعدادات').hitTestable());
    await go(900);
    expect(find.text('أرقام الآيات'), findsOneWidget);
    await shot('setting_open');
    await t.pageBack();
    await go(700);
    expect(AskDo.placeFor('كيف أغير القارئ'), 'reciters');
    expect(AskDo.placeFor('أين أوقات الصلاة'), 'prayer');
    expect(AskDo.placeFor('ما تفسير آية الكرسي'), '');
    expect(AskDo.hear('ما معنى الصمد'), isNull);
    expect(AskDo.hear('ما حكم من أخطأ في الصلاة'), isNull, reason: 'a question of knowledge is not taken for his mistakes');
    r = await ask('كيف أبدأ ختمة؟');
    expect(a.msgs.last.act, 'khatma');
    // the support, in the talk itself
    expect(SupportStore.I.shown, isTrue);
    r = await ask('أريد أن أدعم التطبيق');
    expect(a.msgs.last.act, 'support');
    await go(2500);
    expect(find.text('\u2066\$4.99\u2069'), findsOneWidget);
    expect(find.text('مبلغ آخر'), findsOneWidget);
    await shot('support');
    for (final id in [for (final p in kAskPlaces) p.$1]) {
      expect(AskDo.nameOf(id), isNotEmpty);
    }

    // ---- a video asked for in words: the reciter, the surah and the ayahs read out of them, nothing guessed
    var f = AskDo.film('أريد تصميم قرآن كروما لفارس عباد من سورة النجم من آية 1 إلى آية 18')!;
    expect(f.$2.startsWith('video|'), isTrue, reason: f.$2);
    expect(f.$2.endsWith('|53|1|18'), isTrue, reason: f.$2);
    // ignore: avoid_print
    print('film: ${f.$2}');
    f = AskDo.film('اعمل لي فيديو لسورة الكهف من ٥ الى ١٠')!;
    expect(f.$2.endsWith('|18|5|10'), isTrue, reason: f.$2);
    expect(f.$1, contains('قارئك الآن'));
    expect(f.$1, contains('من الآية 5 إلى 10'));
    f = AskDo.film('أريد مقطع سورة الإخلاص')!;
    expect(f.$2.endsWith('|112|1|4'), isTrue, reason: f.$2);
    f = AskDo.film('فيديو سورة البقرة من 280 إلى 999')!;
    expect(f.$2.endsWith('|2|280|286'), isTrue, reason: f.$2);
    expect(AskDo.film('أريد تصميم جميل')!.$2, '', reason: 'no surah named: it is asked for, not guessed');
    expect(AskDo.film('ما حكم تصميم الصور'), isNull);
    expect(AskDo.film('ما تفسير سورة النجم'), isNull);
    a.newTalk();
    r = await ask('فيديو سورة الكوثر');
    await go(2500);
    expect(find.text('إنشاء الآن'), findsNothing, reason: 'not on a phone that cannot make it');
    expect(find.text('افتح في القرآن كروما'), findsOneWidget);
    await shot('film_android');
    StageExport.testSupported = true;
    a.newTalk();
    r = await ask('أريد تصميم لفارس عباد من سورة النجم من آية 1 إلى آية 18');
    expect(a.msgs.last.act.startsWith('video|'), isTrue);
    await go(2500);
    expect(find.text('إنشاء الآن'), findsOneWidget);
    expect(find.text('افتح في القرآن كروما'), findsOneWidget);
    await shot('film');

    // ---- the ready questions: others each time, none repeated soon
    final first = AskIdeas.fresh(), second = AskIdeas.fresh(), third = AskIdeas.fresh();
    expect(first.length, 9);
    expect(first.toSet().length, 9);
    expect(first.toSet().intersection(second.toSet()), isEmpty);
    expect({...first, ...second}.intersection(third.toSet()), isEmpty);
    expect(first.any((x) => x.startsWith('ما معنى «')), isTrue, reason: '$first');
    // ignore: avoid_print
    print('ideas: $first\n$second');
    final after = AskIdeas.after(q.gOf(2, 255), said: const [], last: 'من التفسير الميسر');
    expect(after.length, greaterThan(4));
    // ignore: avoid_print
    print('after: $after');

    // ---- answers kept on the phone, pressed
    await t.runAsync(AskKept.I.load);
    final k1 = AskKept.keyOf('ما فضل قراءة سورة الكهف يوم الجمعة؟', null)!;
    expect(AskKept.keyOf('ما فضل  قراءة سورة الكهف يوم الجمعة', null), k1);
    expect(AskKept.keyOf('وما معناها؟', null), isNull);
    expect(AskKept.keyOf('اختصر', null), isNull);
    expect(AskKept.I.get(k1), isNull);
    final longA = 'جواب طويل محفوظ. ' * 80;
    AskKept.I.put(k1, longA);
    expect(AskKept.I.get(k1), longA);
    final raw = prefs.getString('askKept')!;
    expect(raw.length, lessThan(longA.length ~/ 3), reason: 'kept pressed');
    final before = DateTime.now();
    a.newTalk();
    r = await ask('ما فضل قراءة سورة الكهف يوم الجمعة؟', wait: 2200);
    expect(r, longA, reason: 'the same question is answered from what is kept');
    expect(DateTime.now().difference(before).inSeconds, lessThan(20));
    a.vote(a.msgs.last, -1);
    expect(AskKept.I.get(k1), isNull, reason: 'one he found no good is not given again');
    debugDefaultTargetPlatformOverride = null;
  });
}
