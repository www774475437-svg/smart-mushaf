// Turning the mushaf's pages: a short flick turns one page, flicks one after another turn a page each
// though the page before has not come to rest, a slow pull of a fifth of the page turns it, a smaller
// one does not, and a touch in the middle of a turn does not send the page back.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/ui/page_flick.dart';

void main() {
  Future<PageController> pump(WidgetTester t, {int at = 10}) async {
    final pc = PageController(initialPage: at);
    final aim = PageAim();
    void down(PointerDownEvent e) {
      aim.downAt = e.timeStamp;
      aim.held = null;
      final pos = pc.position;
      final cur = pos.pixels / pos.viewportDimension;
      final near = cur.roundToDouble();
      final resting = (cur - near).abs() < 0.02;
      final tg = aim.target;
      aim.from = cur;
      aim.base = resting || tg == null || (tg - cur).abs() > 3.05 ? near : tg;
      if (resting) aim.target = null;
    }

    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: down,
        onPointerUp: (e) => aim.held = e.timeStamp - aim.downAt,
        child: PageView.builder(
          controller: pc,
          itemCount: 604,
          pageSnapping: false,
          physics: QuickPagePhysics(aim: aim),
          itemBuilder: (_, i) => ColoredBox(color: Colors.white, child: Center(child: Text('p$i'))),
        ),
      ),
    ));
    return pc;
  }

  testWidgets('a short quick flick turns one page', (t) async {
    final pc = await pump(t);
    await t.fling(find.byType(PageView), const Offset(-40, 0), 900);
    await t.pumpAndSettle();
    expect(pc.page, 11);
    await t.fling(find.byType(PageView), const Offset(40, 0), 900);
    await t.pumpAndSettle();
    expect(pc.page, 10);
  });

  testWidgets('flicks one after another turn a page each', (t) async {
    final pc = await pump(t);
    for (var k = 0; k < 4; k++) {
      await t.fling(find.byType(PageView), const Offset(-40, 0), 900);
      // the next flick comes before the page has come to rest
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pumpAndSettle();
    expect(pc.page, 14);
  });

  testWidgets('a slow pull of a fifth turns, a smaller one returns', (t) async {
    final pc = await pump(t);
    final w = t.getSize(find.byType(PageView)).width;
    var g = await t.startGesture(t.getCenter(find.byType(PageView)));
    for (var k = 0; k < 10; k++) {
      await g.moveBy(Offset(-w * 0.012, 0));
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.pump(const Duration(milliseconds: 300));
    // the finger stayed more than a second
    await g.up(timeStamp: const Duration(milliseconds: 1100));
    await t.pumpAndSettle();
    expect(pc.page, 10);
    g = await t.startGesture(t.getCenter(find.byType(PageView)));
    for (var k = 0; k < 10; k++) {
      await g.moveBy(Offset(-w * 0.03, 0));
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.pump(const Duration(milliseconds: 300));
    await g.up(timeStamp: const Duration(milliseconds: 1100));
    await t.pumpAndSettle();
    expect(pc.page, 11);
  });

  testWidgets('a touch in the middle of a turn does not send the page back', (t) async {
    final pc = await pump(t);
    await t.fling(find.byType(PageView), const Offset(-40, 0), 900);
    await t.pump(const Duration(milliseconds: 30));
    expect(pc.page! < 10.5, isTrue);
    final g = await t.startGesture(t.getCenter(find.byType(PageView)));
    await t.pump(const Duration(milliseconds: 40));
    await g.up();
    await t.pumpAndSettle();
    expect(pc.page, 11);
  });

  testWidgets('a flick back in the middle of a turn returns to the page', (t) async {
    final pc = await pump(t);
    await t.fling(find.byType(PageView), const Offset(-40, 0), 900);
    await t.pump(const Duration(milliseconds: 30));
    await t.fling(find.byType(PageView), const Offset(40, 0), 900);
    await t.pumpAndSettle();
    expect(pc.page, 10);
  });

  testWidgets('the ends hold, and a long pull still turns one page', (t) async {
    final pc = await pump(t, at: 0);
    await t.fling(find.byType(PageView), const Offset(60, 0), 900);
    await t.pumpAndSettle();
    expect(pc.page, 0);
    final w = t.getSize(find.byType(PageView)).width;
    await t.drag(find.byType(PageView), Offset(-w * 0.7, 0));
    await t.pumpAndSettle();
    expect(pc.page, 1);
  });

  testWidgets('a quick small move in place turns the page though its speed could not be read', (t) async {
    final pc = await pump(t);
    for (final (dx, want) in [(-30.0, 11.0), (-26.0, 12.0), (30.0, 11.0)]) {
      final g = await t.startGesture(t.getCenter(find.byType(PageView)));
      // one reading only between the touch and the letting go
      await g.moveBy(Offset(dx, 0), timeStamp: const Duration(milliseconds: 30));
      await g.up(timeStamp: const Duration(milliseconds: 45));
      await t.pumpAndSettle();
      expect(pc.page, want);
    }
  });

  testWidgets('a finger that rests, moves a little and leaves turns nothing', (t) async {
    final pc = await pump(t);
    final g = await t.startGesture(t.getCenter(find.byType(PageView)));
    await t.pump(const Duration(milliseconds: 500));
    await g.moveBy(const Offset(-30, 0), timeStamp: const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 300));
    await g.up(timeStamp: const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(pc.page, 10);
  });
}
