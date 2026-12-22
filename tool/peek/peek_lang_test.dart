import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/lang_list.dart';
import 'package:smart_mushaf/services/lang_pack.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/tr.dart';

/// The interface's languages: the app must give every text the same id the translation
/// source (tool/i18n) gives it, or a downloaded pack would match nothing.
void main() {
  test('text ids are the ones the translation source gives', () {
    var n = 0;
    final dir = Directory('tool/i18n/src');
    for (final f in dir.listSync().whereType<File>().where((f) => f.uri.pathSegments.last.startsWith('app-'))) {
      for (final it in jsonDecode(f.readAsStringSync()) as List) {
        expect(LangPack.idOf(it[2] as String), it[0], reason: it[2] as String);
        n++;
      }
    }
    expect(n, greaterThan(2000));
  });

  test('languages and their fallbacks', () async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.I.init();
    expect(AppSettings.I.langSet, false);
    expect(tr('المصحف'), 'المصحف');
    AppSettings.I.lang = 'en';
    expect(tr('الإعدادات'), 'Settings');
    AppSettings.I.lang = 'fr';
    expect(tr('الإعدادات'), 'Réglages'); // written by hand
    expect(tr('النسخ الاحتياطي'), 'Backup'); // no pack yet: English
    expect(uiRtl, false);
    AppSettings.I.lang = 'sd';
    expect(uiRtl, true);
    AppSettings.I.lang = 'ku';
    expect(LangPack.code('ku'), 'ckb');
    expect(uiRtl, true);
    expect(LangPack.has('zht') && LangPack.has('tl') && LangPack.has('en') && !LangPack.has('he'), true);
    expect(kPackLangs.length, greaterThan(90));
    expect(LangPack.rank('ar') < LangPack.rank('en') && LangPack.rank('en') < LangPack.rank('xx'), true);
  });
}
