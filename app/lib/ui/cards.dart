
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';

import '../theme.dart';
import 'kit.dart';
import 'sf.dart';

/// A white card; with [tint] a breath of that colour melts into it from one corner.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding, margin;
  final VoidCallback? onTap;
  final double radius;
  final Color? tint;
  const SoftCard(
      {super.key, required this.child, this.padding = const EdgeInsets.all(16), this.margin = EdgeInsets.zero, this.onTap, this.radius = 24, this.tint});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context), face = Pal.card(context), t = tint;
    final box = Container(
      decoration: BoxDecoration(
        color: t == null ? face : null,
        gradient: t == null
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color.alphaBlend(t.withValues(alpha: dark ? .26 : .13), face), face]),
        borderRadius: BorderRadius.circular(radius),
        border: t == null ? null : Border.all(color: t.withValues(alpha: dark ? .26 : .16)),
        boxShadow: dark ? null : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
                child: Padding(padding: padding, child: child)),
      ),
    );
    return Padding(padding: margin, child: onTap == null ? box : Pulse(low: .97, child: box));
  }
}

/// A round face: a colour that deepens downwards, a bright rim, and a soft shadow under it.
class Orb extends StatelessWidget {
  final IconData? icon;
  final Color color;
  final double size;
  final Widget? child;
  const Orb(this.icon, this.color, {super.key, this.size = 50, this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, .18)!, color]),
          border: Border.all(color: Colors.white.withValues(alpha: isDark(context) ? .35 : .92), width: 2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .14), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: child ?? Icon(icon!, color: Colors.white, size: size * .48),
      );
}
