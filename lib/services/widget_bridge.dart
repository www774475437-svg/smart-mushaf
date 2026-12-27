import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:home_widget/home_widget.dart';

import 'audio.dart';
import 'prayer_ctl.dart';
import '../ui/tools.dart' show hijriText;
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import 'settings.dart';
import 'store.dart';

/// Sends the app's data to the home-screen widgets (Android and iPhone) and to the Apple Watch.
class WidgetBridge {
  static Timer? _deb;
  static const _names = [
    'PrayerWidget', 'ContinueWidget', 'KhatmaWidget', 'AyahWidget', 'ReviewWidget',
    'StreakWidget', 'TasmeeWidget', 'PlayerWidget', 'MajlisWidget', 'FawasilWidget', 'HifzWidget',
  ];

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  static const _watch = MethodChannel('tibyan/watch');

  static void init() {
    if (!supported) return;
    if (_ios) {
      HomeWidget.setAppGroupId('group.com.abualathari.smartMushaf');
      // the watch's buttons move the recitation on the phone
      _watch.setMethodCallHandler((c) async {
        if (c.method != 'cmd') return;
        final a = AudioCtl.I;
        switch (c.arguments as String?) {
          case 'toggle':
            if (a.currentG == null && !a.playing) {
              final q = QuranData.I;
              final ids = q.pageAyahs[UserStore.I.lastPage.clamp(1, 604)];
              if (ids.isNotEmpty) await a.playRange(ids.first, q.surahEndG(q.ayahs[ids.first].s), continueAfter: true);
            } else {
              await a.toggle();
            }
          case 'next':
            await a.next();
          case 'previous':
            await a.previous();
        }
        schedule();
      });
      AudioCtl.I.addListener(_watchSoon);
    }
    UserStore.I.addListener(schedule);
    Reciters.I.addListener(schedule);
    // each time the app comes back to the front, the widgets get fresh data; and as it is left, what changed
    // goes to them at once: that is when they are seen
    AppLifecycleListener(onResume: () {
      _told = '';
      schedule();
    }, onInactive: () {
      if (_deb?.isActive ?? false) {
        _deb!.cancel();
        update();
      }
    });
    schedule();
  }

  static void schedule() {
    if (!supported) return;
    _deb?.cancel();
    // never in the midst of his turning the pages: on the iPhone the work is off the screen's thread, and
    // elsewhere it waits for a long quiet, or for the app to be left
    _deb = Timer(Duration(seconds: _ios ? 4 : 25), update);
  }

  static int ayahOfDay() {
    final q = QuranData.I;
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(2024, 1, 1)).inDays;
    var g = (days * 7919 + 13) % 6236;
    var tries = 0;
    while ((q.ayahs[g].text.length > 170 || q.ayahs[g].text.length < 40) && tries < 400) {
      g = (g + 97) % 6236;
      tries++;
    }
    return g;
  }

  // what the widgets already have: only what changed is sent, and where nothing did, nothing is done
  static final Map<String, String> _have = {}, _new = {};
  static Future<void> _set(String k, String v) async {
    if (_have[k] == v) return;
    _have[k] = v;
    _new[k] = v;
  }

  static String _told = '';
  static Timer? _wdeb;
  static void _watchSoon() {
    _wdeb?.cancel();
    _wdeb = Timer(const Duration(milliseconds: 800), () => _toWatch(null));
  }

  /// The watch keeps the times, the city, and what is being recited.
  static Future<void> _toWatch(List<DateTime>? times) async {
    try {
      final a = AudioCtl.I;
      final g = a.currentG;
      final m = <String, dynamic>{
        'city': PrayerCtl.I.city,
        'hijri': '${hijriText(DateTime.now(), AppSettings.I.numOf('hijriShift', 0))} هـ',
        'reciter': Reciters.I.current.name,
        'title': g == null ? 'سورة ${surahName(QuranData.I.surahOfPage(UserStore.I.lastPage))}' : QuranData.I.ayahs[g].ref,
        'playing': a.playing,
      };
      if (times != null) m['times'] = [for (final d in times) d.millisecondsSinceEpoch.toDouble()];
      final same = '$m';
      if (same == _told || (times == null && _told.startsWith(same.substring(0, same.length - 1)))) return;
      _told = same;
      await _watch.invokeMethod('update', m);
    } catch (_) {}
  }

  static int _waits = 0;

  /// One part of the widgets' data; a failure in one part never stops the others.
  static Future<void> _part(String name, Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('widgets $name: $e');
    }
  }

  static Future<void> update() async {
    if (!supported) return;
    if (_ios) await HomeWidget.setAppGroupId('group.com.abualathari.smartMushaf');
    // the prayer times need no Quran data: they go first
    await _part('prayer', _prayer);
    if (!QuranData.I.loaded) {
      // the Quran data is still loading: come back for the rest instead of giving up
      if (_waits++ < 30) Timer(const Duration(seconds: 2), update);
      await _reload();
      return;
    }
    _waits = 0;
    await _part('cards', _cards);
    await _reload();
  }

  static Future<void> _reload() async {
    if (_new.isEmpty) return;
    final m = Map<String, String>.of(_new);
    _new.clear();
    if (_ios) {
      // all of it in one word, written and drawn anew off the screen's thread, so no page is held while it turns
      try {
        await _watch.invokeMethod('cards', m);
        return;
      } catch (_) {}
    }
    for (final e in m.entries) {
      try {
        await HomeWidget.saveWidgetData<String>(e.key, e.value);
      } catch (_) {}
    }
    for (final n in _names) {
      try {
        await HomeWidget.updateWidget(name: n, androidName: n, iOSName: n);
      } catch (_) {}
    }
  }

  static Future<void> _prayer() async {
    await PrayerCtl.I.init();
    final now = DateTime.now();
    final t = PrayerCtl.I.timesFor(now);
    final t2 = PrayerCtl.I.timesFor(now.add(const Duration(days: 1)));
    if (t != null && t2 != null) {
      await _set('pr_times', [...t.times, t2.times[0]].map((e) => e.millisecondsSinceEpoch).join(','));
    }
    await _set('pr_city', PrayerCtl.I.city);
    await _set('pr_hijri', '${hijriText(now, AppSettings.I.numOf('hijriShift', 0))} هـ');
    if (_ios) await _toWatch(t == null || t2 == null ? null : [...t.times, t2.times[0]]);
  }

  static Future<void> _cards() async {
    {
      final q = QuranData.I;
      final st = UserStore.I;
      final lp = st.lastPage;
      await _set('co_m', 'سورة ${surahName(q.surahOfPage(lp))}');
      await _set('co_s', 'صفحة $lp • الجزء ${q.juzOfPage(lp)} • اضغط لتكمل');
      await _set('co_u', 'smartmushaf://page?n=$lp');

      await _set('kh_done', '${st.khatmaDone.length}');
      await _set('kh_total', '${st.hasKhatma ? st.khatmaDays : 0}');
      await _set('kh_name', st.khatmaName.isEmpty ? 'الختمة' : st.khatmaName);
      if (st.hasKhatma) {
        final d = st.khatmaToday;
        await _set('kh_m', 'ورد اليوم $d من ${st.khatmaDays}');
        await _set('kh_s', 'من صفحة ${st.khatmaFrom(d)} إلى ${st.khatmaTo(d)}${st.khatmaDone.contains(d) ? ' • تمّ' : ''}');
        await _set('kh_u', 'smartmushaf://page?n=${st.khatmaFrom(d)}');
      } else {
        await _set('kh_m', 'ابدأ ختمة من التطبيق');
        await _set('kh_s', '');
        await _set('kh_u', 'smartmushaf://open?to=kh');
      }

      if (st.hasPlan) {
        final fp = st.planFromPage, tp = st.planToPage;
        final part = st.planPer == 1
            ? 'النصف ${st.planPos.isEven ? 'الأول' : 'الثاني'} من صفحة $fp'
            : (fp == tp ? 'صفحة $fp' : 'من صفحة $fp إلى $tp');
        await _set('hf_m', st.planFinished ? 'أتممت الخطة' : part);
        await _set('hf_s', st.planDoneToday ? 'أتممت ورد اليوم • هذا ورد الغد' : 'سورة ${surahName(q.surahOfPage(fp))}');
      } else {
        await _set('hf_m', 'ابدأ خطة حفظ');
        await _set('hf_s', 'اضغط لتختار ورد كل يوم');
      }

      final g = ayahOfDay();
      await _set('ay_m', q.clean[g]);
      await _set('ay_s', q.ayahs[g].ref);
      await _set('ay_u', 'smartmushaf://page?n=${q.ayahs[g].page}&g=$g');

      final due = AppSettings.I.smartReview ? st.dueReviews : <int>[];
      await _set('rv_m', due.isEmpty ? 'لا مراجعة اليوم' : 'راجع سورة ${surahName(due.first)}');
      await _set('rv_s', due.length > 1 ? 'ومعها ${due.length - 1} سورة أخرى' : '');

      await _set('st_m', '${st.streak}');
      await _set('st_s', 'قرأت اليوم ${st.pagesToday} صفحة');

      await _set('ts_m', 'سمِّع صفحة $lp');
      await _set('ts_s', 'سورة ${surahName(q.surahOfPage(lp))}');
      await _set('pl_m', Reciters.I.current.name);
      await _set('pl_s', 'اضغط للتشغيل من صفحة $lp');
      await _set('mj_m', 'لا حلقة الآن');
      await _set('mj_s', 'يظهر هنا موعد الحلقة وبدء الشيخ بعد ربط الحسابات');

      for (var i = 0; i < 4; i++) {
        final f = st.fawasil[i];
        if (f == null) {
          await _set('fw${i}_m', '');
          await _set('fw${i}_u', 'smartmushaf://open?to=fw');
        } else {
          final ay = q.ayahs[f[0]];
          await _set('fw${i}_m', '${surahName(ay.s)}: ${ay.a}');
          await _set('fw${i}_u', 'smartmushaf://page?n=${ay.page}&g=${f[0]}');
        }
      }

    }
  }
}
