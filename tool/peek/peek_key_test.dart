// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/ask.dart';
import 'package:smart_mushaf/services/ask_key.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/ask.dart';
import 'package:smart_mushaf/ui/ask_key.dart';
import 'package:smart_mushaf/ui/common.dart';

/// «مفتاحي»: the reader's own key from Google. What is asked of Google and how, with a made-up key and
/// a made-up Google (no key of anyone's is used here, and the real Google is never asked); then the
/// page of the key and its marks in «اسأل تبيان», in pictures.
const kTest = 'TEST-KEY-not-a-real-one-0123456789';

String models(List<String> names) => jsonEncode({
      'models': [
        for (final n in names) {'name': 'models/$n', 'supportedGenerationMethods': ['generateContent']},
        {'name': 'models/gemini-3.8-live', 'supportedGenerationMethods': ['bidiGenerateContent']},
      ]
    });
String said(String t) => jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': 'thinking…', 'thought': true},
              {'text': t}
            ]
          }
        }
      ]
    });
http.Response json(String b, [int s = 200]) => http.Response.bytes(utf8.encode(b), s, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('the order of asking is read out of what Google lists', () {
    expect(
        AskKey.pick(['gemini-3.6-flash', 'gemini-3.8-flash', 'gemini-3.8-flash-tts', 'gemini-3.8-live', 'gemini-3.1-flash-lite', 'gemini-3.5-flash-lite', 'gemini-4-argon', 'gemma-4-27b-it', 'gemma-4-4b-it', 'gemma-3-27b-it', 'gemini-nano-banana-2.1']),
        ['gemini-3.8-flash', 'gemini-3.6-flash', 'gemini-3.5-flash-lite', 'gemini-3.1-flash-lite', 'gemma-4-27b-it']);
    expect(AskKey.pick(['something-new']), kOwnDefault);
  });

  test('what is pasted is taken for a key only if it can be one', () {
    expect(AskKey.clean('  "$kTest"  '), kTest);
    expect(AskKey.clean('هذا ليس مفتاحًا'), isNull);
    expect(AskKey.clean('https://aistudio.google.com/apikey'), isNull);
    expect(AskKey.clean('short'), isNull);
    expect(AskKey.clean('two words-of-a-key-0123456789'), isNull);
  });

  test('what is sent: the rules apart, the talk beginning with him, the question with its books', () {
    final b = AskKey.body('gemini-3.8-flash', q: 'ما معنى الفلق؟', name: 'أحمد', hist: [(false, 'أهلًا بك'), (true, 'السلام عليكم'), (false, 'وعليكم السلام')], guide: 'القواعد', ctx: 'الميسر: الصبح');
    expect(((b['systemInstruction'] as Map)['parts'] as List).first['text'], contains('القواعد'));
    final c = b['contents'] as List;
    expect([for (final x in c) (x as Map)['role']], ['user', 'model', 'user']);
    final last = ((c.last as Map)['parts'] as List).first['text'] as String;
    expect(last, contains('اسم القارئ: أحمد'));
    expect(last, contains('الميسر: الصبح'));
    expect(last, endsWith('السؤال: ما معنى الفلق؟'));
    // an open model takes no word apart: the rules go before the first thing he said
    final g = AskKey.body('gemma-4-27b-it', q: 'س', name: '', hist: const [], guide: 'القواعد', ctx: '');
    expect(g.containsKey('systemInstruction'), isFalse);
    expect((((g['contents'] as List).first as Map)['parts'] as List).first['text'], allOf(contains('القواعد'), endsWith('السؤال: س')));
  });

  test('the key goes to Google alone, in the head of the request; the strongest first, then the next', () async {
    SharedPreferences.setMockInitialValues({'askOwnSeen': true});
    AskKey.testBox = {};
    final k = AskKey.I..reset();
    final asked = <String>[];
    var flash = 200, lite = 200, list = 200;
    AskKey.testClient = MockClient((r) async {
      // never anywhere but Google, never in the address, always in the head
      expect(r.url.host, AskKey.host);
      expect(r.url.scheme, 'https');
      expect(r.url.toString().contains(kTest), isFalse);
      expect(r.headers['x-goog-api-key'], kTest);
      if (r.method == 'GET') {
        return list == 200 ? json(models(['gemini-3.8-flash', 'gemini-3.5-flash-lite'])) : json('{"error":{"status":"INVALID_ARGUMENT","details":[{"reason":"API_KEY_INVALID"}]}}', 400);
      }
      final m = r.url.path.split('/').last.split(':').first;
      expect(r.url.path, endsWith(':generateContent'));
      asked.add(m);
      expect(r.body.contains(kTest), isFalse);
      final s = m.contains('lite') ? lite : flash;
      if (s == 200) return json(said('جواب من $m'));
      if (s == 429) return json('{"error":{"status":"RESOURCE_EXHAUSTED","details":[{"violations":[{"quotaId":"GenerateRequestsPerDayPerProjectPerModel-FreeTier"}]}]}}', 429);
      if (s == 428) return json('{"error":{"status":"RESOURCE_EXHAUSTED","details":[{"violations":[{"quotaId":"GenerateRequestsPerMinutePerProjectPerModel-FreeTier"}]}]}}', 429);
      if (s == 403) return json('{"error":{"status":"PERMISSION_DENIED"}}', 403);
      return json('{"error":{"status":"UNAVAILABLE"}}', 503);
    });
    Future<OwnAnswer> ask() => k.ask(q: 'سؤال', name: '', hist: const [], guide: 'القواعد', ctx: '');

    // not a key at all, and a key Google does not know: neither is kept
    expect(await k.take('ليس مفتاحًا'), 'shape');
    list = 400;
    expect(await k.take(kTest), 'key');
    expect(k.on, isFalse);
    expect(AskKey.testBox, isEmpty);
    // a key Google knows: kept, in the box and nowhere else
    list = 200;
    expect(await k.take(kTest), '');
    expect(k.on, isTrue);
    expect(k.order, ['gemini-3.8-flash', 'gemini-3.5-flash-lite']);
    expect(AskKey.testBox!.values, [kTest]);
    final p = await SharedPreferences.getInstance();
    for (final key in p.getKeys()) {
      expect('${p.get(key)}'.contains(kTest), isFalse, reason: 'the key is not among the app\'s settings ($key)');
    }

    // the strongest answers
    var r = await ask();
    expect(r.text, 'جواب من gemini-3.8-flash');
    expect(asked, ['gemini-3.8-flash']);
    // its day is spent: the next is asked
    asked.clear();
    flash = 429;
    r = await ask();
    expect(r.text, 'جواب من gemini-3.5-flash-lite');
    expect(asked, ['gemini-3.8-flash', 'gemini-3.5-flash-lite']);
    // all are spent for the day: he is told so, and the key stays
    lite = 429;
    r = await ask();
    expect((r.text, r.failed), (null, 'ownlimit'));
    expect(k.on, isTrue);
    // the minute's share, not the day's: a short wait
    lite = 428;
    r = await ask();
    expect(r.failed, 'ownwait');
    // busy at Google: neither spent nor lost
    flash = 503;
    lite = 503;
    r = await ask();
    expect(r.failed, 'busy');
    expect(k.on, isTrue);
    // one model closed to a key that is still good: the key stays
    flash = 403;
    lite = 200;
    r = await ask();
    expect(r.text, 'جواب من gemini-3.5-flash-lite');
    expect(k.on, isTrue);
    // Google no longer takes the key: it is taken off the phone, and he is to be told
    list = 400;
    r = await ask();
    expect(r.failed, 'key');
    expect(k.on, isFalse);
    expect(k.lost, isTrue);
    expect(AskKey.testBox, isEmpty);
    // what the faults page is given never holds the key
    expect(r.seen.contains(kTest), isFalse);

    // opened again later: the key that was kept is found, and a fresh install takes up none
    list = 200;
    expect(await k.take(kTest), '');
    k.reset();
    await k.load();
    expect(k.on, isTrue);
    SharedPreferences.setMockInitialValues({});
    k.reset();
    await k.load();
    expect(k.on, isFalse);
    expect(AskKey.testBox, isEmpty);
    AskKey.testClient = null;
  });

  testWidgets('the page of the key, and its marks in the talk', (t) async {
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    SharedPreferences.setMockInitialValues({'askName': 'أحمد', 'lang': 'ar', 'askOwnSeen': true, 'askDay': day, 'askN': 30});
    AskKey.testBox = {};
    AskKey.I.reset();
    AskKey.testClient = MockClient((r) async => r.method == 'GET' ? json(models(['gemini-3.8-flash', 'gemini-3.5-flash-lite'])) : json(said('الفلق: الصبح.')));
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var clip = '';
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel == 'flutter/platform' && message != null) {
        final c = const JSONMethodCodec().decodeMethodCall(message);
        if (c.method == 'Clipboard.getData') return Future.value(const JSONMethodCodec().encodeSuccessEnvelope({'text': clip}));
        if (c.method == 'Clipboard.setData') {
          clip = '${(c.arguments as Map)['text']}';
          return Future.value(const JSONMethodCodec().encodeSuccessEnvelope(null));
        }
      }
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
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/key').createSync(recursive: true);
          File('peek/key/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null) fail('$e');
      }
    }

    Future<void> show(Widget w, Size size, {bool dark = false}) async {
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      await t.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: w))));
      await go(500);
    }

    final a = AskStore.I;
    // until the developer says so, no one else sees any of it
    a.own = false;
    await show(const AskScreen(), const Size(393, 852));
    expect(find.byType(VoiceLines), findsNothing);
    expect(find.byType(OwnOffer), findsNothing);

    // offered: the lines of a voice beside the sending button, and the way to more when the day is spent
    a.own = true;
    await show(const AskScreen(), const Size(393, 852));
    expect(a.left, 0);
    expect(find.byType(VoiceLines), findsOneWidget);
    expect(find.byType(OwnOffer), findsOneWidget);
    await shot('talk_spent');
    // with no key yet, the lines open the key's page
    await t.tap(find.byType(VoiceLines));
    await go(700);
    expect(find.text('أسئلة أكثر بمفتاحك'), findsOneWidget);
    await shot('page_from_lines');

    // the page whole, as long as it is
    await show(const AskKeyScreen(), const Size(393, 1300));
    for (final s in ['أسئلة أكثر بمفتاحك', 'الطريقة', 'افتح صفحة المفتاح', 'الصق المفتاح', 'اعرف قبل أن تفعّله', 'الاتصال الصوتي']) {
      expect(find.textContaining(s), findsWidgets, reason: s);
    }
    await shot('page');
    await show(const AskKeyScreen(), const Size(320, 1500), dark: true);
    await shot('page_small_dark');

    // what was copied is not a key: he is told, and nothing is kept
    await show(const AskKeyScreen(), const Size(393, 1300));
    clip = 'كلام منسوخ';
    await t.tap(find.text('الصق المفتاح'));
    await go(400);
    expect(find.textContaining('ليس مفتاحًا'), findsOneWidget);
    expect(AskKey.I.on, isFalse);
    await shot('page_not_a_key');
    // a key: asked of Google, kept, and what was copied is wiped
    clip = kTest;
    await t.tap(find.text('الصق المفتاح'));
    await go(900);
    expect(AskKey.I.on, isTrue);
    expect(clip, '');
    expect(find.text('مفتاحك مفعّل'), findsOneWidget);
    expect(find.text('الصق المفتاح'), findsNothing);
    // the key itself is nowhere on the page
    expect(find.textContaining('TEST-KEY'), findsNothing);
    await go(3200);
    await shot('page_on');

    // in the talk: his questions are on his key, the offer is gone, and a question is answered by it
    await show(const AskScreen(), const Size(393, 852));
    expect(find.byType(OwnOffer), findsNothing);
    a.send('ما حكمة ترتيب سور القرآن في المصحف يا تبيان وما قال العلماء فيه');
    await go(6000);
    expect(a.msgs.last.text, contains('الفلق: الصبح.'));
    expect(find.textContaining('أسئلتك على مفتاحك'), findsOneWidget);
    expect(find.byType(OwnOffer), findsNothing);
    // his key answers with no account: he is not asked to enter one
    expect(find.textContaining('ادخل بحسابك'), findsNothing);
    await shot('talk_on');
    // the lines, with a key: speaking is on its way
    await t.tap(find.byType(VoiceLines));
    await go(500);
    expect(find.textContaining('قريبًا إن شاء الله'), findsOneWidget);
    await shot('lines_soon');

    // in English
    AppSettings.I.lang = 'en';
    AskKey.I.reset();
    AskKey.testBox = {};
    SharedPreferences.setMockInitialValues({'askOwnSeen': true, 'lang': 'en'});
    await show(const AskKeyScreen(), const Size(393, 1300));
    await shot('page_en');
    AppSettings.I.lang = 'ar';
    AskKey.testClient = null;
    await t.pumpWidget(const SizedBox());
  });
}
