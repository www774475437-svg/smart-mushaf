// The head of the main pages: its buttons never go missing, whatever page was opened over it and however it
// was left, and its title is not covered while the page refreshes.
import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/browse_kit.dart';
import 'package:smart_mushaf/ui/common.dart';

void main() {
  testWidgets('head', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => AppSettings.I.init());
    t.view.physicalSize = const Size(393 * 3, 852 * 3);
    t.view.devicePixelRatio = 3;
    final nav = GlobalKey<NavigatorState>();
    final tab = ValueNotifier(0);
    var done = Completer<void>();
    Widget page(String n) => HeadedList(
          head: BigHead(n, actions: [(CupertinoIcons.search, 'a', () {}), (CupertinoIcons.gear, 'b', () {})]),
          search: const Text('find'),
          onRefresh: () => done.future,
          children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$n $i'))],
        );
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      home: Scaffold(
        body: ValueListenableBuilder<int>(
          valueListenable: tab,
          builder: (_, i, __) => IndexedStack(index: i, children: [for (var k = 0; k < 2; k++) HeroMode(enabled: k == i, child: page('p$k'))]),
        ),
      ),
    ));
    bool seen() {
      // the pane is there, and nothing over it makes it clear
      final f = find.byType(HeadPane);
      if (f.evaluate().isEmpty) return false;
      return !t.widgetList<Opacity>(find.ancestor(of: f.first, matching: find.byType(Opacity))).any((o) => o.opacity == 0);
    }

    expect(seen(), isTrue);
    // a page with its own pane opens over it, then another section is chosen at the same moment
    nav.currentState!.push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(actions: [TopMorph(side: 'trail', child: const SizedBox(width: 80, height: 42))]), body: const SizedBox())));
    await t.pumpAndSettle();
    nav.currentState!.popUntil((r) => r.isFirst);
    tab.value = 1;
    await t.pumpAndSettle();
    tab.value = 0;
    await t.pumpAndSettle();
    expect(seen(), isTrue);

    // pulled down and let go: while it refreshes the title stands clear above the search
    final g = await t.startGesture(const Offset(200, 300));
    for (var i = 0; i < 14; i++) {
      await g.moveBy(const Offset(0, 26));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final title = t.getRect(find.text('p0').first), find0 = t.getRect(find.text('find').first);
    // ignore: avoid_print
    print('refreshing: title $title  search $find0');
    expect(title.top, greaterThan(60));
    expect(find0.top, greaterThan(title.bottom - 4));
    expect(seen(), isTrue);
    done.complete();
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final t2 = t.getRect(find.text('p0').first), f2 = t.getRect(find.text('find').first);
    // ignore: avoid_print
    print('after: title $t2  search $f2');
    expect(t2.top, lessThan(20));
    expect(f2.top, greaterThan(t2.bottom - 4));
    // scrolled up: the small bar with its buttons
    await t.drag(find.text('p0 3').first, const Offset(0, -400));
    await t.pumpAndSettle();
    expect(find.byType(HeadPane), findsWidgets);
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    done = Completer<void>()..complete();
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}
