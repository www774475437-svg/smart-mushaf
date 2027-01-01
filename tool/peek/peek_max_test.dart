// ignore_for_file: invalid_use_of_visible_for_testing_member
// «الفوري برو» that comes from our site with no update: its list is read and refused when it is not ours or not whole,
// its card at the head of «سمّع»; the look-alikes gathered by hand; and what is off from the start in reciting.
import 'dart:convert';
import 'dart:io';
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
import 'package:smart_mushaf/ui/hifz.dart';

void main() {
  testWidgets('the stronger model and the look-alikes', (t) async {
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
          Directory('peek/hifz').createSync(recursive: true);
          File('peek/hifz/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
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


    // 1. what is off from the start: the written word after a silence, the reciter's voice, and the summary between pages
    final a = AppSettings.I;
    must(a.tasWordSecs == 0, 'word hint is off from the start');
    must(!a.tasPrompter, 'the prompter is off from the start');
    must(a.tasAutoNext && a.tasNextSecs == 0, 'reciting goes on with no summary between pages');

    // 2. the look-alikes gathered by hand: both ways, and first among the similar ones
    final q = QuranData.I;
    must(q.hard.length > 1400, 'hard ${q.hard.length}');
    var both = true, first = true;
    for (final e in q.hard.entries) {
      for (final x in e.value) {
        if (!(q.hard[x] ?? const <int>[]).contains(e.key)) both = false;
      }
      if (!e.value.contains(q.similar[e.key]!.first)) first = false;
    }
    must(both, 'look-alikes go both ways');
    must(first, 'the gathered ones stand first');
    must(q.hard[9]!.contains(1162), '2:3 and 8:3');

    // 3. the list of «الفوري برو»: nothing until our site has it; refused unless whole, plain-named and secure
    final o = OfflineAsr.I;
    must(!o.maxThere && o.maxBytes == 0, 'not there yet');
    String list(String name, String url, {bool tokens = true}) => jsonEncode({
          'v': 2,
          'files': [
            {'name': name, 'bytes': 36081762, 'parts': [url, '${url}1']},
            if (tokens) {'name': 'tokens.txt', 'bytes': 180, 'parts': ['https://kalima.tibyanalquran.com/asr/max/tokens.txt']},
          ]
        });
    a.setText('asrMax', list('model.int8.onnx', 'http://x.example/m'));
    must(!o.maxThere, 'an insecure address is refused');
    a.setText('asrMax', list('../model.int8.onnx', 'https://kalima.tibyanalquran.com/asr/max/m'));
    must(!o.maxThere, 'a name with a path is refused');
    a.setText('asrMax', list('model.int8.onnx', 'https://kalima.tibyanalquran.com/asr/max/m', tokens: false));
    must(!o.maxThere, 'a list with no tokens is refused');
    a.setText('asrMax', '{broken');
    must(!o.maxThere, 'a broken list is refused');
    a.setText('asrMax', list('model.int8.onnx', 'https://kalima.tibyanalquran.com/asr/max/m'));
    must(o.maxThere && o.maxFiles!.length == 2 && o.maxFiles!.first.parts.length == 2, 'a whole list is read');
    must(o.maxBytes == 36081762 + 180 && o.maxVersion == 2, 'its size and version');
    a.setText('asrMax', '');

    // 4. the card at the head of «سمّع»: hidden while the model is not there, and shown when it is
    HifzStore.I.choose({for (var j = 29; j <= 30; j++) ...HifzStore.quartersOfJuz(j)}, {});
    await show('max_none', HifzScreen(onTab: (_) {}), const Size(393, 852));
    must(find.text('تنزيل الآن').evaluate().isEmpty, 'no card while it is not there');
    MaxOffer.peek = 1;
    await show('max_offer', HifzScreen(onTab: (_) {}), const Size(393, 852));
    must(find.text('تنزيل الآن').evaluate().length == 1 && find.text('لاحقًا').evaluate().length == 1 && find.text('اعتمد هذا').evaluate().length == 1, 'the three choices');
    await show('max_offer_dark', HifzScreen(onTab: (_) {}), const Size(393, 852), dark: true);
    await show('max_offer_small', HifzScreen(onTab: (_) {}), const Size(320, 700));
    await t.tap(find.text('لاحقًا'));
    await t.pump(const Duration(milliseconds: 200));
    must(find.text('تنزيل الآن').evaluate().isEmpty, 'later hides it');
    // the next time «سمّع» is opened it is there again, until he keeps what he has
    await show('max_again', HifzScreen(onTab: (_) {}), const Size(393, 852));
    must(find.text('تنزيل الآن').evaluate().length == 1, 'it comes back the next time');
    await t.tap(find.text('اعتمد هذا'));
    await t.pump(const Duration(milliseconds: 200));
    must(find.text('تنزيل الآن').evaluate().isEmpty && a.numOf('maxKeep') == 1, 'keeping hides it for good');
    await show('max_kept', HifzScreen(onTab: (_) {}), const Size(393, 852));
    must(find.text('تنزيل الآن').evaluate().isEmpty, 'and it does not come back');
    MaxOffer.peek = 0;

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.join('\n'));
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
