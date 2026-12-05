import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import 'audio.dart';
import 'day_store.dart';

/// The daily listening wird of «اليوم»: it has its own place in the mushaf and its own amount, and only
/// what is heard from its own button counts. Whatever else he listens to in the app leaves it where it was.
class ListenWird extends ChangeNotifier {
  ListenWird._();
  static final ListenWird I = ListenWird._();

  SharedPreferences? _p;
  bool loaded = false;

  /// Where the wird stands: the ayah it continues from.
  int g = 0;

  /// Minutes a day, or surahs a day when [bySurah].
  bool bySurah = false;
  int amount = 10;

  int _day = 0, sec = 0, surahs = 0;

  /// True while he is listening from the wird's own button.
  bool on = false;
  Timer? _t;
  int _last = 0, _idle = 0, _n = 0;

  /// Once the day's minutes are heard: the ayah it was in then, so it stops at its end, not in its middle.
  int? _stopAfter;

  Future<void> load() async {
    if (loaded) return;
    final p = _p = await SharedPreferences.getInstance();
    g = (p.getInt('lwG') ?? 0).clamp(0, 6235);
    bySurah = p.getBool('lwSur') ?? false;
    amount = p.getInt('lwAmt') ?? 10;
    _day = p.getInt('lwDay') ?? 0;
    sec = p.getInt('lwSec') ?? 0;
    surahs = p.getInt('lwSurN') ?? 0;
    _roll();
    loaded = true;
    notifyListeners();
  }

  void _roll() {
    final d = dayKey();
    if (_day != d) {
      _day = d;
      sec = 0;
      surahs = 0;
    }
  }

  void _save() {
    final p = _p;
    if (p == null) return;
    p.setInt('lwG', g);
    p.setBool('lwSur', bySurah);
    p.setInt('lwAmt', amount);
    p.setInt('lwDay', _day);
    p.setInt('lwSec', sec);
    p.setInt('lwSurN', surahs);
  }

  void setAmount(bool surah, int n) {
    bySurah = surah;
    amount = n;
    _save();
    notifyListeners();
  }

  bool get reached => bySurah ? surahs >= amount : sec >= amount * 60;

  /// The page the wird stands on.
  int get page => QuranData.I.ayahs[g].page;

  /// Starts listening from where the wird stopped.
  Future<void> start() async {
    await load();
    _roll();
    on = true;
    _last = g;
    _idle = 0;
    _stopAfter = null;
    notifyListeners();
    await _play();
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _play() => AudioCtl.I.playRange(g, QuranData.I.surahEndG(QuranData.I.ayahs[g].s));

  void _end() {
    on = false;
    _t?.cancel();
    _t = null;
    _save();
    notifyListeners();
  }

  void _goal() {
    if (!reached) return;
    DayStore.I.setDone('listen', true);
    _end();
  }

  void _tick() {
    if (!on) return;
    final a = AudioCtl.I;
    final q = QuranData.I;
    final c = a.currentG;
    if (a.active && c != null) {
      // something else was played from another place: the wird stays where it was
      if (c < _last || c > _last + 3) {
        _end();
        return;
      }
      _idle = 0;
      if (a.playing) sec++;
      _last = c;
      g = c;
      if (++_n % 5 == 0) _save();
      notifyListeners();
      if (!bySurah && reached) {
        _stopAfter ??= c;
        if (c != _stopAfter) {
          // the ayah he was in is finished: the recitation stops here, and tomorrow goes on from this one
          a.stop();
          _goal();
        }
      }
      return;
    }
    if (_stopAfter != null) {
      // the surah ended while the last ayah was being finished
      final e = q.surahEndG(q.ayahs[_last].s);
      g = e >= 6235 ? 0 : e + 1;
      _goal();
      return;
    }
    if (++_idle < 2) return;
    final end = q.surahEndG(q.ayahs[_last].s);
    if (_last >= end - 1) {
      // the surah is done: the wird moves to the one after it
      surahs++;
      g = end >= 6235 ? 0 : end + 1;
      _last = g;
      _idle = 0;
      _save();
      notifyListeners();
      if (reached) {
        _goal();
      } else {
        _play();
      }
    } else {
      // he stopped it himself
      _end();
    }
  }
}
