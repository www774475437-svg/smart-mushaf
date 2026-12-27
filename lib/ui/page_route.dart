import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart' as m;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

/// Every page of the app opens in its own place, not from the side: it rises out of the middle of the
/// screen, growing from a little smaller and coming clear, while the page under it settles back a touch
/// and dims; closing, the same the other way. A finger drawn from the edge takes the page back with it,
/// shrinking it as it follows the finger, and lets it go or brings it back when the finger is lifted.
class MaterialPageRoute<T> extends m.MaterialPageRoute<T> {
  MaterialPageRoute({required super.builder, super.settings, super.maintainState, super.fullscreenDialog, super.allowSnapshotting});

  /// The name of the page this route shows, kept for the report of a fault: where the reader was.
  String? pageName;

  @override
  Widget buildContent(BuildContext context) {
    final w = super.buildContent(context);
    pageName ??= w.runtimeType.toString();
    return w;
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  bool get _canSwipeBack {
    if (isFirst || willHandlePopInternally || fullscreenDialog) return false;
    if (popDisposition == RoutePopDisposition.doNotPop) return false;
    if (navigator?.userGestureInProgress ?? true) return false;
    return animation?.status == AnimationStatus.completed && secondaryAnimation?.status == AnimationStatus.dismissed;
  }

  void _dragStart() => navigator?.didStartUserGesture();

  void _dragUpdate(double delta) {
    final c = controller;
    if (c != null) c.value = (c.value - delta).clamp(0.0, 1.0);
  }

  void _dragEnd(double velocity) {
    final c = controller;
    final nav = navigator;
    if (c == null || nav == null) return;
    // a quick flick decides by its way; a slow lift by how far the page has gone
    final keep = velocity.abs() >= 1.0 ? velocity < 0 : c.value > 0.5;
    if (keep) {
      c.animateTo(1.0, duration: Duration(milliseconds: (300 * (1 - c.value) + 120).round()), curve: Curves.easeOutCubic);
    } else {
      HapticFeedback.selectionClick();
      nav.pop();
      if (c.isAnimating) {
        c.animateBack(0.0, duration: Duration(milliseconds: (300 * c.value + 120).round()), curve: Curves.easeOutCubic);
      }
    }
    if (c.isAnimating) {
      late AnimationStatusListener done;
      done = (_) {
        nav.didStopUserGesture();
        c.removeStatusListener(done);
      };
      c.addStatusListener(done);
    } else {
      nav.didStopUserGesture();
    }
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return _EdgeSwipe(
      route: this,
      child: InPlacePage(primary: animation, secondary: secondaryAnimation, gesture: () => navigator?.userGestureInProgress ?? false, child: child),
    );
  }
}

/// How a page comes and goes in its own place (used by every page of the app, and by the pages the
/// theme builds).
class InPlacePage extends StatelessWidget {
  final Animation<double> primary, secondary;
  final bool Function()? gesture;
  final Widget child;
  const InPlacePage({super.key, required this.primary, required this.secondary, this.gesture, required this.child});

  // quick to start, long and soft to settle, as the phone's own springs
  static const Curve _grow = Cubic(0.2, 0.85, 0.25, 1.0);

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: Listenable.merge([primary, secondary]),
      child: RepaintBoundary(child: child),
      builder: (context, child) {
        final v = primary.value;
        final u = secondary.value.clamp(0.0, 1.0);
        final byFinger = gesture?.call() ?? false;
        final moving = v < 1;
        double scale, dx = 0, opacity;
        if (byFinger) {
          // drawn back by the finger: the page shrinks as it follows the finger to the side it was drawn
          final p = 1 - v;
          scale = 1 - 0.14 * p;
          dx = (rtl ? -1 : 1) * p * MediaQuery.sizeOf(context).width * 0.42;
          opacity = (1 - math.max(0.0, p - 0.7) / 0.3).clamp(0.0, 1.0);
        } else if (primary.status == AnimationStatus.reverse) {
          // going back: the way it came, the other way round, and in one move from the first moment.
          // It clears at once while it settles back a touch (it used to shrink first, whole and in
          // sight, and only then clear: two moves, which read as a waver)
          final p = 1 - v;
          scale = lerpDouble(1.0, 0.94, Curves.easeOut.transform(p))!;
          opacity = 1 - Curves.easeOut.transform((p / 0.55).clamp(0.0, 1.0));
        } else {
          scale = lerpDouble(0.9, 1.0, _grow.transform(v))!;
          opacity = Curves.easeOut.transform((v / 0.55).clamp(0.0, 1.0));
        }
        // the page under the one opening: settles back a little and dims. When the page over it goes,
        // it comes forward the same way: quick to start and soft to rest (not gathering speed into a stop)
        final finger = byFinger || (Navigator.maybeOf(context)?.userGestureInProgress ?? false);
        final under = secondary.status == AnimationStatus.reverse && !finger ? 1 - Curves.easeOut.transform(1 - u) : Curves.easeOut.transform(u);
        final back = 1 - 0.05 * under;
        return Stack(fit: StackFit.passthrough, children: [
          Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(dx, 0, 0)..multiply(Matrix4.diagonal3Values(scale * back, scale * back, 1)),
            child: Opacity(
              opacity: opacity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(moving || under > 0 ? 44 : 0),
                clipBehavior: moving || under > 0 ? Clip.antiAlias : Clip.none,
                child: child,
              ),
            ),
          ),
          Positioned.fill(child: IgnorePointer(child: ColoredBox(color: const Color(0xFF000000).withValues(alpha: 0.16 * under)))),
        ]);
      },
    );
  }
}

/// The strip along the edge the way back is at (the right in Arabic): a finger drawn from it takes the
/// page back.
class _EdgeSwipe extends StatefulWidget {
  final MaterialPageRoute route;
  final Widget child;
  const _EdgeSwipe({required this.route, required this.child});
  @override
  State<_EdgeSwipe> createState() => _EdgeSwipeState();
}

class _EdgeSwipeState extends State<_EdgeSwipe> {
  bool _on = false;

  @override
  Widget build(BuildContext context) {
    // the first page and a page that closes with its cross have no way back to draw
    if (widget.route.isFirst || widget.route.fullscreenDialog) return widget.child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final w = MediaQuery.sizeOf(context).width;
    final edge = math.max(MediaQuery.paddingOf(context).left, MediaQuery.paddingOf(context).right) + 22;
    double toward(double dx) => (rtl ? -dx : dx) / w;
    return Stack(fit: StackFit.passthrough, children: [
      widget.child,
      PositionedDirectional(
        start: 0,
        top: 0,
        bottom: 0,
        width: edge,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            if (!widget.route._canSwipeBack) return;
            _on = true;
            widget.route._dragStart();
          },
          onHorizontalDragUpdate: (d) {
            if (_on) widget.route._dragUpdate(toward(d.delta.dx));
          },
          onHorizontalDragEnd: (d) {
            if (!_on) return;
            _on = false;
            widget.route._dragEnd(toward(d.velocity.pixelsPerSecond.dx));
          },
          onHorizontalDragCancel: () {
            if (!_on) return;
            _on = false;
            widget.route._dragEnd(0);
          },
        ),
      ),
    ]);
  }
}
