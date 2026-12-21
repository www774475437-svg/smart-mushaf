import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide showModalBottomSheet;
import 'common.dart' show MoreBelow;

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
  if (backgroundColor == Colors.transparent) {
    return m.showModalBottomSheet<T>(
      context: context,
      builder: builder,
      backgroundColor: backgroundColor,
      shape: shape,
      barrierColor: barrierColor,
      isScrollControlled: isScrollControlled,
      isDismissible: isDismissible,
      showDragHandle: showDragHandle,
      useSafeArea: useSafeArea,
    );
  }
  // a glass sheet never rises under the clock and the island at the top of the screen
  final screen = MediaQueryData.fromView(View.of(context));
  return m.showModalBottomSheet<T>(
    context: context,
    constraints: BoxConstraints(maxHeight: screen.size.height - screen.viewPadding.top - 10),
    backgroundColor: Colors.transparent,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.22),
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    showDragHandle: false,
    useSafeArea: useSafeArea,
    builder: (c) => GlassSheet(handle: showDragHandle ?? false, child: builder(c)),
  );
}

class GlassSheet extends StatelessWidget {
  final Widget child;
  final bool handle;
  const GlassSheet({super.key, required this.child, this.handle = false});

  @override
  Widget build(BuildContext context) {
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
                    Padding(
                      padding: const EdgeInsets.only(top: 9, bottom: 9),
                      child: Container(
                        width: 38,
                        height: 5,
                        decoration: BoxDecoration(color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.22), borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                  Flexible(child: MoreBelow(child: child)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
