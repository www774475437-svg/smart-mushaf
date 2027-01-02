import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/gharib.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import 'ask_guide.dart';
import 'ask_books.dart';
import 'ask_do.dart';
import 'ask_kept.dart';
import 'ask_key.dart';
import 'ask_teach.dart';
import 'cloud.dart';
import 'err_log.dart';
import 'kalima.dart';
import 'notify.dart';
import 'settings.dart';

/// One line of the talk with «مساعد تبيان».
class AskMsg {
  final bool mine;
  final String text;
  final int at;

  /// Said by the app itself (the welcome, a word about the limit), not by the assistant.
  final bool own;

  /// What he thought of this answer: 1 liked, -1 not, 0 nothing said.
  final int vote;

  /// A picture of one of the app's pages shown with this line («لم أفهم، أرني»): its name, or nothing.
  final String pic;

  /// The ayah a question was asked of, shown over it; -1: none.
  final int g;

  /// The picture of the word asked of, from «كلمة في صورة», shown under this line; 0: none.
  final int k;

  /// What the app can do from this line: the ids of the buttons under it (lib/ui/ask_acts.dart), by commas.
  final String act;
  const AskMsg(this.mine, this.text, this.at, {this.own = false, this.vote = 0, this.pic = '', this.g = -1, this.k = 0, this.act = ''});
  Map<String, dynamic> toJson() => {'m': mine, 'x': text, 'at': at, if (own) 'o': true, if (vote != 0) 'v': vote, if (pic.isNotEmpty) 'p': pic, if (g >= 0) 'g': g, if (k > 0) 'k': k, if (act.isNotEmpty) 'd': act};
  static AskMsg of(Map m) => AskMsg(m['m'] == true, '${m['x'] ?? ''}', (m['at'] as num? ?? 0).toInt(),
      own: m['o'] == true, vote: (m['v'] as num? ?? 0).toInt().clamp(-1, 1), pic: '${m['p'] ?? ''}', g: (m['g'] as num? ?? -1).toInt(), k: (m['k'] as num? ?? 0).toInt(), act: '${m['d'] ?? ''}');
}

/// One talk with the assistant, kept on the phone with the others: «محادثاتي».
class AskTalk {
  final String id;
  int at;
  final List<AskMsg> msgs;

  /// Kept at the head of his talks, and the name he gave it (else its first question names it).
  bool pin;
  String name;

  /// An answer came in it that he has not seen yet; and whether one is on its way now.
  bool fresh;
  bool busy = false;

  /// Not kept: what is being done now for the answer on its way («يفتح «التفسير الميسر»»), and since when; the
  /// answer being written word after word; and which asking this is, so that one he stopped answers no more.
  String step = '';

  /// The steps already done for it, in their order: they stay in sight over the one being done.
  final List<String> done = [];

  /// What he sent while an answer was on its way: sent in its turn when that answer is whole. Not kept.
  final List<String> waiting = [];
  int since = 0, turn = 0;
  AskMsg? writing;
  AskTalk(this.id, this.at, [List<AskMsg>? m, this.pin = false, this.name = '', this.fresh = false]) : msgs = m ?? [];

  /// Nothing was asked in it yet (the welcome alone does not make a talk).
  bool get empty => !msgs.any((m) => m.mine);

  /// Its name in the list: his first question.
  String get title {
    if (name.trim().isNotEmpty) return name.trim();
    for (final m in msgs) {
      if (m.mine) return m.text.replaceAll('\n', ' ').trim();
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at,
        if (pin) 'p': true,
        if (fresh) 'f': true,
        if (name.trim().isNotEmpty) 'n': name.trim(),
        'm': [for (final m in (msgs.length > 80 ? msgs.sublist(msgs.length - 80) : msgs)) m.toJson()],
      };
  static AskTalk of(Map j) => AskTalk('${j['id']}', (j['at'] as num? ?? 0).toInt(), [for (final m in (j['m'] as List? ?? const [])) AskMsg.of(m as Map)], j['p'] == true, '${j['n'] ?? ''}', j['f'] == true);
}

/// «اسأل تبيان»: the app's assistant. The question goes to the app's own server (which keeps the key
/// and counts the day's questions); the talk and the reader's name stay on the phone. It is a trial:
/// it explains the app and answers from the app's books, and gives no rulings.
class AskStore extends ChangeNotifier {
  AskStore._();
  static final AskStore I = AskStore._();
  static const _url = 'https://tibyanalquran.com/ask';

  /// Every talk kept on the phone, and the one that is open now.
  final List<AskTalk> talks = [];
  AskTalk _cur = AskTalk('0', 0);
  List<AskMsg> get msgs => _cur.msgs;
  String get curId => _cur.id;

  /// The talks that have a question in them, the newest first.
  List<AskTalk> get past => [for (final t in talks) if (!t.empty) t]..sort((a, b) => b.at.compareTo(a.at));

  /// The talks he keeps at the head, and the rest.
  List<AskTalk> get pinned => [for (final t in past) if (t.pin) t];
  List<AskTalk> get recent => [for (final t in past) if (!t.pin) t];
  String name = '';
  bool get busy => _cur.busy;
  String get step => _cur.step;
  List<String> get stepsDone => _cur.done;
  int get since => _cur.since;
  AskMsg? get writing => _cur.writing;

  /// Says what is being done for the answer, while it is on its way.
  void _step(AskTalk t, String s) {
    if (!t.busy || t.step == s) return;
    if (t.step.isNotEmpty && !t.done.contains(t.step)) t.done.add(t.step);
    t.step = s;
    if (identical(t, _cur)) notifyListeners();
  }

  /// The answer has been written to its end (or he asked for all of it at once).
  void wrote() {
    if (_cur.writing == null) return;
    _cur.writing = null;
    notifyListeners();
    _drain(_cur);
  }

  /// What waits to be sent in the open talk (asked 2027-01-01, as the great assistants do: a message sent while an
  /// answer is on its way waits, and may be sent at once, mended, or taken back).
  List<String> get waiting => _cur.waiting;

  void queue(String q) {
    final t = q.trim();
    if (t.isEmpty || _cur.waiting.length >= 5) return;
    _cur.waiting.add(t);
    notifyListeners();
    _drain(_cur);
  }

  /// Takes one back out of the waiting; its words are given, to be mended in the place of writing.
  String? unqueue(int i) {
    if (i < 0 || i >= _cur.waiting.length) return null;
    final q = _cur.waiting.removeAt(i);
    notifyListeners();
    return q;
  }

  /// «أرسل الآن»: the answer on its way is waited for no more, and this one goes.
  void sendNow(int i) {
    final t = _cur;
    if (i < 0 || i >= t.waiting.length) return;
    final q = t.waiting.removeAt(i);
    t.waiting.insert(0, q);
    if (t.busy || t.writing != null) {
      stop();
    } else {
      _drain(t);
    }
  }

  void _drain(AskTalk t) {
    if (t.waiting.isEmpty || t.busy || t.writing != null || !identical(t, _cur)) return;
    final q = t.waiting.removeAt(0);
    notifyListeners();
    scheduleMicrotask(() {
      if (identical(t, _cur) && !t.busy) {
        send(q);
      } else {
        t.waiting.insert(0, q);
      }
    });
  }

  /// The square button: an answer being written comes whole at once; one still on its way is waited for no more.
  void stop() {
    final t = _cur;
    if (!t.busy) return wrote();
    t.turn++;
    t.busy = false;
    t.step = '';
    _hold(false);
    _add(AskMsg(false, tr('أوقفتَ الجواب.'), _now, own: true));
    _drain(t);
  }

  /// For the pictures of a test: an answer as if it had just come before his eyes.
  @visibleForTesting
  void layIn(AskMsg m) {
    msgs.add(m);
    _cur.writing = m;
    notifyListeners();
  }

  /// Out of the place of teaching.
  void teachOut() {
    AskTeach.I.leave();
    notifyListeners();
  }

  /// A word of the app's own, after the short moment in which one sees that he was heard.
  Future<void> _say(AskTalk t, String text, {bool own = true, String act = ''}) async {
    final turn = ++t.turn;
    t.busy = true;
    t.step = '';
    t.done.clear();
    t.since = _now;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (t.turn != turn) return;
    t.busy = false;
    _came(t, AskMsg(false, text, _now, own: own, act: act));
  }

  /// Some other talk holds an answer he has not seen: a small yellow mark on the three lines.
  bool get news => talks.any((t) => t.fresh && !identical(t, _cur));

  /// The talk's page tells whether it is in sight; and who is told of an answer that came while it was not.
  final Set<bool Function()> looking = {};
  void Function(AskTalk t, String text)? onAway;
  bool get _here => WidgetsBinding.instance.lifecycleState == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// The open talk is in sight now: what came in it is seen.
  void seen() {
    if (!_cur.fresh) return;
    _cur.fresh = false;
    _save();
    notifyListeners();
  }

  /// From the developer's box: stopped for everyone, hidden from «تصفح», and the day's questions.
  bool off = false, hide = false;
  int cap = 30;

  /// «مفتاحي» (the reader's own key from Google) is offered to everyone; until the developer says so,
  /// he alone sees it. And the film that shows how the key is made, when there is one.
  bool own = false;
  String keyVideo = '';

  /// Whether «مفتاحي» is offered on this phone.
  bool get ownShown => own || Cloud.I.isDev;

  /// What remains of today's questions, once the server has said.
  int? _left;

  /// How many of today's questions remain: what the server says, and never more than the phone itself has
  /// counted. Answers taken straight from the books are not counted.
  int? get left {
    final n = _usedToday;
    if (_left == null && n == 0) return null;
    final own = math.max(0, cap - n);
    return _left == null ? own : math.min(_left!, own);
  }

  int get _day => DateTime.now().difference(DateTime(2026)).inDays;
  int get _usedToday => _p?.getInt('askDay') == _day ? (_p?.getInt('askN') ?? 0) : 0;
  void _countOne() {
    final n = _usedToday + 1;
    _p?.setInt('askDay', _day);
    _p?.setInt('askN', n);
  }

  SharedPreferences? _p;
  bool _askedName = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _conf;

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    name = p.getString('askName') ?? '';
    // a word of prayer once taken for a name is let go
    if (name.isNotEmpty && !_isName(name)) p.setString('askName', name = '');
    talks.clear();
    try {
      final raw = p.getString('askTalks');
      if (raw != null) {
        for (final t in jsonDecode(raw) as List) {
          talks.add(AskTalk.of(t as Map));
        }
      } else {
        // the one talk of the first build becomes the first of his talks
        final l = [for (final m in jsonDecode(p.getString('askTalk') ?? '[]') as List) AskMsg.of(m as Map)];
        if (l.isNotEmpty) talks.add(AskTalk('${l.first.at}', l.last.at, l));
      }
    } catch (_) {}
    final last = p.getString('askCur');
    AskTalk? open;
    for (final t in talks) {
      if (t.id == last) open = t;
    }
    if (open == null && talks.isNotEmpty) open = (talks.toList()..sort((a, b) => b.at.compareTo(a.at))).first;
    if (open == null) talks.add(open = AskTalk('$_now', _now));
    _cur = open;
    notifyListeners();
    _watch();
  }

  /// The developer's word on the assistant, followed as it changes.
  void _watch() {
    if (_conf != null) return;
    try {
      _conf = FirebaseFirestore.instance.collection('config').doc('ask').snapshots().listen((d) {
        final m = d.data() ?? const <String, dynamic>{};
        off = m['off'] == true;
        hide = m['hide'] == true;
        cap = (m['cap'] as num?)?.toInt() ?? 30;
        own = m['own'] == true;
        keyVideo = '${m['keyVideo'] ?? ''}'.trim();
        AskTeach.I.take(m['teach']);
        AskKey.remote = [for (final x in (m['ownModels'] as List? ?? const [])) '$x'.trim()]..removeWhere((x) => x.isEmpty);
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<void> setConf({bool? off, bool? hide, int? cap, bool? own}) => FirebaseFirestore.instance
      .collection('config')
      .doc('ask')
      .set({if (off != null) 'off': off, if (hide != null) 'hide': hide, if (cap != null) 'cap': cap, if (own != null) 'own': own}, SetOptions(merge: true));

  void _save() {
    if (msgs.isNotEmpty) _cur.at = msgs.last.at;
    // the newest thirty talks are kept
    final byAge = talks.toList()..sort((a, b) => b.at.compareTo(a.at));
    for (final t in byAge.skip(30)) {
      if (!identical(t, _cur)) talks.remove(t);
    }
    _p?.setString('askTalks', jsonEncode([for (final t in talks) if (!t.empty || identical(t, _cur)) t.toJson()]));
    _p?.setString('askCur', _cur.id);
  }

  void _add(AskMsg m) {
    msgs.add(m);
    _save();
    notifyListeners();
  }

  int get _now => DateTime.now().millisecondsSinceEpoch;

  void setName(String n) {
    name = n.trim();
    _p?.setString('askName', name);
    notifyListeners();
  }

  /// What was said in the open talk is forgotten, the name stays.
  void clear() {
    msgs.clear();
    _askedName = false;
    _save();
    notifyListeners();
  }

  /// A new talk beside the others: the open one stays in «محادثاتي» if anything was asked in it.
  void newTalk() {
    _cur.writing = null;
    if (_cur.empty) {
      _cur.msgs.clear();
    } else {
      talks.add(_cur = AskTalk('$_now', _now));
    }
    _askedName = false;
    _save();
    notifyListeners();
  }

  /// Goes back to one of his talks.
  void openTalk(String id) {
    if (id == _cur.id) {
      seen();
      return;
    }
    AskTalk? to;
    for (final t in talks) {
      if (t.id == id) to = t;
    }
    if (to == null) return;
    if (_cur.empty) talks.remove(_cur);
    _cur.writing = null;
    _cur = to;
    to.fresh = false;
    _askedName = false;
    _save();
    notifyListeners();
  }

  /// The picture of the app's page a question is about, and that page's name; null when it names none.
  (String, String)? shotFor(String q) {
    final n = normalizeAr(q);
    var best = 0;
    (String, String)? out;
    for (final e in kAskShots) {
      var score = 0;
      for (final k in e.$1) {
        if (n.contains(normalizeAr(k))) score += k.length;
      }
      if (score > best) {
        best = score;
        out = (e.$2, e.$3);
      }
    }
    return out;
  }

  /// «لم أفهم، أرني»: offered under the answer to his last question when that question is about a place
  /// in the app and its picture has not been shown yet.
  (String, String)? get shotNow {
    if (busy) return null;
    final i = msgs.lastIndexWhere((m) => m.mine);
    if (i < 0 || i == msgs.length - 1) return null;
    for (var k = i; k < msgs.length; k++) {
      if (msgs[k].pic.isNotEmpty) return null;
    }
    // only where he asks the way to something in the app. A question about an ayah or its meaning, a
    // greeting, a word of thanks: their answer needs no picture of a page, and none is offered
    final m = msgs[i];
    if (m.g != null || !asksWay(m.text)) return null;
    return shotFor(m.text);
  }

  static const _wayWords = [
    'كيف', 'أين', 'وين', 'فين', 'طريقة', 'كيفية', 'خطوات', 'مكان', 'زر', 'أفتح', 'افتح', 'فتح', 'أجد', 'ألقى', 'أغيّر', 'تغيير',
    'أفعّل', 'تفعيل', 'أشغّل', 'تشغيل', 'أوقف', 'إيقاف', 'أضيف', 'إضافة', 'أحذف', 'حذف', 'أضبط', 'ضبط', 'إعدادات', 'دلّني', 'أرني', 'اشرح',
  ];

  /// True when the question asks how or where something is done in the app.
  static bool asksWay(String q) {
    final n = normalizeAr(q);
    for (final w in _wayWords) {
      if (n.contains(normalizeAr(w))) return true;
    }
    return false;
  }

  /// Shows that picture in the talk, by the app itself: no assistant is asked, and nothing is counted.
  void showMe() {
    final s = shotNow;
    if (s == null) return;
    _add(AskMsg(false, 'هذه خطوات «${s.$2}» من التطبيق نفسه. اضغط البطاقة لتكبيرها.', _now, own: true, pic: s.$1));
  }

  /// His word on an answer (liked, or not); the same word again takes it back.
  void vote(AskMsg m, int v) {
    final i = msgs.indexOf(m);
    if (i < 0) return;
    msgs[i] = AskMsg(m.mine, m.text, m.at, own: m.own, vote: m.vote == v ? 0 : v, pic: m.pic, g: m.g, k: m.k, act: m.act);
    // an answer he found no good is not given again from what is kept
    if (v < 0 && m.vote >= 0) {
      final ask = msgs.sublist(0, i).lastWhere((x) => x.mine, orElse: () => m);
      for (final at in {ask.g < 0 ? null : ask.g, ayahIn(ask.text)}) {
        final key = AskKept.keyOf(ask.text, at);
        if (key != null) AskKept.I.drop(key);
      }
    }
    _save();
    notifyListeners();
  }

  /// Keeps a talk at the head of his talks, or lets it go back among the rest.
  void pinTalk(String id, bool on) {
    for (final t in talks) {
      if (t.id == id) t.pin = on;
    }
    _save();
    notifyListeners();
  }

  /// The name he gives a talk; empty gives it back its first question as its name.
  void renameTalk(String id, String name) {
    for (final t in talks) {
      if (t.id == id) t.name = name.trim();
    }
    _save();
    notifyListeners();
  }

  /// Asks the last question again: its answer did not come, or he wants another.
  Future<void> retry() async {
    if (busy) return;
    final i = msgs.lastIndexWhere((m) => m.mine);
    if (i < 0) return;
    final q = msgs[i].text, g = msgs[i].g;
    msgs.removeRange(i, msgs.length);
    // asked again because he wants another answer: not the one that was kept
    await send(q, g: g < 0 ? null : g, anew: true);
  }

  /// The question the app answered from its own guide: the assistant may still be asked it, for more.
  String? wide;

  static final _known = <(RegExp, String)>[
    (RegExp(r'^(ما|وش|ايش|شو) ?(هو )?اسمك|^من انت|^من تكون|^عرف(ني)? (بنفسك|نفسك|عليك)|^انت مين|^مين انت'), 'أنا «مساعد تبيان»: أدلّك على ما في التطبيق، وأنقل لك من كتبه تفسير الآيات وأسباب نزولها ومعاني كلماتها.'),
    (RegExp(r'(من|مين) (الذي )?(هو )?(طورك|صنعك|برمجك|عملك|انشاك|سواك|صممك|مطورك|مبرمجك|صاحبك)|(من|مين) (الذي )?(هو )?(طور|صنع|برمج|عمل|انشا|صمم|صاحب|مطور|مبرمج) (هذا )?(التطبيق|تطبيق|تبيان)|^من المطور'), 'طوّر تطبيق «تبيان القرآن» ومساعده: أبو عبد الرحمن أحمد الأثري. وتراسله من «المساعدة» ثم «تواصل معنا».'),
    (RegExp(r'^(كيف حالك|كيفك|كيف الحال|شلونك|اخبارك|ما اخبارك|كيف انت)'), 'الحمد لله على كل حال. بماذا أعينك؟'),
    (RegExp(r'^(ماذا|ايش|وش|ما الذي|ما) (تستطيع|تقدر|يمكنك|تعمل|تفعل|تعرف|فائدتك|عملك|وظيفتك|دورك)|^بماذا تفيد|^كيف تساعدني'), 'أستطيع أن:\n- أنقل لك تفسير أي آية من كتب التفسير في التطبيق، وسبب نزولها.\n- أدلّك على مكان أي شيء في التطبيق وكيف تستعمله.\n- أجيبك عن سور القرآن: عدد آياتها وموضعها.\nولا أفتي في الأحكام، ففيها يُرجع إلى أهل العلم.'),
    (RegExp(r'^(هل )?(انت|انك) (انسان|بشر|حقيقي|روبوت|ذكاء)'), 'لست إنسانًا، بل مساعد آلي داخل التطبيق. أنقل لك من كتبه، وقد أخطئ فتحقّق مما يهمّك.'),
    (RegExp(r'^(هل )?(تفتي|يمكنك ان تفتي|تستطيع ان تفتي|تفتيني)|^(اريد|ابي|ابغى) فتوى'), 'لا أفتي. في الأحكام ارجع إلى أهل العلم، وأنا أنقل لك تفسير الآيات من كتبها وأدلّك على ما في التطبيق.'),
    (RegExp(r'^(من اين|ما) (تاتي ب|مصدر|مصادر|معلومات|كتب)'), 'أنقل من كتب التطبيق: التفسير الميسر، والسعدي، وابن كثير، والبغوي، والطبري، والقرطبي، و«الصحيح المسند من أسباب النزول» للوادعي، وأذكر لك اسم الكتاب عند كل نقل.'),
    (RegExp(r'^(مع السلامه|في امان الله|وداعا|الى اللقاء|استودعك الله|باي)'), 'في أمان الله وحفظه.'),
    (RegExp(r'^(امين|اللهم امين)$'), 'آمين.'),
    (RegExp(r'^(طيب|تمام|حسنا|ممتاز|احسنت|جميل|رائع|ماشاء الله|ما شاء الله|اوكي|فهمت|الحمد لله)( جدا| بارك الله فيك| شكرا| عليك)*$'), 'وفّقك الله. إن احتجت شيئًا آخر فاسألني.'),
    (RegExp(r'^كم (عدد )?(سور|سوره) (في )?(القران|المصحف)|^كم سوره'), 'سور القرآن 114 سورة.'),
    (RegExp(r'^كم (عدد )?(ايات|ايه) (في )?(القران|المصحف)'), 'آيات القرآن 6236 آية في العدّ الكوفي، وهو المعتمد في مصحف المدينة النبوية برواية حفص.'),
    (RegExp(r'^كم (عدد )?(اجزاء|جزء) '), 'أجزاء القرآن 30 جزءًا، وأحزابه 60 حزبًا.'),
    (RegExp(r'^كم (عدد )?(صفحات|صفحه) (في )?(القران|المصحف)'), 'صفحات مصحف المدينة النبوية 604 صفحات.'),
  ];

  static final _howIs = RegExp(r'^(كيف|اين|وين|فين|هل يوجد|هل فيه|هل في|من اين|ممكن|اريد ان|ابغى|ابي|دلني|كيفيه|طريقه)( |$)');

  /// What the app knows by itself.
  String? _quick(String q) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.isEmpty || n.length > 90) return null;
    for (final (re, a) in _known) {
      if (re.hasMatch(n)) return a;
    }
    final data = QuranData.I;
    // a surah's count of ayahs, and its page
    if (data.loaded && n.split(' ').length <= 8 && !n.contains('تفسير') && !n.contains('معن')) {
      final count = RegExp(r'(كم|عدد) .*(ايه|ايات|اياتها)').hasMatch(n) || n.startsWith('كم ايه') || n.startsWith('كم ايات');
      final where = RegExp(r'(صفحه|جزء|اي مكان|موضع)').hasMatch(n) && RegExp(r'(اي|كم|اين|ما|رقم)').hasMatch(n);
      if (count || where) {
        final order = [for (var s = 1; s <= 114; s++) s]..sort((x, y) => kSurahNames[y - 1].length.compareTo(kSurahNames[x - 1].length));
        for (final s in order) {
          if (!' $n '.contains(' ${normalizeAr(kSurahNames[s - 1])} ')) continue;
          return 'سورة ${surahName(s)}: آياتها ${data.surahCount[s]}، ورقمها في المصحف $s، وتبدأ من صفحة ${data.surahPage(s)}.\n[[$s:1]]';
        }
      }
    }
    // where a thing is in the app, or how it is done: from the app's own guide, when one entry fits plainly
    if (!_howIs.hasMatch(n) || ayahIn(q) != null) return null;
    var best = 0, next = 0;
    var text = '';
    for (final e in kAskGuide) {
      var score = 0;
      for (final k in e.$1) {
        if (n.contains(normalizeAr(k))) score += k.length;
      }
      if (score > best) {
        next = best;
        best = score;
        text = e.$2;
      } else if (score > next) {
        next = score;
      }
    }
    if (best < 4 || best <= next) return null;
    wide = q;
    return text;
  }

  static final _hi = <(RegExp, String, bool)>[
    (RegExp(r'^(السلام عليكم|سلام عليكم)'), 'وعليكم السلام ورحمة الله وبركاته', true),
    (RegExp(r'^صباح (الخير|النور)'), 'صباح النور', true),
    (RegExp(r'^مساء (الخير|النور)'), 'مساء النور', true),
    (RegExp(r'^(جزاك الله خيرا|جزاكم الله خيرا|جزاك الله خير|جزاكم الله خير)'), 'وجزاك الله خيرًا', false),
    (RegExp(r'^(بارك الله فيك|بارك الله فيكم|الله يبارك فيك)'), 'وفيك بارك الله', false),
    (RegExp(r'^(شكرا لك|شكرا جزيلا|شكرا|مشكور)'), 'العفو، هذا من فضل الله', false),
    (RegExp(r'^(يا هلا|هلا والله|هلا|اهلا وسهلا|اهلا|مرحبا|حياك الله|حياكم الله)'), 'أهلًا وسهلًا', true),
  ];
  static const _hiRest = {'ورحمه', 'الله', 'وبركاته', 'يا', 'تبيان', 'اخي', 'بك', 'بكم', 'وسهلا', 'جميعا', 'والله', 'كثيرا', 'لك'};

  /// A greeting or a word of thanks is answered by the app itself, at once and with no server, as
  /// people answer each other; anything more than that goes on to the assistant.
  String? _greet(String q) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.isEmpty) return null;
    for (final (re, answer, ask) in _hi) {
      final m = re.firstMatch(n);
      if (m == null) continue;
      final rest = n.substring(m.end).trim();
      if (rest.isNotEmpty && !rest.split(' ').every(_hiRest.contains)) return null;
      final who = name.isEmpty ? '' : ' يا $name';
      if (!ask) return '$answer$who.';
      return '$answer$who.\n${name.isEmpty && _askedName ? 'بماذا أناديك؟' : 'بماذا أعينك؟'}';
    }
    return null;
  }

  /// Wipes one talk from the phone.
  void removeTalk(String id) {
    if (talks.any((t) => t.id == id && t.busy)) return;
    talks.removeWhere((t) => t.id == id);
    if (_cur.id == id) {
      talks.add(_cur = AskTalk('$_now', _now));
      _askedName = false;
    }
    _save();
    notifyListeners();
  }

  /// The first word of a talk, said by the app: a greeting by his name, or a question about it.
  void welcome() {
    if (msgs.isNotEmpty) return;
    if (name.isEmpty) {
      _askedName = true;
      _add(AskMsg(false, 'السلام عليكم ورحمة الله وبركاته.\nأنا مساعد تبيان: أدلّك على ما في التطبيق وأزراره، وأجيبك من كتبه عن معاني الآيات والكلمات.\nبماذا أناديك؟', _now, own: true));
    } else {
      _add(AskMsg(false, 'السلام عليكم ورحمة الله يا $name.\nبماذا أعينك اليوم؟', _now, own: true));
    }
  }

  static final _nameSaid = RegExp(r'^(?:انا )?(?:اسمي هو|اسمي|نادني|سمني|ادعني)\s+(.{2,30})$');

  static const _notNames = {'بارك', 'فيك', 'فيكم', 'جزاك', 'جزاكم', 'خير', 'خيرا', 'شكرا', 'نعم', 'لا', 'طيب', 'تمام', 'ممتاز', 'من', 'الى', 'عن', 'اشرح', 'فسر', 'تفسير', 'معنى', 'معني', 'سوره', 'ايه', 'اذكار', 'دعاء', 'اريد', 'ابغى', 'ابي', 'لماذا', 'انت', 'امين', 'حسنا', 'حياك', 'رحمك', 'حفظك', 'وفقك', 'احسنت', 'بطيء', 'قران', 'القران', 'التطبيق', 'المصحف'};

  /// Whether a short word may be a name: words of prayer, thanks and asking are not («عبد الله» is one).
  static bool _isName(String t) {
    final w = normalizeAr(t).split(RegExp(r'\s+'));
    for (var i = 0; i < w.length; i++) {
      if (_notNames.contains(w[i])) return false;
      if (w[i] == 'الله' && (i == 0 || !const {'عبد', 'امه', 'عطا', 'نصر', 'سعد', 'فتح', 'خير', 'سيف', 'فضل', 'جار', 'هبه', 'عبيد', 'نعمه', 'رزق', 'ضيف'}.contains(w[i - 1]))) return false;
    }
    return true;
  }

  /// The name in what he wrote, when he is telling it («اسمي أحمد»، or a short answer to the question).
  String? _nameIn(String q) {
    final t = q.trim().replaceAll(RegExp(r'[.،!؟?]+$'), '').trim();
    final m = _nameSaid.firstMatch(normalizeAr(t));
    if (m != null) {
      // the name as he wrote it, not as it was folded for the search
      final words = t.split(RegExp(r'\s+'));
      final n = normalizeAr(m.group(1)!).split(' ').length;
      return words.sublist(words.length - n.clamp(1, words.length)).join(' ');
    }
    if (!_isName(t)) return null;
    if (_askedName && name.isEmpty && !q.contains('؟') && !q.contains('?') && t.split(RegExp(r'\s+')).length <= 3 && t.length <= 30) {
      const greet = ['السلام', 'سلام', 'مرحبا', 'اهلا', 'هلا', 'كيف', 'صباح', 'مساء', 'ما', 'ماذا', 'اين', 'هل', 'لماذا', 'متى', 'كم'];
      final first = normalizeAr(t).split(' ').first;
      if (!greet.contains(first)) return t;
    }
    return null;
  }

  /// The entries of the guide nearest to a question, best first.
  List<String> guideFor(String q, {int most = 2}) {
    final n = normalizeAr(q);
    final hits = <(int, String)>[];
    for (final e in kAskGuide) {
      var score = 0;
      for (final k in e.$1) {
        if (n.contains(normalizeAr(k))) score += k.length;
      }
      if (score > 0) hits.add((score, e.$2));
    }
    hits.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final h in hits.take(most)) h.$2];
  }

  /// The ayah a question names («البقرة 255»، «آية الكرسي»), if any.
  int? ayahIn(String q) {
    final n = normalizeAr(q);
    final data = QuranData.I;
    if (!data.loaded) return null;
    if (n.contains('ايه الكرسي') || n.contains('اية الكرسي')) return data.gOf(2, 255);
    final num = RegExp(r'(\d{1,3})').firstMatch(q.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m.group(0)!.codeUnitAt(0) - 0x660}'));
    if (num == null) return null;
    final a = int.parse(num.group(1)!);
    // the longest name first, so «آل عمران» is not taken for another
    final order = [for (var s = 1; s <= 114; s++) s]..sort((x, y) => kSurahNames[y - 1].length.compareTo(kSurahNames[x - 1].length));
    for (final s in order) {
      final name = normalizeAr(kSurahNames[s - 1]);
      if (name.length >= 3 && n.contains(name)) {
        if (a >= 1 && a <= data.surahCount[s]) return data.gOf(s, a);
        return null;
      }
    }
    return null;
  }

  static String _short(String t, int n) => t.length > n ? '${t.substring(0, n)}…' : t;

  /// What the book of the causes says in a surah asked about as a whole.
  String _surahCtx(String q) {
    final n = normalizeAr(q);
    final data = QuranData.I;
    if (!data.loaded || !n.contains('نزول')) return '';
    final order = [for (var s = 1; s <= 114; s++) s]..sort((x, y) => kSurahNames[y - 1].length.compareTo(kSurahNames[x - 1].length));
    for (final s in order) {
      if (!n.contains('سوره ${normalizeAr(kSurahNames[s - 1])}')) continue;
      final gs = [for (final g in data.asbab.keys) if (data.ayahs[g].s == s) g]..sort();
      if (gs.isEmpty) return 'ليس في «الصحيح المسند من أسباب النزول» للوادعي شيء في سورة ${surahName(s)}.';
      return 'من «الصحيح المسند من أسباب النزول» للوادعي في سورة ${surahName(s)}:\n${[for (final g in gs.take(6)) '[[$s:${data.ayahs[g].a}]] ${_short(data.asbab[g]!, 700)}'].join('\n')}';
    }
    return '';
  }

  /// What the app's own books say of an ayah, to go with the question: its words, and its tafsir from
  /// the tafsir he reads, shortened.
  Future<String> _ctx(int g, String q) async {
    final data = QuranData.I;
    final ay = data.ayahs[g];
    final b = StringBuffer('الآية [[${ay.s}:${ay.a}]] من سورة ${surahName(ay.s)}: «${g < data.clean.length ? data.clean[g] : ay.text}».');
    // the cause of its coming down, when the book has one for it
    final why = data.asbab[g];
    if (why != null) b.write('\nمن «الصحيح المسند من أسباب النزول» للوادعي: ${_short(why, 1500)}');
    // two tafsirs, his own first: what one passes over the other may say
    final mine = AppSettings.I.tafsirId;
    final n = normalizeAr(q);
    final named = _named(n);
    // the book he named, alone; another when he asked for another; else his own and the two short ones
    final other = n.startsWith('نعم') || n.contains('تفسير اخر') || n.contains('كتاب اخر');
    final ids = named.isNotEmpty ? named.take(2).toList() : (other ? ['ibnkathir', 'saadi'] : {mine, 'muyassar', 'saadi'}.take(3).toList());
    final room = named.length == 1 ? 3600 : 1500;
    final got = await Future.wait([
      for (final id in ids) TafsirService.I.get(id, g).timeout(const Duration(seconds: 7)).then((t) => t.trim()).catchError((_) => ''),
    ]);
    for (var i = 0; i < ids.length; i++) {
      if (got[i].isNotEmpty) b.write('\nمن «${TafsirService.I.byId(ids[i]).name}»: ${_short(got[i], room)}');
    }
    return b.toString();
  }

  /// An answer (or a word on why it did not come) set in its own talk. If he is not looking at that talk
  /// it is marked as not seen, and he is told: inside the app by a small pane at the top, outside it by
  /// the phone's own alert, which does not say what the answer is.
  void _came(AskTalk t, AskMsg m) {
    t.msgs.add(m);
    t.at = m.at;
    final sees = identical(t, _cur) && _here && looking.any((f) => f());
    if (!sees) t.fresh = true;
    // before his eyes it is written, not set down whole at once
    t.writing = sees ? m : null;
    _save();
    notifyListeners();
    if (!sees) _drain(t);
    if (sees || !talks.contains(t)) return;
    if (_here) {
      onAway?.call(t, m.text);
    } else if (!m.own) {
      Notify.answered(t.id);
    }
  }

  Future<void> _resend(AskTalk t, String q, int? g) async {
    final open = _cur;
    if (!talks.contains(t)) return;
    _cur = t;
    final f = send(q, g: g, again: true);
    // the talk he has open stays his: the question has already taken its place in its own
    await Future<void>.delayed(Duration.zero);
    if (!identical(open, t)) {
      _cur = open;
      notifyListeners();
    }
    await f;
  }

  /// Waits until the app is in front again.
  Future<void> _back() async {
    while (!_here) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  /// The iPhone puts an app to sleep as soon as it is left: it is asked for the half minute it grants,
  /// so an answer on its way arrives.
  static void _hold(bool on) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    const MethodChannel('tibyan/mosques').invokeMethod(on ? 'hold' : 'release').catchError((_) => null);
  }

  /// A greeting is answered only when there was one.
  static String _clean(String q, String a) {
    if (normalizeAr(q).contains('سلام')) return a;
    final t = a.replaceFirst(RegExp(r'^\s*(?:و?عليكم السلام)(?:\s+ورحمة الله)?(?:\s+(?:تعالى\s+)?وبركاته)?\s*[.،,!:]*\s*'), '').trim();
    return t.isEmpty ? a : t;
  }

  /// The ayah the talk is on, for a question that goes on from it («نعم»، «ومن تفسير الطبري؟»).
  int? _same(AskTalk t, String q) {
    final n = normalizeAr(q);
    final said = [for (final m in t.msgs) if (!m.mine) m];
    if (!((n.startsWith('نعم') && said.isNotEmpty && said.last.text.contains('هل تريد تفسيرها')) || _named(n).isNotEmpty || n.contains('هذه الايه') || n.contains('كلماتها') || n.contains('سبب نزولها') || n.contains('تفسير اخر') || n.contains('كتاب اخر'))) return null;
    for (final m in t.msgs.reversed) {
      if (m.g >= 0) return m.g;
      if (!m.mine && !m.own) {
        final x = RegExp(r'\[\[(\d{1,3}):(\d{1,3})\]\]').firstMatch(m.text);
        if (x == null) continue;
        final s = int.parse(x.group(1)!), a = int.parse(x.group(2)!);
        if (s >= 1 && s <= 114 && a >= 1 && a <= QuranData.I.surahCount[s]) return QuranData.I.gOf(s, a);
      }
    }
    return null;
  }

  static const _books = {'ميسر': 'muyassar', 'سعدي': 'saadi', 'ابن كثير': 'ibnkathir', 'طبري': 'tabari', 'بغوي': 'baghawi', 'قرطبي': 'qurtubi', 'جلالين': 'jalalayn', 'وسيط': 'waseet'};

  /// The tafsirs a question names.
  static List<String> _named(String n) => [for (final e in _books.entries) if (n.contains(e.key)) e.value];

  static String _opens(String book) => '${tr('يفتح')} «${tr(book)}»';

  /// The books' own words on an ayah, when that is what he asks for; null for any other question.
  Future<String?> _fromBook(AskTalk t, int g, String q) async {
    final n = normalizeAr(q);
    final ay = QuranData.I.ayahs[g];
    final place = '[[${ay.s}:${ay.a}]]';
    final hi = t.msgs.where((m) => !m.mine && !m.own).isEmpty ? 'أهلًا بك.\n' : '';
    if (n.contains('نزول') || n.contains('نزلت')) {
      final why = QuranData.I.asbab[g];
      _step(t, tr('يبحث في أسباب النزول'));
      if (why == null) return '${hi}ليس في «الصحيح المسند من أسباب النزول» للوادعي سبب نزول للآية $place.\n\nهل تريد تفسيرها؟';
      return '${hi}سبب نزول الآية $place من «الصحيح المسند من أسباب النزول» للشيخ مقبل الوادعي:\n\n${_cutAt(why, 2600)}\n\nهل تريد تفسيرها؟';
    }
    final named = _named(n);
    final more = n.startsWith('نعم') || n.contains('تفسير اخر') || n.contains('كتاب اخر');
    final asks = named.isNotEmpty || more || ((n.contains('معن') || n.contains('تفسير') || n.contains('فسر') || n.contains('شرح')) && !n.contains('كلم') && !n.contains('غريب') && !n.contains('معاني'));
    if (!asks) return null;
    // what was already given of this ayah in the talk is not given again when he asks for another
    bool given(String id) => t.msgs.any((m) => !m.mine && m.text.contains('«${TafsirService.I.byId(id).name}»') && m.text.contains(place));
    const order = ['muyassar', 'saadi', 'ibnkathir', 'baghawi', 'tabari', 'qurtubi'];
    final ids = named.isNotEmpty ? named.take(1).toList() : (more ? [for (final id in order) if (!given(id)) id] : [AppSettings.I.tafsirId, 'muyassar', 'saadi']);
    for (final id in ids) {
      try {
        _step(t, _opens(TafsirService.I.byId(id).name));
        final x = (await TafsirService.I.get(id, g).timeout(const Duration(seconds: 14))).trim();
        if (x.isEmpty) continue;
        return '${hi}معنى الآية $place من «${TafsirService.I.byId(id).name}»:\n\n${_cutAt(x, 2600)}\n\nهل تريد تفسيرها من كتاب آخر، كابن كثير أو الطبري؟';
      } catch (_) {}
    }
    if (named.isNotEmpty) return '${hi}لم أستطع فتح «${TafsirService.I.byId(named.first).name}» الآن. تأكد من الإنترنت، أو اختر تفسيرًا آخر.';
    return null;
  }

  /// The answer to a question about a word, and the picture that goes under it (0: none); null where neither
  /// the book of the uncommon words nor the pictures know the word.
  Future<(String, int)?> _ofWord(AskTalk t, String q, int? at) async {
    await KalimaStore.I.load();
    final it = KalimaStore.I.find(q, g: at);
    final asked = KalimaStore.wordsAsked(q, plainly: it == null);
    if (asked == null) return null;
    _step(t, tr('يبحث عن معنى الكلمة'));
    await Gharib.I.load();
    final own = Gharib.I.short(asked, KalimaStore.near, g: at ?? it?.g);
    if (it == null && own == null) return null;
    final shown = it != null && KalimaStore.I.shown(it) ? it.id : 0;
    // the book's own ayah where it is the one asked from, or where there is no picture; else the picture's
    final g = it == null || (own != null && own.g == at) ? own!.g : it.g;
    final ay = QuranData.I.ayahs[g];
    final w = it != null && it.g == g ? it.words.replaceAll(RegExp(r'\s*[،,]\s*'), '، ').trim() : own!.word;
    final out = StringBuffer('كلمة «$w» في الآية [[${ay.s}:${ay.a}]]');
    if (own != null) out.write('\n\nمعناها من «${own.book}» لابن الهائم:\n${_cutAt(own.text, 700)}');
    var got = own != null;
    for (final id in {'muyassar', AppSettings.I.tafsirId}) {
      try {
        _step(t, _opens(TafsirService.I.byId(id).name));
        final x = (await TafsirService.I.get(id, g).timeout(const Duration(seconds: 4))).trim();
        if (x.isEmpty) continue;
        out.write('\n\nومعنى الآية من «${TafsirService.I.byId(id).name}»:\n${_cutAt(x, 1500)}');
        got = true;
        break;
      } catch (_) {}
    }
    if (!got) {
      if (shown == 0) return null;
      out.write('، وهذه صورتها من «كلمة في صورة».\n\nوالتفسير يحتاج إلى الإنترنت.');
    }
    return (out.toString(), shown);
  }

  /// What the books themselves answer, when the question asks it of them: the answer, the buttons under it, and whether
  /// it is the app's own word (nothing found) and not theirs. Null: the question is not asked of the books.
  Future<(String, String, bool)?> _ofBooks(AskTalk t, String q, int? at) async {
    final none = AskBooks.notHere(q);
    if (none != null) return ('كتب $none ليست في التطبيق، فلا أنقل عنه ما ليس بين يديّ.\nعندي من كتب أهل العلم ما كتبه ابن القيم، وكتب الحديث والتفسير.', 'library', true);
    final word = AskBooks.askedWord(q) ?? (at == null ? _loneWord(q) : null);
    if (word != null) {
      _step(t, tr('يفتح «مختار الصحاح»'));
      try {
        final e = await AskBooks.I.word(word).timeout(const Duration(seconds: 9));
        if (e != null) return ('«$word» في «مختار الصحاح» للرازي، مادة (${e.$1}):\n\n${_cutAt(e.$2, 1400, more: false)}', '', false);
        if (AskBooks.askedWord(q) != null) return ('لم أجد «$word» في «مختار الصحاح». جرّب الكلمة مفردة، أو أصلها.', '', true);
      } catch (_) {
        if (AskBooks.askedWord(q) != null) return ('المعجم يحتاج إلى الإنترنت. تأكد من الاتصال ثم أعد السؤال.', '', true);
      }
      return null;
    }
    final of = at == null ? AskBooks.askedOf(q) : null;
    if (of == null) return null;
    final (kind, what) = of;
    final name = kind == 'q' ? 'كتب ابن القيم' : 'كتب الحديث';
    if (AskBooks.termsOf(what).isEmpty) {
      return (kind == 'q' ? 'عن أي شيء تريد كلام ابن القيم؟ اكتب مثلًا: ماذا قال ابن القيم عن الصبر؟' : 'عن أي شيء تريد الحديث؟ اكتب مثلًا: حديث عن بر الوالدين.', '', true);
    }
    _step(t, tr(kind == 'q' ? 'يبحث في كتب ابن القيم' : 'يبحث في كتب الحديث'));
    try {
      final l = await AskBooks.I.find(what, kinds: kind).timeout(const Duration(seconds: 12));
      if (l.isEmpty) return ('لم أجد في $name التي في التطبيق كلامًا عن «$what» بهذا اللفظ. جرّب كلمة أخرى.', '', true);
      _step(t, tr('يرتّب ما وجده في الكتب'));
      return (
        'هذا مما في $name عن «$what»، بلفظه:\n\n${[for (final h in l) '${h.words}\n${kind == 'q' ? 'ابن القيم، ' : ''}${h.source}'].join('\n\n')}',
        [for (final h in l) h.act].join(','),
        false
      );
    } catch (_) {
      return ('البحث في $name يحتاج إلى الإنترنت. تأكد من الاتصال ثم أعد السؤال.', '', true);
    }
  }

  /// A word whose meaning is asked plainly and that the book of the Quran's words did not have: one word alone.
  static String? _loneWord(String q) {
    final l = KalimaStore.wordsAsked(q, plainly: true);
    return l != null && l.length == 1 && l.first.length > 2 ? l.first : null;
  }

  /// A long passage ends at the end of a sentence, and says there is more in the book.
  static String _cutAt(String t, int n, {bool more = true}) {
    if (t.length <= n) return t;
    var i = t.lastIndexOf(RegExp(r'[.؟!\n]'), n);
    if (i < n ~/ 2) i = t.lastIndexOf(' ', n);
    return '${t.substring(0, i + 1).trim()} …${more ? '\n(تتمّته في بطاقة الآية)' : ''}';
  }

  /// Sends a question. [g]: the ayah it was asked from («اسأل عن هذه الآية»).
  Future<void> send(String question, {int? g, bool again = false, bool deep = false, bool anew = false}) async {
    final q = question.trim();
    if (q.isEmpty || busy) return;
    await load();
    // the talk it was asked in: the answer comes to it even if he has gone to another by then
    final talk = _cur;
    // the developer teaching it: heard first, and by the app itself. His number is not written in the talk
    final teach = AskTeach.I, secret = teach.hidesNext;
    final before = [for (final m in talk.msgs) if (m.mine && m.g != -9) m.text];
    _add(AskMsg(true, secret ? '••••' : q, _now, g: g ?? -1));
    if (g == null && !deep) {
      if (teach.on) {
        talk.busy = true;
        talk.since = _now;
        notifyListeners();
      }
      final heard = await teach.hear(q, last: before.isEmpty ? '' : before.last);
      talk.busy = false;
      if (heard != null) {
        // a line of teaching is no question: «قل كذا» after it is still about the question before it
        if (talk.msgs.isNotEmpty && talk.msgs.last.mine) {
          final l = talk.msgs.last;
          talk.msgs[talk.msgs.length - 1] = AskMsg(true, l.text, l.at, g: -9);
          _save();
        }
        await _say(talk, heard);
        return;
      }
      // a question he taught the answer of: in his own words, at once, with no server and out of no count
      final known = teach.answer(q);
      if (known != null) {
        await _say(talk, known, own: false);
        return;
      }
    }
    // a greeting, thanks, who the assistant is, a plain fact of the mushaf, or where a thing is in the app:
    // answered by the app itself at once, with no server and out of no count
    if (g == null && !deep) {
      // a thing to do in the app, or to show of his own (his mistakes, what to go over, a setting, the support)
      wide = null;
      final done = AskDo.hear(q);
      if (done != null) {
        await _say(talk, done.$1, act: done.$2);
        return;
      }
      final hi = _greet(q) ?? _quick(q);
      if (hi != null) {
        // where a thing is in the app: the button under the answer goes there
        await _say(talk, hi, act: asksWay(q) ? AskDo.placeFor(q) : '');
        return;
      }
    }
    // his name, when he tells it: kept on the phone and answered at once
    final told = deep ? null : _nameIn(q);
    if (told != null && g == null) {
      setName(told);
      _askedName = false;
      await _say(talk, 'تشرّفت بك يا $name.\nاسألني عن أي شيء في التطبيق، أو عن معنى آية أو كلمة.');
      return;
    }
    // the question of his name was passed over for another: a later short word is not taken for a name
    _askedName = false;
    wide = null;
    final turn = ++talk.turn;
    bool gone() => talk.turn != turn;
    final t0 = _now;
    // what the phone has at hand comes in an instant: it is given a moment, so that he sees what was opened
    Future<void> moment() async {
      final left = 900 - (_now - t0);
      if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
    }

    talk.writing = null;
    talk.busy = true;
    talk.since = t0;
    talk.done.clear();
    talk.step = tr(deep ? 'يبحث عن جواب أوسع' : 'ينظر في السؤال');
    notifyListeners();
    _hold(true);
    final at = g ?? ayahIn(q) ?? _same(talk, q);
    // the meaning of an ayah, or the cause of its coming down, is given from the book itself, word for word:
    // no assistant writes it, so nothing is added to what the scholars said
    final book = at == null ? null : await _fromBook(talk, at, q);
    if (book != null) await moment();
    if (gone()) return;
    if (book != null) {
      talk.busy = false;
      _came(talk, AskMsg(false, book, _now));
      _hold(false);
      return;
    }
    // the meaning of a word: from the book of the uncommon words that is inside the app and the tafsir of its
    // ayah, word for word, with the word's picture under it where it has one. No assistant writes any of it,
    // and with no internet, or when the day's questions are over, the word is still answered.
    if (kKalimaOn && !deep) {
      final x = await _ofWord(talk, q, at);
      if (x != null) await moment();
      if (gone()) return;
      if (x != null) {
        talk.busy = false;
        _came(talk, AskMsg(false, x.$1, _now, k: x.$2));
        _hold(false);
        return;
      }
    }
    // asked of the books by name («ماذا قال ابن القيم عن الصبر؟»، «حديث عن بر الوالدين»، «معنى كلمة في اللغة»): their
    // own words, with the book and the page, and no assistant
    if (!deep) {
      final x = await _ofBooks(talk, q, at);
      if (gone()) return;
      if (x != null) {
        await moment();
        if (gone()) return;
        talk.busy = false;
        _came(talk, AskMsg(false, x.$1, _now, act: x.$2, own: x.$3));
        _hold(false);
        return;
      }
    }
    // asked before on this phone: the answer that was kept, at once
    await AskKept.I.load();
    final kept = deep || again || anew ? null : AskKept.keyOf(q, at);
    final had = kept == null ? null : AskKept.I.get(kept);
    if (had != null) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (gone()) return;
      talk.busy = false;
      _came(talk, AskMsg(false, had, _now, act: asksWay(q) ? AskDo.placeFor(q) : ''));
      _hold(false);
      return;
    }
    String? answer;
    var failed = '', seen = '';
    Timer? slow;
    try {
      _step(talk, tr(at == null ? 'يبحث في كتب التطبيق' : 'يقرأ الآية وتفسيرها'));
      var from = const <BookHit>[];
      if (at == null && !asksWay(q) && AskBooks.termsOf(q).length >= 2) {
        // what the library's books say of it goes with the question, so the answer is taken from them
        _step(talk, tr('يبحث في كتب المكتبة'));
        try {
          from = await AskBooks.I.find(q).timeout(const Duration(seconds: 4));
        } catch (_) {}
        if (gone()) return;
        if (from.isNotEmpty) _step(talk, tr('يرتّب ما وجده في الكتب'));
      }
      final ctx = [
        teach.about(q),
        at == null ? _surahCtx(q) : await _ctx(at, q),
        if (from.isNotEmpty) 'من كتب المكتبة (إن كان فيها الجواب فانقله بلفظه واذكر الكتاب والصفحة، وإن لم يكن فلا تذكرها):\n${[for (final h in from) '- ${h.who}، ${h.source}:\n${h.words}'].join('\n')}',
      ].where((x) => x.isNotEmpty).join('\n\n');
      final said = [for (final m in talk.msgs) if (!m.own && m.g != -9) m];
      final hist = said.length > 9 ? said.sublist(said.length - 9, said.length - 1) : said.sublist(0, said.length - 1);
      await AskKey.I.load();
      // his own key from Google: the question goes from the phone to Google itself, on his own share
      var mine = AskKey.I.on && ownShown && !(off && !Cloud.I.isDev);
      final token = mine ? null : await Cloud.I.user?.getIdToken();
      if (gone()) return;
      _step(talk, tr('يكتب الجواب'));
      slow = Timer(const Duration(seconds: 7), () {
        if (gone()) return;
        _step(talk, tr('ما زال يكتب الجواب'));
        slow = Timer(const Duration(seconds: 9), () {
          if (!gone()) _step(talk, tr('الجواب يتأخر قليلًا، والعمل جارٍ'));
        });
      });
      if (mine) {
        final r = await AskKey.I.ask(
            q: q, name: name, hist: [for (final m in hist) (m.mine, m.text)], guide: '$kAskRules\n\n${askGuideText()}', ctx: ctx);
        if (gone()) return;
        if (r.text != null) {
          answer = _clean(q, r.text!);
        } else if (r.failed == 'key') {
          // Google no longer takes his key: he is told, and the app's own questions are his again
          mine = false;
          _add(AskMsg(false, tr('مفتاحك لم يعد يعمل عند Google، فرجعتُ بك إلى أسئلة التطبيق. وتستطيع أن تضع مفتاحًا جديدًا متى شئت.'), _now, own: true));
        } else {
          failed = r.failed;
          seen = r.seen;
        }
      }
      final token2 = mine || answer != null || failed.isNotEmpty ? null : (token ?? await Cloud.I.user?.getIdToken());
      if (gone()) return;
      if (mine || answer != null || failed.isNotEmpty) {
        // asked with his own key: nothing is asked of the app's server
      } else if (token2 == null) {
        failed = 'auth';
      } else if (off && !Cloud.I.isDev) {
        failed = 'off';
      } else {
        Future<http.Response> put() => http
            .post(Uri.parse(_url),
                headers: {'content-type': 'application/json', 'authorization': 'Bearer $token2'},
                body: jsonEncode({
                  'q': q,
                  'name': name,
                  'hist': [for (final m in hist) {'r': m.mine ? 'u' : 'a', 'x': m.text}],
                  'guide': '$kAskRules\n\n${askGuideText()}',
                  if (ctx.isNotEmpty) 'ctx': ctx,
                }))
            .timeout(const Duration(seconds: 50));
        var r = await put();
        // the model behind the server was busy for a moment: asked twice more, a little later each time, before he is told
        for (final wait in const [2500, 6000]) {
          if (r.statusCode < 500 || gone()) break;
          _step(talk, tr('يعيد المحاولة'));
          await Future<void>.delayed(Duration(milliseconds: wait));
          if (gone()) break;
          r = await put();
        }

        Object? j;
        try {
          j = jsonDecode(utf8.decode(r.bodyBytes));
        } catch (_) {
          // the server answered, but not as the assistant does: its part is not set up there yet
          j = {'error': 'soon'};
        }
        if (j is Map && j['a'] is String && (j['a'] as String).trim().isNotEmpty) {
          answer = _clean(q, (j['a'] as String).trim());
          _left = (j['left'] as num?)?.toInt();
          _countOne();
        } else {
          // the server was reached and answered, with no answer in it: that is not his internet
          failed = j is Map ? '${j['error'] ?? 'empty'}' : 'empty';
          seen = 'http ${r.statusCode}';
          if (j is Map && j['cap'] is num) cap = (j['cap'] as num).toInt();
        }
      }
    } catch (e) {
      failed = 'net';
      seen = e.runtimeType.toString();
    } finally {
      slow?.cancel();
    }
    // he stopped it while it was on its way
    if (gone()) return;
    // cut off because he left the app while it was on its way: asked once more when he is back
    if (failed == 'net' && !again && !_here) {
      await _back();
      if (talk.msgs.isNotEmpty && talk.msgs.last.mine) talk.msgs.removeLast();
      talk.busy = false;
      _hold(false);
      await _resend(talk, q, g);
      return;
    }
    talk.busy = false;
    if (answer != null) {
      final key = deep ? null : AskKept.keyOf(q, at);
      if (key != null) AskKept.I.put(key, answer);
      _came(talk, AskMsg(false, answer, _now, act: asksWay(q) ? AskDo.placeFor(q) : ''));
      _hold(false);
      return;
    }
    _hold(false);
    // why no answer came is kept for the developer's page of faults: the cause alone, nothing he wrote
    // a phone with no way to the internet is no fault of the app's (its entry could not even be renewed)
    const offline = {'FirebaseAuthException', 'SocketException', 'ClientException', 'TimeoutException', 'HandshakeException', '_ClientSocketException'};
    if (!const {'auth', 'limit', 'off', 'soon', 'ownlimit', 'ownwait', 'region'}.contains(failed) && (failed != 'net' || (_here && !offline.contains(seen)))) {
      ErrLog.note('اسأل تبيان لم يُجب: $failed${seen.isEmpty ? '' : ' ($seen)'}', null);
    }
    // the assistant could not be reached: a plain word why, and what the app's own guide says
    final why = switch (failed) {
      'auth' => 'ادخل بحسابك ليجيبك المساعد الذكي.',
      'limit' => 'بلغتَ حدّ اليوم ($cap أسئلة). يتجدد غدًا إن شاء الله.',
      'off' => 'المساعد الذكي متوقف الآن.',
      // his own key: what Google gives it is spent, and the app's own questions are not drawn on
      'ownlimit' => 'انتهت حصة مفتاحك لهذا اليوم عند Google. تتجدد غدًا إن شاء الله.',
      'ownwait' => 'بلغ مفتاحك حدّه عند Google الآن. أعد السؤال بعد دقيقة، فإن بقي كذلك فقد انتهت حصة اليوم وتتجدد غدًا إن شاء الله.',
      'region' => 'Google لا تتيح حصتها المجانية في بلدك الآن، فلم يُجب مفتاحك.',
      'soon' => 'المساعد الذكي لم يُفعَّل بعد، وسيعمل قريبًا إن شاء الله. إلى ذلك الحين أدلّك من دليل التطبيق على ما فيه وأزراره.',
      // the server was reached, and the model behind it did not answer: not the reader's internet
      'empty' => 'لم أجد جوابًا لهذا. اسألني عن شيء في التطبيق، أو عن معنى آية أو كلمة.',
      // the phone itself could not finish the asking: no connection, or it took too long
      'net' => 'تعذّر الوصول إلى المساعد الذكي الآن. تأكد من الإنترنت ثم أعد المحاولة.',
      // the server was reached, and it or the model behind it did not answer: not the reader's internet
      _ => 'المساعد الذكي لم يُجب الآن، والعطل من خادمه لا من اتصالك. أعد المحاولة بعد قليل.',
    };
    final near = const {'limit', 'ownlimit', 'ownwait', 'region'}.contains(failed) ? const <String>[] : guideFor(q);
    _came(talk, AskMsg(false, near.isEmpty ? why : '$why\n\nومن دليل التطبيق:\n${near.map((e) => '- $e').join('\n')}', _now, own: true));
  }
}

/// How the assistant answers, sent with every question before the app's guide.
const String kAskRules = '''تعليمات الجواب (تُقدَّم على غيرها):
- لا تردّ السلام إلا إن سلّم القارئ في سؤاله هذا نفسه. وفي أول جواب في المحادثة ابدأ بـ«أهلًا بك» ثم الجواب مباشرة، ولا تكرّرها بعد ذلك.
- معنى الآية أو تفسيرها أو سبب نزولها أو غريبها: انقله من نصوص الكتب المرفقة مع السؤال وحدها، بلفظها أو باختصار لا يزيد عليها شيئًا، واذكر اسم الكتاب قبل ما تنقله منه.
- لا تفسّر من عندك، ولا تفتِ، ولا ترجّح، ولا تستنبط حكمًا أو فائدة ليست في النص المرفق. وإن لم يكن الجواب في النص المرفق فقل: «لم أجده فيما بين يديّ من كتب التطبيق»، وفي الأحكام أحِل إلى أهل العلم.
- بعد معنى الآية اختم بسؤال قصير واحد تعرض فيه المزيد، مثل: «هل تريد تفسيرها من كتاب آخر، كابن كثير أو الطبري؟» أو «هل تريد سبب نزولها؟» إن كان مرفقًا.
- لا تشرح طريقة استعمال التطبيق إلا إن سأل عنها.
- كن ودودًا واضح العبارة، قصير الجمل.''';
