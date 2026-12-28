import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon;

import '../services/readers.dart';
import '../services/refs.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'readers_dev.dart' show kGuestGreen;
import 'sf.dart';

/// One who is in the contest, as the developer's tree shows him: his name (or his number), his land, his
/// own mark, the mark he came by, and when he came.
class TreeMan {
  final String id, name, land, mark, by;
  final int at;
  const TreeMan(this.id, this.name, this.land, this.mark, this.by, this.at);
}

/// «من دعا من», in the developer's «إحصاءات المسابقة»: each one who brought others stands at the head of
/// his own card, the two newest he brought stand smaller under him, and under them a small head that
/// opens the rest in the same page. One of those he brought who has brought others himself opens the
/// same way, under his own row. Read from the papers the contest already keeps (umrah and umrahBy).
class UmrahTreeTab extends StatefulWidget {
  const UmrahTreeTab({super.key});

  /// For the pictures only.
  static List<TreeMan>? peek;
  @override
  State<UmrahTreeTab> createState() => _UmrahTreeTabState();
}

class _UmrahTreeTabState extends State<UmrahTreeTab> {
  Map<String, List<TreeMan>> _kids = const {};
  List<TreeMan> _heads = const [];
  int _alone = 0;
  bool _busy = true, _failed = false;
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _build(List<TreeMan> all) {
    final marks = {for (final m in all) if (m.mark.isNotEmpty) m.mark};
    final kids = <String, List<TreeMan>>{};
    var alone = 0;
    for (final m in all) {
      if (m.by.isNotEmpty && m.by != m.mark && (marks.contains(m.by) || isDevMark(m.by))) {
        (kids[m.by] ??= []).add(m);
      } else {
        alone++;
      }
    }
    for (final l in kids.values) {
      l.sort((a, b) => b.at.compareTo(a.at));
    }
    final heads = <TreeMan>[
      for (final m in all) if (m.mark.isNotEmpty && kids[m.mark] != null) m,
      // his own links are not in the contest: each stands as a head by its name
      for (final k in kids.keys)
        if (isDevMark(k)) TreeMan('dev:$k', DevLinks.I.nameOf(k).isEmpty ? 'رابط المطوّر' : DevLinks.I.nameOf(k), '', k, '', 0),
    ]..sort((a, b) => kids[b.mark]!.length.compareTo(kids[a.mark]!.length));
    _kids = kids;
    _heads = heads;
    _alone = alone;
  }

  Future<void> _load() async {
    final k = UmrahTreeTab.peek;
    if (k != null) {
      _build(k);
      _busy = false;
      return;
    }
    setState(() => _busy = true);
    try {
      final db = FirebaseFirestore.instance;
      const fresh = GetOptions(source: Source.server);
      final us = await db.collection('umrah').get(fresh), bs = await db.collection('umrahBy').get(fresh);
      try {
        await DevLinks.I.load();
      } catch (_) {}
      final by = {for (final d in bs.docs) d.id: d.data()};
      int at(Map<String, dynamic>? m) => (m?['at'] as num?)?.toInt() ?? 0;
      final all = [
        for (final d in us.docs)
          TreeMan(d.id, Refs.label('${d.data()['n'] ?? ''}', (d.data()['k'] as num?)?.toInt() ?? 0), '${d.data()['c'] ?? ''}'.trim(), '${d.data()['r'] ?? ''}'.trim(),
              '${by[d.id]?['r'] ?? ''}'.trim(), by[d.id] == null ? at(d.data()) : at(by[d.id])),
      ];
      if (!mounted) return;
      setState(() {
        _build(all);
        _busy = _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String _when(int ms) {
    if (ms <= 0) return '';
    final t = DateTime.fromMillisecondsSinceEpoch(ms), n = DateTime.now();
    final days = DateTime(n.year, n.month, n.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    final hour = '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${_two(t.minute)} ${tr(t.hour < 12 ? 'ص' : 'م')}';
    return '${days <= 0 ? tr('اليوم') : (days == 1 ? tr('أمس') : '${t.year}/${t.month}/${t.day}')} $hour';
  }

  Widget _face(TreeMan m, double size, Color tone) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: isDark(context) ? 0.24 : 0.13)),
        child: Text(m.name.characters.isEmpty ? '' : m.name.characters.first, style: TextStyle(fontSize: size * 0.44, fontWeight: FontWeight.w800, color: tone, height: 1.2)),
      );

  Widget _count(int n, Color tone) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: tone.withValues(alpha: isDark(context) ? 0.24 : 0.13), borderRadius: BorderRadius.circular(13)),
        child: Text('${tr('دعا')} ${ar(n)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: tone, height: 1.4)),
      );

  /// The small head under the two: it opens the rest, and closes them.
  Widget _peak(String id, int more, bool open) {
    final b = brownOf(context);
    return Center(
      child: Pulse(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 14, 4),
              decoration: BoxDecoration(color: b.withValues(alpha: isDark(context) ? 0.22 : 0.10), borderRadius: BorderRadius.circular(15)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(open ? Sf.keyboard_arrow_up_rounded : Sf.keyboard_arrow_down_rounded, size: 19, color: b),
                const SizedBox(width: 3),
                Text(open ? tr('أخفِ') : '${tr('أظهر الكل')} (+${ar(more)})', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: b, height: 1.4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// One of the two under a head: smaller than he is.
  Widget _small(TreeMan m) {
    final soft = softInk(context);
    final has = (_kids[m.mark]?.length ?? 0) > 0 && m.mark.isNotEmpty;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: !has ? null : () => setState(() => _open.contains('s:${m.id}') ? _open.remove('s:${m.id}') : _open.add('s:${m.id}')),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: isDark(context) ? 0.07 : 0.035), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            _face(m, 28, kGuestGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, height: 1.4)),
                Text(_when(m.at), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: soft, height: 1.4)),
              ]),
            ),
            if (has) Text(ar(_kids[m.mark]!.length), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kGuestGreen)),
          ]),
        ),
      ),
    );
  }

  /// A full row of one who was brought, and under it those he brought himself when it is touched.
  List<Widget> _rows(TreeMan m, int depth, Set<String> above) {
    final soft = softInk(context);
    final kids = m.mark.isEmpty || above.contains(m.mark) ? const <TreeMan>[] : (_kids[m.mark] ?? const <TreeMan>[]);
    final open = _open.contains('r:${m.id}');
    return [
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: kids.isEmpty ? null : () => setState(() => open ? _open.remove('r:${m.id}') : _open.add('r:${m.id}')),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(4.0 + (depth > 4 ? 4 : depth) * 18, 7, 4, 7),
          child: Row(children: [
            _face(m, 30, kGuestGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4)),
                Text([m.land, _when(m.at)].where((x) => x.isNotEmpty).join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, height: 1.4)),
              ]),
            ),
            if (kids.isNotEmpty) ...[
              _count(kids.length, kGuestGreen),
              Icon(open ? Sf.keyboard_arrow_up_rounded : Sf.keyboard_arrow_down_rounded, size: 19, color: soft),
            ],
          ]),
        ),
      ),
      if (open)
        for (final k in kids) ..._rows(k, depth + 1, {...above, m.mark}),
    ];
  }

  Widget _card(TreeMan h) {
    final soft = softInk(context), b = brownOf(context);
    final kids = _kids[h.mark] ?? const <TreeMan>[];
    final all = _open.contains(h.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // the head of the pyramid
          Row(children: [
            _face(h, 46, b),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(h.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4)),
                if (h.land.isNotEmpty) Text(h.land, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft, height: 1.4)),
              ]),
            ),
            _count(kids.length, b),
          ]),
          const SizedBox(height: 10),
          if (!all) ...[
            // the two newest he brought, smaller than he is
            Row(children: [
              _small(kids[0]),
              if (kids.length > 1) ...[const SizedBox(width: 8), _small(kids[1])] else const Spacer(),
            ]),
            for (final k in kids.take(2))
              if (_open.contains('s:${k.id}')) ...[
                Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('${tr('دعا')} ${k.name}:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: soft))),
                for (final g in _kids[k.mark] ?? const <TreeMan>[]) ..._rows(g, 1, {h.mark, k.mark}),
              ],
          ] else
            for (final k in kids) ..._rows(k, 0, {h.mark}),
          if (kids.length > 2) _peak(h.id, kids.length - 2, all),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    if (_busy) return const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator()));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_failed)
        Padding(padding: const EdgeInsets.all(30), child: Text(tr('تعذّر إحضار العدد. تأكد من اتصال الشبكة.'), textAlign: TextAlign.center, style: TextStyle(color: soft)))
      else if (_heads.isEmpty)
        Padding(padding: const EdgeInsets.all(30), child: Text(tr('لم يُعرف بعدُ من دعا من'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: soft)))
      else
        for (final h in _heads) _card(h),
      if (!_failed && _alone > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Text('${tr('دخلوا بلا دعوة، أو لم يُعرف من دعاهم')}: ${ar(_alone)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft, height: 1.7)),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
        child: Text(tr('يظهر هنا من عُرف حسابه ممن انضم برابط غيره. من انضم قبل هذا التحديث بلا حساب لا يُعرف من دعاه.'), style: TextStyle(fontSize: 12, color: soft, height: 1.8)),
      ),
      if (UmrahTreeTab.peek == null) SoftButton(label: tr('حدّث'), icon: Sf.refresh_rounded, soft: true, height: 46, onTap: _load),
    ]);
  }
}
