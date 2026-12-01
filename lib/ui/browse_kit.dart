import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/settings.dart';
import 'common.dart';

/// The calm brown of the app's icons and marks.
Color brownOf(BuildContext c) => isDark(c) ? const Color(0xFFD2B27A) : const Color(0xFF8A5E24);

Color softInk(BuildContext c) => isDark(c) ? const Color(0xFFB9AE96) : const Color(0xFF8C8577);

/// A white rounded card with a faint shadow, the body of every page under «تصفح».
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.radius = 22});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Container(
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: dark ? null : const [BoxShadow(color: Color(0x0F5A4020), blurRadius: 12, offset: Offset(0, 3))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// A heading above a group of cards.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Rows of a list inside one card, each with a title and an arrow.
class RowsCard extends StatelessWidget {
  final List<(String, String?, VoidCallback)> rows;
  const RowsCard(this.rows, {super.key});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            InkWell(
              onTap: rows[i].$3,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 12, 15),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(rows[i].$1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                      if (rows[i].$2 != null)
                        Text(rows[i].$2!, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
                    ]),
                  ),
                  Icon(Icons.chevron_left_rounded, color: softInk(context)),
                ]),
              ),
            ),
            if (i < rows.length - 1) Divider(height: 1, indent: 18, endIndent: 18, color: dark ? Colors.white10 : Colors.black12),
          ],
        ]),
      ),
    );
  }
}

/// The size of the reading text in these pages, kept between visits.
double readSize() => AppSettings.I.numOf('readSize', 22).toDouble();

/// «ع ع»: a touch makes the text one step larger, and after the largest it goes back to the smallest.
class TextSizeButton extends StatelessWidget {
  const TextSizeButton({super.key});
  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'حجم الخط',
      onPressed: () {
        const steps = [18, 20, 22, 25, 28, 32];
        final now = AppSettings.I.numOf('readSize', 22);
        final i = steps.indexOf(now);
        AppSettings.I.setNum('readSize', steps[(i + 1) % steps.length]);
      },
      icon: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('ع', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: brownOf(context))),
        const SizedBox(width: 2),
        Text('ع', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: brownOf(context))),
      ]),
    );
  }
}

/// Small quiet buttons under a text: copy and share.
class CopyShare extends StatelessWidget {
  final String text;
  const CopyShare(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = softInk(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'نسخ',
        icon: Icon(Icons.copy_rounded, size: 19, color: c),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) toast(context, 'تم النسخ');
        },
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'مشاركة',
        icon: Icon(Icons.ios_share_rounded, size: 19, color: c),
        onPressed: () => Share.share(text),
      ),
    ]);
  }
}

/// A coloured rounded square with a white icon, for the cards of «استكشف».
class TintSquare extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const TintSquare(this.icon, this.color, {super.key, this.size = 42});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(icon, color: Colors.white, size: size * 0.55),
    );
  }
}

/// Shown while a data file is being read, and when it could not be read.
class LoadingBody extends StatelessWidget {
  final bool failed;
  const LoadingBody({super.key, this.failed = false});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: failed
          ? const Padding(padding: EdgeInsets.all(30), child: Text('تعذّر فتح هذا القسم', textAlign: TextAlign.center))
          : const CircularProgressIndicator(strokeWidth: 2.5),
    );
  }
}
