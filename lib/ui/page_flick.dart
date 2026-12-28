import 'dart:math' as math;

import 'package:flutter/physics.dart' show SpringDescription, Simulation;
import 'package:flutter/widgets.dart';

/// Where a turn of the mushaf's page began, kept from the touch to the letting go: the place the pages
/// stood at under the finger ([from]), the page they were resting on or already going to ([base]), and
/// the page the last turn was sent to ([target]). All in pages, not in pixels.
class PageAim {
  double from = -1, base = -1;
  double? target;
}

/// Turning the mushaf's pages: the page follows the finger closely and settles quickly and firmly,
/// with no slow drift at the end. A light, short flick is enough to turn it, and so is a slow pull of a
/// fifth of the page; and flicks one after another turn a page each, though the page before has not come
/// to rest yet.
class QuickPagePhysics extends PageScrollPhysics {
  final PageAim aim;
  const QuickPagePhysics({required this.aim, super.parent});
  @override
  QuickPagePhysics applyTo(ScrollPhysics? ancestor) => QuickPagePhysics(aim: aim, parent: buildParent(ancestor));
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.4, stiffness: 560, ratio: 1.0);
  @override
  double get minFlingVelocity => 60;
  @override
  double get minFlingDistance => 6;
  @override
  double get dragStartDistanceMotionThreshold => 2;

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) || (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tol = toleranceFor(position);
    final span = position.viewportDimension;
    if (span <= 0) return null;
    final cur = position.pixels / span;
    final near = cur.roundToDouble();
    var from = aim.from, base = aim.base;
    // no touch came before this (the screen changed its size, or the pages were moved by the app): the
    // pages go to the nearest one, as they always did
    if (from < 0 || (cur - from).abs() > 1.2 || (base - cur).abs() > 3.6) {
      from = cur;
      base = near;
    }
    // what a touch left is used once
    aim.from = aim.base = -1;
    final moved = cur - from;
    double to;
    if (velocity > tol.velocity || velocity < -tol.velocity) {
      final dir = velocity > 0 ? 1.0 : -1.0;
      final usual = (cur + 0.5 * dir).roundToDouble();
      // a flick the way the finger went turns one page on from where the pages were going
      to = moved * dir >= -0.02 ? (dir > 0 ? math.max(usual, base + 1) : math.min(usual, base - 1)) : usual;
    } else if (moved.abs() >= 0.2) {
      // a slow pull: a fifth of the page is enough
      to = moved > 0 ? math.max(near, base + 1) : math.min(near, base - 1);
    } else {
      // touched and let go: the pages go on to where they were going
      to = base;
    }
    final target = (to * span).clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    aim.target = target / span;
    if (target != position.pixels) return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tol);
    return null;
  }
}
