import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../data/quran.dart' show normalizeAr;
import 'cloud.dart';
import 'settings.dart';

/// Something the developer taught «اسأل تبيان»: to [q], answer [a]. With no [q] it is a thing to know; with no [a] it is
/// a question offered to the readers.
class Taught {
  final String q, a;
  final int at;
  const Taught(this.q, this.a, this.at);
  Map<String, dynamic> toJson() => {'q': q, 'a': a, 'at': at};
  static Taught of(Map m) => Taught('${m['q'] ?? ''}', '${m['a'] ?? ''}', (m['at'] as num? ?? 0).toInt());
}

/// Teaching «اسأل تبيان» from inside the talk (asked 2027-01-01, 19:32): the developer says «أريد أن أكون مشرفًا», gives
/// his number, and then tells it «قل كذا» after an answer he would have otherwise, or «عندما يسألك أحد كذا قل كذا». What
/// he teaches is answered to everyone, in his own words, with no assistant writing it.
///
/// The key is his account, not the number: what is taught is written to the app's settings, which Firebase lets the
/// developer's verified account alone write. The number is a second door on his own phone: he chooses it there, and only
/// its print is kept; it is never shown in the talk, kept in it, or sent anywhere.
class AskTeach {
  AskTeach._();
  static final AskTeach I = AskTeach._();

  static const int kMost = 150, kLongQ = 200, kLongA = 900;

  /// What was taught, as the app's settings hold it for everyone.
  List<Taught> list = const [];
  void take(Object? raw) => list = [for (final m in (raw as List? ?? const [])) if (m is Map) Taught.of(m)];

  /// The place of teaching is open (until he goes out of it, or the app is closed).
  bool on = false;

  /// What is waited for: 1 his number, 2 a number he chooses for the first time, 3 his yes to what he taught, 4 his yes
  /// to forgetting one.
  int _wait = 0;
  Taught? _new;
  int _gone = -1;
  int _wrong = 0;
  DateTime? _shut;

  /// The next line is his number: it is not to be written in the talk.
  bool get hidesNext => _wait == 1 || _wait == 2;

  /// For the tests on the computer only.
  @visibleForTesting
  bool? testDev;
  @visibleForTesting
  Future<void> Function(List<Taught>)? testPut;
  bool get _dev => testDev ?? Cloud.I.isDev;

  void leave() {
    on = false;
    _wait = 0;
    _new = null;
  }

  static String _flat(String s) => normalizeAr(s.replaceAll(RegExp(r'[.،,!؟?~:؛«»"()\-]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();

  String _print(String pin) => sha256.convert(utf8.encode('${Cloud.I.user?.uid ?? ''}|tibyan|$pin')).toString();

  static final _enter = RegExp(r'(اريد|ابي|ابغي|ابغى|خلني|خذني|اجعلني|ادخلني|دخلني|ادخل).{0,24}(مشرف|الي النظام|الى النظام|وضع التعليم|اعلمك|ان اعلمك)|^(وضع التعليم|وضع المشرف|انا المشرف)$');
  static final _yes = RegExp(r'^(نعم|ايوه|ايوا|اي نعم|احفظ|احفظه|احفظها|تمام|موافق|صح|يلا)( .{0,9})?$');
  static final _no = RegExp(r'^(لا|لا لا|الغ|الغه|الغاء|لا تحفظ|اترك|اتركه)$');

  static const _when = r'(?:عندما|حينما|حين|إذا|اذا|لما|لمّا|متى)';
  static const _asked = r'(?:يسألك|يسالك|سألك|سالك|يسألونك|سألوك|سُئلت|سئلت|يسأل|يقول لك|يقولون لك|قال لك|قالوا لك|يقول|قال|يُقال لك|يقال لك|قيل لك|كتب لك|يكتب لك)';
  static final _rule = RegExp('^$_when\\s+$_asked(?:\\s+(?:أحد|احد|أحدهم|احدهم|الناس|القارئ|شخص|واحد))?(?:\\s+عن)?\\s*[:：]?\\s*(.+?)(?:\\s*[،,]\\s*|\\s+)(?:فقل له|قل له|فقل|قل|فأجبه|أجبه|فأجب|أجب)(?:\\s*[:：]\\s*|\\s+)(.+)\$', dotAll: true);
  static final _say = RegExp(r'^(?:لا[،,]?\s+)?(?:قل له|قل|الجواب الصحيح|الجواب هو|الجواب)(?:\s*[:：]\s*|\s+)(.+)$', dotAll: true);
  static final _know = RegExp(r'^(?:تعلّم|تعلم|اعلم)(?:\s+(?:أن|ان))?(?:\s*[:：]\s*|\s+)(.+)$', dotAll: true);
  static final _offer = RegExp(r'^(?:اقترح على الناس|اقترح عليهم|اقترح)(?:\s*[:：]\s*|\s+)(.+)$', dotAll: true);

  static String _bare(String s) => s.trim().replaceAll(RegExp(r'^[«"]+|[»"]+$'), '').trim();

  /// Hears a line of the talk. Null: it is not for the teaching, and goes on as any question. [last]: the question asked
  /// before it, which «قل كذا» is about.
  Future<String?> hear(String line, {String last = ''}) async {
    final n = _flat(line);
    if (_wait == 1 || _wait == 2) return _number(line);
    if (!on) {
      if (!_enter.hasMatch(n) || n.split(' ').length > 16 || n.contains('مقرا')) return null;
      // not the developer: a plain word, and nothing of how it is entered
      if (!_dev) return 'تعليم «اسأل تبيان» لصاحب التطبيق وحده. وإن كان عندك تصويب أو اقتراح فأرسله من «الرسائل»، ويصل إليه.';
      final shut = _shut;
      if (shut != null && DateTime.now().isBefore(shut)) return 'أُدخل رمز خطأ أكثر من مرة. أعد المحاولة بعد دقائق.';
      if (AppSettings.I.textOf('teachPin').isEmpty) {
        _wait = 2;
        return 'أهلًا بك. هذه أول مرة: اختر رمزًا من 4 أرقام فأكثر وأرسله. لا يظهر في المحادثة، ويبقى في هذا الهاتف وحده. واحفظه عندك.';
      }
      _wait = 1;
      return 'أرسل الرمز.';
    }
    if (!_dev) {
      leave();
      return null;
    }
    if (_wait == 3) {
      final t = _new;
      _wait = 0;
      _new = null;
      if (t != null && _yes.hasMatch(n)) return _keep(t);
      if (_no.hasMatch(n)) return 'لم أحفظه.';
      // anything else: the thing waiting is let go, and the line is heard as it is
    }
    if (_wait == 4) {
      final i = _gone;
      _wait = 0;
      _gone = -1;
      if (_yes.hasMatch(n) && i >= 0 && i < list.length) {
        final was = list[i];
        return await _put([...list]..removeAt(i)) ? 'نسيتُه عند الجميع: «${_cut(was.q.isEmpty ? was.a : was.q, 80)}».' : _failed;
      }
      if (_no.hasMatch(n)) return 'بقي كما هو.';
    }
    if (RegExp(r'^(خروج|اخرج|انتهيت|انتهينا|اغلق التعليم|خلاص خروج)$').hasMatch(n)) {
      leave();
      return 'خرجتَ من وضع التعليم. ما علّمتني إياه باقٍ عند الجميع.';
    }
    if (RegExp(r'^(ماذا تعلمت|ما الذي تعلمته|ايش تعلمت|وش تعلمت|ما تعلمت|اعرض ما تعلمت)$').hasMatch(n)) {
      if (list.isEmpty) return 'لم تعلّمني شيئًا بعد.';
      return 'تعلّمتُ منك ${list.length}:\n${[for (final (i, t) in list.indexed) '${i + 1}. ${t.q.isEmpty ? _cut(t.a, 110) : t.a.isEmpty ? 'أقترح على الناس: ${_cut(t.q, 90)}' : '«${_cut(t.q, 60)}»: ${_cut(t.a, 70)}'}'].join('\n')}\n\nلحذف واحد قل: احذف 3.';
    }
    final del = RegExp(r'^(?:احذف|امسح|انس)\s+(?:رقم\s+)?(\d{1,3})$').firstMatch(n.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}'));
    if (del != null) {
      final i = int.parse(del[1]!) - 1;
      if (i < 0 || i >= list.length) return 'ليس عندي رقم ${del[1]}. قل: ماذا تعلمت؟';
      _gone = i;
      _wait = 4;
      return 'أنسى هذا عند الجميع؟\n«${_cut(list[i].q.isEmpty ? list[i].a : list[i].q, 160)}»\n\nقل: نعم، أو: لا.';
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    Taught? t;
    final said = line.trim();
    final r = _rule.firstMatch(said), s = _say.firstMatch(said), o = _offer.firstMatch(said), k = _know.firstMatch(said);
    if (r != null) {
      t = Taught(_bare(r[1]!), _bare(r[2]!), now);
    } else if (s != null) {
      if (last.trim().isEmpty) return 'على أي سؤال؟ اسألني السؤال أولًا ثم قل: «قل كذا»، أو قل: «عندما يسألك أحد كذا قل كذا».';
      t = Taught(last.trim(), _bare(s[1]!), now);
    } else if (o != null) {
      t = Taught(_bare(o[1]!), '', now);
    } else if (k != null && k[1]!.trim().split(' ').length >= 3) {
      t = Taught('', _bare(k[1]!), now);
    }
    // any other line is a question: he asks, sees the answer, and corrects it
    if (t == null) return null;
    if (t.q.length > kLongQ || t.a.length > kLongA) return 'هذا طويل عليّ. اجعل السؤال أقل من $kLongQ حرف والجواب أقل من $kLongA.';
    _new = t;
    _wait = 3;
    final was = t.q.isEmpty || t.a.isEmpty ? -1 : _same(t.q);
    return '${t.a.isEmpty ? 'أقترح على الناس هذا السؤال:\n«${t.q}»' : t.q.isEmpty ? 'أعرف هذا وأجيب به حين يُسأل عنه:\n«${t.a}»' : 'إذا سُئلتُ:\n«${t.q}»\nأجيب:\n«${t.a}»'}'
        '${was >= 0 ? '\n\nويأخذ مكان جوابك السابق على هذا السؤال.' : ''}\n\nيراه كل الناس. أحفظه؟ قل: نعم، أو: لا.';
  }

  static const _failed = 'تعذّر الحفظ الآن. تأكد من الإنترنت ثم أعده.';

  Future<String> _number(String line) async {
    final pin = line.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAll(RegExp(r'\D'), '');
    final first = _wait == 2;
    _wait = 0;
    if (!_dev) return 'لم يُفتح.';
    if (first) {
      if (pin.length < 4) return 'الرمز 4 أرقام فأكثر. قل مرة أخرى: أريد أن أكون مشرفًا.';
      AppSettings.I.setText('teachPin', _print(pin));
    } else if (_print(pin) != AppSettings.I.textOf('teachPin')) {
      if (++_wrong >= 4) {
        _wrong = 0;
        _shut = DateTime.now().add(const Duration(minutes: 10));
      }
      return 'الرمز غير صحيح.';
    }
    _wrong = 0;
    on = true;
    return 'أهلًا بك أيها المشرف. فُتح وضع التعليم.\n'
        '- اسألني أي سؤال، فإن أردتَ جوابًا غيره فقل: «قل كذا».\n'
        '- أو: «عندما يسألك أحد كذا قل كذا».\n'
        '- أو: «تعلّم أن كذا»، و«اقترح على الناس: كذا؟».\n'
        '- «ماذا تعلمت؟» يعرض ما عندي، و«احذف 2» يُنسيني واحدًا، و«خروج» للخروج.\n'
        'ما تعلّمني إياه أجيب به الجميع بلفظك.';
  }

  static String _cut(String t, int n) => t.length > n ? '${t.substring(0, n)}…' : t;

  Future<String> _keep(Taught t) async {
    final l = [...list];
    final was = t.q.isEmpty || t.a.isEmpty ? -1 : _same(t.q);
    if (was >= 0) {
      l[was] = t;
    } else {
      if (l.length >= kMost) return 'امتلأ ما أحفظه ($kMost). احذف شيئًا أولًا: قل «ماذا تعلمت؟».';
      l.add(t);
    }
    return await _put(l) ? 'حفظتُه، وأجيب به الجميع من الآن.' : _failed;
  }

  Future<bool> _put(List<Taught> l) async {
    try {
      final f = testPut;
      if (f != null) {
        await f(l);
      } else {
        await FirebaseFirestore.instance.collection('config').doc('ask').set({'teach': [for (final t in l) t.toJson()]}, SetOptions(merge: true)).timeout(const Duration(seconds: 20));
      }
      list = l;
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------- what was taught, when a reader asks ----------------
  static const _light = {'ما', 'ماذا', 'هل', 'من', 'عن', 'في', 'هو', 'هي', 'يا', 'لي', 'على', 'علي', 'الي', 'الى', 'كيف', 'هذا', 'هذه', 'ان', 'انا', 'لو', 'سمحت', 'فضلك', 'تبيان', 'اريد', 'معني', 'معنى'};

  static Set<String> _words(String s, {bool all = false}) {
    final w = _flat(s).split(' ').where((x) => x.isNotEmpty);
    return {
      for (final x in w)
        if (all || !_light.contains(x)) x.length > 4 && x.startsWith('ال') ? x.substring(2) : x
    };
  }

  /// How near two questions are: 1 the same words, 0 nothing in common.
  static double _near(String a, String b) {
    final x = _words(a), y = _words(b);
    if (x.isEmpty || y.isEmpty) return _flat(a) == _flat(b) ? 1 : 0;
    return x.intersection(y).length / (x.length > y.length ? x.length : y.length);
  }

  int _same(String q) {
    for (final (i, t) in list.indexed) {
      if (t.q.isNotEmpty && t.a.isNotEmpty && _words(t.q, all: true).difference(_words(q, all: true)).isEmpty && _words(q, all: true).difference(_words(t.q, all: true)).isEmpty) return i;
    }
    return -1;
  }

  /// The answer he taught for this very question, in his words; null when none was taught. Only the same question
  /// counts, however its words are ordered or joined: one near it is not answered with an answer that is not its own.
  String? answer(String q) {
    final i = _same(q);
    return i < 0 ? null : list[i].a;
  }

  /// What he taught that touches the question, to go with it to the assistant.
  String about(String q) {
    final hits = <(double, Taught)>[];
    final w = _words(q);
    for (final t in list) {
      if (t.a.isEmpty) continue;
      final s = t.q.isEmpty ? (w.isEmpty ? 0.0 : w.intersection(_words(t.a)).length / w.length) : _near(t.q, q);
      if (s >= 0.5) hits.add((s, t));
    }
    if (hits.isEmpty) return '';
    hits.sort((a, b) => b.$1.compareTo(a.$1));
    return 'مما علّمه المشرف (يُقدَّم على غيره إن كان السؤال عنه، وبلفظه):\n${[for (final h in hits.take(3)) h.$2.q.isEmpty ? '- ${h.$2.a}' : '- سؤال: ${h.$2.q}\n  جوابه: ${h.$2.a}'].join('\n')}';
  }

  /// The questions he asked to be offered to the readers.
  List<String> get offered => [for (final t in list) if (t.a.isEmpty && t.q.isNotEmpty) t.q];
}
