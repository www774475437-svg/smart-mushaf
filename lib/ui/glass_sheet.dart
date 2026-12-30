
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show VelocityTracker;
import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide showModalBottomSheet;
import 'common.dart' show FirstDrawn, MoreBelow, sheetTop, GlassCircle, behindGlass, isDark;
import 'sf.dart';
import '../services/lite.dart';
import '../services/tr.dart';

/// How a sheet goes: it leaves at an even pace, a little softer at the end, to the very foot of the screen. (Flutter's
/// own way back gathers speed all along: the half of the way took most of the time, and the rest was gone in two
/// frames, 2026-12-30.)
const Curve _kSheetGoes = Cubic(0.35, 0.5, 0.7, 0.9);
final AnimationStyle _kSheetWay = AnimationStyle(
  duration: const Duration(milliseconds: 290),
  reverseCurve: _kSheetGoes.flipped,
  reverseDuration: const Duration(milliseconds: 300),
);

/// Takes away the sheet [c] stands in, going on at the very pace the finger left it with ([speed], in points a
/// second, down); [height] is what is still seen of it.
void _leave(BuildContext c, {double speed = 0, double height = 0}) {
  final r = ModalRoute.of(c);
  if (r is m.ModalBottomSheetRoute && speed > 0 && height > 0) {
    // the pace of the curve's first moment is 1.43 of its whole way
    // ignore: invalid_use_of_protected_member
    r.controller?.reverseDuration = Duration(milliseconds: (height * 1430 / speed).clamp(170.0, 320.0).round());
  }
  Navigator.of(c).maybePop();
}

/// Every sheet that rises from the bottom of the app, as on the iPhone now: a pane of frosted glass that
/// floats a little inside the screen's edges with round corners all about it, its handle drawn in the glass.
/// A sheet that draws its own face (given a clear background) is left as it is.
Future<T?> showModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  ShapeBorder? shape,
  Color? barrierColor,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool? showDragHandle,
  bool useSafeArea = false,
}) {
  final screen = MediaQueryData.fromView(View.of(context));
  final limit = BoxConstraints(maxHeight: screen.size.height - sheetTop(context));
  if (backgroundColor == Colors.transparent) {
    return m.showModalBottomSheet<T>(
      context: context,
      constraints: limit,
      sheetAnimationStyle: _kSheetWay,
      builder: (c) => FirstDrawn(child: SheetPullClose(child: builder(c))),
      backgroundColor: backgroundColor,
      shape: shape,
      barrierColor: barrierColor,
      isScrollControlled: isScrollControlled,
      isDismissible: isDismissible,
      showDragHandle: showDragHandle,
      useSafeArea: useSafeArea,
    );
  }
  // a glass sheet never rises above the one line of every sheet, under the clock and the island
  return m.showModalBottomSheet<T>(
    context: context,
    constraints: limit,
    sheetAnimationStyle: _kSheetWay,
    backgroundColor: Colors.transparent,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.22),
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    showDragHandle: false,
    useSafeArea: useSafeArea,
    // built under the glass, so that a sheet inside may take the glass's hand (SheetGrip)
    builder: (c) => FirstDrawn(child: GlassSheet(handle: showDragHandle ?? false, child: Builder(builder: builder))),
  );
}

/// The hand a glass sheet gives to a sheet inside it that rises and rests ([OneSheet]): that sheet takes this
/// controller, and then the handle drawn in the glass moves it with the finger, up to the top line and away.
class SheetGrip extends InheritedWidget {
  final DraggableScrollableController ctl;
  final SheetRest rest;
  const SheetGrip({super.key, required this.ctl, required this.rest, required super.child});
  static SheetGrip? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<SheetGrip>();
  @override
  bool updateShouldNotify(SheetGrip old) => old.ctl != ctl;
}

/// Where a sheet rests now: where it opened, or the whole height once he has brought it there.
class SheetRest {
  double at = 1;
}

/// A sheet that comes and goes in one move: pulled down it goes away at once, and does not stop half way (he
/// asked it, 2026-12-29). One that opens lower than the top is brought to the top by a pull up, and from there too
/// a pull down takes it away.
class OneSheet extends StatefulWidget {
  final double initial;
  final ScrollableWidgetBuilder builder;
  const OneSheet({super.key, this.initial = 1.0, required this.builder});
  @override
  State<OneSheet> createState() => _OneSheetState();
}

class _OneSheetState extends State<OneSheet> {
  DraggableScrollableController? _own;
  late SheetRest _rest;
  late DraggableScrollableController _ctl;
  VelocityTracker? _speed;
  int _finger = -1;
  bool _gone = false;
  bool _set = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_set) return;
    _set = true;
    final g = SheetGrip.of(context);
    _ctl = g?.ctl ?? (_own = DraggableScrollableController());
    _rest = (g?.rest ?? SheetRest())..at = widget.initial;
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent e) {
    if (_finger >= 0) return;
    _finger = e.pointer;
    _speed = VelocityTracker.withKind(e.kind)..addPosition(e.timeStamp, e.position);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer == _finger) _speed?.addPosition(e.timeStamp, e.position);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = -1;
    final v = e is PointerUpEvent ? (_speed?.getVelocity().pixelsPerSecond.dy ?? 0) : 0.0;
    _speed = null;
    if (_gone || !_ctl.isAttached) return;
    final at = _ctl.size;
    // it has not left its place: the finger only moved what is in it
    if (at > _rest.at - 0.02) return;
    if (v > 350 || (at < _rest.at * 0.66 && v > -250)) {
      _gone = true;
      _leave(context, speed: v > 350 ? v : 0, height: _ctl.pixels);
      // the sheet's own way of settling to its smallest size begins with this same lift of the finger: it is
      // stopped, so that the sheet only goes down, as one piece
      Future.microtask(() {
        if (mounted && _ctl.isAttached) _ctl.jumpTo(_ctl.size);
      });
    }
  }

  bool _moved(DraggableScrollableNotification n) {
    if (n.extent > 0.985 && _rest.at < 1) setState(() => _rest.at = 1);
    return false;
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: NotificationListener<DraggableScrollableNotification>(
          onNotification: _moved,
          child: DraggableScrollableSheet(
            controller: _ctl,
            expand: false,
            initialChildSize: widget.initial,
            maxChildSize: 1.0,
            minChildSize: 0.2,
            snap: true,
            snapSizes: _rest.at < 1 ? [_rest.at] : const [],
            snapAnimationDuration: const Duration(milliseconds: 220),
            // Pulled down, the sheet goes lower with what is in it, and what is in it is not laid out again and again
            // in a smaller and smaller room: a long list lost its rows on the way, and the phone stood still for the
            // time of it (2026-12-30).
            builder: (c, sc) => ClipRect(
              child: CustomSingleChildLayout(delegate: _Whole(_ctl, _rest.at), child: widget.builder(c, sc)),
            ),
          ),
        ),
      );
}

/// What is in a sheet keeps the height it has at rest while the sheet is lower than that.
class _Whole extends SingleChildLayoutDelegate {
  final DraggableScrollableController ctl;
  final double rest;
  const _Whole(this.ctl, this.rest);
  @override
  Size getSize(BoxConstraints c) => c.biggest;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final full = ctl.isAttached ? ctl.sizeToPixels(rest) : 0.0;
    return BoxConstraints.tightFor(width: c.maxWidth, height: full > c.maxHeight ? full : c.maxHeight);
  }

  @override
  bool shouldRelayout(_Whole o) => o.rest != rest || o.ctl != ctl;
}

class GlassSheet extends StatefulWidget {
  final Widget child;
  final bool handle;
  const GlassSheet({super.key, required this.child, this.handle = false});

  @override
  State<GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<GlassSheet> {
  final _ctl = DraggableScrollableController();
  final _rest = SheetRest();

  /// Whether a sheet inside took the controller: only then does the handle answer the finger itself
  /// (elsewhere the pull on the handle stays the sheet's own, as it always was).
  bool _grip = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_ctl.isAttached) {
        setState(() => _grip = true);
        _ctl.addListener(_stir);
      }
    });
  }

  /// The pane is crystal when it is at rest: what lies behind shows through it, frosted. While it rises, falls or
  /// is drawn by the finger it wears its own even colour (nothing to frost, so nothing lags), and the one melts into
  /// the other.
  Animation<double>? _way;
  bool _rests = false;
  Timer? _still;

  void _stir() {
    _still?.cancel();
    if (_rests) setState(() => _rests = false);
    _still = Timer(const Duration(milliseconds: 180), _settle);
  }

  void _settle() {
    final r = _way == null || _way!.status == AnimationStatus.completed;
    if (mounted && r != _rests) setState(() => _rests = r);
  }

  void _onWay(AnimationStatus s) => _settle();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = ModalRoute.of(context)?.animation;
    if (identical(a, _way) && a != null) return;
    _way?.removeStatusListener(_onWay);
    _way = a;
    a?.addStatusListener(_onWay);
    _rests = a == null || a.status == AnimationStatus.completed;
  }

  @override
  void dispose() {
    _still?.cancel();
    _way?.removeStatusListener(_onWay);
    _ctl.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (!_ctl.isAttached) return;
    _ctl.jumpTo(_ctl.pixelsToSize(_ctl.pixels - d.delta.dy).clamp(0.0, 1.0).toDouble());
  }

  void _dragEnd(DragEndDetails d) {
    if (!_ctl.isAttached) return;
    final v = d.primaryVelocity ?? 0, at = _ctl.size;
    // a quick pull decides by its way; a slow one by where the sheet was left: up to the top, back to where it
    // rested, or away in one move
    final rest = _rest.at;
    if (v < -500 || (rest < 1 && at > (rest + 1) / 2)) {
      _ctl.animateTo(1.0, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    } else if (v > 400 || at < rest * 0.7) {
      _leave(context, speed: v > 400 ? v : 0, height: _ctl.pixels);
    } else {
      _ctl.animateTo(rest, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final handle = widget.handle;
    final dark = Theme.of(context).brightness == Brightness.dark;
    const r = BorderRadius.all(Radius.circular(34));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.4 : 0.12), blurRadius: 30, offset: const Offset(0, 10))],
        ),
        child: ClipRRect(
          borderRadius: r,
          // The blur of so wide a pane drawn again at every frame of its rise and its fall was a lag in them: so it
          // is frosted only at rest (see [_stir]).
          child: ValueListenableBuilder<bool>(
            valueListenable: Lite.on,
            builder: (context, lite, inner) {
              final clear = _rests && !lite;
              return Stack(children: [
                Positioned.fill(
                  child: BackdropFilter(
                    enabled: clear,
                    filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: dark
                            ? const [Color(0xC4262629), Color(0xD01A1A1D)]
                            : const [Color(0xCCF9F9FB), Color(0xD4F2F2F6)],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: clear ? 0 : 1,
                      // at the first move the even colour is there at once: while it was coming in, the frost had already
                      // gone, and what lies behind was seen sharp through the sheet for a moment (2026-12-30)
                      duration: Duration(milliseconds: clear ? 260 : 0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            // the very colour the crystal has at rest, so the one is not seen to turn into the other
                            colors: [
                              for (final c in dark ? const [Color(0xC4262629), Color(0xD01A1A1D)] : const [Color(0xCCF9F9FB), Color(0xD4F2F2F6)]) Color.alphaBlend(c, behindGlass(context)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                inner!,
              ]);
            },
            child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: r,
                border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.14 : 0.85), width: 1),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (handle)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: _grip ? _drag : null,
                      onVerticalDragEnd: _grip ? _dragEnd : null,
                      child: SizedBox(
                        width: double.infinity,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 9, bottom: 9),
                            child: Container(
                              width: 38,
                              height: 5,
                              decoration:
                                  BoxDecoration(color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.22), borderRadius: BorderRadius.circular(3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Flexible(child: SheetGrip(ctl: _ctl, rest: _rest, child: SheetPullClose(child: MoreBelow(child: child)))),
                ]),
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}


/// A list in a sheet, pulled down past its top, takes the whole sheet down and closes it, as on the
/// iPhone; the sheet's head (its handle, its title and what is about them) is dragged down as it is.
class SheetPullClose extends StatefulWidget {
  final Widget child;
  const SheetPullClose({super.key, required this.child});
  @override
  State<SheetPullClose> createState() => _SheetPullCloseState();
}

class _SheetPullCloseState extends State<SheetPullClose> {
  double _pull = 0;
  bool _gone = false;

  void _close() {
    if (_gone) return;
    _gone = true;
    Navigator.of(context).maybePop();
  }

  bool _on(ScrollNotification n) {
    if (_gone || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _pull = 0;
    if (n is ScrollUpdateNotification && n.dragDetails != null) {
      // the bounce of the iPhone: the list itself goes below its top
      if (n.metrics.pixels < n.metrics.minScrollExtent - 72) _close();
    } else if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      // the hard edge of Android: what the finger pulls past the top is counted
      _pull -= n.overscroll;
      if (_pull > 72) _close();
    } else if (n is ScrollEndNotification) {
      _pull = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(onNotification: _on, child: widget.child);
}

/// The head of a sheet, the same in every sheet: the way out in its glass circle on one side, the title
/// (and a line under it) in the middle, and the sheet's own button, if it has one, on the other side.
class SheetHeader extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? action;
  final VoidCallback? onClose;
  const SheetHeader({super.key, required this.title, this.sub, this.action, this.onClose});

  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      child: Row(children: [
        SizedBox(width: 88, child: Align(alignment: AlignmentDirectional.centerStart, child: action ?? const SizedBox())),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, maxLines: 1, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
            ),
            if (sub != null)
              Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: ink.withValues(alpha: 0.6))),
          ]),
        ),
        SizedBox(
          width: 88,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: GlassCircle(Sf.close_rounded, size: 44, tip: tr('إغلاق'), onTap: onClose ?? () => Navigator.of(context).maybePop()),
          ),
        ),
      ]),
    );
  }
}
