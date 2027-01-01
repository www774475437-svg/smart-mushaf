import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/day_store.dart';
import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hifz_plan.dart';
import 'khatma.dart';
import 'prayer_screen.dart';

String _clock(int minute) {
  final h = minute ~/ 60, m = minute % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'ص' : 'م'}';
}

/// «الجمعة 9:00 ص»: the day and the hour of the weekly reminder of «الكهف».
String kahfWhen(int v) => v < 0 ? tr('بلا تذكير') : '${tr(v ~/ 1440 == DateTime.thursday ? 'الخميس' : 'الجمعة')} ${_clock(v % 1440)}';

/// The time of the weekly reminder of «الكهف», as he likes it (asked 2027-01-01: Friday morning at nine, after noon,
/// the afternoon, the evening before, or a day and an hour of his own), or none.
Future<void> pickKahf(BuildContext context) async {
  const fri = DateTime.friday * 1440, thu = DateTime.thursday * 1440;
  final now = Notify.kahfAt;
  final ready = <(int, String)>[
    (fri + 9 * 60, 'صباح الجمعة'),
    (fri + 13 * 60 + 30, 'بعد ظهر الجمعة'),
    (fri + 16 * 60, 'عصر الجمعة'),
    (thu + 21 * 60, 'مساء الخميس'),
  ];
  final v = await showDialog<int>(
    context: context,
    builder: (c) => GlassDialog(
      title: Text(tr('تذكير سورة الكهف')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (at, name) in ready)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(tr(name), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_clock(at % 1440)),
            trailing: now == at ? const Icon(Sf.check_rounded, size: 20) : null,
            onTap: () => Navigator.pop(c, at),
          ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(tr('وقت أحدده'), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(now >= 0 && !ready.any((e) => e.$1 == now) ? kahfWhen(now) : tr('الخميس أو الجمعة، في الساعة التي تريد')),
          trailing: now >= 0 && !ready.any((e) => e.$1 == now) ? const Icon(Sf.check_rounded, size: 20) : null,
          onTap: () => Navigator.pop(c, -2),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(tr('بلا تذكير'), style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: now < 0 ? const Icon(Sf.check_rounded, size: 20) : null,
          onTap: () => Navigator.pop(c, -1),
        ),
      ]),
    ),
  );
  if (v == null || !context.mounted) return;
  var at = v;
  if (v == -2) {
    final day = await showDialog<int>(
      context: context,
      builder: (c) => GlassDialog(
        title: Text(tr('في أي يوم؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, DateTime.thursday), child: Text(tr('الخميس'))),
          TextButton(onPressed: () => Navigator.pop(c, DateTime.friday), child: Text(tr('الجمعة'))),
        ],
      ),
    );
    if (day == null || !context.mounted) return;
    final t = await showTimePicker(context: context, initialTime: day == DateTime.friday ? const TimeOfDay(hour: 9, minute: 0) : const TimeOfDay(hour: 21, minute: 0));
    if (t == null) return;
    at = day * 1440 + t.hour * 60 + t.minute;
  }
  if (at >= 0) await Notify.ask();
  AppSettings.I.setNum('kahfAt', at);
  Notify.syncKahf();
}

/// The reminders of the Quran as rows: also what the search of the settings finds.
List<Widget> notifyRows(BuildContext context) {
  final st = AppSettings.I;
  final us = UserStore.I;
  void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  return [
    // «الكهف» every week: on for everyone from the start, at the time each one likes
    GroupTile(
      icon: Sf.wb_sunny_rounded,
      color: const Color(0xFFB08D3C),
      title: tr('سورة الكهف كل جمعة'),
      subtitle: Notify.kahfAt < 0 ? tr('بلا تذكير') : '${kahfWhen(Notify.kahfAt)} • ${tr('اضغط لتغيير الوقت')}',
      onTap: () => pickKahf(context),
    ),
    SwitchListTile(
      secondary: const IconSquare(Sf.event_repeat_rounded, Color(0xFF6B4FA0)),
      title: Text(tr('المراجعة الذكية'), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(tr('يصلك إشعار في الخامسة مساءً بالسور التي حان وقت مراجعتها: بعد 3 أيام، ثم أسبوع، ثم شهر')),
      value: st.smartReview,
      onChanged: (v) async {
        if (v) await Notify.ask();
        st.smartReview = v;
        Notify.syncReview();
      },
    ),
    if (us.hasPlan)
      SwitchListTile(
        secondary: const IconSquare(Sf.flag_rounded, Color(0xFF2F6C8A)),
        title: Text(tr('ورد الحفظ اليومي'), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${tr('كل يوم في')} ${_clock(us.planHour * 60 + us.planMin)}'),
        value: us.planNotify,
        onChanged: (v) async {
          if (v) await Notify.ask();
          us.setPlanTime(us.planHour, us.planMin, v);
          Notify.syncPlan();
        },
      )
    else
      GroupTile(
        icon: Sf.flag_rounded,
        color: const Color(0xFF2F6C8A),
        title: tr('ورد الحفظ اليومي'),
        subtitle: tr('ضع خطة للحفظ ليذكّرك التطبيق بوردها'),
        onTap: () => go(const HifzPlanScreen()),
      ),
    if (us.hasKhatma)
      SwitchListTile(
        secondary: const IconSquare(Sf.menu_book_rounded, Color(0xFF8A5E24)),
        title: Text(tr('ورد الختمة'), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(us.khatmaRem >= 0 ? '${tr('كل يوم في')} ${_clock(us.khatmaRem)} • ${tr('اضغط لتغيير الوقت')}' : tr('بلا تذكير')),
        value: us.khatmaRem >= 0,
        onChanged: (v) async {
          if (!v) {
            us.setKhatmaRem(-1);
            Notify.syncKhatma();
            return;
          }
          final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 16, minute: 0));
          if (t == null) return;
          await Notify.ask();
          us.setKhatmaRem(t.hour * 60 + t.minute);
          Notify.syncKhatma();
        },
      )
    else
      GroupTile(
        icon: Sf.menu_book_rounded,
        color: const Color(0xFF8A5E24),
        title: tr('ورد الختمة'),
        subtitle: tr('ابدأ ختمة ليذكّرك التطبيق بوردها'),
        onTap: () => go(const KhatmaScreen()),
      ),
  ];
}

/// «الإشعارات»: every reminder of the app in one page, each kind in its own group.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    DayStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final pc = PrayerCtl.I;
    const prayers = [(0, 'الفجر'), (2, 'الظهر'), (3, 'العصر'), (4, 'المغرب'), (5, 'العشاء')];
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الإشعارات'))),
      body: ListenableBuilder(
        listenable: Listenable.merge([AppSettings.I, UserStore.I, pc, DayStore.I]),
        builder: (context, _) => ListTileTheme(
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
          child: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 20), children: [
            GroupCard(title: tr('القرآن'), children: notifyRows(context)),
            // the morning and the evening remembrances: each at its own time, changed by turning it off and on
            GroupCard(title: tr('الأذكار'), children: [
              for (final (key, name, icon, tone, at) in [
                ('dhikrAm', 'أذكار الصباح', Sf.wb_sunny_rounded, const Color(0xFFB07A2A), Notify.dhikrAm),
                ('dhikrPm', 'أذكار المساء', Sf.nightlight_round, const Color(0xFF4A5A94), Notify.dhikrPm),
              ])
                SwitchListTile(
                  secondary: IconSquare(icon, tone),
                  title: Text(tr(name), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(at >= 0 ? '${tr('كل يوم في')} ${_clock(at)} • ${tr('أطفئه وأشعله لتغيير الوقت')}' : tr('بلا تذكير')),
                  value: at >= 0,
                  onChanged: (v) async {
                    if (!v) {
                      AppSettings.I.setNum(key, -1);
                      Notify.syncDhikr();
                      return;
                    }
                    final t = await showTimePicker(context: context, initialTime: key == 'dhikrAm' ? const TimeOfDay(hour: 6, minute: 0) : const TimeOfDay(hour: 16, minute: 30));
                    if (t == null) return;
                    await Notify.ask();
                    AppSettings.I.setNum(key, t.hour * 60 + t.minute);
                    Notify.syncDhikr();
                  },
                ),
            ]),
            GroupCard(title: tr('اليوم'), children: [
              SwitchListTile(
                secondary: const IconSquare(Sf.nights_stay_rounded, Color(0xFF4A5BB5)),
                title: Text(tr('كلمة المساء'), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(tr('تذكير واحد في التاسعة مساءً بما بقي من بنود «اليوم»')),
                value: DayStore.I.evening,
                onChanged: (v) async {
                  if (v) await Notify.ask();
                  DayStore.I.evening = v;
                  DayStore.I.save();
                },
              ),
            ]),
            GroupCard(title: tr('الصلاة'), children: [
              if (pc.ready)
                for (final p in prayers)
                  SwitchListTile(
                    secondary: IconSquare(p.$1 == 0 ? Sf.wb_twilight_rounded : (p.$1 >= 4 ? Sf.nightlight_round : Sf.wb_sunny_rounded), const Color(0xFFB07A2A)),
                    title: Text('${tr('تنبيه')} ${tr(p.$2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    value: pc.alert[p.$1],
                    onChanged: (v) => pc.setAlert(p.$1, v),
                  ),
              GroupTile(
                icon: Sf.tune_rounded,
                color: const Color(0xFF4F5B66),
                title: tr('صوت الأذان وإعدادات الأوقات'),
                subtitle: pc.ready ? tr('المؤذن، وطريقة الحساب، وتعديل الدقائق') : tr('حدّد موقعك أولًا لتظهر تنبيهات الصلاة'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => pc.ready ? const PrayerSettingsScreen() : const PrayerScreen())),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 4, 26, 14),
              child: Text(tr('إن لم تصلك الإشعارات فاسمح بها للتطبيق من إعدادات الهاتف.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: SoftButton(
                  label: tr('اسمح بالإشعارات'),
                  icon: Sf.notifications_active_rounded,
                  soft: true,
                  onTap: () async {
                    final ok = await Notify.ask();
                    if (ok) {
                      await Notify.syncPrayers();
                      await Notify.syncReview();
                    }
                    if (context.mounted) toast(context, ok ? tr('الإشعارات مسموحة') : tr('لم يُسمح بالإشعارات. افتح إعدادات الهاتف.'));
                  }),
            ),
          ]),
        ),
      ),
    );
  }
}
