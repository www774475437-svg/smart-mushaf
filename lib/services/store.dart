import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hifz_store.dart';
import 'mistake_clips.dart';
import 'rate_ask.dart';

class Bookmark {
  final int g;
  final int page;
  final int color;
  final int time;
  const Bookmark(this.g, this.page, this.color, this.time);
  Map<String, dynamic> toJson() => {'g': g, 'p': page, 'c': color, 't': time};
  static Bookmark fromJson(Map<String, dynamic> m) =>
      Bookmark(m['g'] as int, m['p'] as int, m['c'] as int, m['t'] as int);
}

class Mistake {
  final int g;
  final List<String> missing;
  final int count;
  final int time;

  /// What kinds of mistake were made here, added up: 1 a word left or changed, 2 reminded,
  /// 4 tashkeel, 8 the ayah was jumped over, 16 went on with a look-alike ayah.
  final int kinds;

  /// How many times in a row it was answered or recited rightly since: at [enough] it is mastered, and goes.
  final int right;
  static const int enough = 3;
  const Mistake(this.g, this.missing, this.count, this.time, [this.kinds = 0, this.right = 0]);
  Map<String, dynamic> toJson() => {'g': g, 'm': missing, 'n': count, 't': time, if (kinds != 0) 'k': kinds, if (right != 0) 'r': right};
  static Mistake fromJson(Map<String, dynamic> m) =>
      Mistake(m['g'] as int, List<String>.from(m['m'] as List), m['n'] as int, m['t'] as int, (m['k'] as int?) ?? 0, (m['r'] as int?) ?? 0);
}

class UserStore extends ChangeNotifier {
  UserStore._();
  static final UserStore I = UserStore._();
  late SharedPreferences _p;

  int lastPage = 1;
  List<Bookmark> bookmarks = [];
  Map<int, int> highlights = {};
  List<Mistake> mistakes = [];
  Set<int> memorized = {};

  /// Smart review of memorized surahs: surah -> [stage, due day number].
  Map<int, List<int>> review = {};

  /// Memorization map: page -> 1 strong (green), 2 weak (yellow), 3 mistakes (red).
  Map<int, int> pageStatus = {};
  static const List<int> reviewSteps = [3, 7, 30, 60];
  static int dayNumber([DateTime? d]) {
    final x = d ?? DateTime.now();
    return DateTime.utc(x.year, x.month, x.day).millisecondsSinceEpoch ~/ 86400000;
  }

  /// Surahs whose review is due today (or overdue).
  List<int> get dueReviews {
    final t = dayNumber();
    final l = review.entries.where((e) => memorized.contains(e.key) && e.value[1] <= t).map((e) => e.key).toList();
    l.sort((a, b) => review[a]![1].compareTo(review[b]![1]));
    return l;
  }

  /// [clean] true: recited without mistakes -> the next review moves further away.
  void reviewed(int s, bool clean) {
    final cur = review[s] ?? [0, dayNumber()];
    if (clean) {
      final st = (cur[0] + 1).clamp(0, reviewSteps.length - 1);
      review[s] = [st, dayNumber() + reviewSteps[st]];
    } else {
      review[s] = [0, dayNumber() + 1];
    }
    _save();
  }
  int khatmaDays = 0;
  int khatmaStart = 0;
  Set<int> khatmaDone = {};

  /// The name he gave the khatma, whether it is resting, whether it starts again when done,
  /// the minute of the day of its reminder (-1 none), and the khatmas he completed before.
  String khatmaName = '';
  bool khatmaPaused = false, khatmaLoop = false;
  int khatmaPauseAt = 0, khatmaRem = -1;
  List<Map<String, dynamic>> khatmaHist = [];

  /// The last page of each wird when the khatma is not cut evenly (whole surahs a day, the
  /// khatma of the Companions); empty for the even cut. [khatmaOpen] has no days to be late by.
  List<int> khatmaPlan = [];
  int khatmaMade = 0;
  bool khatmaOpen = false;

  /// A khatma that goes round within a set time (Ramadan) begins no new round after this moment; 0: no end.
  int khatmaUntil = 0;
  bool get hasRamadanKhatma {
    final now = DateTime.now().millisecondsSinceEpoch;
    return (hasKhatma && khatmaUntil > now) || khatmaOthers.any((m) => ((m['ku'] as num?)?.toInt() ?? 0) > now);
  }

  /// The other khatmas he keeps beside the active one, each packed as [_packKhatma] writes it.
  List<Map<String, dynamic>> khatmaOthers = [];
  Map<int, String> notes = {};

  /// Four coloured place-markers (الفواصل): colour -> [ayah index, time].
  Map<int, List<int>> fawasil = {};
  Map<String, int> dayPages = {};

  /// Per-day activity for the weekly report: day -> [quiz right, quiz total, pages recited, wrong words].
  Map<String, List<int>> dayStats = {};

  /// Daily memorization plan, counted in half pages. [planPer] 0 means no plan.
  int planPos = 0, planPer = 0, planDoneDay = 0, planHour = 6, planMin = 0;
  bool planNotify = true;
  Set<int> _todayPages = {};
  String _todayKey = '';

  static String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// The parts of the kept paper that could not be read at this opening, for the developer's list of faults.
  String broken = '';

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    lastPage = _p.getInt('lastPage') ?? 1;
    try {
      final dz = _p.getString('dayDhikr');
      if (dz != null) dayDhikr = (jsonDecode(dz) as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {}
    final raw = _p.getString('userStore');
    if (raw == null) return;
    final lost = _read(raw);
    if (lost == null || lost.isNotEmpty) {
      // Something of it could not be read. What was read stays; the rest is taken from the copy put by the day
      // before, and the paper itself is kept aside: nothing he memorised is lost by the next writing over it.
      _p.setString('userStoreBad', raw);
      broken = lost == null ? 'كله' : lost.join(' ');
      final old = _p.getString('userStoreOld');
      if (old != null) _read(old, only: lost);
    } else if (_p.getInt('userStoreOldDay') != dayNumber()) {
      // once a day a copy of it is put by
      _p.setString('userStoreOld', raw);
      _p.setInt('userStoreOldDay', dayNumber());
    }
  }

  /// Reads what was kept, each part by itself, so a part that cannot be read does not take the others with it.
  /// Gives the parts that could not be read; null where nothing of it could. [only]: these parts alone.
  Set<String>? _read(String raw, {Set<String>? only}) {
    final Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
    final lost = <String>{};
    void part(String k, void Function() f) {
      if (only != null && !only.contains(k)) return;
      try {
        f();
      } catch (_) {
        lost.add(k);
      }
    }

    Map<String, dynamic> map(String k) => m[k] as Map<String, dynamic>? ?? {};
    List<dynamic> list(String k) => m[k] as List? ?? const [];
    part('b', () => bookmarks = list('b').map((e) => Bookmark.fromJson(e as Map<String, dynamic>)).toList());
    part('h', () => highlights = map('h').map((k, v) => MapEntry(int.parse(k), v as int)));
    part('m', () => mistakes = list('m').map((e) => Mistake.fromJson(e as Map<String, dynamic>)).toList());
    part('mem', () => memorized = Set<int>.from(list('mem').map((e) => e as int)));
    part('ps', () => pageStatus = map('ps').map((k, v) => MapEntry(int.parse(k), v as int)));
    part('rv', () => review = map('rv').map((k, v) => MapEntry(int.parse(k), List<int>.from(v as List))));
    part('khatma', () {
      khatmaDays = m['kd'] as int? ?? 0;
      khatmaStart = m['ks'] as int? ?? 0;
      khatmaDone = Set<int>.from(list('kdn').map((e) => e as int));
      khatmaName = m['kn'] as String? ?? '';
      khatmaPaused = m['kp'] as bool? ?? false;
      khatmaLoop = m['kl'] as bool? ?? false;
      khatmaPauseAt = m['kpa'] as int? ?? 0;
      khatmaRem = m['kr'] as int? ?? -1;
      khatmaPlan = List<int>.from(list('kpl'));
      khatmaMade = m['kmd'] as int? ?? khatmaStart;
      khatmaOpen = m['ko'] as bool? ?? false;
      khatmaUntil = m['ku'] as int? ?? 0;
    });
    part('kh', () => khatmaHist = [for (final e in list('kh')) Map<String, dynamic>.from(e as Map)]);
    part('kot', () => khatmaOthers = [for (final e in list('kot')) Map<String, dynamic>.from(e as Map)]);
    part('fw', () => fawasil = map('fw').map((k, v) => MapEntry(int.parse(k), List<int>.from(v as List))));
    part('n', () => notes = map('n').map((k, v) => MapEntry(int.parse(k), v as String)));
    part('dp', () => dayPages = map('dp').map((k, v) => MapEntry(k, v as int)));
    part('ds', () => dayStats = map('ds').map((k, v) => MapEntry(k, List<int>.from(v as List))));
    part('pl', () {
      final pl = List<int>.from(list('pl'));
      if (pl.length < 6) return;
      planPos = pl[0];
      planPer = pl[1];
      planDoneDay = pl[2];
      planHour = pl[3];
      planMin = pl[4];
      planNotify = pl[5] == 1;
    });
    part('tk', () {
      _todayKey = m['tk'] as String? ?? '';
      _todayPages = Set<int>.from(list('tp').map((e) => e as int));
    });
    return lost;
  }

  void _save() {
    _p.setString(
        'userStore',
        jsonEncode({
          'b': bookmarks.map((e) => e.toJson()).toList(),
          'h': highlights.map((k, v) => MapEntry(k.toString(), v)),
          'm': mistakes.map((e) => e.toJson()).toList(),
          'mem': memorized.toList(),
          'rv': review.map((k, v) => MapEntry(k.toString(), v)),
          'ps': pageStatus.map((k, v) => MapEntry(k.toString(), v)),
          'kd': khatmaDays,
          'ks': khatmaStart,
          'kdn': khatmaDone.toList(),
          'kn': khatmaName,
          'kp': khatmaPaused,
          'kl': khatmaLoop,
          'kpa': khatmaPauseAt,
          'kr': khatmaRem,
          'kh': khatmaHist,
          'kpl': khatmaPlan,
          'kmd': khatmaMade,
          'ko': khatmaOpen,
          'ku': khatmaUntil,
          'kot': khatmaOthers,
          'n': notes.map((k, v) => MapEntry(k.toString(), v)),
          'fw': fawasil.map((k, v) => MapEntry(k.toString(), v)),
          'dp': dayPages,
          'ds': dayStats,
          'pl': [planPos, planPer, planDoneDay, planHour, planMin, planNotify ? 1 : 0],
          'tk': _todayKey,
          'tp': _todayPages.toList(),
        }));
    notifyListeners();
  }

  void setLastPage(int p) {
    final k = dayKey(DateTime.now());
    if (k != _todayKey) {
      _todayKey = k;
      _todayPages = {};
    }
    final newPage = _todayPages.add(p);
    if (newPage) dayPages[k] = _todayPages.length;
    if (p != lastPage) {
      lastPage = p;
      _p.setInt('lastPage', p);
    }
    if (newPage) {
      _save();
    } else {
      notifyListeners();
    }
  }

  int get pagesToday => dayPages[dayKey(DateTime.now())] ?? 0;
  int get totalDays => dayPages.values.where((v) => v > 0).length;

  /// Consecutive days with reading, ending today (or yesterday).
  int get streak {
    var d = DateTime.now();
    if ((dayPages[dayKey(d)] ?? 0) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while ((dayPages[dayKey(d)] ?? 0) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  List<int> statsOf(DateTime d) => dayStats[dayKey(d)] ?? const [0, 0, 0, 0];

  /// The remembrances said on each day (every press of a counter), kept light in a key of its own.
  Map<String, int> dayDhikr = {};
  void addDhikr() {
    final k = dayKey(DateTime.now());
    dayDhikr[k] = (dayDhikr[k] ?? 0) + 1;
    if (dayDhikr.length > 500) dayDhikr.remove(dayDhikr.keys.first);
    _p.setString('dayDhikr', jsonEncode(dayDhikr));
  }

  /// The longest run of days in a row with something in [m].
  static int longestRun(Map<String, int> m) {
    final days = <int>{};
    m.forEach((k, v) {
      if (v <= 0) return;
      final p = k.split('-');
      if (p.length == 3) days.add(DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2])).millisecondsSinceEpoch ~/ 86400000);
    });
    var best = 0;
    for (final d in days) {
      if (days.contains(d - 1)) continue;
      var n = 1;
      while (days.contains(d + n)) {
        n++;
      }
      if (n > best) best = n;
    }
    return best;
  }

  /// Days in a row with something in [m], ending today or yesterday.
  static int runNow(Map<String, int> m) {
    var d = DateTime.now();
    if ((m[dayKey(d)] ?? 0) == 0) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while ((m[dayKey(d)] ?? 0) > 0) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  void _stat(int i, int add) {
    final k = dayKey(DateTime.now());
    final l = List<int>.from(dayStats[k] ?? const [0, 0, 0, 0]);
    l[i] += add;
    dayStats[k] = l;
    if (dayStats.length > 120) dayStats.remove(dayStats.keys.first);
  }

  void logQuiz(bool right) {
    if (right) _stat(0, 1);
    _stat(1, 1);
    _save();
  }

  void logTasmee(int wrong) {
    _stat(2, 1);
    _stat(3, wrong);
    _save();
  }

  // Daily memorization plan
  bool get hasPlan => planPer > 0;
  bool get planDoneToday => planDoneDay == dayNumber();
  bool get planFinished => planPos >= 1208;
  int get planFromPage => (planPos ~/ 2 + 1).clamp(1, 604);
  int get planToPage => ((planPos + planPer - 1) ~/ 2 + 1).clamp(1, 604);

  void setPlan({required int startPage, required int per}) {
    planPos = (startPage - 1) * 2;
    planPer = per;
    planDoneDay = 0;
    _save();
  }

  void setPlanTime(int h, int m, bool notify) {
    planHour = h;
    planMin = m;
    planNotify = notify;
    _save();
  }

  void planDone() {
    if (!hasPlan || planDoneToday) return;
    planPos += planPer;
    planDoneDay = dayNumber();
    _save();
    RateAsk.joy();
  }

  void stopPlan() {
    planPer = 0;
    _save();
  }

  /// Another amount for each day of the plan, from where it stands: nothing of it is lost.
  void setPlanPer(int per) {
    if (!hasPlan || per <= 0 || per == planPer) return;
    planPer = per;
    _save();
  }

  void setFasil(int color, int? g) {
    if (g == null) {
      fawasil.remove(color);
    } else {
      fawasil[color] = [g, DateTime.now().millisecondsSinceEpoch];
    }
    _save();
  }

  void setPageStatus(int page, int? st) {
    if (st == null) {
      pageStatus.remove(page);
    } else {
      pageStatus[page] = st;
    }
    _save();
  }

  // Notes
  void setNote(int g, String text) {
    if (text.trim().isEmpty) {
      notes.remove(g);
    } else {
      notes[g] = text.trim();
    }
    _save();
  }

  // Bookmarks
  bool isPageBookmarked(int page) => bookmarks.any((b) => b.page == page && b.g < 0);
  bool isAyahBookmarked(int g) => bookmarks.any((b) => b.g == g);

  void togglePageBookmark(int page) {
    if (isPageBookmarked(page)) {
      bookmarks.removeWhere((b) => b.page == page && b.g < 0);
    } else {
      bookmarks.insert(0, Bookmark(-1, page, 0, DateTime.now().millisecondsSinceEpoch));
    }
    _save();
  }

  void toggleAyahBookmark(int g, int page, {int color = 0}) {
    if (isAyahBookmarked(g)) {
      bookmarks.removeWhere((b) => b.g == g);
    } else {
      bookmarks.insert(0, Bookmark(g, page, color, DateTime.now().millisecondsSinceEpoch));
    }
    _save();
  }

  void removeBookmark(Bookmark b) {
    bookmarks.remove(b);
    _save();
  }

  // Highlights
  void setHighlight(int g, int? color) {
    if (color == null) {
      highlights.remove(g);
    } else {
      highlights[g] = color;
    }
    _save();
  }

  // Mistakes
  void addMistake(int g, List<String> missing, {int kinds = 0}) {
    final i = mistakes.indexWhere((m) => m.g == g);
    if (i >= 0) {
      final old = mistakes.removeAt(i);
      final merged = {...old.missing, ...missing}.toList();
      mistakes.insert(0, Mistake(g, merged, old.count + 1, DateTime.now().millisecondsSinceEpoch, old.kinds | kinds));
    } else {
      mistakes.insert(0, Mistake(g, missing, 1, DateTime.now().millisecondsSinceEpoch, kinds));
    }
    _save();
  }

  /// A question about a past mistake was answered: three right answers in a row and it is mastered and gone; a wrong
  /// one begins the count again and makes it heavier.
  void mistakeAnswered(int g, bool right) {
    final i = mistakes.indexWhere((m) => m.g == g);
    if (i < 0) return;
    final old = mistakes[i];
    final n = right ? old.right + 1 : 0;
    if (n >= Mistake.enough) {
      mistakes.removeAt(i);
      MistakeClips.I.drop(g);
    } else {
      mistakes[i] = Mistake(g, old.missing, right ? old.count : old.count + 1, old.time, old.kinds, n);
    }
    _save();
  }

  /// Everything the user saved, as text, to keep a copy outside the phone.
  String exportJson() => jsonEncode({'app': 'smart-mushaf', 'v': 1, 'lastPage': lastPage, 'store': _p.getString('userStore') ?? '{}', 'hifz': HifzStore.I.loaded ? HifzStore.I.write() : (_p.getString(HifzStore.key) ?? '')});

  /// Puts back a copy made by [exportJson]. False when the text is not such a copy.
  Future<bool> importJson(String text) async {
    try {
      final m = jsonDecode(text.trim()) as Map<String, dynamic>;
      if (m['app'] != 'smart-mushaf') return false;
      final store = m['store'] as String;
      jsonDecode(store) as Map<String, dynamic>;
      await _p.setString('userStore', store);
      await _p.setInt('lastPage', (m['lastPage'] as int? ?? 1).clamp(1, 604));
      await init();
      final h = m['hifz'];
      if (h is String && h.length > 2) await HifzStore.I.bring(h);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void removeMistake(int g) {
    mistakes.removeWhere((m) => m.g == g);
    MistakeClips.I.drop(g);
    _save();
  }

  void clearMistakes() {
    mistakes.clear();
    MistakeClips.I.clear();
    _save();
  }

  // Memorized surahs
  /// What he chose in the picker of «حفظي»: a surah new to the list begins its smart review, one taken off leaves it.
  void setMemorized(Set<int> s) {
    for (final x in s.difference(memorized)) {
      review[x] = [0, dayNumber() + reviewSteps[0]];
    }
    for (final x in memorized.difference(s)) {
      review.remove(x);
    }
    memorized = {...s};
    _save();
  }

  void toggleMemorized(int s) {
    if (!memorized.remove(s)) {
      memorized.add(s);
      review[s] = [0, dayNumber() + reviewSteps[0]];
      RateAsk.joy();
    } else {
      review.remove(s);
    }
    _save();
  }

  // Khatma
  bool get hasKhatma => khatmaDays > 0;
  int get khatmaToday {
    if (!hasKhatma) return 0;
    final start = DateTime.fromMillisecondsSinceEpoch(khatmaStart);
    // while it rests, the days do not run
    final now = khatmaPaused && khatmaPauseAt > 0 ? DateTime.fromMillisecondsSinceEpoch(khatmaPauseAt) : DateTime.now();
    final d = DateTime(now.year, now.month, now.day).difference(DateTime(start.year, start.month, start.day)).inDays;
    return (d + 1).clamp(1, khatmaDays);
  }

  /// The first wird not yet read (0 when all are read): where «استئناف» continues.
  int get khatmaNext {
    for (var d = 1; d <= khatmaDays; d++) {
      if (!khatmaDone.contains(d)) return d;
    }
    return 0;
  }

  bool get khatmaFinished => hasKhatma && khatmaNext == 0;

  /// How many days he is behind the plan.
  int get khatmaLate {
    final n = khatmaNext;
    if (n == 0 || khatmaPaused || khatmaOpen) return 0;
    final l = khatmaToday - n;
    return l < 0 ? 0 : l;
  }

  DateTime khatmaDateOf(int day) {
    final s = DateTime.fromMillisecondsSinceEpoch(khatmaStart);
    return DateTime(s.year, s.month, s.day + day - 1);
  }

  int get pagesPerDay => hasKhatma ? (604 / khatmaDays).ceil() : 0;
  bool get _planned => khatmaPlan.length == khatmaDays && khatmaDays > 0;
  int khatmaFrom(int day) {
    if (_planned) return day <= 1 ? 1 : (khatmaPlan[(day - 2).clamp(0, khatmaDays - 1)] + 1).clamp(1, 604);
    return ((day - 1) * pagesPerDay + 1).clamp(1, 604);
  }

  int khatmaTo(int day) {
    if (_planned) return khatmaPlan[(day - 1).clamp(0, khatmaDays - 1)].clamp(1, 604);
    return (day * pagesPerDay).clamp(1, 604);
  }

  Map<String, dynamic> _packKhatma() => {
        'kd': khatmaDays,
        'ks': khatmaStart,
        'kdn': khatmaDone.toList(),
        'kn': khatmaName,
        'kp': khatmaPaused,
        'kl': khatmaLoop,
        'kpa': khatmaPauseAt,
        'kr': khatmaRem,
        'kpl': khatmaPlan,
        'kmd': khatmaMade,
        'ko': khatmaOpen,
        'ku': khatmaUntil,
      };

  void _unpackKhatma(Map<String, dynamic> m) {
    khatmaDays = (m['kd'] as num?)?.toInt() ?? 0;
    khatmaStart = (m['ks'] as num?)?.toInt() ?? 0;
    khatmaDone = Set<int>.from((m['kdn'] as List? ?? []).map((e) => (e as num).toInt()));
    khatmaName = m['kn'] as String? ?? '';
    khatmaPaused = m['kp'] as bool? ?? false;
    khatmaLoop = m['kl'] as bool? ?? false;
    khatmaPauseAt = (m['kpa'] as num?)?.toInt() ?? 0;
    khatmaRem = (m['kr'] as num?)?.toInt() ?? -1;
    khatmaPlan = List<int>.from((m['kpl'] as List? ?? const []).map((e) => (e as num).toInt()));
    khatmaMade = (m['kmd'] as num?)?.toInt() ?? khatmaStart;
    khatmaOpen = m['ko'] as bool? ?? false;
    khatmaUntil = (m['ku'] as num?)?.toInt() ?? 0;
  }

  /// Reads something of a khatma that is not the active one, as if it were, and puts all back.
  T peekKhatma<T>(int i, T Function() f) {
    final keep = _packKhatma();
    _unpackKhatma(khatmaOthers[i]);
    try {
      return f();
    } finally {
      _unpackKhatma(keep);
    }
  }

  /// A new khatma beside what he has. [activate] makes it the one the app follows; the one
  /// in hand is then kept among the others, never lost.
  void startKhatma(int days,
      {String name = '', bool loop = false, int rem = -1, List<int> plan = const [], bool open = false, bool activate = true, int start = 0, int until = 0}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final fresh = <String, dynamic>{
      'kd': days,
      'ks': start > now ? start : now,
      'kdn': <int>[],
      'kn': name,
      'kp': false,
      'kl': loop,
      'kpa': 0,
      'kr': rem,
      'kpl': plan,
      'kmd': now,
      'ko': open,
      'ku': until,
    };
    final keepOld = hasKhatma && !khatmaFinished;
    if (keepOld && !activate) {
      khatmaOthers.add(fresh);
    } else {
      if (keepOld) khatmaOthers.insert(0, _packKhatma());
      _unpackKhatma(fresh);
    }
    _save();
  }

  /// Makes one of the other khatmas the active one; the active one takes its place.
  void activateKhatma(int i) {
    if (i < 0 || i >= khatmaOthers.length) return;
    final m = khatmaOthers[i];
    if (hasKhatma) {
      khatmaOthers[i] = _packKhatma();
    } else {
      khatmaOthers.removeAt(i);
    }
    _unpackKhatma(m);
    _save();
  }

  void removeOtherKhatma(int i) {
    if (i < 0 || i >= khatmaOthers.length) return;
    khatmaOthers.removeAt(i);
    _save();
  }

  /// When the last wird is read the khatma goes to the record, and a continuous one starts again.
  void _khatmaCheck() {
    if (!khatmaFinished) return;
    khatmaHist.insert(0, {'n': khatmaName, 'd': khatmaDays, 'e': DateTime.now().millisecondsSinceEpoch});
    if (khatmaHist.length > 60) khatmaHist = khatmaHist.sublist(0, 60);
    if (khatmaLoop && (khatmaUntil == 0 || DateTime.now().millisecondsSinceEpoch < khatmaUntil)) {
      khatmaStart = DateTime.now().millisecondsSinceEpoch;
      khatmaDone = {};
    }
  }

  void toggleKhatmaDay(int day) {
    if (!khatmaDone.remove(day)) {
      khatmaDone.add(day);
      _khatmaCheck();
      RateAsk.joy();
    }
    _save();
  }

  /// Marks every wird that ends at or before [page] as read.
  void khatmaReadTo(int page) {
    for (var d = 1; d <= khatmaDays; d++) {
      if (khatmaTo(d) <= page) khatmaDone.add(d);
    }
    _khatmaCheck();
    _save();
  }

  void setKhatmaPaused(bool v) {
    if (v == khatmaPaused) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (v) {
      khatmaPauseAt = now;
    } else if (khatmaPauseAt > 0) {
      // the days it rested are not counted against him
      khatmaStart += now - khatmaPauseAt;
      khatmaPauseAt = 0;
    }
    khatmaPaused = v;
    _save();
  }

  /// The minute of the day the khatma reminds at; -1 for none.
  void setKhatmaRem(int v) {
    khatmaRem = v;
    _save();
  }

  void restartKhatma() {
    khatmaStart = DateTime.now().millisecondsSinceEpoch;
    khatmaDone = {};
    khatmaPaused = false;
    khatmaPauseAt = 0;
    _save();
  }

  void stopKhatma() {
    khatmaDays = 0;
    khatmaDone = {};
    khatmaPlan = [];
    khatmaOpen = false;
    khatmaUntil = 0;
    khatmaPaused = false;
    khatmaPauseAt = 0;
    // the next one he keeps steps forward
    if (khatmaOthers.isNotEmpty) _unpackKhatma(khatmaOthers.removeAt(0));
    _save();
  }
}
