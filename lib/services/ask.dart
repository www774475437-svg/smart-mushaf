import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import 'ask_guide.dart';
import 'cloud.dart';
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
  const AskMsg(this.mine, this.text, this.at, {this.own = false, this.vote = 0, this.pic = ''});
  Map<String, dynamic> toJson() => {'m': mine, 'x': text, 'at': at, if (own) 'o': true, if (vote != 0) 'v': vote, if (pic.isNotEmpty) 'p': pic};
  static AskMsg of(Map m) => AskMsg(m['m'] == true, '${m['x'] ?? ''}', (m['at'] as num? ?? 0).toInt(),
      own: m['o'] == true, vote: (m['v'] as num? ?? 0).toInt().clamp(-1, 1), pic: '${m['p'] ?? ''}');
}

/// One talk with the assistant, kept on the phone with the others: «محادثاتي».
class AskTalk {
  final String id;
  int at;
  final List<AskMsg> msgs;

  /// Kept at the head of his talks, and the name he gave it (else its first question names it).
  bool pin;
  String name;
  AskTalk(this.id, this.at, [List<AskMsg>? m, this.pin = false, this.name = '']) : msgs = m ?? [];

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
        if (name.trim().isNotEmpty) 'n': name.trim(),
        'm': [for (final m in (msgs.length > 80 ? msgs.sublist(msgs.length - 80) : msgs)) m.toJson()],
      };
  static AskTalk of(Map j) => AskTalk('${j['id']}', (j['at'] as num? ?? 0).toInt(), [for (final m in (j['m'] as List? ?? const [])) AskMsg.of(m as Map)], j['p'] == true, '${j['n'] ?? ''}');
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
  bool busy = false;

  /// From the developer's box: stopped for everyone, hidden from «تصفح», and the day's questions.
  bool off = false, hide = false;
  int cap = 10;

  /// What remains of today's questions, once the server has said.
  int? left;

  SharedPreferences? _p;
  bool _askedName = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _conf;

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    name = p.getString('askName') ?? '';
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
        cap = (m['cap'] as num?)?.toInt() ?? 10;
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<void> setConf({bool? off, bool? hide, int? cap}) =>
      FirebaseFirestore.instance.collection('config').doc('ask').set({if (off != null) 'off': off, if (hide != null) 'hide': hide, if (cap != null) 'cap': cap}, SetOptions(merge: true));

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
    if (busy) return;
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
    if (busy || id == _cur.id) return;
    AskTalk? to;
    for (final t in talks) {
      if (t.id == id) to = t;
    }
    if (to == null) return;
    if (_cur.empty) talks.remove(_cur);
    _cur = to;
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
    return shotFor(msgs[i].text);
  }

  /// Shows that picture in the talk, by the app itself: no assistant is asked, and nothing is counted.
  void showMe() {
    final s = shotNow;
    if (s == null) return;
    _add(AskMsg(false, 'هذه صفحة «${s.$2}» كما هي في التطبيق. اضغط الصورة لتكبيرها.', _now, own: true, pic: s.$1));
  }

  /// His word on an answer (liked, or not); the same word again takes it back.
  void vote(AskMsg m, int v) {
    final i = msgs.indexOf(m);
    if (i < 0) return;
    msgs[i] = AskMsg(m.mine, m.text, m.at, own: m.own, vote: m.vote == v ? 0 : v, pic: m.pic);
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
    final q = msgs[i].text;
    msgs.removeRange(i, msgs.length);
    await send(q);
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
    if (busy) return;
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

  /// What the app's own books say of an ayah, to go with the question: its words, and its tafsir from
  /// the tafsir he reads, shortened.
  Future<String> _ctx(int g) async {
    final data = QuranData.I;
    final ay = data.ayahs[g];
    final b = StringBuffer('الآية [[${ay.s}:${ay.a}]] من سورة ${surahName(ay.s)}: «${g < data.clean.length ? data.clean[g] : ay.text}».');
    try {
      final id = AppSettings.I.tafsirId;
      final t = await TafsirService.I.get(id, g).timeout(const Duration(seconds: 8));
      if (t.trim().isNotEmpty) {
        final cut = t.length > 1800 ? '${t.substring(0, 1800)}…' : t;
        b.write('\nمن «${TafsirService.I.byId(id).name}»: $cut');
      }
    } catch (_) {}
    return b.toString();
  }

  /// Sends a question. [g]: the ayah it was asked from («اسأل عن هذه الآية»).
  Future<void> send(String question, {int? g}) async {
    final q = question.trim();
    if (q.isEmpty || busy) return;
    await load();
    _add(AskMsg(true, q, _now));
    // his name, when he tells it: kept on the phone and answered at once
    final told = _nameIn(q);
    if (told != null && g == null) {
      setName(told);
      _askedName = false;
      _add(AskMsg(false, 'تشرّفت بك يا $name.\nاسألني عن أي شيء في التطبيق، أو عن معنى آية أو كلمة.', _now, own: true));
      return;
    }
    final hi = g == null ? _greet(q) : null;
    if (hi != null) {
      _add(AskMsg(false, hi, _now, own: true));
      return;
    }
    busy = true;
    notifyListeners();
    String? answer;
    var failed = '';
    try {
      final at = g ?? ayahIn(q);
      final ctx = at == null ? '' : await _ctx(at);
      final talk = [for (final m in msgs) if (!m.own) m];
      final hist = talk.length > 9 ? talk.sublist(talk.length - 9, talk.length - 1) : talk.sublist(0, talk.length - 1);
      final token = await Cloud.I.user?.getIdToken();
      if (token == null) {
        failed = 'auth';
      } else if (off && !Cloud.I.isDev) {
        failed = 'off';
      } else {
        final r = await http
            .post(Uri.parse(_url),
                headers: {'content-type': 'application/json', 'authorization': 'Bearer $token'},
                body: jsonEncode({
                  'q': q,
                  'name': name,
                  'hist': [for (final m in hist) {'r': m.mine ? 'u' : 'a', 'x': m.text}],
                  'guide': askGuideText(),
                  if (ctx.isNotEmpty) 'ctx': ctx,
                }))
            .timeout(const Duration(seconds: 50));
        Object? j;
        try {
          j = jsonDecode(utf8.decode(r.bodyBytes));
        } catch (_) {
          // the server answered, but not as the assistant does: its part is not set up there yet
          j = {'error': 'soon'};
        }
        if (j is Map && j['a'] is String && (j['a'] as String).trim().isNotEmpty) {
          answer = (j['a'] as String).trim();
          left = (j['left'] as num?)?.toInt();
        } else {
          failed = j is Map ? '${j['error'] ?? 'net'}' : 'net';
          if (j is Map && j['cap'] is num) cap = (j['cap'] as num).toInt();
        }
      }
    } catch (_) {
      failed = 'net';
    }
    busy = false;
    if (answer != null) {
      _add(AskMsg(false, answer, _now));
      return;
    }
    // the assistant could not be reached: a plain word why, and what the app's own guide says
    final why = switch (failed) {
      'auth' => 'ادخل بحسابك من «المزيد» ليجيبك المساعد الذكي.',
      'limit' => 'بلغتَ حدّ اليوم ($cap أسئلة). يتجدد غدًا إن شاء الله.',
      'off' => 'المساعد الذكي متوقف الآن.',
      'soon' => 'المساعد الذكي لم يُفعَّل بعد، وسيعمل قريبًا إن شاء الله. إلى ذلك الحين أدلّك من دليل التطبيق على ما فيه وأزراره.',
      // the server was reached, and the model behind it did not answer: not the reader's internet
      'ai' => 'المساعد الذكي لم يُجب الآن، والعطل من خادمه لا من اتصالك. أعد المحاولة بعد قليل.',
      _ => 'تعذّر الوصول إلى المساعد الذكي الآن. تأكد من الإنترنت ثم أعد المحاولة.',
    };
    final near = failed == 'limit' ? const <String>[] : guideFor(q);
    _add(AskMsg(false, near.isEmpty ? why : '$why\n\nومن دليل التطبيق:\n${near.map((e) => '- $e').join('\n')}', _now, own: true));
  }
}
