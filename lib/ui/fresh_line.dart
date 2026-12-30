import 'package:flutter/material.dart' hide Icon;

import '../services/settings.dart';
import '../services/tr.dart';
import 'browse_kit.dart' show softInk;
import 'common.dart' show ar;

/// An hour as it is said: «2:43 م», with its day before it where it is not today's.
String freshHour(int ms, {DateTime? now}) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms), n = now ?? DateTime.now();
  final h = '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${tr(t.hour < 12 ? 'ص' : 'م')}';
  return t.year == n.year && t.month == n.month && t.day == n.day ? h : '${ar(t.day)}/${ar(t.month)} $h';
}

/// «آخر تحديث 2:43 م»: when the numbers under it were brought, the same line on every page of the developer's that
/// has numbers. [part]: some of them, or the new ones, could not be brought, and what is shown is of that hour.
class FreshLine extends StatelessWidget {
  final int at;
  final bool part, busy;
  final EdgeInsets padding;
  const FreshLine(this.at, {super.key, this.part = false, this.busy = false, this.padding = const EdgeInsets.fromLTRB(6, 0, 6, 10)});

  @override
  Widget build(BuildContext context) {
    if (at <= 0) return const SizedBox.shrink();
    final soft = softInk(context);
    final more = busy ? tr('يتجدد الآن…') : (part ? tr('تعذّر تجديد بعضها') : '');
    return Padding(
      padding: padding,
      child: Text('${tr('آخر تحديث')} ${freshHour(at)}${more.isEmpty ? '' : ' • $more'}',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.5, fontWeight: FontWeight.w700, color: part && !busy ? const Color(0xFFB07A2A) : soft)),
    );
  }
}
