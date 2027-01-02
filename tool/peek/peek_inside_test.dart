import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/offline_asr.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/max_gate.dart';

/// «الفوري برو» inside the app: laid out whole from the app itself with no internet, never asked for, never laid over a
/// newer one, and the model he recites with unless he chose another.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the model inside the app', () async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
    await AppSettings.I.init();
    final d = Directory.systemTemp.createTempSync('asr_in');
    OfflineAsr.testDir = d.path;
    final a = OfflineAsr.I;
    expect(await a.installed('max'), isFalse);
    OfflineAsr.testInside = true;
    // an unfinished download of before is cleared, and two who ask together lay it out once
    Directory('${d.path}/asr_max').createSync(recursive: true);
    File('${d.path}/asr_max/model.int8.onnx.part').writeAsStringSync('half');
    expect(await Future.wait([a.installed('max'), a.installed('max')]), [true, true]);
    expect(File('${d.path}/asr_max/model.int8.onnx').lengthSync(), 36081762);
    expect(File('${d.path}/asr_max/tokens.txt').lengthSync(), 180);
    expect(File('${d.path}/asr_max/model.int8.onnx.part').existsSync(), isFalse);
    expect(await a.installed('ctc'), isFalse, reason: 'the lighter one is not inside the app any more');
    // our site lists the same one: it is not newer, and nothing is asked
    AppSettings.I.setText('asrMax', jsonEncode({'v': 1, 'name': 'quran-asr-small', 'files': [{'name': 'model.int8.onnx', 'bytes': 36081762, 'parts': ['https://x/a']}, {'name': 'tokens.txt', 'bytes': 180, 'parts': ['https://x/b']}]}));
    expect(await a.maxStale(), isFalse);
    expect(a.maxName, 'الفوري برو', reason: 'the name of a file is not shown to readers');
    expect(await MaxGate.due(), isFalse);
    // a damaged copy is laid out anew
    File('${d.path}/asr_max/model.int8.onnx').writeAsStringSync('x');
    expect(await a.installed('max'), isTrue);
    expect(File('${d.path}/asr_max/model.int8.onnx').lengthSync(), 36081762);
    // a newer one brought from our site is left as it is
    File('${d.path}/asr_max/model.int8.onnx').writeAsStringSync('newer');
    File('${d.path}/asr_max/ok').writeAsStringSync(jsonEncode({'v': 2, 'files': [{'name': 'model.int8.onnx', 'bytes': 5, 'parts': ['https://x/a']}, {'name': 'tokens.txt', 'bytes': 180, 'parts': ['https://x/b']}]}));
    expect(await a.installed('max'), isTrue);
    expect(File('${d.path}/asr_max/model.int8.onnx').readAsStringSync(), 'newer');
    // who recites with what
    expect(OfflineAsr.best({}), 'max');
    expect(OfflineAsr.best({'ctc', 'max'}), 'max');
    OfflineAsr.tight = true;
    expect(OfflineAsr.best({'ctc', 'max'}), 'ctc', reason: 'a weak phone keeps the lighter one it has');
    expect(OfflineAsr.best({'max'}), 'max');
    OfflineAsr.tight = false;
    AppSettings.I.tasModel = 'ctc';
    expect(OfflineAsr.best({'ctc', 'max'}), 'ctc', reason: 'what he chose himself stays');
    expect(OfflineAsr.best({'max'}), 'max');
    OfflineAsr.testDir = null;
    OfflineAsr.testInside = false;
    d.deleteSync(recursive: true);
  });
}
