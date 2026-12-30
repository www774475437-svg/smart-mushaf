import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:flutter/services.dart';

import '../data/browse_data.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

/// «المسبحة»: a large round button that counts, with the usual words and targets.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});
  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const words = [
    'سُبْحَانَ اللهِ',
    'الْحَمْدُ للهِ',
    'اللهُ أَكْبَرُ',
    'لَا إِلَهَ إِلَّا اللهُ',
    'سُبْحَانَ اللهِ وَبِحَمْدِهِ',
    'سُبْحَانَ اللهِ الْعَظِيمِ',
    'أَسْتَغْفِرُ اللهَ',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللهِ',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
  ];
  static const targets = [33, 100, 1000, 0];

  late int _w = AppSettings.I.numOf('tasbihWord', 0).clamp(0, words.length - 1);
  late int _t = AppSettings.I.numOf('tasbihTarget', 33);
  late int _n = AppSettings.I.numOf('tasbihCount', 0);
  late int _total = AppSettings.I.numOf('tasbihTotal', 0);

  void _save() {
    final s = AppSettings.I;
    s.putNum('tasbihWord', _w);
    s.putNum('tasbihTarget', _t);
    s.putNum('tasbihCount', _n);
    s.putNum('tasbihTotal', _total);
  }

  void _tap() {
    setState(() {
      _n++;
      _total++;
    });
    if (_t > 0 && _n % _t == 0) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final round = _t > 0 ? _n ~/ _t : 0;
    final inRound = _t > 0 ? _n % _t : _n;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المسبحة'))),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, room) {
          // a short phone gets a smaller ring, so that nothing under it is cut
          final side = (room.maxHeight - 330).clamp(140.0, 250.0);
          return Column(children: [
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (var i = 0; i < words.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(words[i], style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 17, height: 1.4)),
                      selected: _w == i,
                      showCheckmark: false,
                      onSelected: (_) {
                        setState(() {
                          _w = i;
                          _n = 0;
                        });
                        _save();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(words[_w], style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 34, color: brown, height: 2.0)),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _tap,
            child: SizedBox(
              width: side,
              height: side,
              child: FittedBox(child: SizedBox(
              width: 250,
              height: 250,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: CircularProgressIndicator(
                    value: _t > 0 ? inRound / _t : 0,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    color: brown,
                    backgroundColor: brown.withValues(alpha: 0.14),
                  ),
                ),
                Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.surface,
                    boxShadow: const [BoxShadow(color: Color(0x225A4020), blurRadius: 18, offset: Offset(0, 6))],
                  ),
                  alignment: Alignment.center,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(ar(inRound == 0 && _n > 0 && _t > 0 ? _t : inRound),
                        style: TextStyle(fontSize: 58, fontWeight: FontWeight.w800, color: brown, height: 1.2)),
                    Text(_t > 0 ? 'من ${ar(_t)}' : 'عدّ حرّ', style: TextStyle(fontSize: 14, color: softInk(context), fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),
              )),
            ),
          ),
          const SizedBox(height: 14),
          Text('الدورات: ${ar(round)}   •   المجموع: ${ar(_total)}',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: softInk(context))),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(children: [
              for (final t in targets) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        setState(() {
                          _t = t;
                          _n = 0;
                        });
                        _save();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _t == t ? brown : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(t == 0 ? tr('حرّ') : ar(t),
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _t == t ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : null)),
                      ),
                    ),
                  ),
                ),
              ],
              IconButton(
                tooltip: tr('تصفير'),
                onPressed: () {
                  setState(() => _n = 0);
                  _save();
                },
                icon: Icon(Sf.refresh_rounded, color: softInk(context)),
              ),
            ]),
          ),
          ]);
        }),
      ),
    );
  }
}

String hijriText(DateTime d, [int shift = 0]) {
  final h = hijriOf(d, shift);
  return '${ar(h.$3)} ${hijriMonths[(h.$2 - 1).clamp(0, 11)]} ${ar(h.$1)}';
}

/// The known occasions of the Hijri year: month, day, name.
const List<(int, int, String)> kHijriMarks = [
  (1, 1, 'رأس السنة الهجرية'),
  (1, 10, 'يوم عاشوراء'),
  (9, 1, 'أول رمضان'),
  (9, 21, 'العشر الأواخر من رمضان'),
  (10, 1, 'عيد الفطر'),
  (12, 1, 'عشر ذي الحجة'),
  (12, 9, 'يوم عرفة'),
  (12, 10, 'عيد الأضحى'),
  (12, 11, 'أيام التشريق'),
];

/// The occasions around a day: the name, how many days from that day (less than zero when it has
/// passed), its date, and its Hijri date. Each occasion once, the nearest of it.
List<(String, int, DateTime, (int, int, int))> hijriOccasions(DateTime today, int shift, {bool past = false}) {
  final out = <(String, int, DateTime, (int, int, int))>[];
  for (var k = past ? 1 : 0; k <= (past ? 200 : 360); k++) {
    final i = past ? -k : k;
    final d = DateTime(today.year, today.month, today.day + i);
    final x = hijriOf(d, shift);
    for (final m in kHijriMarks) {
      if (m.$1 == x.$2 && m.$2 == x.$3 && !out.any((c) => c.$1 == m.$3)) out.add((m.$3, i, d, x));
    }
  }
  return out;
}

/// «بعد 64 يومًا», «بعد يومين», «قبل 3 أيام».
String daysAway(int n) {
  if (n == 0) return 'اليوم';
  final k = n.abs();
  final w = k == 1 ? 'يوم' : (k == 2 ? 'يومين' : (k <= 10 ? '${ar(k)} أيام' : '${ar(k)} يومًا'));
  return '${n > 0 ? 'بعد' : 'قبل'} $w';
}

String _hijriDate((int, int, int) h) => '${ar(h.$3)} ${hijriMonths[(h.$2 - 1).clamp(0, 11)]} ${ar(h.$1)} هـ';
String _gregDate(DateTime d) => '${d.day}/${d.month}/${d.year} م';

/// The Hijri calendar on the browse page, right under the prayer times: how long until the nearest
/// occasion, today's date, and the occasion after it. A press opens the whole calendar.
class HijriCard extends StatelessWidget {
  final bool open;
  const HijriCard({super.key, this.open = true});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    final shift = AppSettings.I.numOf('hijriShift', 0);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final all = hijriOccasions(today, shift);
    if (all.isEmpty) return const SizedBox.shrink();
    final first = all.first;
    final next = all.length > 1 ? all[1] : null;
    final name = first.$1 == 'أول رمضان' ? 'رمضان' : first.$1;
    final card = SoftCard(
      onTap: open ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HijriScreen())) : null,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(children: [
        Container(
          width: 62,
          height: 62,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.18 : 0.11), borderRadius: BorderRadius.circular(18)),
          child: first.$2 == 0
              ? Icon(Sf.celebration_rounded, color: brown, size: 28)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(ar(first.$2), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: brown, height: 1.15)),
                  ),
                  Text(first.$2 == 1 ? tr('يوم') : (first.$2 == 2 ? tr('يومان') : (first.$2 <= 10 ? tr('أيام') : tr('يومًا'))),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: brown, height: 1.3)),
                ]),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(first.$2 == 0 ? 'اليوم $name' : 'بقي على $name',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text('${tr('اليوم')} ${hijriText(today, shift)} هـ',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600, height: 1.6)),
            if (next != null)
              Text('ثم ${next.$1} ${daysAway(next.$2)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
          ]),
        ),
        if (open) FwdIcon(color: soft),
      ]),
    );
    return open ? Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 6), child: card) : card;
  }
}

/// «التقويم الهجري»: today's date, the nearest occasion, the month as a grid, then the occasions
/// to come and those that have passed, each with its two dates and how far it is.
class HijriScreen extends StatefulWidget {
  const HijriScreen({super.key});
  @override
  State<HijriScreen> createState() => _HijriScreenState();
}

class _HijriScreenState extends State<HijriScreen> {
  late int _shift = AppSettings.I.numOf('hijriShift', 0);

  /// The month the grid shows, counted from this month: 0 is now, 1 the next, -1 the one before.
  int _off = 0;

  /// The first day of the Hijri month that holds [d], and how many days a month that starts at [first] has.
  DateTime _startOf(DateTime d) => DateTime(d.year, d.month, d.day - (hijriOf(d, _shift).$3 - 1));
  int _lenOf(DateTime first) =>
      hijriOf(DateTime(first.year, first.month, first.day + 29), _shift).$2 == hijriOf(first, _shift).$2 ? 30 : 29;

  void _move(int by) {
    setState(() => _shift = (_shift + by).clamp(-2, 2));
    AppSettings.I.setNum('hijriShift', _shift);
  }

  Widget _list(BuildContext context, List<(String, int, DateTime, (int, int, int))> items) {
    final brown = brownOf(context);
    final soft = softInk(context);
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(items[i].$1, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.5)),
                  Text('${_hijriDate(items[i].$4)}  •  ${_gregDate(items[i].$3)}', style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: (items[i].$2 >= 0 ? brown : soft).withValues(alpha: isDark(context) ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(daysAway(items[i].$2),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: items[i].$2 >= 0 ? brown : soft)),
              ),
            ]),
          ),
          if (i < items.length - 1) Divider(height: 1, color: isDark(context) ? Colors.white10 : Colors.black12),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final h = hijriOf(today, _shift);
    // the first day of this Hijri month, and how many days it has
    final first = _startOf(today);
    final len = _lenOf(first);
    // the month the grid shows: this one, or one reached with the arrows
    var shownFirst = first;
    for (var i = 0; i < _off.abs(); i++) {
      shownFirst = _off > 0
          ? DateTime(shownFirst.year, shownFirst.month, shownFirst.day + _lenOf(shownFirst))
          : _startOf(DateTime(shownFirst.year, shownFirst.month, shownFirst.day - 1));
    }
    final sh = hijriOf(shownFirst, _shift);
    final shownLen = _lenOf(shownFirst);
    final shownLast = DateTime(shownFirst.year, shownFirst.month, shownFirst.day + shownLen - 1);
    final coming = hijriOccasions(today, _shift);
    final gone = hijriOccasions(today, _shift, past: true).take(4).toList();
    final marked = {for (final m in kHijriMarks) if (m.$1 == sh.$2) m.$2: m.$3};
    const week = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];
    final lead = shownFirst.weekday % 7; // Sunday first
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
          child: Text(tr(t), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        );
    Widget arrow(bool next) => IconButton(
          tooltip: tr(next ? 'الشهر التالي' : 'الشهر السابق'),
          visualDensity: VisualDensity.compact,
          onPressed: () {
            HapticFeedback.selectionClick();
            setState(() => _off = (_off + (next ? 1 : -1)).clamp(-24, 24));
          },
          icon: Icon(next == rtl ? Sf.chevron_left_rounded : Sf.chevron_right_rounded, color: brown, size: 24),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('التقويم الهجري'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 10),
        children: [
          // today, on the app's dark pane: the day large in pale gold, the month and year, the day of the
          // week with the other date, and how far the month has gone
          DarkHead(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 80,
                  height: 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: paneInk(context).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: paneTone(context).withValues(alpha: 0.45), width: 1.2),
                  ),
                  child: Text(ar(h.$3), style: TextStyle(color: paneTone(context), fontSize: 40, fontWeight: FontWeight.w800, height: 1.2)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('اليوم'), style: TextStyle(fontSize: 12.5, color: paneTone(context), fontWeight: FontWeight.w700, height: 1.5)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('${hijriMonths[(h.$2 - 1).clamp(0, 11)]} ${ar(h.$1)} هـ',
                          style: TextStyle(color: paneInk(context), fontSize: 23, fontWeight: FontWeight.w800, height: 1.5)),
                    ),
                    Text('${week[today.weekday % 7]}  •  ${_gregDate(today)}',
                        style: TextStyle(fontSize: 13, color: paneInk(context).withValues(alpha: 0.66), height: 1.7)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (h.$3 / len).clamp(0.0, 1.0).toDouble(),
                  minHeight: 6,
                  color: paneTone(context),
                  backgroundColor: paneInk(context).withValues(alpha: 0.12),
                ),
              ),
              const SizedBox(height: 7),
              Row(children: [
                Text('${tr('اليوم')} ${ar(h.$3)} ${tr('من')} ${ar(len)}',
                    style: TextStyle(fontSize: 12, color: paneInk(context).withValues(alpha: 0.66), fontWeight: FontWeight.w600)),
                const Spacer(),
                Text('${tr('بقي من الشهر')}: ${ar(len - h.$3)}',
                    style: TextStyle(fontSize: 12, color: paneInk(context).withValues(alpha: 0.66), fontWeight: FontWeight.w600)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          HijriCard(key: ValueKey(_shift), open: false),
          const SizedBox(height: 12),
          // the month as a grid: the arrows move between the months, each day with its other date small
          // under it, today full in the app's colour and the days of the seasons ringed
          SoftCard(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
            child: Column(children: [
              Row(children: [
                arrow(false),
                Expanded(
                  child: Column(children: [
                    Text('${hijriMonths[(sh.$2 - 1).clamp(0, 11)]} ${ar(sh.$1)}',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                    Text('${_gregDate(shownFirst)}  –  ${_gregDate(shownLast)}', style: TextStyle(fontSize: 11.5, color: soft, height: 1.5)),
                  ]),
                ),
                arrow(true),
              ]),
              if (_off != 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Pulse(
                    low: 0.94,
                    child: Material(
                      color: brown.withValues(alpha: isDark(context) ? 0.20 : 0.10),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _off = 0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          child: Text(tr('العودة إلى هذا الشهر'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(children: [
                for (final w in week)
                  Expanded(
                    child: Center(child: Text(w, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: soft))),
                  ),
              ]),
              const SizedBox(height: 6),
              for (var r = 0; r * 7 < lead + shownLen; r++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(
                        child: Builder(builder: (context) {
                          final day = r * 7 + c - lead + 1;
                          if (day < 1 || day > shownLen) return const SizedBox(height: 52);
                          final on = _off == 0 && day == h.$3;
                          final mark = marked.containsKey(day);
                          final g = DateTime(shownFirst.year, shownFirst.month, shownFirst.day + day - 1);
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              toast(context,
                                  '${mark ? '${marked[day]} • ' : ''}${week[g.weekday % 7]} ${ar(day)} ${hijriMonths[(sh.$2 - 1).clamp(0, 11)]} ${ar(sh.$1)} هـ • ${_gregDate(g)}');
                            },
                            child: SizedBox(
                              height: 52,
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: on ? brown : Colors.transparent,
                                    shape: BoxShape.circle,
                                    border: mark && !on ? Border.all(color: brown.withValues(alpha: 0.6), width: 1.4) : null,
                                  ),
                                  child: Text(ar(day),
                                      style: TextStyle(
                                          fontSize: 15,
                                          height: 1.2,
                                          fontWeight: on || mark ? FontWeight.w800 : FontWeight.w600,
                                          color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : (mark ? brown : null))),
                                ),
                                Text(g.day == 1 ? '${g.day}/${g.month}' : '${g.day}',
                                    style: TextStyle(fontSize: 10, height: 1.4, color: soft.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
                              ]),
                            ),
                          );
                        }),
                      ),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(tr('الرقم الصغير تحت كل يوم تاريخه الميلادي، واليوم المحاط بدائرة موسم. اضغط على أي يوم لتراه كاملًا.'),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft, height: 1.7)),
              ),
            ]),
          ),
          if (coming.isNotEmpty) ...[head('المواسم القادمة'), _list(context, coming)],
          if (gone.isNotEmpty) ...[head('مواسم مضت'), _list(context, gone)],
          head('ضبط التاريخ'),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(children: [
              Expanded(
                child: Text(tr('ضبط التاريخ بحسب رؤية بلدك'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.5)),
              ),
              IconButton(onPressed: () => _move(-1), icon: Icon(Sf.remove_circle_rounded, color: brown.withValues(alpha: 0.75), size: 28)),
              SizedBox(
                width: 30,
                child: Text(_shift == 0 ? tr('0') : (_shift > 0 ? '+${ar(_shift)}' : '-${ar(-_shift)}'),
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              IconButton(onPressed: () => _move(1), icon: Icon(Sf.add_circle_rounded, color: brown.withValues(alpha: 0.75), size: 28)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Text(tr('التاريخ بالحساب، وقد يختلف يومًا عن رؤية الهلال في بلدك؛ قدّمه أو أخّره من هنا.'),
                style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
          ),
        ],
      ),
    );
  }
}

/// «حاسبة الزكاة»: zakat of money, a quarter of a tenth once it reaches the nisab.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});
  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final _money = TextEditingController();
  final _gold = TextEditingController(text: AppSettings.I.textOf('zakatGold'));

  static double _num(String s) {
    const ard = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = ard.indexOf(c);
      if (i >= 0) {
        b.write(i);
      } else if (c == '.' || c == ',') {
        b.write(c == '.' ? '.' : '');
      } else {
        b.write(c);
      }
    }
    return double.tryParse(b.toString().trim()) ?? 0;
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _money.dispose();
    _gold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final money = _num(_money.text);
    final gold = _num(_gold.text);
    final nisab = gold * 85;
    final due = money > 0 && (gold <= 0 || money >= nisab);
    final zakat = money * 0.025;
    InputDecoration dec(String label, String hint) => InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('حاسبة الزكاة'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.fromLTRB(16, 12, 16, 40)),
        children: [
          TextField(
            controller: _money,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: dec('المال الذي حال عليه الحول', 'النقد وما في الحسابات وقيمة عروض التجارة'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _gold,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) {
              AppSettings.I.setText('zakatGold', v);
              setState(() {});
            },
            decoration: dec('سعر غرام الذهب اليوم بعملتك', 'لمعرفة النصاب (85 غرامًا من الذهب)'),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (gold > 0)
                Text('النصاب: ${_fmt(nisab)}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: softInk(context), height: 1.8)),
              if (money <= 0)
                Text(tr('اكتب مقدار المال لتظهر زكاته.'), style: TextStyle(fontSize: 15, height: 1.8))
              else if (!due)
                Text(tr('المال لم يبلغ النصاب، فلا زكاة فيه.'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.8))
              else ...[
                Text(tr('مقدار الزكاة (ربع العشر 2.5٪)'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.8)),
                Text(_fmt(zakat), style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: brown, height: 1.4)),
                if (gold <= 0)
                  Text(tr('اكتب سعر غرام الذهب للتحقق من بلوغ النصاب.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
              ],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
            child: Text(
                tr('هذه حاسبة لزكاة النقود وما في حكمها، على نصاب الذهب (85 غرامًا) وربع العشر بعد مرور سنة هجرية. زكاة الزروع والأنعام وما فيه تفصيل: اسأل عنها أهل العلم.'),
                style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.8)),
          ),
        ],
      ),
    );
  }
}

/// «قضاء رمضان»: the days owed and the days made up.
class QadaScreen extends StatefulWidget {
  const QadaScreen({super.key});
  @override
  State<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends State<QadaScreen> {
  late int _owed = AppSettings.I.numOf('qadaOwed', 0);
  late int _done = AppSettings.I.numOf('qadaDone', 0);

  void _set(int owed, int done) {
    setState(() {
      _owed = owed.clamp(0, 400);
      _done = done.clamp(0, _owed);
    });
    AppSettings.I.setNum('qadaOwed', _owed);
    AppSettings.I.setNum('qadaDone', _done);
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final left = _owed - _done;
    Widget stepper(String title, int v, VoidCallback minus, VoidCallback plus) => SoftCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
            IconButton(onPressed: minus, icon: const Icon(Sf.remove_circle_outline_rounded)),
            SizedBox(width: 44, child: Center(child: Text(ar(v), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)))),
            IconButton(onPressed: plus, icon: const Icon(Sf.add_circle_outline_rounded)),
          ]),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('قضاء رمضان'))),
      body: ListView(
        padding: barPad(context, const EdgeInsets.fromLTRB(16, 12, 16, 40)),
        children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            child: Column(children: [
              Text(left == 0 ? (_owed == 0 ? 'لا أيام مسجّلة' : 'أتممت القضاء') : 'بقي عليك',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: softInk(context))),
              if (left > 0) Text(ar(left), style: TextStyle(fontSize: 60, fontWeight: FontWeight.w800, color: brown, height: 1.3)),
              if (left > 0) Text(left == 1 ? tr('يوم واحد') : (left == 2 ? 'يومان' : (left <= 10 ? 'أيام' : 'يومًا')), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              if (_owed > 0) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                      value: _done / _owed, minHeight: 8, color: brown, backgroundColor: brown.withValues(alpha: 0.15)),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          stepper('الأيام التي أفطرتها', _owed, () => _set(_owed - 1, _done), () => _set(_owed + 1, _done)),
          const SizedBox(height: 10),
          stepper('الأيام التي قضيتها', _done, () => _set(_owed, _done - 1), () => _set(_owed, _done + 1)),
          if (left > 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: brown,
                    foregroundColor: isDark(context) ? const Color(0xFF1B1408) : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () {
                  _set(_owed, _done + 1);
                  toast(context, tr('سُجّل يوم قضاء'));
                },
                icon: const Icon(Sf.check_rounded),
                label: Text(tr('قضيت يومًا اليوم'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
        ],
      ),
    );
  }
}
