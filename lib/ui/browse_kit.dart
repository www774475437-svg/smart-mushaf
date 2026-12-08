import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/settings.dart';
import 'common.dart';

/// The calm brown of the app's icons and marks.
Color brownOf(BuildContext c) => accentOf(isDark(c));

Color softInk(BuildContext c) => isDark(c) ? const Color(0xFFB9AE96) : const Color(0xFF8C8577);

/// The two sections keep their own hue at the same depth: gold for the adhkar, green for the supplications.
const Color adhkarTone = Color(0xFFB07A2A);
const Color duaTone = Color(0xFF2F6F5E);

/// [tone] laid softly over the card surface.
Color tintOf(BuildContext c, Color tone, [double a = 0.10]) =>
    Color.alphaBlend(tone.withValues(alpha: isDark(c) ? a * 1.6 : a), Theme.of(c).colorScheme.surface);

/// The page background with a breath of [tone].
Color pageTint(BuildContext c, Color tone) =>
    Color.alphaBlend(tone.withValues(alpha: isDark(c) ? 0.07 : 0.06), Theme.of(c).scaffoldBackgroundColor);

/// A white rounded card with a faint shadow, the body of every page under «تصفح».
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;

  /// A colour that melts into the white from one corner, as on the adhkar and dua cards.
  final Color? tint;
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.radius = 22, this.tint});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = color ?? Theme.of(context).colorScheme.surface;
    final t = tint;
    final box = Container(
      decoration: BoxDecoration(
        color: t == null ? face : null,
        gradient: t == null
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [Color.alphaBlend(t.withValues(alpha: dark ? 0.26 : 0.13), face), face],
              ),
        borderRadius: BorderRadius.circular(radius),
        border: t == null ? null : Border.all(color: t.withValues(alpha: dark ? 0.26 : 0.16)),
        boxShadow: dark ? null : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return onTap == null ? box : Pulse(low: 0.97, child: box);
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
        Expanded(child: Text(tr(text), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Rows of a list inside one card, each with a title and an arrow.
class RowsCard extends StatelessWidget {
  final List<(String, String?, VoidCallback)> rows;
  final Color? tone;
  const RowsCard(this.rows, {super.key, this.tone});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        color: tone == null ? null : tintOf(context, tone!, 0.10),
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
                      Text(tr(rows[i].$1), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                      if (rows[i].$2 != null)
                        Text(tr(rows[i].$2!), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
                    ]),
                  ),
                  FwdIcon(color: tone ?? softInk(context)),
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
      tooltip: tr('حجم الخط'),
      onPressed: () {
        const steps = [18, 20, 22, 25, 28, 32];
        final now = AppSettings.I.numOf('readSize', 22);
        final i = steps.indexOf(now);
        AppSettings.I.setNum('readSize', steps[(i + 1) % steps.length]);
      },
      icon: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(tr('ع'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: brownOf(context))),
        const SizedBox(width: 2),
        Text(tr('ع'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: brownOf(context))),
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
        tooltip: tr('نسخ'),
        icon: Icon(Icons.copy_rounded, size: 19, color: c),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) toast(context, tr('تم النسخ'));
        },
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tr('مشاركة'),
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
          ? Padding(padding: EdgeInsets.all(30), child: Text(tr('تعذّر فتح هذا القسم'), textAlign: TextAlign.center))
          : const CircularProgressIndicator(strokeWidth: 2.5),
    );
  }
}

/// The top of a main page: its name large, and a white pill of small buttons at the other end.
class BigHead extends StatelessWidget {
  final String title;
  final List<(IconData, String, VoidCallback)> actions;
  const BigHead(this.title, {super.key, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 16, 4),
      child: Row(children: [
        Expanded(child: Text(tr(title), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.3))),
        if (actions.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(26),
              boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x145A4020), blurRadius: 12, offset: Offset(0, 3))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final a in actions) IconButton(tooltip: a.$2, onPressed: a.$3, icon: Icon(a.$1)),
            ]),
          ),
      ]),
    );
  }
}

/// A main page: its big title and buttons stay at the top while what is under them scrolls.
class HeadedList extends StatelessWidget {
  final Widget head;
  final EdgeInsetsGeometry? padding;
  final List<Widget> children;
  const HeadedList({super.key, required this.head, this.padding, required this.children});
  @override
  Widget build(BuildContext context) => Column(children: [
        head,
        Expanded(child: ListView(padding: padding, children: children)),
      ]);
}

/// A card of rows, each with a leading widget, a title, a line under it and something at its end.
class ListCard extends StatelessWidget {
  final List<Widget> rows;
  const ListCard(this.rows, {super.key});
  @override
  Widget build(BuildContext context) {
    final line = isDark(context) ? Colors.white10 : Colors.black12;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1) Divider(height: 1, indent: 18, endIndent: 18, color: line),
          ],
        ]),
      ),
    );
  }
}

/// One row of a [ListCard].
class RowTile extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const RowTile({super.key, this.leading, required this.title, this.sub, this.trailing, this.onTap, this.onLongPress});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 10, 12),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
              if (sub != null && sub!.isNotEmpty)
                Text(tr(sub!),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
          trailing ?? (onTap == null ? const SizedBox.shrink() : FwdIcon(color: softInk(context))),
        ]),
      ),
    );
  }
}

/// The room a main page leaves at its end so its last card clears the floating bar.
double barRoom(BuildContext c) => MediaQuery.of(c).padding.bottom + 24;
