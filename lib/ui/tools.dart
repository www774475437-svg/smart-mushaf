import 'package:flutter/material.dart';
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
      appBar: AppBar(title: Text(tr('المسبحة'))),
      body: SafeArea(
        child: Column(children: [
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
                icon: Icon(Icons.refresh_rounded, color: softInk(context)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

String hijriText(DateTime d, [int shift = 0]) {
  final h = hijriOf(d, shift);
  return '${ar(h.$3)} ${hijriMonths[(h.$2 - 1).clamp(0, 11)]} ${ar(h.$1)}';
}

/// «التقويم الهجري»: today's date, the month as a grid, and the coming occasions.
class HijriScreen extends StatefulWidget {
  const HijriScreen({super.key});
  @override
  State<HijriScreen> createState() => _HijriScreenState();
}

class _HijriScreenState extends State<HijriScreen> {
  late int _shift = AppSettings.I.numOf('hijriShift', 0);

  void _move(int by) {
    setState(() => _shift = (_shift + by).clamp(-2, 2));
    AppSettings.I.setNum('hijriShift', _shift);
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final h = hijriOf(today, _shift);
    // the first day of this Hijri month, and how many days it has
    final first = DateTime(today.year, today.month, today.day - (h.$3 - 1));
    var len = 29;
    if (hijriOf(DateTime(first.year, first.month, first.day + 29), _shift).$2 == h.$2) len = 30;
    // the occasions still ahead, within a year
    const marks = <(int, int, String)>[
      (1, 1, 'رأس السنة الهجرية'),
      (1, 10, 'يوم عاشوراء'),
      (9, 1, 'أول رمضان'),
      (10, 1, 'عيد الفطر'),
      (12, 9, 'يوم عرفة'),
      (12, 10, 'عيد الأضحى'),
    ];
    final coming = <(String, int, DateTime)>[];
    for (var i = 0; i <= 360 && coming.length < marks.length; i++) {
      final d = DateTime(today.year, today.month, today.day + i);
      final x = hijriOf(d, _shift);
      for (final m in marks) {
        if (m.$1 == x.$2 && m.$2 == x.$3 && !coming.any((c) => c.$1 == m.$3)) coming.add((m.$3, i, d));
      }
    }
    const week = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];
    final lead = first.weekday % 7; // Sunday first
    return Scaffold(
      appBar: AppBar(title: Text(tr('التقويم الهجري'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF34466F), Color(0xFF263352), Color(0xFF1B2338)],
              ),
            ),
            child: Column(children: [
              Text(ar(h.$3), style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w800, height: 1.2)),
              Text('${hijriMonths[(h.$2 - 1).clamp(0, 11)]} ${ar(h.$1)} هـ',
                  style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 20, fontWeight: FontWeight.w700, height: 1.7)),
              Text('${week[today.weekday % 7]} • ${today.day}/${today.month}/${today.year} م',
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.8)),
            ]),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(children: [
              Row(children: [
                for (final w in week)
                  Expanded(
                    child: Center(child: Text(w, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: softInk(context)))),
                  ),
              ]),
              const SizedBox(height: 8),
              for (var r = 0; r * 7 < lead + len; r++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(
                        child: Builder(builder: (context) {
                          final day = r * 7 + c - lead + 1;
                          if (day < 1 || day > len) return const SizedBox(height: 38);
                          final on = day == h.$3;
                          return Center(
                            child: Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: on ? brown : Colors.transparent, shape: BoxShape.circle),
                              child: Text(ar(day),
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                                      color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : null)),
                            ),
                          );
                        }),
                      ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(children: [
              Expanded(
                child: Text(tr('ضبط التاريخ بحسب رؤية بلدك'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.5)),
              ),
              IconButton(onPressed: () => _move(-1), icon: const Icon(Icons.remove_circle_outline_rounded)),
              Text(_shift == 0 ? tr('0') : (_shift > 0 ? '+${ar(_shift)}' : '-${ar(-_shift)}'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              IconButton(onPressed: () => _move(1), icon: const Icon(Icons.add_circle_outline_rounded)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Text(tr('التاريخ بالحساب، وقد يختلف يومًا عن رؤية الهلال في بلدك؛ قدّمه أو أخّره من هنا.'),
                style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
          ),
          if (coming.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(8, 18, 8, 8),
              child: Text(tr('المواسم القادمة'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < coming.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(children: [
                      Expanded(child: Text(coming[i].$1, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
                      Text(coming[i].$2 == 0 ? 'اليوم' : 'بعد ${ar(coming[i].$2)} يومًا',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: brown)),
                    ]),
                  ),
                  if (i < coming.length - 1) Divider(height: 1, color: isDark(context) ? Colors.white10 : Colors.black12),
                ],
              ]),
            ),
          ],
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
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('حاسبة الزكاة'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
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
            IconButton(onPressed: minus, icon: const Icon(Icons.remove_circle_outline_rounded)),
            SizedBox(width: 44, child: Center(child: Text(ar(v), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)))),
            IconButton(onPressed: plus, icon: const Icon(Icons.add_circle_outline_rounded)),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('قضاء رمضان'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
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
                icon: const Icon(Icons.check_rounded),
                label: Text(tr('قضيت يومًا اليوم'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
        ],
      ),
    );
  }
}
