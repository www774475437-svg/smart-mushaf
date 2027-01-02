import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart' show HapticFeedback;

import '../data/kutub.dart';
import '../data/riwaya.dart';
import '../services/kalima.dart' show kKalimaOn;
import '../services/offline_asr.dart';
import '../services/lite.dart';
import '../services/storage_map.dart';
import '../services/tr.dart';
import 'browse_kit.dart' show barRoom, softInk;
import 'common.dart';
import 'kalima.dart' show KalimaScreen;
import 'page_route.dart';
import 'reciters_screen.dart' show RecitersScreen;

const _blue = Color(0xFF3A86F7);

/// How each part looks: its name, its mark and its colour in the ring.
const Map<Kept, (String, IconData, Color)> _looks = {
  Kept.audio: ('التلاوات', Sf.headphones_rounded, Color(0xFF4274EE)),
  Kept.books: ('الكتب والتفاسير', Sf.menu_book_rounded, Color(0xFFF09A37)),
  Kept.riwayat: ('الروايات والتجويد', Sf.auto_stories_rounded, Color(0xFF30B0A6)),
  Kept.kids: ('وضع الأطفال', Sf.spellcheck_rounded, Color(0xFFEB445A)),
  Kept.model: ('نماذج التسميع', Sf.mic_rounded, Color(0xFF9B5DE0)),
  Kept.pics: ('الصور والخلفيات', Sf.image_outlined, Color(0xFF6FBFF3)),
  Kept.temp: ('الملفات المؤقتة', Sf.schedule_rounded, Color(0xFF8E9BAE)),
  Kept.app: ('المصحف الأصلي والتطبيق', Sf.lock_rounded, Color(0xFFB08A4A)),
  Kept.mine: ('بياناتك', Sf.bookmark_rounded, Color(0xFF5E6AD2)),
};

/// A size as people read it: «82.2 م.ب», «1.04 غ.ب».
String sizeText(num b) {
  if (b >= 1e9) return '${(b / 1e9).toStringAsFixed(2)} ${tr('غ.ب')}';
  if (b >= 1e6) return '${(b / 1e6).toStringAsFixed(b >= 1e8 ? 0 : 1)} ${tr('م.ب')}';
  return '${math.max(b > 0 ? 1 : 0, (b / 1e3).round())} ${tr('ك.ب')}';
}

/// (the mark before it keeps the sign after the number inside Arabic words)
String _pct(double v) => '\u200E${v > 0 && v < 0.001 ? '0.1' : (v * 100).toStringAsFixed(1)}%';

/// The row in the settings: how much the app takes now, and the way in.
class StorageTile extends StatefulWidget {
  const StorageTile({super.key});
  @override
  State<StorageTile> createState() => _StorageTileState();
}

class _StorageTileState extends State<StorageTile> {
  @override
  void initState() {
    super.initState();
    if (!StorageMap.I.ready) StorageMap.I.look();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: StorageMap.I,
        builder: (context, _) {
          final s = StorageMap.I;
          void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StorageScreen()));
          final total = math.max(1, s.total);
          // the same parts in the same order as on the page itself: what can be removed, the largest first, then what stays
          final parts = [
            ...[for (final k in Kept.values) if (k != Kept.app && k != Kept.mine && s.bytesOf(k) > 0) k]..sort((a, b) => s.bytesOf(b) - s.bytesOf(a)),
            for (final k in const [Kept.app, Kept.mine]) if (s.bytesOf(k) > 0) k,
          ];
          return Column(mainAxisSize: MainAxisSize.min, children: [
            GroupTile(
              icon: Sf.pie_chart_rounded,
              color: const Color(0xFFF09A37),
              title: tr('استخدام التخزين'),
              subtitle: tr('اعرف ما يأخذه التطبيق، واحذف ما تريد'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (s.ready) Text(sizeText(s.total), style: TextStyle(fontSize: 14.5, color: softInk(context))),
                const SizedBox(width: 4),
                FwdIcon(color: softInk(context).withValues(alpha: 0.8), size: 22),
              ]),
              onTap: open,
            ),
            // the ring itself under the row, so that he sees at a glance what fills his phone and goes in to remove
            // it; smaller than on the page inside, for the settings are long (both asked 2026-12-31)
            if (s.ready && parts.isNotEmpty)
              Semantics(
                button: true,
                label: tr('استخدام التخزين'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                    child: Center(
                      child: AbsorbPointer(
                        child: _Ring(
                          parts: [for (final k in parts) (k, s.bytesOf(k) / total)],
                          touched: null,
                          onTap: (_) {},
                          size: sizeText(s.total),
                          ground: Theme.of(context).colorScheme.surface,
                          side: math.min(MediaQuery.sizeOf(context).width * 0.36, 150),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        },
      );
}

/// «استخدام التخزين»: a ring of what the app keeps on the phone, and under it each part with its share; what is
/// ticked is removed. The mushaf itself and what the reader made stand apart, with a lock.
class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});
  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  final Set<String> _on = {'temp'};
  final Set<Kept> _open = {};
  Kept? _touched;
  bool _working = false;
  final _s = StorageMap.I;

  @override
  void initState() {
    super.initState();
    _s.look();
    // the names of the books, from the list kept on the phone
    if (Kutub.I.list.isEmpty) {
      Kutub.I.load().then((_) {
        if (mounted) _s.look();
      });
    }
  }

  List<KeptItem> _of(Kept k) => [for (final e in _s.items) if (e.kind == k) e];

  /// The parts that may be removed, the largest first; the ones that stay.
  List<Kept> get _free => [for (final k in Kept.values) if (k != Kept.app && k != Kept.mine && _s.bytesOf(k) > 0) k]..sort((a, b) => _s.bytesOf(b) - _s.bytesOf(a));
  List<Kept> get _stay => [for (final k in const [Kept.app, Kept.mine]) if (_s.bytesOf(k) > 0) k];

  int get _chosen => _s.items.where((e) => !e.locked && _on.contains(e.key)).fold(0, (a, b) => a + b.bytes);

  /// Of a part: null when some of it is chosen, true when all, false when none.
  bool? _state(Kept k) {
    final l = _of(k).where((e) => !e.locked);
    if (l.isEmpty) return false;
    final n = l.where((e) => _on.contains(e.key)).length;
    return n == 0 ? false : (n == l.length ? true : null);
  }

  void _flip(Kept k) {
    HapticFeedback.selectionClick();
    final keys = [for (final e in _of(k)) if (!e.locked) e.key];
    if (keys.isEmpty) return toast(context, tr('هذا تستعمله الآن، فلا يُحذف'));
    setState(() => _state(k) == true ? _on.removeAll(keys) : _on.addAll(keys));
  }

  Future<void> _remove() async {
    final picked = [for (final e in _s.items) if (!e.locked && _on.contains(e.key)) e];
    if (picked.isEmpty || _working) return;
    // temporary files leave without a question; what he brought himself is asked about once
    if (picked.any((e) => e.kind != Kept.temp)) {
      final names = <String>[
        for (final k in _free)
          if (_of(k).any((e) => picked.contains(e)))
            _state(k) == true || _of(k).length == 1 ? tr(_looks[k]!.$1) : '${tr(_looks[k]!.$1)} (${_of(k).where(picked.contains).length})'
      ];
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => GlassDialog(
          title: Text('${tr('احذف المحدد')} · ${sizeText(_chosen)}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final n in names) Text('• $n'),
            const SizedBox(height: 8),
            Text(tr('تستطيع تنزيلها مرة أخرى متى شئت، ولا يُمس المصحف ولا بياناتك.')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('احذف'))),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => _working = true);
    final n = await _s.remove({for (final e in picked) e.key});
    if (!mounted) return;
    setState(() {
      _working = false;
      _on
        ..clear()
        ..add('temp');
    });
    HapticFeedback.mediumImpact();
    toast(context, n > 0 ? '${tr('فرغت مساحة')} ${sizeText(n)}' : tr('لا يوجد ما يُحذف الآن'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        // no bar across the ring: the way back floats beside it, and what scrolls up melts under the clock
        body: Stack(children: [
          ListenableBuilder(
          listenable: _s,
          builder: (context, _) {
            final soft = softInk(context);
            if (!_s.ready) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
                  const SizedBox(height: 14),
                  Text(tr('أحسب ما على هاتفك…'), style: TextStyle(color: soft, fontSize: 15)),
                ]),
              );
            }
            final free = _free, stay = _stay, all = [...free, ...stay];
            final total = math.max(1, _s.total);
            final room = _s.free;
            final share = room == null ? null : _s.total / (_s.total + room);
            return Wide(
              child: ListView(
                padding: EdgeInsets.only(top: screenTopInset(context) + 10, bottom: barRoom(context) + 24),
                children: [
                  Center(
                    child: _Ring(
                      parts: [for (final k in all) (k, _s.bytesOf(k) / total)],
                      touched: _touched,
                      onTap: (k) => setState(() => _touched = _touched == k ? null : k),
                      size: _touched == null ? sizeText(_s.total) : sizeText(_s.bytesOf(_touched!)),
                      name: _touched == null ? null : tr(_looks[_touched]!.$1),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(tr('استخدام التخزين'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.3)),
                  if (share != null) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Text(_shareText(share), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.6, color: soft)),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          width: 210,
                          height: 5,
                          child: LinearProgressIndicator(value: math.max(share, 0.02), color: _blue, backgroundColor: _blue.withValues(alpha: 0.24)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (free.isNotEmpty) ...[
                    GroupCard(children: [
                      for (final k in free) _part(context, k, total),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: _button(context)),
                    ]),
                    _note(context, tr('كل ما تحذفه من هنا تستطيع تنزيله مرة أخرى متى احتجت إليه.')),
                  ],
                  // what is there to be had and is not on the phone yet (asked 2027-01-01: «لا يدري أين مكانها»)
                  AvailableGroup(onDone: () => _s.look()),
                  GroupCard(title: 'أساسي لا يُحذف', children: [for (final k in stay) _part(context, k, total)]),
                  GroupCard(title: 'الحذف التلقائي', children: [
                    _auto(context, Sf.headphones_rounded, const Color(0xFF4274EE), tr('السور التي نزلت وحدها وأنت تستمع'), _s.autoDays,
                        [(0, tr('بعد سماعها')), (7, tr('بعد أسبوع')), (-1, tr('أبدًا'))], (v) => _s.autoDays = v),
                    _auto(context, Sf.schedule_rounded, const Color(0xFF8E9BAE), tr('الملفات المؤقتة'), _s.tempDays,
                        [(1, tr('بعد يوم')), (7, tr('بعد أسبوع')), (30, tr('بعد شهر'))], (v) => _s.tempDays = v),
                  ]),
                  _note(context, tr('ما نزّلته بنفسك يبقى حتى تحذفه أنت. وما تسمعه من الإنترنت لا يبقى على هاتفك.')),
                ],
              ),
            );
          },
          ),
          PositionedDirectional(start: 0, end: 0, top: 0, height: screenTopInset(context) + 14, child: IgnorePointer(child: _Melt(Theme.of(context).scaffoldBackgroundColor))),
          PositionedDirectional(
            start: 14,
            top: screenTopInset(context) + (kToolbarHeight - kTopH) / 2,
            child: Tooltip(
              message: MaterialLocalizations.of(context).backButtonTooltip,
              child: Pulse(low: 0.9, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(context).maybePop(), child: const CrystalBack())),
            ),
          ),
        ]),
      );

  String _shareText(double v) {
    final t = tr('يستخدم التطبيق {n} من المساحة المتاحة في هاتفك');
    return t.contains('{n}') ? t.replaceFirst('{n}', _pct(v)) : '$t ${_pct(v)}';
  }

  Widget _note(BuildContext context, String t) =>
      Padding(padding: const EdgeInsets.fromLTRB(30, 0, 30, 14), child: Text(t, style: TextStyle(fontSize: 13.2, height: 1.65, color: softInk(context))));

  Widget _auto(BuildContext context, IconData icon, Color color, String title, int value, List<(int, String)> items, ValueChanged<int> on) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(children: [
          RowTones(tones: {icon: color}, child: IconSquare(icon, color)),
          const SizedBox(width: 14),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 15.8, fontWeight: FontWeight.w500, height: 1.45))),
          GlassPick<int>(value: value, items: items, onChanged: on, style: TextStyle(fontSize: 14.8, fontWeight: FontWeight.w600, color: softInk(context))),
        ]),
      );

  /// A part of the list: its tick, its name with its share, its size; what is in it opens under it.
  Widget _part(BuildContext context, Kept k, int total) {
    final (name, icon, color) = _looks[k]!;
    final soft = softInk(context);
    final items = _of(k);
    final n = _s.bytesOf(k);
    final stays = k == Kept.app || k == Kept.mine;
    final more = items.length > 1 || (!stays && k != Kept.temp && items.any((e) => tr(e.name) != tr(name)));
    final open = _open.contains(k);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        InkWell(
          onTap: stays ? null : () => _flip(k),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 15, 14, 15),
            child: stays ? _Lock(color: color, icon: icon) : _Tick(on: _state(k), color: color, label: tr(name)),
          ),
        ),
        Expanded(
          child: InkWell(
            onTap: () {
              if (more) {
                HapticFeedback.selectionClick();
                setState(() => open ? _open.remove(k) : _open.add(k));
              } else if (!stays) {
                _flip(k);
              }
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 15, 16, 15),
              child: Row(children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: tr(name), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
                      TextSpan(text: '  ${_pct(n / total)}', style: TextStyle(fontSize: 14.5, color: soft)),
                    ]),
                    style: const TextStyle(height: 1.4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(sizeText(n), style: TextStyle(fontSize: 15, color: soft)),
                if (more) ...[
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(Sf.expand_more_rounded, size: 17, color: soft.withValues(alpha: 0.8)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ]),
      AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !open || !more
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(children: [
                  for (final e in items)
                    InkWell(
                      onTap: stays
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              if (e.locked) return toast(context, tr('هذا تستعمله الآن، فلا يُحذف'));
                              setState(() => _on.contains(e.key) ? _on.remove(e.key) : _on.add(e.key));
                            },
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(56, 9, 16, 9),
                        child: Row(children: [
                          if (!stays) ...[
                            if (e.locked)
                              Icon(Sf.lock_rounded, size: 17, color: soft)
                            else
                              _Tick(on: _on.contains(e.key), color: color, label: tr(e.name), size: 20),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: Text.rich(TextSpan(children: [
                              TextSpan(text: tr(e.name)),
                              if (e.held != null) TextSpan(text: '  ${tr(e.held!)}', style: TextStyle(fontSize: 12.8, color: soft)),
                            ]), style: const TextStyle(fontSize: 15, height: 1.4)),
                          ),
                          const SizedBox(width: 8),
                          Text(sizeText(e.bytes), style: TextStyle(fontSize: 14, color: soft)),
                        ]),
                      ),
                    ),
                ]),
              ),
      ),
    ]);
  }

  Widget _button(BuildContext context) {
    final n = _chosen;
    final off = n == 0 || _working;
    return Pulse(
      child: Material(
        color: off && !_working ? _blue.withValues(alpha: 0.32) : _blue,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: off ? null : _remove,
          child: SizedBox(
            height: 54,
            child: Center(
              child: _working
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                  : Text.rich(
                      TextSpan(children: [
                        TextSpan(text: n == 0 ? tr('حدّد ما تريد حذفه') : tr('احذف المحدد')),
                        if (n > 0) TextSpan(text: '  ${sizeText(n)}', style: TextStyle(color: Colors.white.withValues(alpha: 0.68))),
                      ]),
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Melt extends StatelessWidget {
  final Color ground;
  const _Melt(this.ground);
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ground, ground.withValues(alpha: 0.92), ground.withValues(alpha: 0)], stops: const [0, 0.6, 1]),
        ),
      );
}

/// The round tick, in the colour of its part; a dash where only some of the part is chosen.
class _Tick extends StatelessWidget {
  final bool? on;
  final Color color;
  final String label;
  final double size;
  const _Tick({required this.on, required this.color, required this.label, this.size = 24});
  @override
  Widget build(BuildContext context) {
    final full = on != false;
    return Semantics(
      label: label,
      checked: on == true,
      mixed: on == null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // each part wears the colour of its slice of the ring, chosen or not (asked 2026-12-31): full when it is
          // chosen, a faint wash of it inside its own ring when it is not
          color: full ? color : color.withValues(alpha: 0.13),
          border: Border.all(color: color, width: 1.8),
        ),
        child: full ? Icon(on == null ? Sf.remove_rounded : Sf.check_rounded, size: size * 0.66, color: Colors.white) : null,
      ),
    );
  }
}

class _Lock extends StatelessWidget {
  final Color color;
  final IconData icon;
  const _Lock({required this.color, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: Icon(Sf.lock_rounded, size: 13, color: Colors.white),
      );
}

/// The ring: a slice for every part with its share on it, its mark floating faintly inside, and the whole size in
/// the middle. A slice that is touched comes forward and says its own name and size there.
class _Ring extends StatefulWidget {
  final List<(Kept, double)> parts;
  final Kept? touched;
  final ValueChanged<Kept?> onTap;
  final String size;
  final String? name;

  /// What lies under the ring, shown between its slices and in its middle; the page's own ground when not given.
  final Color? ground;

  /// How wide the ring is; the page's own large one when not given.
  final double? side;
  const _Ring({required this.parts, required this.touched, required this.onTap, required this.size, this.name, this.ground, this.side});
  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with TickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final _float = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // still on a weak phone, and for whoever asked his phone for less movement
    if (Lite.on.value || MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _float.dispose();
    super.dispose();
  }

  /// Every part is wide enough to be seen and touched, however small it is.
  List<(Kept, double, double)> get _shown {
    final l = [for (final (k, v) in widget.parts) (k, v, math.max(v, 0.018))];
    final sum = l.fold(0.0, (a, b) => a + b.$3);
    return [for (final (k, v, w) in l) (k, v, w / sum)];
  }

  @override
  Widget build(BuildContext context) {
    final side = widget.side ?? math.min(MediaQuery.sizeOf(context).width * 0.56, 250.0);
    final ground = widget.ground ?? Theme.of(context).scaffoldBackgroundColor;
    final ink = Theme.of(context).colorScheme.onSurface;
    final shown = _shown;
    return Semantics(
      label: '${tr('استخدام التخزين')} ${widget.size}',
      child: GestureDetector(
        onTapUp: (d) {
          final p = d.localPosition - Offset(side / 2, side / 2);
          final r = p.distance / (side / 2);
          if (r < 0.5 || r > 1.06) return widget.touched == null ? null : widget.onTap(widget.touched);
          var a = (math.atan2(p.dy, p.dx) + math.pi / 2) / (2 * math.pi);
          if (a < 0) a += 1;
          HapticFeedback.selectionClick();
          for (final (k, _, w) in shown) {
            if (a <= w) return widget.onTap(k);
            a -= w;
          }
        },
        child: SizedBox.square(
          dimension: side,
          child: Stack(alignment: Alignment.center, children: [
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([_in, _float]),
                builder: (_, __) => CustomPaint(
                  size: Size.square(side),
                  painter: _RingPaint(shown, widget.touched, ground, Curves.easeOutCubic.transform(_in.value), _float.value, DefaultTextStyle.of(context).style.fontFamily),
                ),
              ),
            ),
            SizedBox(
              width: side * 0.44,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(child: Text(widget.size, style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25, color: ink))),
                if (widget.name != null)
                  Text(widget.name!, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600, color: softInk(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RingPaint extends CustomPainter {
  final List<(Kept, double, double)> parts;
  final Kept? touched;
  final Color ground;
  final double t, flow;
  final String? font;
  const _RingPaint(this.parts, this.touched, this.ground, this.t, this.flow, this.font);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final big = size.width / 2, hole = big * 0.5;
    var a = -math.pi / 2;
    for (final (k, v, w) in parts) {
      final sweep = w * 2 * math.pi * t;
      final (_, icon, color) = _looks[k]!;
      final up = touched == k;
      final r = up ? big * 1.045 : big;
      final faded = touched != null && !up;
      final slice = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: r), a, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: hole), a + sweep, -sweep, false)
        ..close();
      canvas.save();
      canvas.clipPath(slice);
      canvas.drawPaint(Paint()
        ..shader = RadialGradient(colors: [
          Color.lerp(color, Colors.black, 0.07)!.withValues(alpha: faded ? 0.45 : 1),
          color.withValues(alpha: faded ? 0.45 : 1),
          Color.lerp(color, Colors.white, 0.10)!.withValues(alpha: faded ? 0.45 : 1),
        ], stops: const [0.5, 0.72, 1]).createShader(Rect.fromCircle(center: c, radius: big)));
      // its mark, small and faint, drifting outwards and coming again
      final n = (sweep * 2.1).round().clamp(1, 11);
      if (sweep > 0.22) {
        for (var i = 0; i < n; i++) {
          final p = (flow * 2 + i * 0.381966) % 1.0;
          final at = a + sweep * ((i + 0.5) / n) + 0.10 * math.sin(i * 2.4);
          final far = hole + (r - hole) * (0.04 + 0.94 * p);
          final light = math.sin(p * math.pi) * 0.34;
          _mark(canvas, icon, c + Offset(math.cos(at), math.sin(at)) * far, big * (0.10 + 0.045 * ((i * 7) % 3) / 2), light * (faded ? 0.4 : 1));
        }
      }
      canvas.restore();
      // a share is written only where it has room
      if (sweep > (big < 90 ? 0.8 : 0.44) && t > 0.75) {
        final mid = a + sweep / 2;
        final tp = TextPainter(
          text: TextSpan(
              text: _pct(v),
              style: TextStyle(fontFamily: font, fontSize: math.min(big < 90 ? 10.5 : big * 0.135, 8 + sweep * 9), fontWeight: FontWeight.w800, color: Colors.white.withValues(alpha: (t - 0.75) * 4 * (faded ? 0.6 : 1)))),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c + Offset(math.cos(mid), math.sin(mid)) * ((r + hole) / 2) - Offset(tp.width / 2, tp.height / 2));
      }
      a += sweep;
    }
    // the thin gaps between the slices, in the colour of the page
    if (parts.length > 1) {
      final gap = Paint()
        ..color = ground
        ..strokeWidth = 2.4;
      a = -math.pi / 2;
      for (final (_, _, w) in parts) {
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(c + d * (hole - 1), c + d * (big * 1.06), gap);
        a += w * 2 * math.pi * t;
      }
    }
  }

  void _mark(Canvas canvas, IconData icon, Offset at, double s, double alpha) {
    final sym = SymAtlas.of(icon);
    if (sym != null) {
      final w = sym.$2 * s, h = sym.$3 * s;
      canvas.drawImageRect(sym.$1, Rect.fromLTWH(0, 0, sym.$1.width.toDouble(), sym.$1.height.toDouble()), Rect.fromCenter(center: at, width: w, height: h),
          Paint()..colorFilter = ColorFilter.mode(Colors.white.withValues(alpha: alpha), BlendMode.srcIn));
      return;
    }
    final tp = TextPainter(
      text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(fontSize: s, height: 1, fontFamily: icon.fontFamily, package: icon.fontPackage, color: Colors.white.withValues(alpha: alpha))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_RingPaint o) => o.t != t || o.flow != flow || o.touched != touched || o.parts.length != parts.length || o.ground != ground || !_same(o.parts);
  bool _same(List<(Kept, double, double)> o) {
    for (var i = 0; i < parts.length; i++) {
      if (o[i] != parts[i]) return false;
    }
    return true;
  }
}


/// «متاح ولم تنزّله»: what the app can bring and the phone does not hold yet, in one place (asked 2027-01-01: the page of
/// what is kept is tidy, but what was never downloaded has no place he knows of). The models of reciting and the
/// other readings are brought from here, each with its size where it is known and a ring while it comes; the
/// recitations, the books and the pictures are many, so each has the way to its own page. What is brought shows
/// at once in the parts above, where it can be removed.
class AvailableGroup extends StatefulWidget {
  final VoidCallback? onDone;
  const AvailableGroup({super.key, this.onDone});
  @override
  State<AvailableGroup> createState() => _AvailableGroupState();
}

class _AvailableGroupState extends State<AvailableGroup> {
  /// The models and the readings that are not on the phone: key, name, what it is, bytes (0 unknown).
  List<(String, String, String, int)> _left = [];
  final Map<String, double> _dl = {};
  final Set<String> _failed = {};
  bool _read = false;

  @override
  void initState() {
    super.initState();
    OfflineAsr.I.maxDl.addListener(_onMax);
    _look();
  }

  @override
  void dispose() {
    OfflineAsr.I.maxDl.removeListener(_onMax);
    super.dispose();
  }

  void _onMax() {
    if (!mounted) return;
    final v = OfflineAsr.I.maxDl.value;
    setState(() => v == null ? _dl.remove('model:max') : _dl['model:max'] = v);
    if (v == null) _look();
  }

  Future<void> _look() async {
    final out = <(String, String, String, int)>[];
    try {
      final a = OfflineAsr.I;
      if (OfflineAsr.supported) {
        // a better one of ours than the one on the phone
        if (a.maxThere && await a.installed('max') && await a.maxStale()) {
          out.add(('model:max', '${tr('نموذج التسميع')} «${tr(a.maxName)}»', tr('أقوى سماع لتلاوتك، ويعمل بلا إنترنت'), a.maxBytes));
        }
        for (final (k, name, what) in const [('ctc', 'الفوري', 'الأخف والأسرع، للهواتف الضعيفة'), ('pro', 'العادي', 'يسمع التشكيل مع الحروف'), ('fc', 'القوي', 'أكبر حجمًا، للهواتف القوية')]) {
          if (k == 'fc' && OfflineAsr.tight) continue;
          if (!await a.installed(k)) out.add(('model:$k', '${tr('نموذج التسميع')} «${tr(name)}»', tr(what), OfflineAsr.totalBytes[k] ?? 0));
        }
      }
      for (final r in kRiwayat) {
        if (r.edition == null) continue;
        if (!await RiwayaService.I.isDownloaded(r.id)) out.add(('riwaya:${r.id}', '${tr('رواية')} ${tr(r.name)}', tr('تُقرأ في صفحة المصحف نفسها'), 0));
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _left = out;
      _read = true;
    });
  }

  Future<void> _bring(String key) async {
    if (_dl.containsKey(key)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dl[key] = 0;
      _failed.remove(key);
    });
    var ok = true;
    try {
      final id = key.substring(key.indexOf(':') + 1);
      if (key == 'model:max') {
        // it goes on by itself in the background, from where it stopped, and tells its ring through maxDl
        OfflineAsr.I.bringMax();
        return;
      } else if (key.startsWith('model:')) {
        await OfflineAsr.I.download(id, (v) {
          if (mounted) setState(() => _dl[key] = v);
        });
        ok = await OfflineAsr.I.installed(id);
      } else {
        await RiwayaService.I.download(riwayaById(id), onProgress: (v) {
          if (mounted) setState(() => _dl[key] = v);
        });
        ok = await RiwayaService.I.isDownloaded(id);
      }
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _dl.remove(key);
      if (!ok) _failed.add(key);
    });
    if (ok) {
      widget.onDone?.call();
      _look();
    }
  }

  Widget _row(IconData icon, Color color, String title, String sub, Widget end, {VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 11, 12, 11),
          child: Row(children: [
            IconSquare(icon, color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.5, color: softInk(context))),
              ]),
            ),
            const SizedBox(width: 10),
            end,
          ]),
        ),
      );

  Widget _get(String key) {
    final v = _dl[key];
    if (v != null) {
      return SizedBox(
        width: 44,
        height: 44,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(width: 34, height: 34, child: CircularProgressIndicator(value: v <= 0 ? null : v.clamp(0.0, 1.0), strokeWidth: 3, color: _blue, backgroundColor: _blue.withValues(alpha: 0.18))),
          Text(ar((v * 100).round()), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
        ]),
      );
    }
    return Material(
      color: _blue.withValues(alpha: isDark(context) ? 0.26 : 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _bring(key),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(tr(_failed.contains(key) ? 'أعد المحاولة' : 'نزّل'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: isDark(context) ? const Color(0xFF8DB8FF) : _blue)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_read) return const SizedBox.shrink();
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final soft = softInk(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GroupCard(title: 'متاح ولم تنزّله', children: [
        for (final (key, name, what, bytes) in _left)
          _row(
            key.startsWith('model:') ? Sf.mic_rounded : Sf.auto_stories_rounded,
            key.startsWith('model:') ? const Color(0xFF9B5DE0) : const Color(0xFF30B0A6),
            name,
            _failed.contains(key) ? tr('لم يكتمل التنزيل. تأكد من الإنترنت ثم أعد المحاولة.') : (bytes > 0 ? '${sizeText(bytes)} • $what' : what),
            _get(key),
          ),
        // the many: each is downloaded from its own page
        _row(Sf.headphones_rounded, const Color(0xFF4274EE), tr('تلاوات القرّاء'), tr('نزّل السورة أو التلاوة كلها من صفحة القارئ'), FwdIcon(color: soft), onTap: () => go(const RecitersScreen())),
        _row(Sf.menu_book_rounded, const Color(0xFFF09A37), tr('الكتب والتفاسير'), tr('نزّل الكتاب من المكتبة لتقرأه بلا إنترنت'), FwdIcon(color: soft), onTap: () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          navRequest.value = kTabLibrary;
        }),
        if (kKalimaOn) _row(Sf.image_outlined, const Color(0xFF6FBFF3), tr('كلمة في صورة'), tr('صور غريب القرآن، تنزل سورةً سورة'), FwdIcon(color: soft), onTap: () => go(const KalimaScreen())),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(30, 0, 30, 14),
        child: Text(tr('ما تنزّله من هنا يظهر في الأقسام أعلاه، وتحذفه منها متى شئت.'), style: TextStyle(fontSize: 13.2, height: 1.65, color: soft)),
      ),
    ]);
  }
}
