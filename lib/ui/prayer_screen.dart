import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/prayer.dart';
import '../services/audio.dart';
import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'permissions.dart';
import 'qibla.dart';
import 'tools.dart';

const List<IconData> kPrayerIcons = [
  Sf.wb_twilight_rounded,
  Sf.wb_sunny_outlined,
  Sf.wb_sunny_rounded,
  Sf.light_mode_outlined,
  Sf.nights_stay_rounded,
  Sf.nightlight_round,
];

const List<String> _gMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];

String _hm(DateTime t) => arText(prayerHm(t));

String _left(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  return arText('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}');
}

/// Rebuilds its child every second (the countdown to the coming prayer).
class _EverySecond extends StatefulWidget {
  final Widget Function(BuildContext, DateTime) builder;
  const _EverySecond({required this.builder});
  @override
  State<_EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<_EverySecond> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

/// The prayer times on the browse page: the coming prayer with its countdown, and the five times in a row.
class PrayerCard extends StatelessWidget {
  const PrayerCard({super.key});

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrayerScreen()));
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: ListenableBuilder(
        listenable: PrayerCtl.I,
        builder: (context, _) {
          final c = PrayerCtl.I;
          if (!c.ready) {
            Widget frost(Widget w) => ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5), child: w);
            const sample = ['5:12', '12:25', '3:40', '6:05', '7:30'];
            return SoftCard(
              onTap: open,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  TintSquare(Sf.access_time_filled_rounded, const Color(0xFF5856D6), size: 46, full: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('أوقات الصلاة'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                      Text(tr('حدّد موقعك لتظهر الأوقات'), style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  frost(Text('02:30:00',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: brown, height: 1.5, fontFeatures: const [FontFeature.tabularFigures()]))),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  for (var k = 0; k < 5; k++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(children: [
                          Text(PrayerTimes.names[const [0, 2, 3, 4, 5][k]], style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
                          const SizedBox(height: 3),
                          frost(Text(sample[k], style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800))),
                        ]),
                      ),
                    ),
                ]),
                const SizedBox(height: 6),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Sf.my_location_rounded, size: 16, color: brown),
                      const SizedBox(width: 6),
                      Text(tr('اضغط لتحديد موقعك'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
                    ]),
                  ),
                ),
              ]),
            );
          }
          return SoftCard(
            onTap: open,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: _EverySecond(builder: (context, now) {
              final t = c.timesFor(now)!;
              final nx = c.next(now);
              final ni = nx?.$1 ?? -1;
              final today = t.nextIndex(now) >= 0;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  TintSquare(ni >= 0 ? kPrayerIcons[ni] : Sf.access_time_filled_rounded, const Color(0xFF5856D6), size: 46, full: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('الصلاة القادمة'), style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
                      Text(nx == null ? '' : '${PrayerTimes.names[ni]}  ${_hm(nx.$2)}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(tr('بعد'), style: TextStyle(fontSize: 12, color: softInk(context), fontWeight: FontWeight.w600)),
                    Text(nx == null ? '' : _left(nx.$2.difference(now)),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: brown,
                            height: 1.5,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ]),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  for (final i in const [0, 2, 3, 4, 5])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: today && i == ni ? brown.withValues(alpha: 0.14) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(children: [
                          Text(PrayerTimes.names[i],
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: today && i == ni ? brown : softInk(context))),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(_hm(t.times[i]).split(' ').first,
                                style: TextStyle(
                                    fontSize: 14.5, fontWeight: FontWeight.w800, color: today && i == ni ? brown : null)),
                          ),
                        ]),
                      ),
                    ),
                ]),
                if (c.city.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(Sf.near_me_rounded, size: 13, color: softInk(context)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(c.city.split('،').take(2).join('،'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: softInk(context))),
                    ),
                    Text(hijriText(now, AppSettings.I.numOf('hijriShift', 0)), style: TextStyle(fontSize: 12, color: softInk(context))),
                  ]),
                ],
              ]);
            }),
          );
        },
      ),
    );
  }
}

/// «أوقات الصلاة»: the day, the coming prayer and its countdown, the times with their alerts, and the qibla.
class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});
  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> with WidgetsBindingObserver {
  bool _busy = false;
  String? _err;

  /// The phone has said no to the place for good: only its settings can allow it now.
  bool _refused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // back from the phone's settings: if the place is allowed now, it is found at once
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _refused) {
      _check().then((_) {
        if (!_refused && !PrayerCtl.I.ready && mounted) _locate();
      });
    }
  }

  Future<void> _check() async {
    final r = await locationRefused();
    if (mounted && r != _refused) setState(() => _refused = r);
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = await PrayerCtl.I.locate();
    await _check();
    if (mounted) {
      setState(() {
        _busy = false;
        _err = _refused ? null : e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(tr('أوقات الصلاة')),
        actions: [
          BarIcon(
            tooltip: tr('التقويم الهجري'),
            icon: const Icon(Sf.calendar_month_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HijriScreen())),
          ),
          BarIcon(
            tooltip: tr('إعدادات أوقات الصلاة'),
            icon: const Icon(Sf.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrayerSettingsScreen())),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([PrayerCtl.I, AppSettings.I]),
        builder: (context, _) {
          final c = PrayerCtl.I;
          if (!c.ready) {
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  color: Theme.of(context).colorScheme.surface,
                ),
                child: _refused
                    // the place refused: said plainly, with the way to allow it, or a city instead
                    ? Column(children: [
                        Icon(Sf.wrong_location_outlined, color: brown, size: 50),
                        const SizedBox(height: 10),
                        Text(tr('الموقع غير مسموح'),
                            textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.6)),
                        const SizedBox(height: 6),
                        Text(tr('منعتَ التطبيق من معرفة موقعك، فلا تُحسب أوقات صلاتك ولا اتجاه القبلة. افتح إعدادات الجوال، ثم «الموقع»، واختر «أثناء استخدام التطبيق».'),
                            textAlign: TextAlign.center, style: TextStyle(color: softInk(context), fontSize: 13.5, height: 1.8)),
                        const SizedBox(height: 18),
                        SoftButton(label: tr('فعّل الموقع'), icon: Sf.settings_outlined, onTap: openPhoneSettings),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => showCitySearch(context),
                          child: Text(tr('أو اختر مدينتك'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ])
                    : Column(children: [
                  Icon(Sf.location_on_rounded, color: brown, size: 46),
                  const SizedBox(height: 10),
                  Text(tr('حدّد موقعك لحساب أوقات الصلاة'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.6)),
                  const SizedBox(height: 6),
                  Text(tr('الأوقات تُحسب على جوالك بلا إنترنت، وموقعك يبقى عندك.'),
                      textAlign: TextAlign.center, style: TextStyle(color: softInk(context), fontSize: 13.5, height: 1.7)),
                  const SizedBox(height: 18),
                  SoftButton(
                    label: _busy ? tr('جارٍ تحديد الموقع…') : tr('حدّد موقعي تلقائيًّا'),
                    icon: Sf.my_location_rounded,
                    onTap: _busy ? null : _locate,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => showCitySearch(context),
                    child: Text(tr('أو اكتب اسم مدينتك'), style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_err!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC62828), height: 1.7)),
                ),
            ]);
          }
          return _EverySecond(builder: (context, now) {
            final t = c.timesFor(now)!;
            final nx = c.next(now)!;
            final ni = nx.$1;
            final today = t.nextIndex(now) >= 0;
            // how far the time has gone between the last prayer and the coming one
            DateTime prev;
            if (!today) {
              prev = t.times[5];
            } else if (ni == 0) {
              prev = c.timesFor(now.subtract(const Duration(days: 1)))!.times[5];
            } else {
              prev = t.times[ni == 2 ? 0 : ni - 1];
            }
            final pi = !today || ni == 0 ? 5 : (ni == 2 ? 0 : ni - 1);
            final span = nx.$2.difference(prev).inSeconds;
            final gone = span <= 0 ? 0.0 : (now.difference(prev).inSeconds / span).clamp(0.0, 1.0).toDouble();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                // until the phone is allowed to alert, nothing sounds: one slim line asks for it
                if (AppSettings.I.textOf('notifOk').isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        final ok = await Notify.ask();
                        if (ok) {
                          AppSettings.I.setText('notifOk', '1');
                          for (final i in const [0, 2, 3, 4, 5]) {
                            await c.setAlert(i, true);
                          }
                          await Notify.syncPrayers();
                          if (context.mounted) toast(context, tr('فُعّلت تنبيهات الصلوات الخمس'));
                        } else if (context.mounted) {
                          // the phone has said no: only its settings can allow the alerts now
                          final go = await explainPermission(context,
                              icon: Sf.notifications_off_outlined,
                              title: tr('التنبيهات غير مسموحة'),
                              body: tr('منعتَ التطبيق من التنبيهات، فلا يصلك الأذان عند دخول الوقت. افتح إعدادات الجوال، ثم «الإشعارات»، وفعّلها لتبيان القرآن.'),
                              go: tr('افتح الإعدادات'));
                          if (go) await openPhoneSettings();
                        }
                        if (mounted) setState(() {});
                      },
                      // a slim line of the app's own cards; only its bell is red
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18)),
                        child: Row(children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFB4483C).withValues(alpha: 0.12)),
                            child: const Icon(Sf.notifications_active_rounded, size: 15, color: Color(0xFFB4483C)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(tr('فعّل الأذان ليصلك عند كل صلاة'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: paneInk(context), fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5)),
                          ),
                          FwdIcon(color: softInk(context)),
                        ]),
                      ),
                    ),
                  ),
                // the head, dark like the app's own panes: the two dates and the place, then the coming
                // prayer with what is left to it, and the road from the prayer before it, which fills as its time draws near
                DarkHead(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(hijriText(now, AppSettings.I.numOf('hijriShift', 0)),
                              style: TextStyle(color: paneInk(context), fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                          Text('${ar(now.day)} ${_gMonths[now.month - 1]} ${ar(now.year)}',
                              style: TextStyle(color: paneInk(context).withValues(alpha: 0.62), fontSize: 12.5, height: 1.6)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: paneInk(context).withValues(alpha: 0.055),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrayerSettingsScreen())),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Sf.near_me_rounded, size: 13, color: paneInk(context)),
                              const SizedBox(width: 5),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 132),
                                child: Text(c.city.isEmpty ? tr('موقعك المحفوظ') : c.city.split('،').first.split(',').first.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: paneInk(context), fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('الصلاة القادمة'), style: TextStyle(color: softInk(context), fontSize: 13, fontWeight: FontWeight.w700, height: 1.4)),
                          Text(tr(PrayerTimes.names[ni]),
                              style: TextStyle(color: paneInk(context), fontSize: 26, fontWeight: FontWeight.w800, height: 1.4)),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(_left(nx.$2.difference(now)),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  color: paneInk(context),
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                  height: 1.25,
                                  fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    // the road from the last prayer to the coming one, with the marks of the row below
                    Row(children: [
                      PrayerMark(pi, size: 20, color: softInk(context)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 12,
                          child: LayoutBuilder(
                            builder: (context, b) => Stack(alignment: AlignmentDirectional.centerStart, children: [
                              Container(height: 4, decoration: BoxDecoration(color: paneInk(context).withValues(alpha: 0.09), borderRadius: BorderRadius.circular(2))),
                              Container(width: 6 + (b.maxWidth - 12) * gone, height: 4, decoration: BoxDecoration(color: paneInk(context), borderRadius: BorderRadius.circular(2))),
                              PositionedDirectional(
                                start: (b.maxWidth - 12) * gone,
                                child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: paneInk(context))),
                              ),
                            ]),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      PrayerMark(ni, size: 24, color: paneInk(context)),
                    ]),
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('${tr(PrayerTimes.names[pi])} ${_hm(prev)}', style: TextStyle(color: paneInk(context).withValues(alpha: 0.62), fontSize: 12.5, height: 1.6)),
                      Text('${tr('يدخل وقتها')} ${_hm(nx.$2)}', style: TextStyle(color: paneInk(context).withValues(alpha: 0.62), fontSize: 12.5, height: 1.6)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                // the six times in one row, the coming one marked, each with its bell
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
                  child: Row(children: [
                    for (var i = 0; i < 6; i++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            color: today && i == ni ? paneInk(context).withValues(alpha: 0.055) : null,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(children: [
                            PrayerMark(i, size: 22, color: today && i == ni ? paneInk(context) : softInk(context)),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(PrayerTimes.names[i],
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: today && i == ni ? FontWeight.w800 : FontWeight.w600,
                                      // what has passed today is quieter than what is to come
                                      color: today && i < ni ? softInk(context) : null)),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_hm(t.times[i]).replaceAll(' ص', '').replaceAll(' م', ''),
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: today && i < ni ? softInk(context) : null,
                                      fontFeatures: const [FontFeature.tabularFigures()])),
                            ),
                            if (i == 1)
                              const SizedBox(height: 40)
                            else
                              // the bell as a small round button of the app: full in the app's colour when the
                              // alert is on, a quiet ring when it is off
                              SizedBox(
                                height: 40,
                                child: Center(
                                  child: Tooltip(
                                    message: c.alert[i] ? 'التنبيه مفعّل' : 'التنبيه متوقف',
                                    child: Pulse(
                                      low: 0.88,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          c.setAlert(i, !c.alert[i]);
                                        },
                                        // a bell alone, no plate under it: dark when it will sound, crossed and pale when not
                                        child: SizedBox(
                                          width: 44,
                                          height: 40,
                                          child: Icon(c.alert[i] ? Sf.notifications_active_rounded : Sf.notifications_off_outlined,
                                              color: c.alert[i] ? paneInk(context) : softInk(context).withValues(alpha: 0.7), size: 18),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ]),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                  child: Text(tr('الجرس تحت كل صلاة يشغّل تنبيهها أو يوقفه.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                ),
                const SizedBox(height: 14),
                QiblaMapCard(lat: c.lat!, lng: c.lng!),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                  child: Text(
                      'طريقة الحساب: ${c.method.name}. الأوقات محسوبة فلكيًّا وقد تختلف دقيقة أو دقيقتين عن تقويم مسجدك، ويمكنك تصحيحها من الإعدادات.',
                      style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                ),
              ],
            );
          });
        },
      ),
    );
  }
}

/// The mark of a prayer's hour, a different one for each: the first light on the horizon, the sun rising out
/// of it, the sun full at noon, the sun leaning in the afternoon, the sun gone under, and the crescent.
class PrayerMark extends StatelessWidget {
  final int i;
  final double size;
  final Color color;
  const PrayerMark(this.i, {super.key, this.size = 22, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _HourPaint(i, color)));
}

class _HourPaint extends CustomPainter {
  final int i;
  final Color color;
  _HourPaint(this.i, this.color);
  @override
  void paint(Canvas c, Size z) {
    final s = z.width;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final full = Paint()..color = color;
    Offset o(double x, double y) => Offset(s * x, s * y);
    void rays(Offset m, double a, double b, Iterable<double> degs) {
      for (final d in degs) {
        final u = Offset(math.cos(d * math.pi / 180), math.sin(d * math.pi / 180));
        c.drawLine(m + u * (s * a), m + u * (s * b), pen);
      }
    }

    void ground() => c.drawLine(o(0.10, 0.74), o(0.90, 0.74), pen);
    switch (i) {
      case 0: // the first light: a low bow over the horizon
        ground();
        c.drawArc(Rect.fromCircle(center: o(0.5, 0.74), radius: s * 0.20), math.pi, math.pi, false, pen);
        c.drawArc(Rect.fromCircle(center: o(0.5, 0.74), radius: s * 0.37), math.pi * 1.12, math.pi * 0.76, false, pen);
      case 1: // rising
        ground();
        c.drawArc(Rect.fromCircle(center: o(0.5, 0.74), radius: s * 0.20), math.pi, math.pi, true, full);
        rays(o(0.5, 0.74), 0.33, 0.45, const [200, 235, 270, 305, 340]);
      case 2: // noon
        c.drawCircle(o(0.5, 0.5), s * 0.19, full);
        rays(o(0.5, 0.5), 0.32, 0.44, [for (var k = 0; k < 8; k++) k * 45.0]);
      case 3: // the afternoon: the sun leaning, its shadow long
        c.drawCircle(o(0.62, 0.36), s * 0.17, pen);
        c.drawLine(o(0.10, 0.84), o(0.60, 0.84), pen);
        c.drawLine(o(0.40, 0.62), o(0.14, 0.84), pen);
      case 4: // gone under
        ground();
        c.drawArc(Rect.fromCircle(center: o(0.5, 0.74), radius: s * 0.20), math.pi, math.pi, true, full);
        c.drawLine(o(0.5, 0.14), o(0.5, 0.40), pen);
        c.drawPath(Path()..moveTo(s * 0.38, s * 0.29)..lineTo(s * 0.5, s * 0.41)..lineTo(s * 0.62, s * 0.29), pen);
      default: // night
        c.drawPath(
            Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o(0.48, 0.52), radius: s * 0.36)), Path()..addOval(Rect.fromCircle(center: o(0.64, 0.38), radius: s * 0.31))), full);
    }
  }

  @override
  bool shouldRepaint(_HourPaint o) => o.i != i || o.color != color;
}

/// A small dial: north on top, and a hand toward the qibla.
class _QiblaPainter extends CustomPainter {
  final double deg;
  final Color tone, soft;
  _QiblaPainter(this.deg, this.tone, this.soft);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = soft.withValues(alpha: 0.5));
    // the mark of the north
    canvas.drawLine(c + Offset(0, -r), c + Offset(0, -r + 7), Paint()..strokeWidth = 2.4..color = soft);
    final a = (deg - 90) * math.pi / 180;
    final tip = c + Offset(math.cos(a), math.sin(a)) * (r - 6);
    canvas.drawLine(c, tip, Paint()..strokeWidth = 3.4..strokeCap = StrokeCap.round..color = tone);
    canvas.drawCircle(tip, 4.5, Paint()..color = tone);
    canvas.drawCircle(c, 3.5, Paint()..color = tone);
  }

  @override
  bool shouldRepaint(covariant _QiblaPainter old) => old.deg != deg || old.tone != tone;
}

/// Looks for a city by its name and keeps the chosen one as the place of the prayer times.
Future<void> showCitySearch(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _CitySearch(),
  );
}

class _CitySearch extends StatefulWidget {
  const _CitySearch();
  @override
  State<_CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends State<_CitySearch> {
  final _c = TextEditingController();
  List<Place> _res = const [];
  bool _busy = false;
  String? _msg;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final q = _c.text.trim();
    if (q.length < 2) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final l = await PrayerCtl.I.search(q);
      if (!mounted) return;
      setState(() {
        _res = l;
        _msg = l.isEmpty ? 'لم أجد مدينة بهذا الاسم. جرّب كتابته بطريقة أخرى.' : null;
      });
    } catch (_) {
      if (mounted) setState(() => _msg = 'تعذّر البحث. تحقق من الإنترنت.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr('اكتب اسم مدينتك'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
          controller: _c,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _go(),
          decoration: InputDecoration(
            hintText: tr('مثال: مكة المكرمة'),
            filled: true,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            suffixIcon: IconButton(onPressed: _go, icon: const Icon(Sf.search_rounded)),
          ),
        ),
        if (_busy) const Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator(strokeWidth: 2.5)),
        if (_msg != null) Padding(padding: const EdgeInsets.all(16), child: Text(_msg!, textAlign: TextAlign.center)),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final p in _res)
                ListTile(
                  leading: Icon(Sf.location_city_rounded, color: brownOf(context)),
                  title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.6)),
                  onTap: () {
                    PrayerCtl.I.setPlace(p.lat, p.lng, p.name.split('،').take(3).join('،'));
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// The settings of the prayer times, each matter in its own card.
class PrayerSettingsScreen extends StatefulWidget {
  const PrayerSettingsScreen({super.key});
  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends State<PrayerSettingsScreen> {
  bool _busy = false;

  Future<void> _locate() async {
    setState(() => _busy = true);
    final e = await PrayerCtl.I.locate();
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, e ?? 'تم تحديد موقعك');
  }

  Future<void> _coords() async {
    final c = PrayerCtl.I;
    final a = TextEditingController(text: c.lat?.toStringAsFixed(4) ?? '');
    final b = TextEditingController(text: c.lng?.toStringAsFixed(4) ?? '');
    const kb = TextInputType.numberWithOptions(decimal: true, signed: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassDialog(
        title: Text(tr('إدخال الإحداثيات')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, keyboardType: kb, decoration: InputDecoration(labelText: tr('خط العرض (مثال: 42.39)'))),
          TextField(controller: b, keyboardType: kb, decoration: InputDecoration(labelText: tr('خط الطول (مثال: -83.05)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ'))),
        ],
      ),
    );
    final x = double.tryParse(a.text.trim()), y = double.tryParse(b.text.trim());
    if (ok == true && x != null && y != null && x.abs() <= 90 && y.abs() <= 180) {
      c.setPlace(x, y, '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final line = isDark(context) ? Colors.white10 : Colors.black12;

    Widget card(List<Widget> rows) => Padding(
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

    Widget mark(bool on) => Icon(on ? Sf.check_circle_rounded : Sf.radio_button_unchecked_rounded,
        color: on ? brown : softInk(context).withValues(alpha: 0.6), size: 24);

    Widget choice(String title, bool on, VoidCallback f, {String? sub, Widget? before, IconData? icon}) => InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 13, 14, 13),
            child: Row(children: [
              if (icon != null) ...[Icon(icon, color: softInk(context), size: 22), const SizedBox(width: 12)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                  if (sub != null) Text(sub, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
                ]),
              ),
              if (before != null) before,
              mark(on),
            ]),
          ),
        );

    // the heading of a group, as in the app's settings: the app's own colour over its card
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(26, 18, 26, 8),
          child: Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: brown)),
        );
    // the colour of each time of the day, on its mark wherever the times are listed
    const tones = [Color(0xFF4E5BA6), Color(0xFFE08A1E), Color(0xFFD9A300), Color(0xFFCB6D2E), Color(0xFFB4483C), Color(0xFF3F4A8A)];
    // one choice among many in a row of its own: its mark, its name, and the choice in the small crystal list
    Widget pickRow<T>(IconData icon, Color tone, String title, T value, List<(T, String)> items, ValueChanged<T> f, {String? sub}) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconSquare(icon, tone),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                  if (sub != null) Text(sub, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
                ]),
              ),
            ]),
            GlassPick<T>(wide: true, value: value, items: items, onChanged: f, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: brown)),
          ]),
        );

    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('إعدادات أوقات الصلاة'))),
      body: ListenableBuilder(
        listenable: PrayerCtl.I,
        builder: (context, _) {
          final c = PrayerCtl.I;
          final t = c.timesFor(DateTime.now());
          return ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              head(tr('الموقع')),
              card([
                InkWell(
                  onTap: _busy ? null : _locate,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 14, 12),
                    child: Row(children: [
                      const IconSquare(Sf.near_me_rounded, Color(0xFF3478F6)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_busy ? tr('جارٍ تحديد الموقع…') : 'تحديد تلقائي بحسب موقع الجوال',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                          if (c.ready)
                            Text(c.city.isEmpty ? tr('موقع محفوظ بلا اسم') : c.city,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: brown, height: 1.5)),
                        ]),
                      ),
                      Icon(Sf.my_location_rounded, color: brown, size: 22),
                    ]),
                  ),
                ),
                InkWell(
                  onTap: () => showCitySearch(context),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(18, 15, 12, 15),
                    child: Row(children: [
                      const IconSquare(Sf.location_city_rounded, Color(0xFFE08A1E)),
                      const SizedBox(width: 14),
                      Expanded(child: Text(tr('إدخال اسم المدينة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      FwdIcon(color: softInk(context)),
                    ]),
                  ),
                ),
                InkWell(
                  onTap: _coords,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(18, 15, 12, 15),
                    child: Row(children: [
                      const IconSquare(Sf.pin_drop_outlined, Color(0xFF6B4FA0)),
                      const SizedBox(width: 14),
                      Expanded(child: Text(tr('إدخال خط العرض والطول'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      FwdIcon(color: softInk(context)),
                    ]),
                  ),
                ),
              ]),
              head(tr('التنبيه عند دخول الوقت')),
              card([
                for (final i in const [0, 2, 3, 4, 5])
                  SwitchListTile(
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 2, 10, 2),
                    secondary: IconSquare(kPrayerIcons[i], tones[i]),
                    title: Text(PrayerTimes.names[i], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    value: c.alert[i],
                    onChanged: (v) => c.setAlert(i, v),
                  ),
              ]),
              head(tr('صوت الأذان')),
              card([
                for (final e in kAlertSounds.entries)
                  choice(
                    kAdhanPlace[e.key] == null ? e.value : '${e.value} • ${kAdhanPlace[e.key]}',
                    c.sound == e.key,
                    () => c.setSound(e.key),
                    before: e.key == 'default'
                        ? null
                        : IconButton(
                            tooltip: tr('استمع إلى الأذان'),
                            onPressed: () async {
                              final ok = await AudioCtl.I.playAdhan(e.key, e.value);
                              if (!ok && context.mounted) toast(context, tr('تعذّر تشغيل الأذان. تأكد من الاتصال.'));
                            },
                            icon: Icon(Sf.play_circle_fill_rounded, color: softInk(context), size: 26),
                          ),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
                child: Text(tr('اضغط علامة التشغيل لتسمع أذان المؤذن كاملًا قبل أن تختاره. عند دخول الوقت يُسمع أول الأذان، فالجوال لا يسمح للتنبيه بأكثر من ثلاثين ثانية.'),
                    style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
              ),
              head(tr('تصحيح الأوقات بالدقائق')),
              card([
                for (var i = 0; i < 6; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
                    child: Row(children: [
                      IconSquare(kPrayerIcons[i], tones[i]),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(PrayerTimes.names[i], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                          if (t != null) Text(_hm(t.times[i]), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.4)),
                        ]),
                      ),
                      IconButton(
                          onPressed: () => c.setAdj(i, c.adj[i] - 1),
                          icon: Icon(Sf.remove_circle_rounded, color: brown.withValues(alpha: 0.75), size: 28)),
                      SizedBox(
                        width: 34,
                        child: Text(arText('${c.adj[i]}'),
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.adj[i] == 0 ? null : brown)),
                      ),
                      IconButton(
                          onPressed: () => c.setAdj(i, c.adj[i] + 1),
                          icon: Icon(Sf.add_circle_rounded, color: brown.withValues(alpha: 0.75), size: 28)),
                    ]),
                  ),
              ]),
              head(tr('وقت العصر')),
              card([
                choice('الشافعي والمالكي والحنبلي', !c.hanafi, () => c.setHanafi(false), sub: tr('ظلّ كل شيء مثله')),
                choice('الحنفي', c.hanafi, () => c.setHanafi(true), sub: tr('ظلّ كل شيء مثلاه')),
              ]),
              head(tr('طريقة الحساب')),
              card([
                pickRow<String>(
                  Sf.public_rounded,
                  const Color(0xFF1F7F93),
                  tr('طريقة الحساب'),
                  c.methodId,
                  [('', tr('تلقائي')), for (final m in kPrayerMethods) (m.id, m.name), ('custom', tr('زوايا مخصصة'))],
                  c.setMethod,
                  sub: c.methodId.isEmpty
                      ? kPrayerMethods.firstWhere((e) => e.id == c.autoMethodId).name
                      : (c.methodId == 'custom'
                          ? 'الفجر ${arText(c.fajrAngle.toStringAsFixed(1))}° • العشاء ${arText(c.ishaAngle.toStringAsFixed(1))}°'
                          : null),
                ),
                if (c.methodId == 'custom')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                    child: Column(children: [
                      Row(children: [
                        SizedBox(width: 60, child: Text(tr('الفجر'), style: TextStyle(fontWeight: FontWeight.w600))),
                        Expanded(
                          child: Slider(
                              min: 12,
                              max: 21,
                              divisions: 18,
                              value: c.fajrAngle.clamp(12, 21).toDouble(),
                              onChanged: (v) => c.setAngles(v, c.ishaAngle)),
                        ),
                      ]),
                      Row(children: [
                        SizedBox(width: 60, child: Text(tr('العشاء'), style: TextStyle(fontWeight: FontWeight.w600))),
                        Expanded(
                          child: Slider(
                              min: 12,
                              max: 21,
                              divisions: 18,
                              value: c.ishaAngle.clamp(12, 21).toDouble(),
                              onChanged: (v) => c.setAngles(c.fajrAngle, v)),
                        ),
                      ]),
                    ]),
                  ),
              ]),
              head(tr('خطوط العرض العليا')),
              card([
                pickRow<String>(Sf.wb_twilight_rounded, const Color(0xFF6B4FA0), tr('قاعدة الفجر والعشاء'), c.highLat,
                    [for (final e in kHighLatRules.entries) (e.key, e.value)], c.setHighLat),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
                child: Text(tr('حيث لا تكاد الشمس تغيب لا يُعرف الفجر والعشاء بالزاوية وحدها، وهذه القاعدة تحدّدهما.'),
                    style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
              ),
            ],
          );
        },
      ),
    );
  }
}
