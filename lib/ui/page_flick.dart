import 'dart:math' as math;

import 'package:flutter/physics.dart' show SpringDescription, Simulation;
import 'package:flutter/widgets.dart';

/// Where a turn of the mushaf's page began, kept from the touch to the letting go: the place the pages
/// stood at under the finger ([from]), the page they were resting on or already going to ([base]), and
/// the page the last turn was sent to ([target]). All in pages, not in pixels.
class PageAim {
  double from = -1, base = -1;
  double? target;

  /// When the finger came down, and how long it stayed before it was lifted (null while it is down).
  Duration downAt = Duration.zero;
  Duration? held;
}

/// Turning the mushaf's pages: the page follows the finger closely and settles quickly and firmly,
/// with no slow drift at the end. A light, short flick is enough to turn it, and so is a slow pull of a
/// fifth of the page, and a quick small move in place; and flicks one after another turn a page each, though the page before has not come
/// to rest yet.
class QuickPagePhysics extends PageScrollPhysics {
  final PageAim aim;
  const QuickPagePhysics({required this.aim, super.parent});
  @override
  QuickPagePhysics applyTo(ScrollPhysics? ancestor) => QuickPagePhysics(aim: aim, parent: buildParent(ancestor));
  // the page is in its place in about an eighth of a second, with no swing past it
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.4, stiffness: 1000, ratio: 1.0);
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
    final held = aim.held;
    aim.held = null;
    // A very short flick leaves the phone too few readings of the finger to tell its speed (most of all
    // where the screen reads the finger less often), and it used to be taken for a touch and sent back.
    // A finger that came down, moved the page and left within a third of a second is a flick all the same.
    final quick = held != null && held < const Duration(milliseconds: 320) && (moved * span).abs() >= 2;
    final fast = velocity > tol.velocity || velocity < -tol.velocity;
    double to;
    if (fast || quick) {
      final dir = (fast ? velocity : moved) > 0 ? 1.0 : -1.0;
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
