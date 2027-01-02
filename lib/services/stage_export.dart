import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/tafsir.dart';
import '../ui/watch_kit.dart';
import 'audio.dart';
import 'err_log.dart';
import 'pip.dart';
import 'settings.dart';

/// The video of a whole surah as «المشاهدة» shows it — the same letters, colours, background and tafsir —
/// with the reciter's voice, made on the phone and kept in the phone's photos. The pictures of the ayahs are
/// drawn here by the app (the stage's own drawing); the phone itself lays them over the background in time
/// with the voice and writes the video. Also the phone's own list of screens to send the sound to (AirPlay).
class StageExport extends ChangeNotifier {
  StageExport._() {
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'progress' && busy) {
        final p = (c.arguments as num?)?.toDouble() ?? 0;
        _set('يُكتب الفيديو', 0.55 + 0.45 * p.clamp(0, 1));
      }
      return null;
    });
  }
  static final StageExport I = StageExport._();
  static const _ch = MethodChannel('tibyan/stage');

  /// Only the iPhone makes the video for now (and has AirPlay).
  static bool get supported => testSupported ?? (!kIsWeb && Platform.isIOS);

  /// For the pictures of a test on the computer only.
  @visibleForTesting
  static bool? testSupported;

  /// The quality of the video kept: 480, 720 or 1080 lines.
  static int get quality => AppSettings.I.numOf('wQuality', 1080);
  static set quality(int v) => AppSettings.I.setNum('wQuality', v);

  double? progress;
  String what = '';

  /// Where the last video stands when it was made to be shared ([run] with keep false).
  String? made;

  /// How much room the video asked for when the phone had none, in megabytes (0: the phone did not say).
  int needMb = 0;
  bool _stop = false;
  bool get busy => progress != null;

  void _set(String w, double p) {
    what = w;
    progress = p.clamp(0.0, 1.0);
    notifyListeners();
  }

  /// The phone's list of screens and speakers to send to.
  static Future<void> route() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod('route');
    } catch (_) {}
  }

  /// Whether the phone's screen is shown on another screen now.
  static Future<bool> mirrored() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('mirrored') ?? false;
    } catch (_) {
      return false;
    }
  }

  void cancel() {
    _stop = true;
    if (supported) _ch.invokeMethod('cancel').catchError((_) => null);
  }

  Future<File> _fetch(String url, String path, void Function(double) onP) async {
    final f = File(path);
    if (await f.exists() && await f.length() > 1000) return f;
    final req = await http.Client().send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
    if (req.statusCode != 200) throw Exception('http ${req.statusCode}');
    final total = req.contentLength ?? 0;
    final sink = f.openWrite();
    var got = 0;
    await for (final b in req.stream) {
      if (_stop) {
        await sink.close();
        throw Exception('stopped');
      }
      sink.add(b);
      got += b.length;
      if (total > 0) onP(got / total);
    }
    await sink.close();
    return f;
  }

  /// Makes the video of surah [s] with [r]'s voice and keeps it in the photos. Gives null when done, else
  /// what stopped it, in words for the reader. With [keep] false it is not kept in the photos but left in [made],
  /// to be shared. [from]..[to]: only these ayahs of it (asked 2027-01-01, from «اسأل تبيان»); that is made of the
  /// reciter's ayah-by-ayah files, so it needs a reciter who has them.
  Future<String?> run(int s, Reciter r, {bool keep = true, int from = 1, int? to}) async {
    if (!supported) return 'حفظ الفيديو متاح على الآيفون الآن، ويأتي على أندرويد قريبًا.';
    if (busy) return 'يُصنع فيديو الآن؛ انتظر حتى يتم.';
    _stop = false;
    made = null;
    final q = QuranData.I;
    final dir = Directory('${(await getTemporaryDirectory()).path}/stage_export');
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      _set('تجهيز الصوت', 0.01);
      // ---- the voice, and where each ayah lies in it ----
      final audio = <String>[];
      final overs = <Map<String, Object>>[];
      final shots = <(int, int)>[];
      final last = (to ?? q.surahCount[s]).clamp(1, q.surahCount[s]);
      final first = from.clamp(1, last);
      final whole = first == 1 && last == q.surahCount[s];
      if (!whole && !r.perAyah) return 'مقطع من آيات يُصنع بقارئ مرتَّب آيةً بآية. اختر قارئًا آخر، أو اصنع السورة كاملة.';
      final timed = r.timed ? r : Reciters.I.timedFor(r);
      List<List<int>>? timing;
      Reciter? who;
      if (whole && timed != null) {
        timing = await AudioCtl.I.timingFor(timed, s);
        if (timing != null) who = timed;
      }
      if (whole && who == null && !r.perAyah) {
        timing = await AudioCtl.I.timingFor(r, s);
        if (timing != null) who = r;
      }
      if (who != null && timing != null) {
        final local = AudioCtl.I.localSurah(who, s);
        final f = File(local).existsSync()
            ? File(local)
            : await _fetch(who.surahUrl(s), '${dir.path}/voice.mp3', (p) => _set('تنزيل التلاوة', 0.01 + 0.14 * p));
        audio.add(f.path);
        final rows = [for (final e in timing) if (e[0] >= 1 && e[0] <= q.surahCount[s]) e];
        for (var i = 0; i < rows.length; i++) {
          final g = q.gOf(s, rows[i][0]);
          final k = watchChunks(g);
          // the first ayah is shown from the start (the opening words before it), each until the next begins
          final st = i == 0 ? 0 : rows[i][1];
          final en = i + 1 < rows.length ? rows[i + 1][1] : (rows[i][2] > rows[i][1] ? rows[i][2] + 600000 : rows[i][1] + 600000);
          for (var c = 0; c < k; c++) {
            overs.add({'g': g, 'c': c, 'from': st + (en - st) * c / k, 'to': st + (en - st) * (c + 1) / k});
            shots.add((g, c));
          }
        }
      } else if (r.perAyah) {
        final ayahs = last - first + 1;
        var n = 0;
        Future<String> piece(int ss, int a) async {
          final local = AudioCtl.I.localAyah(r, ss, a);
          if (File(local).existsSync()) return local;
          final f = await _fetch(r.ayahUrl(ss, a), '${dir.path}/a_${ss}_$a.mp3', (_) {});
          return f.path;
        }

        if (s != 1 && s != 9 && first == 1) {
          audio.add(await piece(1, 1));
          final g = q.gOf(s, 1);
          overs.add({'g': g, 'c': 0, 'piece': 0, 'part': 0, 'parts': 1});
          shots.add((g, 0));
        }
        for (var a = first; a <= last; a++) {
          if (_stop) return 'أُوقف.';
          audio.add(await piece(s, a));
          n++;
          _set('تنزيل التلاوة', 0.01 + 0.14 * n / ayahs);
          final g = q.gOf(s, a);
          final k = watchChunks(g);
          for (var c = 0; c < k; c++) {
            overs.add({'g': g, 'c': c, 'piece': audio.length - 1, 'part': c, 'parts': k});
            shots.add((g, c));
          }
        }
      } else {
        return 'هذه التلاوة بلا توقيت للآيات، فلا تُكتب الآيات معها. اختر قارئًا مرتّبًا بالآيات.';
      }

      // ---- the background ----
      final bg = WatchBgs.I.current;
      var bgVideo = '', bgImage = '';
      if (bg.kind == 'vid') {
        bgVideo = bg.path ?? (await _fetch(bg.url!, '${dir.path}/bg.mp4', (p) => _set('تنزيل الخلفية', 0.15 + 0.05 * p))).path;
      } else if (bg.kind == 'img') {
        bgImage = bg.path ?? (await _fetch(bg.url!, '${dir.path}/bg.jpg', (p) => _set('تنزيل الخلفية', 0.15 + 0.05 * p))).path;
      }
      final bare = bgVideo.isNotEmpty || bgImage.isNotEmpty;

      // ---- the pictures of the ayahs, drawn as the stage draws them ----
      final lines = quality;
      final size = lines >= 1080 ? const Size(960, 540) : (lines >= 720 ? const Size(640, 360) : const Size(427, 240));
      final w = (size.width * 2).round() ~/ 2 * 2, h = (size.height * 2).round() ~/ 2 * 2;
      final lay = MushafLayout.I;
      final made = <String, String>{};
      final subId = AppSettings.I.textOf('wSub');
      for (var i = 0; i < shots.length; i++) {
        if (_stop) return 'أُوقف.';
        final (g, c) = shots[i];
        final key = '$g:$c';
        if (made.containsKey(key)) continue;
        final p = q.ayahs[g].page;
        for (final pg in [p, p + 1]) {
          if (pg > 604) continue;
          await lay.ensureFont(pg);
          if (AppSettings.I.numOf('wFont') == 0) await lay.ensureTaj(pg, !bg.light);
        }
        var sub = '';
        if (subId.isNotEmpty) {
          try {
            sub = subId == 'en' ? (await q.translation())[g] : await TafsirService.I.get(subId, g);
          } catch (_) {}
        }
        final png = await NativePip.shot(WatchStage(frozenG: g, frozenChunk: c, frozenSub: sub, bare: bare, saved: true), size, 2);
        if (png == null) return 'تعذّر رسم الآيات.';
        final f = File('${dir.path}/o_$key.png'.replaceAll(':', '_'));
        await f.writeAsBytes(png, flush: true);
        made[key] = f.path;
        _set('رسم الآيات', 0.2 + 0.35 * (i + 1) / shots.length);
      }
      final list = [
        for (final o in overs)
          {
            'img': made['${o['g']}:${o['c']}']!,
            if (o.containsKey('from')) 'from': (o['from'] as num).toDouble(),
            if (o.containsKey('to')) 'to': (o['to'] as num).toDouble(),
            if (o.containsKey('piece')) 'piece': o['piece']!,
            if (o.containsKey('part')) 'part': o['part']!,
            if (o.containsKey('parts')) 'parts': o['parts']!,
          }
      ];
      _set('يُكتب الفيديو', 0.55);
      final ok = await _ch.invokeMethod<Object>('export', {
        'keep': keep,
        'audio': audio,
        'overlays': list,
        'bgVideo': bgVideo,
        'bgImage': bgImage,
        'w': w,
        'h': h,
      });
      if (!keep) {
        if (ok is! String || !File(ok).existsSync()) return 'تعذّر صنع الفيديو.';
        this.made = ok;
        return null;
      }
      if (ok != true) return 'تعذّر حفظ الفيديو.';
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'denied') return 'اسمح للتطبيق بإضافة الصور من إعدادات الآيفون ثم أعد المحاولة.';
      if (_stop) return 'أُوقف.';
      // the phone has no room for it: said as it is, with how much it needs where the phone told
      if (e.code == 'space') {
        needMb = int.tryParse(e.message ?? '') ?? 0;
        return needMb > 0 ? 'مساحة الهاتف لا تكفي لهذا الفيديو: يحتاج نحو {n} ميجابايت. احذف شيئًا من هاتفك ثم أعد المحاولة.' : 'مساحة الهاتف لا تكفي لهذا الفيديو. احذف شيئًا من هاتفك ثم أعد المحاولة.';
      }
      // why it failed goes to the developer's list of faults (the cause alone), so it is mended and not guessed at
      ErrLog.note('فيديو السورة لم يُحفظ: ${e.code}', null, more: (e.message ?? '').length > 90 ? e.message!.substring(0, 90) : (e.message ?? ''));
      if (e.code == 'away') return 'توقف صنع الفيديو لأن التطبيق خرج من الشاشة. أعد المحاولة وابقَ في التطبيق حتى يكتمل.';
      if (e.code == 'save') return 'صُنع الفيديو ولم يقبله تطبيق الصور. أعد المحاولة، أو اضغط «مشاركة» ثم «حفظ الفيديو».';
      return 'تعذّر صنع الفيديو. أعد المحاولة.';
    } catch (e) {
      if (!_stop) ErrLog.note('فيديو السورة لم يُحفظ: ${e.runtimeType}', null);
      return _stop ? 'أُوقف.' : 'تعذّر صنع الفيديو. تحقق من الإنترنت.';
    } finally {
      progress = null;
      what = '';
      notifyListeners();
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}
