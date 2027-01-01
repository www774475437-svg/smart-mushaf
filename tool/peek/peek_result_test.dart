// ignore_for_file: invalid_use_of_visible_for_testing_member
// The result of a recitation as a page of its own with his whole voice, the recording kept on the phone, the
// strongest model brought by obligation and from where it stopped, and the questions of the first entry to «سمّع».
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/hifz_store.dart';
import 'package:smart_mushaf/services/offline_asr.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/max_gate.dart';
import 'package:smart_mushaf/ui/samme_start.dart';
import 'package:smart_mushaf/ui/tasmee_result.dart';

void main() {
  testWidgets('the result page, the recording, the obligation and the first entry', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await QuranData.I.load();
      await MushafLayout.I.load();
      await HifzStore.I.load();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await AppFonts.init();
      if (File('assets/fonts/AmiriQuran.ttf').existsSync()) await font('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
      final mi = File('/home/claude/sdk/flutter/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf');
      if (mi.existsSync()) await font('MaterialIcons', [mi.path]);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });

    final bad = <String>[];
    void must(bool ok, String what) {
      if (!ok) bad.add(what);
    }

    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').take(2).join(' '));
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/result').createSync(recursive: true);
          File('peek/result/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> show(String name, Widget w, Size size, {bool dark = false}) async {
      t.view.physicalSize = size * 2;
      await t.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: w))));
      for (var i = 0; i < 16; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 60));
      }
      await shot(name);
    }



    final a = AppSettings.I, o = OfflineAsr.I, q = QuranData.I;

    // 1. his whole recitation is kept in one file and made into a sound that plays; it goes on after a result
    final tmp = Directory.systemTemp.createTempSync('tape');
    OfflineAsr.testDir = tmp.path;
    await t.runAsync(() async {
      o.tapeBegin();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      must(o.taping, 'taping');
      final sec = Uint8List(32000);
      for (var i = 0; i < 3; i++) {
        o.tapeFeed(sec);
      }
      must(o.tapeMs == 3000, 'three seconds in: ${o.tapeMs}');
      final one = await o.tapeSnap();
      must(one != null && one.$2 == 3000, 'snap 1 $one');
      final f1 = File(one!.$1);
      final b = f1.readAsBytesSync();
      must(b.length == 44 + 96000, 'wav size ${b.length}');
      must(String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' && String.fromCharCodes(b.sublist(8, 12)) == 'WAVE', 'wav head');
      final bd = ByteData.sublistView(b);
      must(bd.getUint32(40, Endian.little) == 96000 && bd.getUint32(24, Endian.little) == 16000 && bd.getUint16(34, Endian.little) == 16, 'wav numbers');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      o.tapeFeed(sec);
      final two = await o.tapeSnap();
      must(two != null && two.$2 == 4000 && File(two.$1).lengthSync() == 44 + 128000, 'it went on: $two');
      must(!f1.existsSync(), 'the older sound is gone');
      o.tapeDrop();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      must(!o.taping && o.tapeMs == 0, 'dropped');
      must(tmp.listSync().whereType<File>().where((f) => f.path.endsWith('.pcm')).isEmpty, 'no raw file left');
      must(File(two!.$1).existsSync(), 'the sound of the result stays for its page');
      must(await o.tapeSnap() == null, 'nothing to give when nothing is kept');
    });

    // 2. the strongest model: brought part after part, and after a break from the part it stopped in, byte for byte
    final parts = [List<int>.generate(70000, (i) => i % 251), List<int>.generate(90000, (i) => (i * 7) % 253), List<int>.generate(40000, (i) => (i * 3) % 239)];
    final whole = [for (final p in parts) ...p];
    final hits = [0, 0, 0, 0];
    await t.runAsync(() async {
      HttpOverrides.global = null;
      final srv = await HttpServer.bind('127.0.0.1', 0);
      srv.listen((r) async {
        final n = int.parse(r.uri.pathSegments.last);
        hits[n]++;
        if (n == 3) {
          r.response.add(utf8.encode('a b c'));
          await r.response.close();
          return;
        }
        final data = parts[n];
        r.response.contentLength = data.length;
        if (n == 1 && hits[1] == 1) {
          // the internet goes in the middle of the second part
          final sock = await r.response.detachSocket(writeHeaders: false);
          sock.add(utf8.encode('HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: ${data.length}\r\n\r\n'));
          sock.add(data.sublist(0, 30000));
          await sock.flush();
          sock.destroy();
          return;
        }
        r.response.add(data);
        await r.response.close();
      });
      final base = 'http://127.0.0.1:${srv.port}';
      final was = a.textOf('asrMax');
      a.setText('asrMax', jsonEncode({
        'v': 7,
        'name': 'الأقوى',
        'files': [
          {'name': 'model.int8.onnx', 'bytes': whole.length, 'parts': ['$base/0', '$base/1', '$base/2']},
          {'name': 'tokens.txt', 'bytes': 5, 'parts': ['$base/3']},
        ],
      }));
      must(o.maxThere && o.maxName == 'الأقوى', 'the list is read, with the name our site gives');
      must(!await o.installed('max'), 'not on the phone yet');
      var sawWait = false;
      void w() => sawWait = sawWait || o.maxWaits.value;
      o.maxWaits.addListener(w);
      await o.bringMax().timeout(const Duration(seconds: 40));
      o.maxWaits.removeListener(w);
      must(sawWait, 'it told of the break');
      must(hits[0] == 1 && hits[1] == 2 && hits[2] == 1, 'only the broken part is asked for again: $hits');
      final got = File('${tmp.path}/asr_max/model.int8.onnx').readAsBytesSync();
      must(got.length == whole.length && () {
        for (var i = 0; i < got.length; i++) {
          if (got[i] != whole[i]) return false;
        }
        return true;
      }(), 'the model is whole, byte for byte (${got.length})');
      must(await o.installed('max') && !await o.maxStale(), 'it is on the phone');
      must(a.tasModel == 'max' && a.numOf('maxWant') == 1, 'and it is the model he recites with');
      must(o.maxDl.value == null && !o.maxWaits.value, 'nothing is left running');
      must(Directory('${tmp.path}/asr_max').listSync().every((f) => !f.path.endsWith('.part') && !f.path.endsWith('.at')), 'no half files');
      await srv.close(force: true);
      a.setText('asrMax', was);
      a.tasModel = 'ctc';
    });
    must(o.maxName == 'الفوري برو', 'its own name when our site gives none');
    OfflineAsr.testDir = null;

    // 3. the result of a recitation: a page of its own, his voice at its head, and every ayah he slipped in
    final gs = q.pageAyahs[526];
    final said = <(int, String, int)>[];
    for (final (n, g) in gs.indexed) {
      final ws = q.ayahs[g].text.split(' ');
      for (final (k, w) in ws.indexed) {
        final st = n == 1 && k == 2 ? 2 : (n == 3 && k == 0 ? 3 : (n == 3 && k == 4 ? 4 : (n == 5 && k == 1 ? 6 : 1)));
        said.add((g, w, st));
      }
    }
    final res = TasResult(
      title: 'صفحة 526',
      pages: 1,
      mins: 3,
      done: true,
      said: said,
      slips: {gs[1]: gs[1] + 40},
      at: {for (final (n, g) in gs.indexed) g: n * 14000},
      tape: Future.value(('/none/tape.wav', 222000)),
      next: true,
    );
    await show('result', TasResultPage(res), const Size(393, 852));
    must(find.text('نتيجة التسميع').evaluate().isNotEmpty, 'the result is a page');
    must(find.text('استمع لتلاوتك').evaluate().isNotEmpty, 'his voice is at its head');
    must(find.text('مواضع الخطأ').evaluate().isNotEmpty, 'the ayahs he slipped in');
    must(find.text('الصفحة التالية').evaluate().isNotEmpty && find.text('أعد الصفحة').evaluate().isNotEmpty, 'its two buttons');
    must(find.textContaining('صوتك 0:14').evaluate().isNotEmpty, 'each slip has its place in the recording');
    await show('result_all', TasResultPage(res), const Size(393, 1900));
    must(find.text('انتقال إلى متشابه').evaluate().isNotEmpty, 'the look-alike he went to');
    await show('result_dark', TasResultPage(res), const Size(393, 852), dark: true);
    await show('result_tk', TasResultPage(res), const Size(393, 1900));
    await t.tap(find.textContaining('تشكيل  ').first);
    await t.pump(const Duration(milliseconds: 300));
    await shot('result_tk');
    must(find.textContaining('صوتك 0:42').evaluate().isNotEmpty && find.textContaining('صوتك 0:14').evaluate().isEmpty, 'the kinds sift the ayahs');
    final clean = TasResult(title: 'صفحة 526', pages: 1, mins: 2, done: false, said: [for (final e in said) (e.$1, e.$2, 1)], slips: const {}, at: const {}, tape: Future.value(null));
    await show('result_clean', TasResultPage(clean), const Size(393, 852));
    must(find.text('استمع لتلاوتك').evaluate().isEmpty && find.text('تم').evaluate().isNotEmpty && find.text('لم تُكمل الصفحة').evaluate().isNotEmpty, 'with no recording and no slip');

    // 4. the page of the obligation: the ring and the count in the middle, and the card when the internet goes
    MaxGate.peek = -2;
    await show('gate_ask', const MaxGatePage(), const Size(393, 852));
    must(find.text('تنزيل الآن').evaluate().isNotEmpty && find.text('لاحقًا').evaluate().isNotEmpty, 'a choice: now or later');
    must(find.textContaining('حجم التنزيل').evaluate().isNotEmpty, 'its size is shown');
    must(find.text('37٪').evaluate().isEmpty, 'nothing comes before he chooses');
    MaxGate.peek = 0.37;
    await show('gate', const MaxGatePage(), const Size(393, 852));
    must(find.text('37٪').evaluate().isNotEmpty && find.text('استخدم النموذج الحالي').evaluate().isEmpty, 'the count in the middle');
    must(find.text('أكمل في الخلفية وسمِّع الآن').evaluate().isNotEmpty, 'he is not made to wait');
    MaxGate.peek = -1;
    await show('gate_away', const MaxGatePage(), const Size(393, 852));
    must(find.text('سيُنزَّل النموذج لاحقًا إن شاء الله').evaluate().isNotEmpty && find.text('استخدم النموذج الحالي').evaluate().isNotEmpty, 'the internet away');
    await show('gate_dark', const MaxGatePage(), const Size(393, 852), dark: true);
    MaxGate.peek = null;
    must(!await t.runAsync(() => MaxGate.due()).then((v) => v ?? false), 'no obligation on the computer');

    // 5. the first entry to «سمّع»: three steps, and what he chose is what is set
    for (var i = 0; i < 3; i++) {
      SammeStart.peek = i;
      await show('start_$i', const SammeStart(), const Size(393, 852));
    }
    SammeStart.peek = 0;
    await show('start_go', Builder(builder: (c) => Center(child: TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const Directionality(textDirection: TextDirection.rtl, child: SammeStart()))), child: const Text('go')))), const Size(393, 852));
    Future<void> tap(String s) async {
      if (find.text(s).evaluate().isEmpty) {
        // further down its page: brought up as a finger would bring it
        await t.drag(find.byType(Scrollable).last, const Offset(0, -320));
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.ensureVisible(find.text(s).first);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text(s).first);
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 80));
      }
    }

    must(!HifzStore.I.asked, 'not asked before');
    await tap('go');
    await tap('جزء عمّ وتبارك');
    await tap('التالي');
    must(find.text('متى نذكّرك بمراجعتك؟').evaluate().isNotEmpty, 'the second step');
    await tap('بعد صلاة المغرب');
    await tap('أسبوعين');
    await tap('التالي');
    await tap('لقّنّي إذا توقفت');
    await tap('ابدأ');
    final h = HifzStore.I;
    must(h.asked && h.quarters.length == 16, 'two juz are his: ${h.quarters.length}');
    must(h.remind == 2003 && h.cycle == 14, 'reminder and round: ${h.remind} ${h.cycle}');
    must(a.tasPrompter && a.tasAutoNext && a.tasTashkeel, 'how he is heard');
    must(find.text('go').evaluate().isNotEmpty && find.text('ابدأ').evaluate().isEmpty, 'and the page is left');
    a.tasPrompter = false;

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.join('\n'));
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
