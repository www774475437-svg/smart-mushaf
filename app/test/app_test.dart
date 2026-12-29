import 'dart:convert';
import 'package:ajwiba/data/api.dart';
import 'package:ajwiba/main.dart';
import 'package:ajwiba/screens/fatwa_screen.dart';
import 'package:ajwiba/services/prefs.dart';
import 'package:ajwiba/widgets/fatwa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> f(int id) => {'id': id, 'title': 'حكم المسألة $id', 'question': 'ما حكم كذا؟', 'summary': '', 'answer': 'قال ابن تيمية: «كلام طويل». وانظر الفتوى رقم 1002.', 'chapter': 'taharah', 'chapter_name': 'الطهارة', 'sheikh': 'سلمان بن صالح العماد', 'sheikh_title': 'الشيخ', 'sheikh_id': 1, 'views': 9, 'published_at': 1798000000000, 'dates': {'h': '20 رجب 1448 هـ'}, 'refs': [{'id': 1002, 'title': 'فتوى محال إليها'}], 'back': [], 'related': []};
http.Response js(Object o) => http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json; charset=utf-8'});
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefs.I.load();
    Api.I.client = MockClient((r) async => switch (r.url.path) {
          '/api/home' => js({'fresh': [f(1001)], 'read': [f(1001)], 'featured': [], 'chapters': [{'id': 'taharah', 'name': 'الطهارة', 'n': 1, 'subs': []}], 'sheikhs': [{'id': 1, 'name': 'سلمان بن صالح العماد', 'title': 'الشيخ', 'n': 1, 'accepts': 1, 'links': []}], 'sessions': [], 'notice': ''}),
          _ when r.url.path.startsWith('/api/fatwa/') => js(f(1001)),
          _ => js({'items': []}),
        });
  });
  testWidgets('الرئيسية تفتح وفيها الفتوى، ثم تفتح الفتوى', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const App());
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('حكم المسألة 1001'), findsWidgets);
    expect(find.text('اللوحة'), findsNothing);
    await t.tap(find.text('حكم المسألة 1001').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(FatwaScreen), findsOneWidget);
    expect(find.text('أجاب عنها'), findsOneWidget);
    expect(find.text('الجواب'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
  testWidgets('رقم الفتوى رابط إن كان من المحال إليها وحده', (t) async {
    var got = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RichAnswer('انظر الفتوى 1002 وسنة 1445', refs: const {1002}, onRef: (n) => got = n))));
    final r = t.widgetList<RichText>(find.byType(RichText)).map((e) => e.text.toPlainText()).join();
    expect(r, contains('1445'));
    await t.tapOnText(find.textRange.ofSubstring('1002'));
    expect(got, 1002);
  });
}
