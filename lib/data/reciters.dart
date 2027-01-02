import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/lang_pack.dart';
import 'reciter_quality.dart';
import 'reciter_surahs.dart';

String pad3(int n) => n.toString().padLeft(3, '0');

/// «المختصر الصوتي»: the recorded tafsir (each ayah is recited, then explained).
/// It behaves like a recitation that has ayah timings, so every ayah can be played by itself.
const String kMukhtasarId = 'tf:mukhtasar';

enum RecKind { ayah, surah, timed }

class Reciter {
  final String id, name, sub;
  final RecKind kind;
  final String base;
  final List<int>? surahs;
  final bool custom;

  /// MP3Quran read id (for whole-surah recitations that come with ayah timings).
  final int? readId;
  const Reciter(this.id, this.name, this.kind, this.base,
      {this.sub = '', this.surahs, this.custom = false, this.readId});
  bool get timed => kind == RecKind.timed;

  String ayahUrl(int s, int a) => '$base${pad3(s)}${pad3(a)}.mp3';
  String surahUrl(int s) => id == kMukhtasarId
      ? '${base}ar-${pad3(s)}-mokhtasar-fe-tafceer.mp3'
      : '${Reciters.I.strongIds.contains(id) ? strongCopy?.$1 ?? base : base}${pad3(s)}.mp3';

  /// Its number in MP3Quran's lists (tm: the timed ones, mq: the whole list; the same numbers in both).
  int? get readNo => id.startsWith('tm:') || id.startsWith('mq:') ? int.tryParse(id.substring(3)) : null;

  /// The same recording in a cleaner copy, and its quality; null for nearly all.
  (String, int)? get strongCopy => kStrongCopies[readNo];

  /// The quality of its own files (thousands of bits for a second), where it was measured or is written in their name.
  int? get kbps {
    final k = kReadKbps[readNo];
    if (k != null) return k;
    final m = RegExp(r'_(\d{2,3})kbps').firstMatch(base);
    return m == null ? null : int.parse(m[1]!);
  }

  /// Some reciters have not recorded the whole Quran. What MP3Quran's own list says now comes first
  /// ([Reciters.all]); before it has come, what the app holds.
  bool hasSurah(int s) {
    final l = surahs ?? (readId == null || !timed ? null : Reciters.I.listOf(readId!) ?? kPartSurahs[readId]);
    return l == null || l.contains(s);
  }
  bool get perAyah => kind == RecKind.ayah;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sub': sub,
        'kind': kind.index,
        'base': base,
        'surahs': surahs,
        'custom': custom,
        'readId': readId,
      };

  static Reciter fromJson(Map<String, dynamic> m) => Reciter(
        m['id'] as String,
        m['name'] as String,
        RecKind.values[(m['kind'] as int? ?? 0).clamp(0, 2)],
        m['base'] as String,
        sub: (m['sub'] as String?) ?? '',
        surahs: (m['surahs'] as List?)?.map((e) => (e as num).toInt()).toList(),
        custom: (m['custom'] as bool?) ?? false,
        readId: (m['readId'] as num?)?.toInt(),
      );
}

/// The recitation the app starts with: ماهر المعيقلي, the continuous one he chose.
const String kDefaultReciter = 'tm:133';

/// The recitations offered in the guided way of memorizing, عبد الباسط first. They are kept inside
/// the app so the page works before the list of reciters arrives.
const List<Reciter> kHifzReciters = [
  Reciter('tm:53', 'عبدالباسط عبدالصمد', RecKind.timed, 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/', sub: 'مرتل', readId: 53),
  Reciter('tm:118', 'محمود خليل الحصري', RecKind.timed, 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/', sub: 'مرتل', readId: 118),
  Reciter('tm:112', 'محمد صديق المنشاوي', RecKind.timed, 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/', sub: 'مرتل', readId: 112),
  Reciter('ea:Ayman_Sowaid_64kbps', 'أيمن سويد', RecKind.ayah, 'https://everyayah.com/data/Ayman_Sowaid_64kbps/', sub: 'المصحف المعلِّم'),
  Reciter('tm:133', 'ماهر المعيقلي', RecKind.timed, 'https://cdn.mp3quran.net/audio/maher-muaiqly/r3/', sub: 'مجود', readId: 133),
];

/// The reciters shown first, in his order: the words of the name, and whether the mujawwad one is meant.
const List<(List<String>, bool)> kFrontReciters = [
  (['فارس', 'عباد'], false),
  (['ياسر', 'الدوسري'], false),
  (['محمد', 'أيوب'], false),
  (['الحذيفي'], false),
  (['علي', 'جابر'], false),
  (['عبدالعزيز', 'الزهراني'], false),
  (['عبدالله', 'المطرود'], false),
  (['عبدالله', 'خياط'], false),
  (['عبدالباسط', 'عبدالصمد'], true),
  (['عبدالعزيز', 'الأحمد'], false),
  (['صلاح', 'بو', 'خاطر'], false),
];

const List<List<String>> _everyAyah = [
  ['Maher_AlMuaiqly_64kbps', 'ماهر المعيقلي'],
  ['Alafasy_128kbps', 'مشاري راشد العفاسي'],
  ['Abdurrahmaan_As-Sudais_192kbps', 'عبد الرحمن السديس'],
  ['Saood_ash-Shuraym_128kbps', 'سعود الشريم'],
  ['Yasser_Ad-Dussary_128kbps', 'ياسر الدوسري'],
  ['Fares_Abbad_64kbps', 'فارس عباد'],
  ['Nasser_Alqatami_128kbps', 'ناصر القطامي'],
  ['Abdullaah_3awwaad_Al-Juhaynee_128kbps', 'عبد الله الجهني'],
  ['Khaalid_Abdullaah_al-Qahtaanee_192kbps', 'خالد القحطاني'],
  ['Abdul_Basit_Murattal_192kbps', 'عبد الباسط عبد الصمد (مرتل)'],
  ['Abdul_Basit_Mujawwad_128kbps', 'عبد الباسط عبد الصمد (مجود)'],
  ['Husary_128kbps', 'محمود خليل الحصري'],
  ['Husary_128kbps_Mujawwad', 'محمود خليل الحصري (مجود)'],
  ['Minshawy_Murattal_128kbps', 'محمد صديق المنشاوي'],
  ['Abu_Bakr_Ash-Shaatree_128kbps', 'أبو بكر الشاطري'],
  ['Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net', 'أحمد بن علي العجمي'],
  ['Ghamadi_40kbps', 'سعد الغامدي'],
  ['Hani_Rifai_192kbps', 'هاني الرفاعي'],
  ['Hudhaify_128kbps', 'علي الحذيفي'],
  ['Muhammad_Ayyoub_128kbps', 'محمد أيوب'],
  ['Muhammad_Jibreel_128kbps', 'محمد جبريل'],
  ['Abdullah_Basfar_192kbps', 'عبد الله بصفر'],
  ['Ali_Jaber_64kbps', 'علي جابر'],
  ['Akram_AlAlaqimy_128kbps', 'أكرم العلاقمي'],
  ['Muhsin_Al_Qasim_192kbps', 'محسن القاسم'],
  ['Salaah_AbdulRahmaan_Bukhatir_128kbps', 'صلاح بو خاطر'],
  ['Mohammad_al_Tablaway_128kbps', 'محمد محمود الطبلاوي'],
  ['Mustafa_Ismail_48kbps', 'مصطفى إسماعيل'],
  ['Ibrahim_Akhdar_32kbps', 'إبراهيم الأخضر'],
  ['Ayman_Sowaid_64kbps', 'أيمن سويد'],
  ['Yaser_Salamah_128kbps', 'ياسر سلامة'],
  ['Abdullah_Matroud_128kbps', 'عبد الله المطرود'],
  ['Mahmoud_Ali_Al_Banna_32kbps', 'محمود علي البنا'],
  ['aziz_alili_128kbps', 'عزيز عليلي'],
  ['Sahl_Yassin_128kbps', 'سهل ياسين'],
];

/// Spoken translations of the meanings, ayah by ayah (EveryAyah): folder, language, reader, language code.
const List<List<String>> _spoken = [
  ['English/Sahih_Intnl_Ibrahim_Walk_192kbps', 'الإنجليزية', 'إبراهيم ووك', 'en'],
  ['translations/urdu_shamshad_ali_khan_46kbps', 'الأردية', 'شمشاد علي خان', 'ur'],
  ['translations/besim_korkut_ajet_po_ajet', 'البوسنية', 'بسيم كوركوت', 'bs'],
  ['translations/azerbaijani/balayev', 'الأذرية', 'بالاييف', 'az'],
];

dynamic _decode(String s) => jsonDecode(s);

/// Women who recite: MP3Quran lists them among the others, and the app does not show them.
/// Known by the folder of their files, which is the same in both of its lists.
const _women = {'rodziah-abdulrahman', 'rogayah-sulong', 'sapinah-mamat'};
const _womenIds = {'tm:183', 'tm:184', 'tm:185', 'mq:183', 'mq:184', 'mq:185'};
bool isWomanReciter(String base) => _women.any(base.contains);

class Reciters extends ChangeNotifier {
  Reciters._();
  static final Reciters I = Reciters._();

  late SharedPreferences _p;
  final List<Reciter> perAyah = [
    for (final r in _everyAyah)
      Reciter('ea:${r[0]}', r[1], RecKind.ayah, 'https://everyayah.com/data/${r[0]}/', sub: 'آية بآية'),
  ];
  final Reciter mukhtasar = const Reciter(kMukhtasarId, 'المختصر الصوتي', RecKind.timed,
      'https://d1.islamhouse.com/data/ar/ih_sounds/chain_01/mokhtasar-fe-tafceer/',
      sub: 'عبدالله الأسمري وصابر عبدالحكم');

  /// The murattal mushaf of الشيخ يحيى الحجوري, kept surah by surah on the app's Cloudflare store
  /// (the first store held الأعراف and الأنفال under each other's numbers).
  /// Its ayahs and words are timed by «القرآن كروما» (its reading 90001) on these very files, so it is
  /// shown ayah by ayah and word by word like the other timed reciters.
  final Reciter hajuri = const Reciter('st:hajuri', 'الشيخ يحيى الحجوري', RecKind.timed,
      'https://quran-align.www774475437.workers.dev/a/hajuri/',
      sub: 'مصحف مرتل • تلاوة متصلة', readId: 90001);

  /// The meanings read aloud in other languages: English first, then the phone's own language, then the rest.
  final List<Reciter> spoken = [
    for (final r in [..._spoken]..sort((a, b) {
        final ra = LangPack.rank(a[3]), rb = LangPack.rank(b[3]);
        return ra != rb ? ra.compareTo(rb) : _spoken.indexOf(a).compareTo(_spoken.indexOf(b));
      }))
      Reciter('tr:${r[0]}', 'معاني القرآن ب${r[1]}', RecKind.ayah, 'https://everyayah.com/data/${r[0]}/', sub: r[2]),
  ];
  /// Kept inside the app so the first listening works before the list of reciters arrives.
  final Reciter maher = const Reciter(kDefaultReciter, 'ماهر المعيقلي', RecKind.timed, 'https://cdn.mp3quran.net/audio/maher-muaiqly/r3/',
      sub: 'تلاوة متصلة • المصحف المجود', readId: 133);

  List<Reciter> all = [];
  List<Reciter>? _listsOf;
  Map<int, List<int>> _lists = const {};

  /// The surahs of a reading as MP3Quran's list has them, when that list is on the phone.
  List<int>? listOf(int read) {
    if (!identical(_listsOf, all)) {
      _listsOf = all;
      _lists = {
        for (final r in all)
          if (r.id.startsWith('mq:') && (r.surahs?.isNotEmpty ?? false)) (int.tryParse(r.id.substring(3)) ?? -1): r.surahs!
      };
    }
    return _lists[read];
  }

  List<Reciter> custom = [];

  /// Those he chose to hear in their stronger copy (only who has one; the light copy is the rule).
  Set<String> strongIds = {};

  void setStrong(String id, bool on) {
    if (on == strongIds.contains(id)) return;
    strongIds = {...strongIds}..remove(id);
    if (on) strongIds.add(id);
    _p.setStringList('recStrong', strongIds.toList());
    notifyListeners();
  }

  /// What MP3Quran calls this recitation after its riwaya (مرتل، المصحف المجود، المصحف المعلم، بالتوسط…); the list of
  /// the timed ones does not say it. Null before the whole list has come.
  String? kindOf(Reciter r) {
    final n = r.readNo;
    if (n == null) return null;
    if (!identical(_kindsOf, all)) {
      _kindsOf = all;
      _kinds = {for (final e in all) if (e.readNo != null) e.readNo!: e.sub};
    }
    final s = _kinds[n];
    final i = s == null ? -1 : s.indexOf(' - ');
    return i < 0 ? null : s!.substring(i + 3).replaceAll(RegExp(r'^-\s*|\s+'), ' ').trim();
  }

  List<Reciter>? _kindsOf;
  Map<int, String> _kinds = const {};

  /// Whole-surah recitations with ayah timings: continuous sound + ayah highlight.
  List<Reciter> timed = [];
  bool loadingTimed = false;
  String _currentId = kDefaultReciter;
  bool loadingAll = false;
  String? allError;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    _currentId = _p.getString('reciter') ?? _currentId;
    strongIds = {...?_p.getStringList('recStrong')};
    // once: whoever still has the first default moves to the recitation he chose as the app's own
    if (_p.getBool('recDef2') != true) {
      if (_currentId == 'ea:Maher_AlMuaiqly_64kbps') {
        _currentId = kDefaultReciter;
        _p.setString('reciter', _currentId);
      }
      _p.setBool('recDef2', true);
    }
    if (_womenIds.contains(_currentId)) {
      _currentId = kDefaultReciter;
      _p.setString('reciter', _currentId);
    }
    try {
      final raw = _p.getString('customReciters');
      if (raw != null) {
        custom = (jsonDecode(raw) as List).map((e) => Reciter.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    try {
      final raw = _p.getString('timedReciters');
      if (raw != null) {
        timed = (jsonDecode(raw) as List).map((e) => Reciter.fromJson(e as Map<String, dynamic>)).where((r) => !isWomanReciter(r.base)).toList();
      }
    } catch (_) {}
    loadTimed();
    try {
      if (kIsWeb) throw UnsupportedError('web');
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/mp3quran_reciters.json');
      if (await f.exists()) {
        all = _parseAll((await compute(_decode, await f.readAsString())) as Map<String, dynamic>);
      }
    } catch (_) {}
  }

  List<Reciter> get everything =>
      [mukhtasar, hajuri, if (!timed.any((e) => e.id == kDefaultReciter)) maher, ...timed, ...perAyah, ...spoken, ...custom, ...all];

  /// The riwaya of a recitation; حفص when it is the common one (the mujawwad and the teaching mushafs are حفص too).
  static String riwayaOf(Reciter r) {
    final s = r.sub.replaceAll('تلاوة متصلة • ', '').split(' - ').first.trim();
    if (r.perAyah || s.isEmpty || s.contains('حفص') || s.contains('المجود') || s.contains('المعلم') || s.contains('مصحف')) return 'حفص عن عاصم';
    return s;
  }

  static bool isHafs(Reciter r) => riwayaOf(r) == 'حفص عن عاصم';

  /// مرتل or مجود or معلم.
  static String styleOf(Reciter r) {
    final s = '${r.name} ${r.sub}';
    if (s.contains('مجود')) return 'مجود';
    if (s.contains('معلم')) return 'معلم';
    return 'مرتل';
  }

  static String _key(String n) => n.replaceAll(RegExp('[\u064b-\u0652\\s]'), '').replaceAll(RegExp('[أإآ]'), 'ا');

  /// The name as it is listed: when a reciter has more than one recitation, its kind follows in brackets.
  String label(Reciter r) {
    if (r.name.contains('(') || !(r.timed || r.id.startsWith('mq:'))) return r.name;
    final k = _key(r.name);
    final pool = r.timed ? timed : all;
    var n = 0;
    for (final e in pool) {
      if (_key(e.name) == k && ++n > 1) break;
    }
    if (n < 2 && styleOf(r) == 'مرتل') return r.name;
    final riw = isHafs(r) ? '' : '، ${riwayaOf(r).split(' ').first}';
    return '${r.name} (${styleOf(r)}$riw)';
  }

  /// The reciters he wants at the head of the list, the app's own first.
  List<Reciter> get front {
    final out = <Reciter>[byId(kDefaultReciter) ?? maher];
    for (final f in kFrontReciters) {
      final words = [for (final w in f.$1) _key(w)];
      Reciter? hit;
      for (final t in timed) {
        final k = _key(t.name);
        if (!isHafs(t) || !words.every(k.contains)) continue;
        final muj = styleOf(t) == 'مجود';
        if (muj == f.$2) {
          hit = t;
          break;
        }
        hit ??= t;
      }
      final h = hit;
      if (h != null && !out.any((e) => e.id == h.id)) out.add(h);
    }
    return out;
  }

  Reciter? byId(String id) {
    for (final r in everything) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// The continuous (whole-surah, timed) recitation of the same reciter, if there is one.
  Reciter? timedFor(Reciter r) {
    if (r.timed) return r;
    final name = r.name.split('(').first.trim();
    final parts = name.split(' ').where((e) => e.length > 2).toList();
    if (parts.isEmpty) return null;
    final murattalOnly = !r.name.contains('مجود');
    for (final t in timed) {
      if (parts.every((p) => t.name.contains(p)) && (murattalOnly ? !t.sub.contains('مجود') : true)) return t;
    }
    final last = parts.last;
    for (final t in timed) {
      if (t.name.contains(last) && t.name.contains(parts.first) && !t.sub.contains('مجود')) return t;
    }
    return null;
  }

  List<Reciter>? _twinsOf;
  Set<String> _twinBases = const {}, _twinNames = const {};
  static String _bare(String n) => _key(n.split('(').first.trim());

  /// The same voice is listed once. A recitation is a twin when the continuous, timed list already
  /// holds it: the very same files (MP3Quran's plain copy of a timed recitation), the same reciter's
  /// ayah-by-ayah copy, or his plain murattal or teaching copy. His other kinds (the mujawwad, another
  /// riwaya) are not twins. Nothing is removed: a twin still plays, stays downloaded and stays chosen.
  bool isTwin(Reciter r) {
    if (r.custom || r.timed || r.id == hajuri.id || r.id == kMukhtasarId || r.id.startsWith('tr:')) return false;
    if (!identical(_twinsOf, timed)) {
      _twinsOf = timed;
      _twinBases = {for (final t in timed) t.base};
      _twinNames = {for (final t in timed) if (isHafs(t)) _bare(t.name)};
    }
    if (_twinBases.contains(r.base)) return true;
    if (r.perAyah) {
      if (_twinNames.contains(_bare(r.name))) return true;
      // the name is written a little differently in the two sources (عبد الله الجهني / عبدالله عواد الجهني)
      final t = timedFor(r);
      return t != null && isHafs(t);
    }
    if (!_twinNames.contains(_bare(r.name))) return false;
    final st = styleOf(r);
    return isHafs(r) && (st == 'مرتل' || st == 'معلم');
  }

  /// [list] with each voice once: the twins left out, the recitation chosen now always kept.
  Iterable<Reciter> once(Iterable<Reciter> list) => list.where((r) => r.id == _currentId || !isTwin(r));

  Reciter get current => byId(_currentId) ?? perAyah.first;
  String get currentId => current.id;

  void select(String id) {
    _currentId = id;
    _p.setString('reciter', id);
    notifyListeners();
  }

  void addCustom(Reciter r) {
    custom.add(r);
    _saveCustom();
    notifyListeners();
  }

  void removeCustom(String id) {
    custom.removeWhere((r) => r.id == id);
    if (_currentId == id) _currentId = perAyah.first.id;
    _saveCustom();
    notifyListeners();
  }

  void _saveCustom() => _p.setString('customReciters', jsonEncode(custom.map((r) => r.toJson()).toList()));

  List<Reciter> _parseAll(Map<String, dynamic> m) {
    final out = <Reciter>[];
    for (final rec in (m['reciters'] as List? ?? const [])) {
      final rm = rec as Map<String, dynamic>;
      final name = (rm['name'] as String? ?? '').trim();
      for (final mo in (rm['moshaf'] as List? ?? const [])) {
        final mm = mo as Map<String, dynamic>;
        var server = (mm['server'] as String? ?? '').trim();
        if (server.isEmpty || isWomanReciter(server)) continue;
        if (!server.endsWith('/')) server = '$server/';
        if (server.startsWith('http://')) server = server.replaceFirst('http://', 'https://');
        final list = (mm['surah_list'] as String? ?? '')
            .split(',')
            .map((e) => int.tryParse(e.trim()) ?? 0)
            .where((e) => e > 0)
            .toList();
        out.add(Reciter('mq:${mm['id']}', name, RecKind.surah, server,
            sub: (mm['name'] as String? ?? '').trim(), surahs: list));
      }
    }
    return out;
  }

  Future<void> loadTimed({bool force = false}) async {
    if (loadingTimed || (timed.isNotEmpty && !force)) return;
    loadingTimed = true;
    try {
      final r = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/ayat_timing/reads'))
          .timeout(const Duration(seconds: 30));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        final list = j is List ? j : ((j as Map)['reads'] ?? j['data'] ?? []) as List;
        final out = <Reciter>[];
        for (final e in list) {
          final m = e as Map<String, dynamic>;
          var base = ((m['folder_url'] ?? m['server'] ?? '') as String).trim();
          final id = (m['id'] as num?)?.toInt();
          if (base.isEmpty || id == null || isWomanReciter(base)) continue;
          if (!base.endsWith('/')) base = '$base/';
          if (base.startsWith('http://')) base = base.replaceFirst('http://', 'https://');
          out.add(Reciter('tm:$id', ((m['name'] ?? '') as String).trim(), RecKind.timed, base,
              sub: 'تلاوة متصلة • ${((m['rewaya'] ?? '') as String).trim()}', readId: id));
        }
        if (out.isNotEmpty) {
          timed = out;
          _p.setString('timedReciters', jsonEncode(out.map((e) => e.toJson()).toList()));
          // First run: prefer a continuous recitation.
          if (_p.getString('reciter') == null) {
            _currentId = kDefaultReciter;
          }
        }
      }
    } catch (_) {}
    loadingTimed = false;
    notifyListeners();
  }

  Future<void> loadAll({bool force = false}) async {
    if (loadingAll) return;
    if (all.isNotEmpty && !force) return;
    loadingAll = true;
    allError = null;
    notifyListeners();
    try {
      final r = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/reciters?language=ar'))
          .timeout(const Duration(seconds: 40));
      if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
      final body = utf8.decode(r.bodyBytes);
      final parsed = _parseAll((await compute(_decode, body)) as Map<String, dynamic>);
      if (parsed.isEmpty) throw Exception('empty');
      all = parsed;
      try {
        if (!kIsWeb) {
          final dir = await getApplicationDocumentsDirectory();
          await File('${dir.path}/mp3quran_reciters.json').writeAsString(body);
        }
      } catch (_) {}
    } catch (_) {
      allError = 'تعذّر تحميل قائمة القرّاء، تأكد من الاتصال بالإنترنت ثم أعد المحاولة';
    }
    loadingAll = false;
    notifyListeners();
  }
}
