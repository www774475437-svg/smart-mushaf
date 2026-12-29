import 'package:flutter/material.dart' hide Icon;
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../ui/kit.dart' show toast;
import '../ui/sf.dart';

const kGoldChip = Color(0xFFB4552D);

Future<void> openUrl(BuildContext c, String url) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  if (c.mounted) toast(c, 'تعذّر فتح الرابط', bad: true);
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 42, color: Pal.muted(context)),
            const SizedBox(height: 14),
            Text(text, textAlign: TextAlign.center, style: TextStyle(fontFamily: kUiFont, color: Pal.muted(context), fontSize: 16, height: 1.7)),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}
