import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../services/majlis_cloud.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'majlis_family.dart' show RoadRing;

/// The circle of a sheikh who asked for a number of students before it begins: how many have booked, and
/// the meeting before it. The sheikh may begin earlier; nothing here stops him.
class CircleStart extends StatefulWidget {
  final Sheikh s;

  /// Under it, for the sheikh: his button that begins with all who wait.
  final Widget? below;

  /// Hidden once the number is reached (for who only looks at the page).
  final bool hideFull;
  const CircleStart({super.key, required this.s, this.below, this.hideFull = false});
  @override
  State<CircleStart> createState() => _CircleStartState();
}

class _CircleStartState extends State<CircleStart> {
  late final _taken = MajlisCloud.I.taken(widget.s);

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    if (s.min <= 0 && s.meet.isEmpty) return const SizedBox.shrink();
    return StreamBuilder<(Set<String>, int)>(
      stream: _taken,
      builder: (context, v) {
        if (!v.hasData) return const SizedBox.shrink();
        final n = v.data!.$2, full = n >= s.min;
        if (widget.hideFull && full) return const SizedBox.shrink();
        final soft = softInk(context), brown = brownOf(context);
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SoftCard(
            radius: 22,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                if (s.min > 0) ...[
                  RoadRing(n: n.clamp(0, s.min), of: s.min, size: 92, on: brown, off: soft.withValues(alpha: 0.18)),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(full ? 'اكتمل عدد الحلقة' : 'الحلقة تنتظر اكتمال العدد'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(tr(full ? 'يبدأ الشيخ الحلقة في موعدها.' : 'تبدأ حين يكتمل العدد، وللشيخ أن يبدأ قبل ذلك.'), style: TextStyle(fontSize: 13, height: 1.7, color: soft)),
                  ]),
                ),
              ]),
              if (s.meet.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(children: [
                    Icon(Sf.event_available_rounded, size: 20, color: brown),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${tr('لقاء التعارف قبل البدء')}: ${s.meet}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.6))),
                  ]),
                ),
              if (widget.below != null) Padding(padding: const EdgeInsets.only(top: 12), child: widget.below!),
            ]),
          ),
        );
      },
    );
  }
}
