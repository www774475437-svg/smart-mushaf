import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/prayer.dart';
import '../data/surah_names.dart';
import 'settings.dart';
import 'audio.dart';
import 'prayer_ctl.dart';
import 'store.dart';

/// The daily reminder of the memorization plan, and the alerts of the prayer times.
class Notify {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _planId = 71;

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> init() async {
    if (!supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // the permission is asked for when an alert is first turned on, not when the app opens
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ), onDidReceiveNotificationResponse: (r) => _tapped(r.payload));
      // opened by touching the alert of a prayer: the whole adhan is heard
      try {
        final l = await _plugin.getNotificationAppLaunchDetails();
        if (l?.didNotificationLaunchApp == true) _tapped(l?.notificationResponse?.payload);
      } catch (_) {}
      _ready = true;
      // the channel of what is sent to the phone while the app is closed (Android draws those alerts in it)
      if (_android) {
        try {
          await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.createNotificationChannel(const AndroidNotificationChannel('tibyan_push', 'رسائل التطبيق', description: 'تحديث جديد، والردّ على رسالتك', importance: Importance.high));
        } catch (_) {}
      }
      // the permission is asked once, a little after the first opening, so the alerts that are on by
      // default (the prayers, the review, the evening word) reach him while the app is closed
      try {
        final p = await SharedPreferences.getInstance();
        // the filmed tour and the store pictures never show the phone's question over the app
        const filming = String.fromEnvironment('DEMO') != '' || String.fromEnvironment('SHOTS') != '';
        if (!filming && p.getBool('notifyAsked') != true) {
          await Future.delayed(const Duration(seconds: 4));
          await ask();
          await p.setBool('notifyAsked', true);
        }
      } catch (_) {}
      await syncPlan();
      await syncKhatma();
      await syncDhikr();
      await syncKahf();
      await PrayerCtl.I.init();
      await syncPrayers();
      await syncReview();
      // what he memorizes or reviews moves the coming reminders; set them again a moment after
      UserStore.I.addListener(() {
        _again?.cancel();
        _again = Timer(const Duration(seconds: 3), syncReview);
      });
    } catch (_) {}
  }

  static Timer? _again;
  static const _reviewBase = 400;

  /// «المراجعة الذكية» outside the app: one word in the late afternoon on each of the coming days that
  /// has surahs due, naming them. Set again whenever the reviews change and whenever the app opens.
  static String _reviewWas = '-';
  static Future<void> syncReview() async {
    if (!supported || !_ready) return;
    // a turned page or a mark changes nothing here: the alerts are set anew only when the reviews themselves
    // (or the day) changed, for setting them holds the screen a moment
    final us = UserStore.I;
    final sig = '${AppSettings.I.smartReview}|${UserStore.dayNumber()}|${[for (final e in us.review.entries) if (us.memorized.contains(e.key)) '${e.key}:${e.value.length > 1 ? e.value[1] : 0}'].join(',')}';
    if (sig == _reviewWas) return;
    _reviewWas = sig;
    try {
      for (var d = 0; d < 7; d++) {
        await _plugin.cancel(_reviewBase + d);
      }
      if (!AppSettings.I.smartReview) return;
      final st = UserStore.I;
      final now = DateTime.now();
      final today = UserStore.dayNumber();
      for (var d = 0; d < 7; d++) {
        final dn = today + d;
        final due = st.review.entries.where((e) => st.memorized.contains(e.key) && e.value[1] <= dn).map((e) => e.key).toList()
          ..sort((a, b) => st.review[a]![1].compareTo(st.review[b]![1]));
        if (due.isEmpty) continue;
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
        final at = DateTime(day.year, day.month, day.day, 17);
        if (!at.isAfter(now)) continue;
        final names = due.take(3).map((x) => 'سورة ${surahName(x)}').join('، ');
        final more = due.length > 3 ? ' وغيرها' : '';
        await _plugin.zonedSchedule(
          _reviewBase + d,
          'حان وقت المراجعة',
          'راجع اليوم من حفظك: $names$more',
          tz.TZDateTime.from(at.toUtc(), tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails('review', 'المراجعة الذكية',
                channelDescription: 'تذكير بمراجعة السور المحفوظة في وقتها', importance: Importance.high, priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {}
  }

  /// A verse about the prayer, shown in the alert of each prayer (0 الفجر, 2 الظهر, 3 العصر, 4 المغرب, 5 العشاء).
  static const Map<int, String> _adhanAyah = {
    0: '﴿أَقِمِ الصَّلَاةَ لِدُلُوكِ الشَّمْسِ إِلَىٰ غَسَقِ اللَّيْلِ وَقُرْآنَ الْفَجْرِ ۖ إِنَّ قُرْآنَ الْفَجْرِ كَانَ مَشْهُودًا﴾',
    2: '﴿إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ كِتَابًا مَّوْقُوتًا﴾',
    3: '﴿حَافِظُوا عَلَى الصَّلَوَاتِ وَالصَّلَاةِ الْوُسْطَىٰ وَقُومُوا لِلَّهِ قَانِتِينَ﴾',
    4: '﴿وَأَقِمِ الصَّلَاةَ طَرَفَيِ النَّهَارِ وَزُلَفًا مِّنَ اللَّيْلِ ۚ إِنَّ الْحَسَنَاتِ يُذْهِبْنَ السَّيِّئَاتِ﴾',
    5: '﴿وَاسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ ۚ وَإِنَّهَا لَكَبِيرَةٌ إِلَّا عَلَى الْخَاشِعِينَ﴾',
  };

  /// Opens the talk whose answer an alert told of.
  static void Function(String id)? onAsk;

  /// «اسأل تبيان» answered while the app was not in front: only that it answered, not what it said.
  static Future<void> answered(String id) async {
    if (!supported || !_ready) return;
    try {
      await _plugin.show(
        72,
        tr('اسأل تبيان'),
        tr('أُجيب عن سؤالك. اضغط هنا لعرض الإجابة.'),
        const NotificationDetails(
          android: AndroidNotificationDetails('ask', 'اسأل تبيان', channelDescription: 'وصول جواب سؤالك', importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(),
        ),
        payload: 'ask:$id',
      );
    } catch (_) {}
  }

  /// The alert carries only the first half minute of the adhan; a touch on it plays it whole.
  static void _tapped(String? payload) {
    if (payload != null && payload.startsWith('ask:')) {
      final id = payload.substring(4);
      Future.delayed(const Duration(milliseconds: 900), () => onAsk?.call(id));
      return;
    }
    if (payload != null && payload.startsWith('dhikr:')) {
      final evening = payload.endsWith('e');
      Future.delayed(const Duration(milliseconds: 900), () => onDhikr?.call(evening));
      return;
    }
    if (payload == 'kahf') {
      Future.delayed(const Duration(milliseconds: 900), () => onKahf?.call());
      return;
    }
    if (payload == null || !payload.startsWith('adhan:')) return;
    final id = payload.substring(6);
    final name = kAlertSounds[id];
    if (name == null) return;
    Future.delayed(const Duration(milliseconds: 900), () => AudioCtl.I.playAdhan(id, name));
  }

  /// Asks for the notification permission (needed on Android 13 and later).
  static Future<bool> ask() async {
    final ok = await _ask();
    // once he allows alerts, the phone also hears what the developer sends while the app is closed
    if (ok) afterAllowed?.call();
    return ok;
  }

  /// Called when he has allowed alerts.
  static void Function()? afterAllowed;

  static Future<bool> _ask() async {
    if (!supported) return false;
    try {
      if (_android) {
        return await _plugin
                .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            true;
      } else {
        return await _plugin
                .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
                ?.requestPermissions(alert: true, sound: true) ??
            false;
      }
    } catch (_) {
      return false;
    }
  }

  static const _prayerBase = 200;

  static final Set<String> _iosHas = {};

  /// On an iPhone an alert can sound a file kept in the app's Library/Sounds: the opening of the chosen adhan is put there.
  static Future<void> _iosSound(String id) async {
    if (_android || kIsWeb || _iosHas.contains(id)) return;
    try {
      final dir = Directory('${(await getLibraryDirectory()).path}/Sounds');
      if (!await dir.exists()) await dir.create(recursive: true);
      final f = File('${dir.path}/adhan_$id.caf');
      if (!await f.exists()) {
        final b = await rootBundle.load('assets/adhan/$id.caf');
        await f.writeAsBytes(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), flush: true);
      }
      _iosHas.add(id);
    } catch (_) {}
  }

  /// Sets the prayer alerts of the coming days to match the chosen prayers, place and sound.
  /// They are set again every time the app opens, so they never run out while the app is in use.
  static Future<void> syncPrayers() async {
    if (!supported || !_ready) return;
    try {
      for (var k = 0; k < 7 * 6; k++) {
        await _plugin.cancel(_prayerBase + k);
      }
      final c = PrayerCtl.I;
      if (!c.ready || !c.alert.contains(true)) return;
      var exact = false;
      if (_android) {
        try {
          exact = await _plugin
                  .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                  ?.canScheduleExactNotifications() ??
              false;
        } catch (_) {}
      }
      final own = c.sound != 'default';
      if (own) await _iosSound(c.sound);
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'prayer_adhan_${c.sound}',
          'أوقات الصلاة',
          channelDescription: 'تنبيه عند دخول وقت الصلاة',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          sound: own ? RawResourceAndroidNotificationSound('adhan_${c.sound}') : null,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, sound: own && _iosHas.contains(c.sound) ? 'adhan_${c.sound}.caf' : null),
      );
      final now = DateTime.now();
      for (var d = 0; d < 6; d++) {
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
        final t = c.timesFor(day);
        if (t == null) return;
        for (final i in const [0, 2, 3, 4, 5]) {
          if (!c.alert[i] || !t.times[i].isAfter(now)) continue;
          await _plugin.zonedSchedule(
            _prayerBase + d * 6 + i,
            '${PrayerTimes.names[i]} · ${prayerHm(t.times[i])}',
            '${_adhanAyah[i] ?? ''} حيَّ على الصلاة، حيَّ على الفلاح.'.trim(),
            tz.TZDateTime.from(t.times[i].toUtc(), tz.UTC),
            details,
            androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            payload: 'adhan:${c.sound}',
          );
        }
      }
    } catch (_) {}
  }

  /// The two daily reminders of the morning and the evening remembrances (asked 2027-01-01, after a reader wished
  /// for them in the store): each at its own minute, on from the start, and a touch opens that chapter itself.
  /// A minute below zero is a reminder turned off.
  static const _dhikrAm = 73, _dhikrPm = 74;
  static void Function(bool evening)? onDhikr;
  static int get dhikrAm => AppSettings.I.numOf('dhikrAm', 6 * 60);
  static int get dhikrPm => AppSettings.I.numOf('dhikrPm', 16 * 60 + 30);

  static Future<void> syncDhikr() async {
    if (!supported || !_ready) return;
    for (final (id, minute, title, body, pay) in [
      (_dhikrAm, dhikrAm, 'أذكار الصباح', 'حان وقت أذكار الصباح', 'dhikr:m'),
      (_dhikrPm, dhikrPm, 'أذكار المساء', 'حان وقت أذكار المساء', 'dhikr:e'),
    ]) {
      try {
        await _plugin.cancel(id);
        if (minute < 0) continue;
        final now = DateTime.now();
        var at = DateTime(now.year, now.month, now.day, minute ~/ 60, minute % 60);
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tz.TZDateTime.from(at.toUtc(), tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails('dhikr', 'أذكار الصباح والمساء',
                channelDescription: 'تذكير يومي بأذكار الصباح والمساء', importance: Importance.high, priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: pay,
        );
      } catch (_) {}
    }
  }

  /// «سورة الكهف» every week, for everyone from the start and at the time he likes (asked 2027-01-01, in place of the
  /// Friday line that stood on «تصفح»): Friday morning, after noon, the afternoon, or the evening before. What is kept
  /// is the day of the week (4 Thursday, 5 Friday) times 1440 and the minute of the day; below zero it is off.
  static const _kahfId = 75;
  static const int kahfDefault = DateTime.friday * 1440 + 9 * 60;
  static void Function()? onKahf;
  static int get kahfAt => AppSettings.I.numOf('kahfAt', kahfDefault);

  static Future<void> syncKahf() async {
    if (!supported || !_ready) return;
    try {
      await _plugin.cancel(_kahfId);
      final v = kahfAt;
      if (v < 0) return;
      final wd = (v ~/ 1440).clamp(1, 7), min = v % 1440;
      final now = DateTime.now();
      var at = DateTime(now.year, now.month, now.day + (wd - now.weekday) % 7, min ~/ 60, min % 60);
      if (!at.isAfter(now)) at = DateTime(at.year, at.month, at.day + 7, at.hour, at.minute);
      await _plugin.zonedSchedule(
        _kahfId,
        tr('سورة الكهف'),
        tr(wd == DateTime.friday ? 'يوم الجمعة: اقرأ سورة الكهف' : 'غدًا الجمعة: لا تنسَ سورة الكهف'),
        tz.TZDateTime.from(at.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails('kahf', 'سورة الكهف يوم الجمعة',
              channelDescription: 'تذكير أسبوعي بقراءة سورة الكهف', importance: Importance.high, priority: Priority.high),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'kahf',
      );
    } catch (_) {}
  }

  /// Sets or removes the daily reminder to match the saved plan.
  static const _khatmaId = 72;

  /// The daily reminder of the khatma, at the minute he chose.
  static Future<void> syncKhatma() async {
    if (!supported || !_ready) return;
    try {
      await _plugin.cancel(_khatmaId);
      final st = UserStore.I;
      if (!st.hasKhatma || st.khatmaRem < 0 || st.khatmaPaused || st.khatmaFinished) return;
      final now = DateTime.now();
      var at = DateTime(now.year, now.month, now.day, st.khatmaRem ~/ 60, st.khatmaRem % 60);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      // one made for days to come (Ramadan) says nothing before its first day; from then on it is set daily
      final s = DateTime.fromMillisecondsSinceEpoch(st.khatmaStart);
      final first = DateTime(s.year, s.month, s.day, st.khatmaRem ~/ 60, st.khatmaRem % 60);
      final ahead = first.isAfter(at);
      if (ahead) at = first;
      await _plugin.zonedSchedule(
        _khatmaId,
        'حان وقت ورد الختمة',
        'اقرأ وردك اليوم من المصحف',
        tz.TZDateTime.from(at.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails('khatma', 'ورد الختمة',
              channelDescription: 'تذكير يومي بورد الختمة', importance: Importance.high, priority: Priority.high),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: ahead ? null : DateTimeComponents.time,
      );
    } catch (_) {}
  }

  static Future<void> syncPlan() async {
    if (!supported || !_ready) return;
    try {
      await _plugin.cancel(_planId);
      final st = UserStore.I;
      if (!st.hasPlan || !st.planNotify || st.planFinished) return;
      final now = DateTime.now();
      var at = DateTime(now.year, now.month, now.day, st.planHour, st.planMin);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      final from = st.planFromPage, to = st.planToPage;
      await _plugin.zonedSchedule(
        _planId,
        'حان وقت ورد الحفظ',
        from == to ? 'ورد اليوم: صفحة $from' : 'ورد اليوم: من صفحة $from إلى صفحة $to',
        tz.TZDateTime.from(at.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails('hifz_plan', 'ورد الحفظ اليومي',
              channelDescription: 'تذكير يومي بورد الحفظ', importance: Importance.high, priority: Priority.high),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  static const _goalBase = 520;

  /// The goals of every week: (weekday 1..7, minute of the day, words), each returning on its day.
  static Future<void> syncGoals(List<(int, int, String)> goals) => _weekly(_goalBase, 'هدفك الأسبوعي', goals);

  /// The lessons alone with the sheikh, a quarter of an hour before each.
  static Future<void> syncSlots(List<(int, int, String)> l) => _weekly(_goalBase + 20, 'درسك بعد ربع ساعة', l);

  static Future<void> _weekly(int base, String title, List<(int, int, String)> goals) async {
    if (!supported || !_ready) return;
    try {
      for (var i = 0; i < 14; i++) {
        await _plugin.cancel(base + i);
      }
      final now = DateTime.now();
      for (var i = 0; i < goals.length && i < 14; i++) {
        final (wd, min, body) = goals[i];
        var at = DateTime(now.year, now.month, now.day + (wd - now.weekday) % 7, min ~/ 60, min % 60);
        if (!at.isAfter(now)) at = DateTime(at.year, at.month, at.day + 7, at.hour, at.minute);
        await _plugin.zonedSchedule(
          base + i,
          title,
          body,
          tz.TZDateTime.from(at.toUtc(), tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails('week_goal', 'الأهداف الأسبوعية',
                channelDescription: 'تذكير بالسورة التي اخترتها في يومها من كل أسبوع', importance: Importance.high, priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    } catch (_) {}
  }

  static const _majlisBase = 300;

  /// A reminder ten minutes before each circle's hour (hour, minute, circle's name), every day.
  static Future<void> syncMajlis(List<(int, int, String)> times) async {
    if (!supported || !_ready) return;
    try {
      for (var i = 0; i < 12; i++) {
        await _plugin.cancel(_majlisBase + i);
      }
      final now = DateTime.now();
      for (var i = 0; i < times.length && i < 12; i++) {
        var at = DateTime(now.year, now.month, now.day, times[i].$1, times[i].$2).subtract(const Duration(minutes: 10));
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
        await _plugin.zonedSchedule(
          _majlisBase + i,
          'الحلقة بعد عشر دقائق',
          times[i].$3,
          tz.TZDateTime.from(at.toUtc(), tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails('majlis', 'مواعيد المقرأة',
                channelDescription: 'تذكير قبل موعد الحلقة', importance: Importance.high, priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } catch (_) {}
  }

  /// One reminder at a given moment (the evening summary of «اليوم», the return to a memorized page).
  static Future<void> once(int id, DateTime at, String title, String body) async {
    if (!supported || !_ready) return;
    try {
      await _plugin.cancel(id);
      if (!at.isAfter(DateTime.now())) return;
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(at.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails('daily', 'وِرد اليوم والحفظ',
              channelDescription: 'ملخّص المساء، والعودة إلى الصفحة المحفوظة', importance: Importance.high, priority: Priority.high),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {}
  }

  /// A word shown at once (the developer's round numbers).
  static Future<void> now(int id, String title, String body) async {
    if (!supported || !_ready) return;
    try {
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails('dev', 'أرقام التطبيق', channelDescription: 'للمطوّر وحده', importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: true),
        ),
      );
    } catch (_) {}
  }

  static Future<void> drop(int id) async {
    if (!supported || !_ready) return;
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }
}
