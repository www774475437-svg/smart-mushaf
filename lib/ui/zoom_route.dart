import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Where the last finger came down, and the box it pressed (a card, a row, a button), so a page
/// opened by that press grows out of the very same place and shrinks back into it when closed,
/// the way the phone's own apps open a cell.
class TapOrigin {
  TapOrigin._();
  static Rect? rect;
  static DateTime _at = DateTime(2000);
  static bool _on = false;

  /// Watches every press in the app (once, at start).
  static void install() {
    if (_on) return;
    _on = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_seen);
  }

  static void _seen(PointerEvent e) {
    if (e is! PointerDownEvent) return;
    try {
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final screen = view.physicalSize / view.devicePixelRatio;
      final hit = HitTestResult();
      WidgetsBinding.instance.hitTestInView(hit, e.position, e.viewId);
      Rect? best;
      for (final h in hit.path) {
        final t = h.target;
        if (t is! RenderBox || !t.attached || !t.hasSize) continue;
        final s = t.size;
        if (s.height < 44 || s.width < screen.width * 0.28) continue;
        if (s.width * s.height > screen.width * screen.height * 0.5) continue;
        best = t.localToGlobal(Offset.zero) & s;
        break;
      }
      rect = best ?? Rect.fromCenter(center: e.position, width: 120, height: 120);
      _at = DateTime.now();
    } catch (_) {
      rect = null;
    }
  }

  /// The box of a press made just now, if any (a page opened later, by itself, slides in as usual).
  static Rect? fresh() {
    final r = rect;
    if (r == null || DateTime.now().difference(_at).inMilliseconds > 700) return null;
    return r;
  }
}

class _Zoom {
  final Rect from;
  _Zoom(this.from);
}

final Expando<_Zoom> _zoomOf = Expando<_Zoom>();
final Expando<bool> _seenRoute = Expando<bool>();
int _zoomMoving = 0;

/// Pages open from the place pressed and close back into it; the edge swipe back keeps the
/// phone's own sliding page. A page opened with no press under it slides in as before.
class ZoomFromTapTransitions extends PageTransitionsBuilder {
  const ZoomFromTapTransitions();
  static const _cup = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (_seenRoute[route] != true) {
      _seenRoute[route] = true;
      final r = (route.isFirst || route.fullscreenDialog) ? null : TapOrigin.fresh();
      if (r != null) {
        _zoomOf[route] = _Zoom(r);
        TapOrigin.rect = null;
        var moving = false;
        void watch(AnimationStatus s) {
          final m = s == AnimationStatus.forward || s == AnimationStatus.reverse;
          if (m != moving) {
            moving = m;
            _zoomMoving += m ? 1 : -1;
          }
        }

        animation.addStatusListener(watch);
        watch(animation.status);
      }
    }
    final z = _zoomOf[route];
    final gesture = route.navigator?.userGestureInProgress ?? false;
    final below = _Held(secondaryAnimation, route);
    if (z == null || gesture) {
      return _cup.buildTransitions(route, context, animation, below, child);
    }
    // the swipe back stays live underneath; only the opening and closing take the zoom
    final still = _cup.buildTransitions(route, context, kAlwaysCompleteAnimation, below, child);
    return _ZoomBody(animation: animation, from: z.from, child: still);
  }
}

/// The page under a zooming one stays where it is (no sideways slip), as on the phone.
class _Held extends Animation<double> with AnimationWithParentMixin<double> {
  @override
  final Animation<double> parent;
  final PageRoute route;
  _Held(this.parent, this.route);
  @override
  double get value {
    if (_zoomMoving > 0 && !(route.navigator?.userGestureInProgress ?? false)) return 0;
    return parent.value;
  }
}

class _ZoomBody extends AnimatedWidget {
  final Rect from;
  final Widget child;
  const _ZoomBody({required Animation<double> animation, required this.from, required this.child}) : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final a = listenable as Animation<double>;
    final going = a.status == AnimationStatus.reverse;
    final t = (going ? Curves.easeInOutCubic : Curves.easeOutCubic).transform(a.value.clamp(0.0, 1.0));
    if (t >= 0.999) return child;
    final size = MediaQuery.sizeOf(context);
    final full = Offset.zero & size;
    final r = Rect.lerp(from, full, t)!;
    final s = (r.width / size.width).clamp(0.05, 1.0);
    final radius = 22.0 * (1 - t) + 34.0 * t * (1 - t);
    final fade = (a.value / 0.35).clamp(0.0, 1.0);
    return Stack(children: [
      Positioned.fromRect(
        rect: r,
        child: Opacity(
          opacity: fade,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12 * (1 - t)), blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minWidth: size.width,
                maxWidth: size.width,
                minHeight: size.height,
                maxHeight: size.height,
                child: Transform.scale(scale: s, alignment: Alignment.topCenter, child: child),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
