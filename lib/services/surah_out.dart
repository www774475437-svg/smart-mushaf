import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import 'audio.dart';

/// A whole surah as it goes out of the app: its words, or a reciter's voice in one file.
class SurahOut {
  SurahOut._();

  /// The words of surah [s] from its first ayah to its last, each with its number after it, its name over them and
  /// the basmala where it has one; with the marks as in the mushaf, or bare in the common writing.
  static String text(int s, {bool marks = true}) {
    final q = QuranData.I;
    final b = StringBuffer('سورة ${surahName(s)}\n\n');
    if (s != 1 && s != 9) b.write('${marks ? q.ayahs[0].text : q.clean[0]}\n\n');
    for (var g = q.surahStart[s]; g <= q.surahEndG(s); g++) {
      b.write('${marks ? q.ayahs[g].text : q.clean[g]} ﴿${q.ayahs[g].a}﴾ ');
    }
    return b.toString().trim();
  }

  static bool _stop = false;
  static void cancel() => _stop = true;

  static Future<File> _get(String url, File to, void Function(double) onP) async {
    final client = http.Client();
    try {
      final r = await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw HttpException('${r.statusCode}');
      final total = r.contentLength ?? 0;
      var got = 0;
      final sink = to.openWrite();
      try {
        await for (final b in r.stream.timeout(const Duration(seconds: 40))) {
          if (_stop) throw const HttpException('stopped');
          sink.add(b);
          got += b.length;
          if (total > 0) onP(got / total);
        }
      } finally {
        await sink.close();
      }
      if (await to.length() < 1000) throw const HttpException('empty');
      return to;
    } finally {
      client.close();
    }
  }

  /// The voice of [r] in surah [s] as one sound file, named by the surah and the reciter: what is kept on the phone
  /// is taken from it, and the rest is brought. A reciter whose files are ayah by ayah has them joined in their order.
  static Future<File> voice(Reciter r, int s, void Function(double) onP) async {
    _stop = false;
    final q = QuranData.I;
    final dir = Directory('${(await getTemporaryDirectory()).path}/surah_out');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final name = r.name.replaceAll(RegExp(r'[^\u0600-\u06FFA-Za-z0-9 ]'), ' ').replaceAll(RegExp(r' +'), ' ').trim();
    final out = File('${dir.path}/سورة ${surahName(s)} - $name.mp3');
    if (!r.perAyah) {
      final kept = File(AudioCtl.I.localSurah(r, s));
      if (kept.existsSync() && kept.lengthSync() > 1000) return kept.copy(out.path);
      return _get(r.surahUrl(s), out, onP);
    }
    final sink = out.openWrite();
    try {
      final parts = <(int, int)>[
        if (s != 1 && s != 9) (1, 1),
        for (var a = 1; a <= q.surahCount[s]; a++) (s, a),
      ];
      for (var i = 0; i < parts.length; i++) {
        if (_stop) throw const HttpException('stopped');
        final (ss, a) = parts[i];
        final kept = File(AudioCtl.I.localAyah(r, ss, a));
        final f = kept.existsSync() && kept.lengthSync() > 500 ? kept : await _get(r.ayahUrl(ss, a), File('${dir.path}/p.mp3'), (_) {});
        sink.add(await f.readAsBytes());
        onP((i + 1) / parts.length);
      }
    } finally {
      await sink.close();
    }
    return out;
  }
}
