import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide showModalBottomSheet;
import 'common.dart' show MoreBelow, sheetTop, GlassCircle, isDark;
import 'sf.dart';
import '../services/tr.dart';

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
      builder: (c) => SheetPullClose(child: builder(c)),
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
    backgroundColor: Colors.transparent,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.22),
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    showDragHandle: false,
    useSafeArea: useSafeArea,
    // built under the glass, so that a sheet inside may take the glass's hand (SheetGrip)
    builder: (c) => GlassSheet(handle: showDragHandle ?? false, child: Builder(builder: builder)),
  );
}

/// The hand a glass sheet gives to a sheet inside it that rises and rests (a DraggableScrollableSheet):
/// that sheet takes this controller, and then the handle drawn in the glass moves it with the finger,
/// up to the top line, down to the middle, and away.
class SheetGrip extends InheritedWidget {
  final DraggableScrollableController ctl;
  const SheetGrip({super.key, required this.ctl, required super.child});
  static DraggableScrollableController? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<SheetGrip>()?.ctl;
  @override
  bool updateShouldNotify(SheetGrip old) => old.ctl != ctl;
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

  /// Whether a sheet inside took the controller: only then does the handle answer the finger itself
  /// (elsewhere the pull on the handle stays the sheet's own, as it always was).
  bool _grip = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _ctl.isAttached) setState(() => _grip = true);
    });
  }

  @override
  void dispose() {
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
    // a quick pull decides by its way; a slow one by where the sheet was left
    double? to;
    if (v < -700) {
      to = 1.0;
    } else if (v > 700) {
      to = at > 0.55 ? 0.5 : null;
    } else {
      to = at >= 0.75 ? 1.0 : (at >= 0.3 ? 0.5 : null);
    }
    if (to == null) {
      Navigator.of(context).maybePop();
    } else {
      _ctl.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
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
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [Color(0xE02A2A2E), Color(0xE61C1C1F)]
                      : const [Color(0xE6FBFBFD), Color(0xEBF2F2F7)],
                ),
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
                  Flexible(child: SheetGrip(ctl: _ctl, child: SheetPullClose(child: MoreBelow(child: child)))),
                ]),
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
