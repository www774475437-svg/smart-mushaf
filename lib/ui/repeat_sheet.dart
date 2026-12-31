import 'package:flutter/cupertino.dart' hide Icon;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import 'common.dart';

/// «التكرار»: the portion (from an ayah to an ayah), how many times it is repeated, and how many
/// times each ayah is said. Opened from the repeat mark of the player.
/// With [g] (from the pane of an ayah) it opens on that ayah, its repeating turned on.
Future<void> showRepeatSheet(BuildContext context, {int? g}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RepeatSheet(g: g),
    );

class _RepeatSheet extends StatefulWidget {
  final int? g;
  const _RepeatSheet({this.g});
  @override
  State<_RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends State<_RepeatSheet> {
  final q = QuranData.I;
  late int from, to;
  late bool rangeOn, ayahOn;
  late int rangeN, ayahN;

  @override
  void initState() {
    super.initState();
    final st = AppSettings.I;
    final g = _at = widget.g ?? AudioCtl.I.currentG ?? q.pageAyahs[1].first;
    final s = q.ayahs[g].s;
    from = g;
    to = q.surahEndG(s);
    rangeOn = st.repeatRange != 1;
    rangeN = st.repeatRange > 1 ? st.repeatRange : 3;
    ayahOn = st.repeatAyah > 1;
    ayahN = st.repeatAyah > 1 ? st.repeatAyah : 3;
    if (widget.g != null) {
      to = g;
      rangeOn = true;
      ayahOn = false;
    }
  }

  /// The ayah the sheet was opened on; the ready portions are its own ayah, page and surah.
  late final int _at;
  (int, int) _part(int k) {
    final a = q.ayahs[_at], ids = q.pageAyahs[a.page];
    return switch (k) { 0 => (_at, _at), 1 => ids.isEmpty ? (_at, _at) : (ids.first, ids.last), _ => (q.surahStart[a.s], q.surahEndG(a.s)) };
  }

  String _ref(int g) => '${surahName(q.ayahs[g].s)}: ${ar(q.ayahs[g].a)}';

  /// Whole surahs: from the first ayah of one to the last ayah of another.
  Future<void> _pickSurah(bool start) async {
    var v = q.ayahs[start ? from : to].s - 1;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: 320,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(tr(start ? 'من سورة' : 'إلى سورة'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: CupertinoPicker(
              itemExtent: 40,
              scrollController: FixedExtentScrollController(initialItem: v),
              onSelectedItemChanged: (i) => v = i,
              children: [for (var s = 1; s <= 114; s++) Center(child: Text('${ar(s)}. ${surahName(s)}', style: const TextStyle(fontSize: 18)))],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SoftButton(label: tr('تم'), onTap: () => Navigator.pop(ctx)),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    final s = v + 1;
    setState(() {
      if (start) {
        from = q.surahStart[s];
        if (to < from) to = q.surahEndG(s);
      } else {
        to = q.surahEndG(s);
        if (to < from) from = q.surahStart[s];
      }
    });
  }

  Future<void> _pick(bool start) async {
    final s = q.ayahs[start ? from : to].s;
    final first = q.surahStart[s], n = q.surahCount[s];
    var v = (start ? from : to) - first;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: 300,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('${tr(start ? 'من الآية' : 'إلى الآية')} • ${tr('سورة')} ${surahName(s)}', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: CupertinoPicker(
              itemExtent: 40,
              scrollController: FixedExtentScrollController(initialItem: v),
              onSelectedItemChanged: (i) => v = i,
              children: [for (var a = 1; a <= n; a++) Center(child: Text(ar(a), style: const TextStyle(fontSize: 19)))],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SoftButton(label: tr('تم'), onTap: () => Navigator.pop(ctx)),
          ),
        ]),
      ),
    );
    setState(() {
      if (start) {
        from = first + v;
        if (to < from) to = from;
      } else {
        to = first + v;
        if (to < from) from = to;
      }
    });
  }

  void _apply() {
    final st = AppSettings.I;
    st.repeatRange = rangeOn ? rangeN : 1;
    st.repeatAyah = ayahOn ? ayahN : 1;
    Navigator.pop(context);
    // counted repeats are played ayah by ayah, so each count is exact
    AudioCtl.I.playRange(from, to, forceAyah: rangeOn || ayahOn);
  }

  Widget _card(List<Widget> rows) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) Divider(height: 1, indent: 18, endIndent: 18, color: cs.outlineVariant.withValues(alpha: 0.5)), rows[i]]
      ]),
    );
  }

  Widget _line(String t, String v, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(children: [
            Text(tr(t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(v, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
          ]),
        ),
      );

  Widget _switch(String t, bool v, ValueChanged<bool> f) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
        child: Row(children: [
          Expanded(child: Text(tr(t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          Switch(value: v, onChanged: f),
        ]),
      );

  Widget _wheel(int v, ValueChanged<int> f, {bool endless = false}) => SizedBox(
        height: 132,
        child: CupertinoPicker(
          itemExtent: 38,
          scrollController: FixedExtentScrollController(initialItem: endless && v == 0 ? 0 : v - (endless ? 1 : 2)),
          onSelectedItemChanged: (i) => f(endless ? (i == 0 ? 0 : i + 1) : i + 2),
          children: [
            if (endless) Center(child: Text(tr('بلا توقف'), style: const TextStyle(fontSize: 18))),
            for (var n = 2; n <= 100; n++) Center(child: Text('${ar(n)} ${tr(n <= 10 ? 'مرات' : 'مرة')}', style: const TextStyle(fontSize: 18))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      decoration: BoxDecoration(color: dark ? const Color(0xFF070709) : const Color(0xFFF2F2F7), borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      child: SafeArea(
        top: false,
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
          Row(children: [
            const SizedBox(width: 44),
            Expanded(child: Text(tr('التكرار'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            Material(
              color: Theme.of(context).colorScheme.surface,
              shape: const CircleBorder(),
              child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(context), child: const SizedBox(width: 44, height: 44, child: Icon(Sf.close_rounded))),
            ),
          ]),
          const SizedBox(height: 12),
          Center(
            child: Pills<int>(
              values: const [0, 1, 2],
              selected: [0, 1, 2].firstWhere((k) => _part(k) == (from, to), orElse: () => -1),
              label: (k) => tr(const ['الآية', 'الصفحة', 'السورة'][k]),
              onChanged: (k) => setState(() {
                final p = _part(k);
                from = p.$1;
                to = p.$2;
                if (!rangeOn && !ayahOn) rangeOn = true;
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            child: Text(tr('السور'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
          ),
          _card([
            _line('من سورة', surahName(q.ayahs[from].s), () => _pickSurah(true)),
            _line('إلى سورة', surahName(q.ayahs[to].s), () => _pickSurah(false)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(tr('المقطع'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
          ),
          _card([_line('من', _ref(from), () => _pick(true)), _line('إلى', _ref(to), () => _pick(false))]),
          _card([
            _switch('تكرار المقطع', rangeOn, (v) => setState(() => rangeOn = v)),
            if (rangeOn) _wheel(rangeN, (n) => rangeN = n, endless: true),
          ]),
          _card([
            _switch('تكرار الآية', ayahOn, (v) => setState(() => ayahOn = v)),
            if (ayahOn) _wheel(ayahN, (n) => ayahN = n),
          ]),
          SoftButton(label: tr('شغِّل'), icon: Sf.play_arrow_rounded, onTap: _apply),
        ]),
      ),
    );
  }
}
