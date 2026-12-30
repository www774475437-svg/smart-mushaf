import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart' as m;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

import 'common.dart' show TurnsPages, Wide, WholePage;

/// Every page of the app opens in its own place, not from the side, and the very way the sections of
/// the bottom bar change: it comes clear, quickly, and nothing else moves (2026-12-28: it used to grow
/// from a little smaller under rounded corners while the page under it settled back and dimmed, which
/// a weaker phone could not keep up with, and read as a lag). Closing, the same the other way. A finger
/// drawn from the edge takes the page back with it, shrinking it as it follows the finger, and lets it
/// go or brings it back when the finger is lifted.
class MaterialPageRoute<T> extends m.MaterialPageRoute<T> {
  MaterialPageRoute({required super.builder, super.settings, super.maintainState, super.fullscreenDialog, super.allowSnapshotting});

  /// Its leaves turn under the finger: the edge of the screen belongs to them, and the page is left by its cross.
  final ValueNotifier<bool> noEdge = ValueNotifier<bool>(false);

  /// The name of the page this route shows, kept for the report of a fault: where the reader was.
  String? pageName;

  @override
  Widget buildContent(BuildContext context) {
    final w = super.buildContent(context);
    pageName ??= w.runtimeType.toString();
    if (w is TurnsPages && !noEdge.value) Future.microtask(() => noEdge.value = true);
    // on a tablet a page of lists keeps a comfortable width; a page of the mushaf takes the whole screen
    return w is WholePage ? w : Wide(child: w);
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 210);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 180);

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
        double scale, dx = 0, opacity;
        if (byFinger) {
          // drawn back by the finger: the page shrinks as it follows the finger to the side it was drawn
          final p = 1 - v;
          scale = 1 - 0.14 * p;
          dx = (rtl ? -1 : 1) * p * MediaQuery.sizeOf(context).width * 0.42;
          opacity = (1 - math.max(0.0, p - 0.7) / 0.3).clamp(0.0, 1.0);
        } else if (primary.status == AnimationStatus.reverse) {
          // going back: it clears, in one move from the first moment
          scale = 1;
          opacity = 1 - Curves.easeOut.transform(1 - v);
        } else {
          // coming: as a section of the bottom bar comes, already a third in sight and clearing quickly
          scale = 1;
          opacity = lerpDouble(0.3, 1.0, Curves.easeOut.transform(v))!;
        }
        // the page under the one opening: settles back a little and dims. When the page over it goes,
        // it comes forward the same way: quick to start and soft to rest (not gathering speed into a stop)
        final finger = byFinger || (Navigator.maybeOf(context)?.userGestureInProgress ?? false);
        // the page under moves only when a finger draws the one over it; otherwise it stays as it is
        final under = !finger ? 0.0 : Curves.easeOut.transform(u);
        final back = 1 - 0.05 * under;
        final round = byFinger || under > 0;
        return Stack(fit: StackFit.passthrough, children: [
          Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(dx, 0, 0)..multiply(Matrix4.diagonal3Values(scale * back, scale * back, 1)),
            child: Opacity(
              opacity: opacity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(round ? 44 : 0),
                clipBehavior: round ? Clip.antiAlias : Clip.none,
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
        child: ValueListenableBuilder<bool>(
          valueListenable: widget.route.noEdge,
          builder: (_, off, strip) => off ? const SizedBox.shrink() : strip!,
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
      ),
    ]);
  }
}
