import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/common.dart' show barExtra, hifzOrder, hifzOrderOf, hifzOrderText;

/// Whether the «المقرأة» tab shows in the bottom bar on this phone.
final ValueNotifier<bool> majlisVisible = ValueNotifier(true);

const kSite = 'https://tibyanalquran.com/';

/// Who a person is inside one circle. The developer owns everything; the sheikh teaches and
/// broadcasts; the supervisor watches the messages; the student recites; a guest only looks.
enum Role { dev, sheikh, mod, student, guest }

String roleName(Role r, {bool woman = false}) => switch (r) {
      Role.dev => 'المطوّر',
      Role.sheikh => woman ? 'المعلّمة' : 'الشيخ',
      Role.mod => woman ? 'المشرفة' : 'المشرف',
      Role.student => woman ? 'طالبة' : 'طالب',
      Role.guest => 'زائر',
    };

int _now() => DateTime.now().millisecondsSinceEpoch;
int dayStamp([DateTime? d]) {
  final t = d ?? DateTime.now();
  return t.year * 10000 + t.month * 100 + t.day;
}

List<Map<String, dynamic>> _maps(dynamic v) =>
    (v as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// One member of a circle. Kept as a plain map so that it moves to the server as it is later.
class Member {
  final Map<String, dynamic> d;
  Member(this.d);
  factory Member.make(String number, String name, {bool free = false, bool paid = false, int? joined}) =>
      Member({'n': number, 'm': name, 'free': free, 'paid': paid, 'joined': joined ?? _now()});

  String get number => '${d['n']}';
  String get name => '${d['m'] ?? ''}';
  set name(String v) => d['m'] = v;
  bool _b(String k) => d[k] == true;
  int _i(String k, [int def = 0]) => (d[k] as num?)?.toInt() ?? def;

  int get joined => _i('joined');
  bool get muted => _b('muted');
  set muted(bool v) => d['muted'] = v;
  bool get frozen => _b('frozen');
  set frozen(bool v) => d['frozen'] = v;
  bool get noVoice => _b('noVoice');
  set noVoice(bool v) => d['noVoice'] = v;
  bool get noPhoto => _b('noPhoto');
  set noPhoto(bool v) => d['noPhoto'] = v;
  bool get free => _b('free');
  set free(bool v) => d['free'] = v;
  bool get paid => _b('paid');
  bool get seen => _b('seen');
  set seen(bool v) => d['seen'] = v;

  /// Shown as «جديد» until the sheikh has opened his page, and for a week at most.
  bool get isNew => !seen && _now() - joined < 7 * 86400000;

  int get grade => _i('grade', -1);
  set grade(int v) => d['grade'] = v;
  bool get hafiz => _b('hafiz');
  set hafiz(bool v) => d['hafiz'] = v;
  String get memorized => '${d['mem'] ?? ''}';
  set memorized(String v) => d['mem'] = v;
  String get lacking => '${d['lack'] ?? ''}';
  set lacking(String v) => d['lack'] = v;
  int get mastery => _i('mastery');
  set mastery(int v) => d['mastery'] = v;
  int get tajweed => _i('tajweed');
  set tajweed(int v) => d['tajweed'] = v;
  String get qiraat => '${d['qiraat'] ?? ''}';
  set qiraat(String v) => d['qiraat'] = v;

  /// The sheikh's private notes on him: {t, k: note|weak|err, x: text}.
  List<Map<String, dynamic>> get notes {
    final v = d['notes'];
    if (v is List<Map<String, dynamic>>) return v;
    final l = _maps(v);
    d['notes'] = l;
    return l;
  }

  /// What the sheikh set for him to memorize now, and the steps of his plan: {x, done}.
  String get wird => '${d['wird'] ?? ''}';
  set wird(String v) => d['wird'] = v;
  bool get wirdDone => _b('wirdDone');
  set wirdDone(bool v) => d['wirdDone'] = v;
  List<Map<String, dynamic>> get plan {
    final v = d['plan'];
    if (v is List<Map<String, dynamic>>) return v;
    final l = _maps(v);
    d['plan'] = l;
    return l;
  }

  /// His thirty juz as the sheikh sees them: 0 not yet, 1 weak, 2 fair, 3 mastered.
  List<int> get map {
    final v = d['map'];
    if (v is List<int> && v.length == 30) return v;
    final src = v as List? ?? const [];
    final l = <int>[for (var i = 0; i < 30; i++) i < src.length ? (src[i] as num).toInt() : 0];
    d['map'] = l;
    return l;
  }

  int get stars => _i('stars');
  set stars(int v) => d['stars'] = v;

  /// A student the sheikh trusts to listen to the others.
  bool get reviewer => _b('reviewer');
  set reviewer(bool v) => d['reviewer'] = v;

  /// Tests the sheikh gave him: {t, kind, n, ok, grade}.
  List<Map<String, dynamic>> get tests {
    final v = d['tests'];
    if (v is List<Map<String, dynamic>>) return v;
    final l = _maps(v);
    d['tests'] = l;
    return l;
  }

  /// Days in a row he attended, counting back from today (or from yesterday if today is not over).
  int get streak {
    final set = days.toSet();
    var day = DateTime.now();
    if (!set.contains(dayStamp(day))) day = day.subtract(const Duration(days: 1));
    var c = 0;
    while (set.contains(dayStamp(day))) {
      c++;
      day = day.subtract(const Duration(days: 1));
    }
    return c;
  }

  /// Days since he last attended (from the day he joined if he never did).
  int get absent {
    final now = DateTime.now();
    final set = days.toSet();
    final since = ((now.millisecondsSinceEpoch - joined) / 86400000).floor();
    for (var i = 0; i < 60; i++) {
      if (set.contains(dayStamp(now.subtract(Duration(days: i))))) return i;
    }
    return since < 60 ? since : 60;
  }

  /// Days he attended, as yyyymmdd.
  List<int> get days {
    final v = d['days'];
    if (v is List<int>) return v;
    final l = <int>[for (final e in (v as List? ?? const [])) (e as num).toInt()];
    d['days'] = l;
    return l;
  }
  int get minutes => _i('min');

  void attend(int mins) {
    final s = dayStamp();
    final l = days;
    if (!l.contains(s)) l.add(s);
    d['min'] = minutes + mins;
  }

  /// Days attended out of the last seven.
  int get week {
    final now = DateTime.now();
    final set = days.toSet();
    var c = 0;
    for (var i = 0; i < 7; i++) {
      if (set.contains(dayStamp(now.subtract(Duration(days: i))))) c++;
    }
    return c;
  }

  bool get regular => week >= 3;
}

/// One circle («محفظة»): its sheikh, its members, its own forum and its live session.
class Halaqa {
  final Map<String, dynamic> d;
  late final List<Member> members = _maps(d['members']).map(Member.new).toList();
  late final List<Map<String, dynamic>> chat = _maps(d['chat']);
  late final List<Map<String, dynamic>> reports = _maps(d['reports']);
  late final List<Map<String, dynamic>> flags = _maps(d['flags']);
  late final List<Map<String, dynamic>> requests = _maps(d['requests']);
  late final List<Map<String, dynamic>> anns = _maps(d['anns']);

  /// Issued certificates (never changed after they are issued), competitions, and private bookings.
  late final List<Map<String, dynamic>> certs = _maps(d['certs']);
  late final List<Map<String, dynamic>> comps = _maps(d['comps']);
  late final List<Map<String, dynamic>> books = _maps(d['books']);

  /// The sheikh's lessons {id, title, kind, t, pub}, the times as clock entries {h, m, x}, and his ready phrases.
  late final List<Map<String, dynamic>> lessons = _maps(d['lessons']);
  late final List<Map<String, dynamic>> clock = _maps(d['clock']);
  late final List<String> phrases = List<String>.from(d['phrases'] as List? ??
      const ['متقن، بارك الله فيك', 'أحسنت، بارك الله فيك', 'أحسنت كثيرًا، تبقى لك بعض الأخطاء', 'تحسّنتَ عن المرة السابقة', 'راجع الحفظ ثم سمّعه مرة أخرى']);
  late final List<String> times = List<String>.from(d['times'] as List? ?? const []);
  late final List<String> hands = List<String>.from(d['hands'] as List? ?? const []);
  late final Map<String, dynamic> present = Map<String, dynamic>.from(d['present'] as Map? ?? const {});

  Halaqa(this.d);
  factory Halaqa.make(String name, String sheikh, int branch) =>
      Halaqa({'id': 'h${_now()}', 'name': name, 'sheikh': sheikh, 'branch': branch});

  Map<String, dynamic> toJson() => {
        ...d,
        'members': members.map((e) => e.d).toList(),
        'chat': chat,
        'reports': reports,
        'flags': flags,
        'requests': requests,
        'anns': anns,
        'certs': certs,
        'comps': comps,
        'books': books,
        'lessons': lessons,
        'clock': clock,
        'phrases': phrases,
        'times': times,
        'hands': hands,
        'present': present,
      };

  String get id => '${d['id']}';
  String get name => '${d['name']}';
  set name(String v) => d['name'] = v;
  String get sheikh => '${d['sheikh'] ?? ''}';
  set sheikh(String v) => d['sheikh'] = v;
  String get mod => '${d['mod'] ?? ''}';
  set mod(String v) => d['mod'] = v;
  int get branch => (d['branch'] as num?)?.toInt() ?? 0;
  bool get women => branch == 1;
  int get capacity => (d['cap'] as num?)?.toInt() ?? 50;
  set capacity(int v) => d['cap'] = v;
  double get price => (d['price'] as num?)?.toDouble() ?? 6;

  String get sanad => '${d['sanad'] ?? ''}';
  set sanad(String v) => d['sanad'] = v;

  /// The sheikh's signature: strokes of points between 0 and 1.
  List get sig => d['sig'] as List? ?? const [];
  set sig(List v) => d['sig'] = v;

  /// Whether this sheikh may write to his students in private (the developer decides).
  bool get pm => d['pm'] != false;
  set pm(bool v) => d['pm'] = v;
  bool get kids => d['kids'] == true;
  set kids(bool v) => d['kids'] = v;

  /// Minutes a review call between two students may last.
  int get reviewMins => (d['revMin'] as num?)?.toInt() ?? 10;
  set reviewMins(int v) => d['revMin'] = v;

  /// A single lesson for every circle, granted by the developer and used up once.
  bool get publicOnce => d['pubOnce'] == true;
  set publicOnce(bool v) => d['pubOnce'] = v;

  bool get allowVoice => d['voice'] != false;
  set allowVoice(bool v) => d['voice'] = v;
  bool get allowPhoto => d['photo'] != false;
  set allowPhoto(bool v) => d['photo'] = v;

  /// Seconds a student waits between two of his messages (0: none).
  int get gap => (d['gap'] as num?)?.toInt() ?? 0;
  set gap(int v) => d['gap'] = v;

  bool get live => d['live'] == true;
  int get liveSince => (d['liveT'] as num?)?.toInt() ?? 0;
  int get livePage => (d['liveP'] as num?)?.toInt() ?? 1;
  set livePage(int v) => d['liveP'] = v;
  String get speaker => '${d['speaker'] ?? ''}';
  set speaker(String v) => d['speaker'] = v;

  void startLive(int page) {
    d['live'] = true;
    d['liveT'] = _now();
    d['liveP'] = page;
    hands.clear();
    present.clear();
    speaker = '';
  }

  void endLive() {
    final mins = ((_now() - liveSince) / 60000).ceil();
    for (final m in members) {
      final t = present[m.number];
      if (t != null) m.attend(math.min(mins, ((_now() - (t as num).toInt()) / 60000).ceil()));
    }
    d['live'] = false;
    hands.clear();
    present.clear();
    speaker = '';
  }

  Member? member(String number) {
    for (final m in members) {
      if (m.number == number) return m;
    }
    return null;
  }

  int get paidCount => members.where((m) => m.paid && !m.free).length;
  int get freeCount => members.where((m) => m.free).length;
  int get newCount => members.where((m) => m.isNew).length;
  int get openFlags => flags.where((f) => f['done'] != true).length;
  int get openRequests => requests.where((f) => f['state'] == null).length;
}

/// «المقرأة» on this phone. Accounts, payment and the live voice are connected later; until then
/// everything is kept here and only the developer can enter and manage the circles.
class MajlisStore extends ChangeNotifier {
  MajlisStore._();
  static final MajlisStore I = MajlisStore._();
  SharedPreferences? _p;
  List<Halaqa> list = [];
  bool loaded = false;

  String myNumber = '';
  String myName = '';
  bool dev = false;

  /// The role the developer is trying the circles as.
  Role viewAs = Role.dev;
  List<Map<String, dynamic>> blocks = [];

  Future<void> load() async {
    if (loaded) return;
    final p = _p = await SharedPreferences.getInstance();
    myNumber = p.getString('myNumber') ?? '';
    if (myNumber.isEmpty) {
      myNumber = newNumber();
      p.setString('myNumber', myNumber);
    }
    myName = p.getString('majlisName') ?? '';
    dev = p.getBool('majlisDev') ?? false;
    hidden = p.getBool('majlisHidden') ?? false;
    pmLocked = p.getBool('majlisPmLock') ?? false;
    rulesOk = p.getBool('majlisRules') ?? false;
    remoteOn = p.getBool('majlisRemote') ?? true;
    barExtra.value = (p.getBool('barMajlis') ?? false, p.getBool('barPrizes') ?? true);
    hifzOrder.value = hifzOrderOf(p.getString('sammeBar'));
    try {
      blocks = _maps(jsonDecode(p.getString('majlisBlocks') ?? '[]'));
    } catch (_) {}
    try {
      final raw = p.getString('majlis2');
      if (raw != null) list = _maps(jsonDecode(raw)).map(Halaqa.new).toList();
    } catch (_) {}
    if (list.isEmpty) list = _samples();
    loaded = true;
    _syncVisible();
    notifyListeners();
    _fetchFlags();
  }

  /// Private messages from every sheikh closed at once; and whether I accepted the rules.
  bool pmLocked = false;
  bool rulesOk = false;

  void setPmLocked(bool v) {
    pmLocked = v;
    _p?.setBool('majlisPmLock', v);
    notifyListeners();
  }

  void acceptRules() {
    rulesOk = true;
    _p?.setBool('majlisRules', true);
  }

  /// May the one acting as sheikh here write to a student in private?
  bool mayPm(Halaqa h) => roleIn(h) == Role.dev || (!pmLocked && h.pm);

  /// The developer's switch (this phone) and the published switch (every phone).
  bool hidden = false;
  bool remoteOn = true;

  bool get member => list.any((h) => h.member(myNumber) != null);

  /// Hidden from followers when the developer says so; a subscriber and the developer always see it.
  void _syncVisible() => majlisVisible.value = dev || member || (remoteOn && !hidden);

  void setHidden(bool v) {
    hidden = v;
    _p?.setBool('majlisHidden', v);
    _syncVisible();
    notifyListeners();
  }

  /// Whether «المقرأة» shows for everyone: the developer's switch, kept in config/majlis (one read when
  /// the app opens, without the database library).
  Future<void> _fetchFlags() async {
    try {
      final r = await http
          .get(Uri.parse('https://firestore.googleapis.com/v1/projects/tibyan-quran/databases/(default)/documents/config/majlis'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return;
      final f = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['fields'] as Map? ?? const {};
      remoteOn = (f['shown'] as Map?)?['booleanValue'] != false;
      _p?.setBool('majlisRemote', remoteOn);
      // the bar's two switches: «المقرأة» is out of the bar until he puts it there, «الجوائز» in it until he takes it out
      _setBar((f['barMajlis'] as Map?)?['booleanValue'] == true, (f['barPrizes'] as Map?)?['booleanValue'] != false);
      // the places of the bar of «سمّع», in his order and without what he hid
      setSamme(hifzOrderOf('${(f['samme'] as Map?)?['stringValue'] ?? ''}'));
      _syncVisible();
      notifyListeners();
    } catch (_) {}
  }

  void _setBar(bool majlis, bool prizes) {
    barExtra.value = (majlis, prizes);
    _p?.setBool('barMajlis', majlis);
    _p?.setBool('barPrizes', prizes);
  }

  /// The order of the bar of «سمّع», on this phone at once.
  void setSamme(List<int> l) {
    final t = hifzOrderText(l);
    if (t == hifzOrderText(hifzOrder.value)) return;
    hifzOrder.value = List<int>.unmodifiable(l);
    _p?.setString('sammeBar', t);
  }

  /// The developer puts «المقرأة» and «الجوائز» in the bar or takes them out, on this phone at once.
  void setBar({bool? majlis, bool? prizes}) => _setBar(majlis ?? barExtra.value.$1, prizes ?? barExtra.value.$2);

  /// The developer shows or hides «المقرأة» for everyone (he and the subscribers always see it).
  void setShownForAll(bool v) {
    remoteOn = v;
    _p?.setBool('majlisRemote', v);
    _syncVisible();
    notifyListeners();
  }

  /// A certificate by its number, in any circle.
  (Halaqa, Map<String, dynamic>)? findCert(String no) {
    final n = no.trim().toUpperCase();
    for (final h in list) {
      for (final c in h.certs) {
        if ('${c['no']}'.toUpperCase() == n) return (h, c);
      }
    }
    return null;
  }

  String newCertNo() {
    while (true) {
      final n = 'TQ${10000000 + math.Random().nextInt(89999999)}';
      if (findCert(n) == null) return n;
    }
  }

  String newNumber() => (1000000 + math.Random().nextInt(8999999)).toString();

  List<Halaqa> _samples() {
    final day = 86400000;
    final t = _now();
    Member s(String n, String m, {int ago = 30, bool free = false, List<int> att = const []}) {
      final x = Member.make(n, m, free: free, paid: !free, joined: t - ago * day);
      final now = DateTime.now();
      x.d['days'] = [for (final a in att) dayStamp(now.subtract(Duration(days: a)))];
      return x;
    }

    return [
      Halaqa({
        'id': 's1',
        'name': 'محفظة النور',
        'sheikh': 'الشيخ (مثال)',
        'mod': 'المشرف (مثال)',
        'branch': 0,
        'times': ['كل يوم بعد الفجر • 6:00 ص', 'السبت والثلاثاء • 9:00 م'],
        'anns': [
          {'t': t - day, 'x': 'ورد هذا الأسبوع من صفحة 105 إلى صفحة 110.'}
        ],
        'members': [
          s('4821730', 'طالب (مثال) 1', att: [0, 1, 2, 4, 5]).d,
          s('7350912', 'طالب (مثال) 2', att: [1, 3]).d,
          s('2194468', 'طالب (مثال) 3', ago: 2, free: true).d,
        ],
        'chat': [
          {'id': 'c1', 'n': 'sheikh', 'm': 'الشيخ (مثال)', 'r': 'sheikh', 't': t - day, 'k': 't', 'x': 'حيّاكم الله، ورد اليوم من صفحة 105 إلى 107.'},
          {'id': 'c2', 'n': '4821730', 'm': 'طالب (مثال) 1', 'r': 'student', 't': t - day + 600000, 'k': 't', 'x': 'جزاكم الله خيرًا يا شيخ.'},
        ],
      }),
      Halaqa({
        'id': 's2',
        'name': 'محفظة الهدى',
        'sheikh': 'الشيخ (مثال)',
        'branch': 0,
        'times': ['كل يوم بعد العصر • 4:30 م'],
        'members': [s('5567201', 'طالب (مثال)', att: [0, 2, 3]).d],
      }),
      Halaqa({
        'id': 's3',
        'name': 'محفظة أسماء',
        'sheikh': 'المعلّمة (مثال)',
        'mod': 'المشرفة (مثال)',
        'branch': 1,
        'times': ['كل يوم • 10:00 ص'],
        'members': [
          s('3312075', 'طالبة (مثال) 1', att: [0, 1, 2, 3]).d,
          s('9046617', 'طالبة (مثال) 2', ago: 1).d,
        ],
        'requests': [
          {'t': t - 3600000, 'm': 'طالبة (مثال) 3', 'paid': true}
        ],
      }),
      Halaqa({'id': 's4', 'name': 'محفظة عائشة', 'sheikh': 'المعلّمة (مثال)', 'branch': 1, 'times': ['الأحد والأربعاء • 8:00 م']}),
    ];
  }

  void save() {
    _p?.setString('majlis2', jsonEncode(list.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  void setName(String v) {
    myName = v;
    _p?.setString('majlisName', v);
    notifyListeners();
  }

  static int _h(String s, int mod, int mul) {
    var h = 7;
    for (final c in s.codeUnits) {
      h = (h * mul + c) % mod;
    }
    return h;
  }

  /// The developer's key opens the management of every circle on this phone.
  bool unlock(String code) {
    final c = code.trim();
    if (_h(c, 1000000007, 31) != 700685379 || _h(c, 998244353, 131) != 620616466) return false;
    dev = true;
    viewAs = Role.dev;
    _p?.setBool('majlisDev', true);
    _syncVisible();
    notifyListeners();
    return true;
  }

  void lock() {
    dev = false;
    _p?.setBool('majlisDev', false);
    _syncVisible();
    notifyListeners();
  }

  void setView(Role r) {
    viewAs = r;
    notifyListeners();
  }

  /// My role in a circle.
  Role roleIn(Halaqa h) {
    if (dev) return viewAs;
    final m = h.member(myNumber);
    return (m != null && !m.frozen) ? Role.student : Role.guest;
  }

  bool isStaff(Halaqa h) {
    final r = roleIn(h);
    return r == Role.dev || r == Role.sheikh || r == Role.mod;
  }

  /// The sheikh's private things (notes, grades) are for him and the developer only.
  bool isTeacher(Halaqa h) {
    final r = roleIn(h);
    return r == Role.dev || r == Role.sheikh;
  }

  String displayName(Halaqa h) {
    final r = roleIn(h);
    if (r == Role.sheikh) return h.sheikh;
    if (r == Role.mod) return h.mod.isEmpty ? roleName(Role.mod, woman: h.women) : h.mod;
    if (r == Role.dev) return myName.isEmpty ? 'المطوّر' : myName;
    return myName.isEmpty ? '${roleName(Role.student, woman: h.women)} $myNumber' : myName;
  }

  /// The member the developer acts as while trying the student's side.
  Member? meIn(Halaqa h) => h.member(myNumber);

  void add(Halaqa h) {
    list.insert(0, h);
    save();
  }

  void remove(Halaqa h) {
    list.remove(h);
    save();
  }

  bool isBlocked(String number) => blocks.any((b) => b['n'] == number);

  void block(String number, String name) {
    if (isBlocked(number)) return;
    blocks.add({'n': number, 'm': name, 't': _now()});
    _saveBlocks();
  }

  void unblock(String number) {
    blocks.removeWhere((b) => b['n'] == number);
    _saveBlocks();
  }

  void _saveBlocks() {
    _p?.setString('majlisBlocks', jsonEncode(blocks));
    notifyListeners();
  }

  /// Seconds left before a student may send again (0: he may send now).
  int waitFor(Halaqa h) {
    if (isStaff(h) || h.gap <= 0) return 0;
    for (final c in h.chat.reversed) {
      if (c['n'] == myNumber) {
        final left = h.gap - ((_now() - (c['t'] as num).toInt()) / 1000).floor();
        return left > 0 ? left : 0;
      }
    }
    return 0;
  }

  void send(Halaqa h, String kind, String body, {int dur = 0, String? to}) {
    final r = roleIn(h);
    h.chat.add({
      'id': 'c${_now()}',
      'n': r == Role.sheikh ? 'sheikh' : (r == Role.mod ? 'mod' : myNumber),
      'm': displayName(h),
      'r': r.name,
      't': _now(),
      'k': kind,
      'x': body,
      if (dur > 0) 'dur': dur,
      if (to != null) 'to': to,
    });
    save();
  }

  void flag(Halaqa h, String about, String aboutName, String reason, {String? msg}) {
    h.flags.add({'t': _now(), 'from': myNumber, 'fromName': displayName(h), 'about': about, 'aboutName': aboutName, 'why': reason, if (msg != null) 'msg': msg});
    save();
  }
}
