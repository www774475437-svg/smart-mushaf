import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

import 'settings.dart';

/// Speech recognition that runs inside the phone, with no internet.
///
/// The models are Whisper «base» and «tiny» trained on Quran recitation by Tarteel
/// (tarteel-ai/whisper-base-ar-quran and whisper-tiny-ar-quran, Apache-2.0), run by sherpa-onnx.
/// A model is downloaded once from the app's store and kept on the phone. They write the
/// words with their tashkeel, which is how tashkeel mistakes are noticed. The microphone is cut into
/// stretches of speech; while a stretch is still being said it is written down again and again
/// (about once a second), so the words appear while the reciter is reading.
class OfflineAsr {
  OfflineAsr._();
  static final OfflineAsr I = OfflineAsr._();

  static const String _raw = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf-store';
  static const String _store = 'https://github.com/www774475437-svg/smart-mushaf-store/releases/download';

  /// The two models: «base» hears best, «tiny» is about twice as fast (for older phones).
  /// file name -> [release, smallest size that counts as a complete download]
  static const Map<String, Map<String, List<Object>>> models = {
    // «ctc» is Abdou/quran-asr-tiny (MIT), taught a little further on phone recordings of ordinary
    // people (RetaSy/quranic_audio_dataset): small and many times faster than real time. It was the one inside the
    // app until 2027-01-01; now «max» is («يدخل داخل التطبيق»), and this lighter one is brought by who wants it. One
    // who had it keeps it.
    'ctc': {
      'model.int8.onnx': ['asr-quran-ctc2-a75', 18000000],
      'tokens.txt': ['asr-quran-ctc2-a75', 100],
      'silero_vad.onnx': ['asr-quran-base', 500000],
    },
    // «pro» is «ctc» taught anew to write each letter with its vowel (two lessons on reciters and on ordinary
    // people's phones, 2026-12-30): as small and as fast, and it sees a wrong vowel. Downloaded, beside «ctc».
    'pro': {
      'model.int8.onnx': ['$_raw/asr-pro', 18900000],
      'tokens.txt': ['$_raw/asr-pro', 3000],
    },
    // «fc» is mohammed/fastconformer-quran-ar (CC-BY-4.0, from NVIDIA's Arabic FastConformer):
    // large, writes full tashkeel. Measured on the same pages: a little better than «ctc» on the
    // letters, and it can check the vowels.
    'fc': {
      'model.int8.onnx': ['asr-quran-fc', 170000000],
      'tokens.txt': ['asr-quran-fc', 5000],
    },
    'base': {
      'encoder.int8.onnx': ['asr-quran-base', 25000000],
      'decoder.int8.onnx': ['asr-quran-base', 120000000],
      'tokens.txt': ['asr-quran-base', 500000],
      'silero_vad.onnx': ['asr-quran-base', 500000],
    },
    'tiny': {
      'encoder.int8.onnx': ['asr-quran-tiny', 11000000],
      'decoder.int8.onnx': ['asr-quran-tiny', 80000000],
      'tokens.txt': ['asr-quran-tiny', 500000],
      'silero_vad.onnx': ['asr-quran-base', 500000],
    },
  };
  static const Map<String, int> totalBytes = {'ctc': 19500000, 'pro': 18954380, 'fc': 173900000, 'base': 161200000, 'tiny': 104300000};

  static bool get supported => testSupported ?? (!kIsWeb && (Platform.isAndroid || Platform.isIOS));

  /// For the tests on the computer only: the pages as a phone shows them, with what needs the microphone on them.
  static bool? testSupported;

  /// For the tests on the computer only: a folder to keep the files in, and leave to use it.
  @visibleForTesting
  static String? testDir;
  @visibleForTesting
  void tapeFeed(Uint8List b) => _tapeAdd(b);

  // ---------------- «الفوري برو» ----------------
  // «max» is a stronger model of the same kind as «ctc» (letters, no vowels). Since the evening of 2027-01-01 it comes
  // inside the app (assets/asr, put there by tool/get_asr.sh), so nobody is asked to bring anything. A small file on
  // our own site still lists it: when a better one of ours is listed there (a greater «v»), it can take its place with
  // no update of the app.
  static const String maxAt = 'https://kalima.tibyanalquran.com/asr/max.json';
  static final RegExp _plainName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,60}$');

  /// Tells the pages that the model has become available, or has been brought.
  final ValueNotifier<int> maxTick = ValueNotifier<int>(0);

  /// The files of «max» as our site lists them: name, bytes, and the parts it is brought in. Null: not there yet.
  List<({String name, int bytes, List<String> parts})>? get maxFiles => _maxOf(AppSettings.I.textOf('asrMax'));
  int get maxVersion => _maxV(AppSettings.I.textOf('asrMax'));
  int get maxBytes => (maxFiles ?? const []).fold(0, (a, f) => a + f.bytes);
  bool get maxThere => maxFiles != null;

  static int _maxV(String raw) {
    try {
      return ((jsonDecode(raw) as Map)['v'] as num).toInt();
    } catch (_) {
      return 0;
    }
  }

  static List<({String name, int bytes, List<String> parts})>? _maxOf(String raw) {
    if (raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map;
      final out = <({String name, int bytes, List<String> parts})>[];
      for (final f in m['files'] as List) {
        final name = '${(f as Map)['name']}', bytes = (f['bytes'] as num).toInt();
        final parts = [for (final p in f['parts'] as List) '$p'];
        // only plain file names, and only our own secure addresses
        if (!_plainName.hasMatch(name) || bytes <= 0 || parts.isEmpty || parts.any((p) => !p.startsWith('https://') && !(testDir != null && p.startsWith('http://127.0.0.1:')))) return null;
        out.add((name: name, bytes: bytes, parts: parts));
      }
      final names = {for (final f in out) f.name};
      return names.contains('model.int8.onnx') && names.contains('tokens.txt') ? out : null;
    } catch (_) {
      return null;
    }
  }

  /// Asks our site whether «الفوري برو» is there: at most once in twelve hours, and quietly.
  Future<void> askMax({bool now = false}) async {
    if (!supported) return;
    // a page asks this while it is being built: what is written down tells the pages, so it waits for the build to end
    await null;
    final t = DateTime.now().millisecondsSinceEpoch;
    if (!now && t - AppSettings.I.numOf('asrMaxAsked', 0) * 1000 < 12 * 3600 * 1000) return;
    AppSettings.I.setNum('asrMaxAsked', t ~/ 1000);
    try {
      final r = await http.get(Uri.parse(maxAt)).timeout(const Duration(seconds: 12));
      // taken away from our site (no such file), or the file there lists nothing: it is offered no more. One who
      // has already brought the model keeps it. A fault of the network changes nothing.
      if (r.statusCode == 404 || (r.statusCode == 200 && _maxOf(utf8.decode(r.bodyBytes)) == null)) {
        if (AppSettings.I.textOf('asrMax').isNotEmpty) {
          AppSettings.I.setText('asrMax', '');
          maxTick.value++;
        }
        return;
      }
      if (r.statusCode != 200) return;
      final raw = utf8.decode(r.bodyBytes);
      if (raw == AppSettings.I.textOf('asrMax')) return;
      AppSettings.I.setText('asrMax', raw);
      maxTick.value++;
    } catch (_) {}
  }

  /// A newer «max» than the one on the phone is listed on our site.
  Future<bool> maxStale() async {
    try {
      final f = File('${await _dir('max')}/ok');
      if (!await f.exists()) return false;
      return maxVersion > _maxV(await f.readAsString());
    } catch (_) {
      return false;
    }
  }

  Future<bool> _maxInstalled() async {
    try {
      final d = await _dir('max');
      final ok = File('$d/ok');
      if (!await ok.exists()) return false;
      // what was brought, as it was brought: it goes on working with no internet and whatever the site lists later
      final had = _maxOf(await ok.readAsString());
      if (had == null) return false;
      for (final f in had) {
        final x = File('$d/${f.name}');
        if (!await x.exists() || await x.length() != f.bytes) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _maxDownload(void Function(double) onProgress) async {
    final raw = AppSettings.I.textOf('asrMax');
    final files = _maxOf(raw);
    if (files == null) throw Exception('not there');
    final v = _maxV(raw);
    final d = await _dir('max');
    final total = files.fold<int>(0, (a, f) => a + f.bytes);
    var done = 0;
    final client = http.Client();
    try {
      // Every file is brought whole beside the old one first, part after part, and what has come is kept: a break in
      // the internet goes on from the part it stopped in, and the model he has stays his until the new one is whole.
      for (final f in files) {
        final tmp = File('$d/${f.name}.part'), mark = File('$d/${f.name}.at');
        final id = '$v:${f.bytes}';
        var from = 0, got = 0;
        try {
          if (await tmp.exists() && await mark.exists()) {
            final m = (await mark.readAsString()).split(' ');
            final len = await tmp.length();
            if (m.length == 3 && m[2] == id && int.parse(m[0]) <= f.parts.length && int.parse(m[1]) <= len) {
              from = int.parse(m[0]);
              got = int.parse(m[1]);
              if (len > got) {
                final r = await tmp.open(mode: FileMode.append);
                await r.truncate(got);
                await r.close();
              }
            }
          }
        } catch (_) {
          from = 0;
          got = 0;
        }
        if (from < f.parts.length) {
          final sink = tmp.openWrite(mode: from == 0 ? FileMode.write : FileMode.append);
          var last = got;
          try {
            for (var i = from; i < f.parts.length; i++) {
              final r = await client.send(http.Request('GET', Uri.parse(f.parts[i]))).timeout(const Duration(seconds: 20));
              if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
              await for (final chunk in r.stream.timeout(const Duration(seconds: 25))) {
                sink.add(chunk);
                got += chunk.length;
                if (got - last > 200000) {
                  last = got;
                  onProgress(((done + got) / total).clamp(0.0, 1.0));
                }
              }
              await sink.flush();
              await mark.writeAsString('${i + 1} $got $id', flush: true);
            }
          } finally {
            try {
              await sink.close();
            } catch (_) {}
          }
        }
        if (got != f.bytes) {
          try {
            await tmp.delete();
            await mark.delete();
          } catch (_) {}
          throw Exception('wrong size');
        }
        done += got;
        onProgress((done / total).clamp(0.0, 1.0));
      }
      // all of it has come: now it takes the place of the one before it. The list it was brought by is written
      // last, so a half-changed model never counts.
      final ok = File('$d/ok');
      if (await ok.exists()) await ok.delete();
      for (final f in files) {
        final out = File('$d/${f.name}');
        if (await out.exists()) await out.delete();
        await File('$d/${f.name}.part').rename(out.path);
        try {
          await File('$d/${f.name}.at').delete();
        } catch (_) {}
      }
      await ok.writeAsString(raw, flush: true);
      onProgress(1);
      maxTick.value++;
    } finally {
      client.close();
    }
  }

  /// The name «max» is shown by. Our site may give it another, so that a stronger model of ours can take its place,
  /// name and all, with no update of the app (asked 2027-01-01).
  String get maxName {
    try {
      final n = (jsonDecode(AppSettings.I.textOf('asrMax')) as Map)['name'];
      // a name for readers, not the file's own (quran-asr-small)
      if (n is String && n.trim().length <= 24 && RegExp('[\u0621-\u064A]').hasMatch(n)) return n.trim();
    } catch (_) {}
    return 'الفوري برو';
  }

  /// Whether our site answers now, so that the model can be brought.
  Future<bool> online() async {
    try {
      final r = await http.head(Uri.parse(maxAt)).timeout(const Duration(seconds: 4));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// How much of «max» has come while it is being brought by itself; null when it is not.
  final ValueNotifier<double?> maxDl = ValueNotifier<double?>(null);

  /// The internet is away in the middle of it: it waits, and goes on from where it stopped when the internet returns.
  final ValueNotifier<bool> maxWaits = ValueNotifier<bool>(false);
  bool _bringing = false;

  /// Brings «max» behind whatever he is doing and makes it the model he recites with. However many times it fails
  /// it tries again, from where it stopped, for as long as the app is open (asked 2027-01-01).
  Future<void> bringMax() async {
    if (_bringing || (!supported && testDir == null)) return;
    _bringing = true;
    AppSettings.I.setNum('maxWant', 1);
    // what is inside the app is laid out first, so that a whole model is there whatever becomes of the download
    await installed('max');
    var wait = 3;
    try {
      while (true) {
        if (!maxThere) await askMax(now: true);
        if (maxThere && await _maxInstalled() && !await maxStale()) break;
        if (maxThere) {
          maxDl.value ??= 0;
          try {
            await _maxDownload((p) {
              maxDl.value = p;
              maxWaits.value = false;
              wait = 3;
            });
            AppSettings.I.tasModel = 'max';
            break;
          } catch (_) {}
        }
        maxWaits.value = true;
        await Future<void>.delayed(Duration(seconds: wait));
        wait = min(wait * 2, 60);
      }
    } finally {
      _bringing = false;
      maxDl.value = null;
      maxWaits.value = false;
    }
  }

  /// At the opening of the app: one who began bringing «max» and was cut off gets it behind, with no asking.
  Future<void> resumeMax() async {
    if (!supported || AppSettings.I.numOf('maxWant') != 1) return;
    try {
      if (await installed('max') && !await maxStale()) return;
      if (await online()) unawaited(bringMax());
    } catch (_) {}
  }

  /// The model the next listening session uses.
  String kind = 'max';

  /// Of the models on the phone ([have]) the one he recites with: the one he chose; else the one inside the app; and on
  /// a phone of little memory the lighter one first, where it is there from before.
  static String best(Set<String> have) {
    final want = AppSettings.I.tasChosen;
    if (want != null && have.contains(want)) return want;
    if (tight && have.contains('ctc')) return 'ctc';
    if (have.isEmpty || have.contains('max')) return 'max';
    return have.contains('ctc') ? 'ctc' : have.first;
  }

  Future<String> _dir(String k) async {
    final d = Directory('${testDir ?? (await getApplicationSupportDirectory()).path}/${k == 'base' ? 'asr' : 'asr_$k'}');
    if (!await d.exists()) await d.create(recursive: true);
    return d.path;
  }

  Future<void>? _unpacking;

  /// Copies the model that ships inside the app to where the engine can read it (once). The list it is known by is
  /// written last, so a half-copied model never counts; one brought from our site, the same or newer, is left as it is.
  Future<void> _unpack() => _unpacking ??= _unpackMax().whenComplete(() => _unpacking = null);

  Future<void> _unpackMax() async {
    if (testDir != null && !testInside) return;
    try {
      if (await _maxInstalled()) return;
      final d = await _dir('max');
      final ok = File('$d/ok');
      if (await ok.exists()) await ok.delete();
      final files = <Map<String, Object>>[];
      for (final n in const ['tokens.txt', 'model.int8.onnx']) {
        final b = await rootBundle.load('assets/asr/$n');
        final tmp = File('$d/$n.new');
        await tmp.writeAsBytes(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), flush: true);
        await tmp.rename('$d/$n');
        files.add({
          'name': n,
          'bytes': b.lengthInBytes,
          'parts': ['https://kalima.tibyanalquran.com/asr/max/$n']
        });
        // what had come of an unfinished download of the same model is not needed any more
        for (final x in ['$d/$n.part', '$d/$n.at']) {
          try {
            if (await File(x).exists()) await File(x).delete();
          } catch (_) {}
        }
      }
      await ok.writeAsString(jsonEncode({'v': 1, 'files': files}), flush: true);
    } catch (_) {}
  }

  /// For the tests on the computer only: the model inside the app is laid out in [testDir] as on a phone.
  @visibleForTesting
  static bool testInside = false;

  Future<bool> installed(String k) async {
    if (!supported && testDir == null) return false;
    if (k == 'max') {
      // while a newer one is being put in its place nothing is laid over it
      if (!_bringing || !await File('${await _dir('max')}/ok').exists()) await _unpack();
      return _maxInstalled();
    }
    try {
      final d = await _dir(k);
      for (final e in models[k]!.entries) {
        final f = File('$d/${e.key}');
        if (!await f.exists() || await f.length() < (e.value[1] as int)) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> download(String k, void Function(double) onProgress) async {
    if (k == 'max') return _maxDownload(onProgress);
    final d = await _dir(k);
    final total = totalBytes[k]!;
    var done = 0;
    final client = http.Client();
    try {
      for (final e in models[k]!.entries) {
        final need = e.value[1] as int;
        final f = File('$d/${e.key}');
        if (await f.exists() && await f.length() >= need) {
          done += await f.length();
          onProgress((done / total).clamp(0.0, 1.0));
          continue;
        }
        final tmp = File('${f.path}.part');
        final r = await client.send(http.Request('GET', Uri.parse('${'${e.value[0]}'.startsWith('http') ? '' : '$_store/'}${e.value[0]}/${e.key}')));
        if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
        final sink = tmp.openWrite();
        var last = 0;
        await for (final chunk in r.stream) {
          sink.add(chunk);
          done += chunk.length;
          if (done - last > 400000) {
            last = done;
            onProgress((done / total).clamp(0.0, 1.0));
          }
        }
        await sink.close();
        if (await tmp.length() < need) throw Exception('short file');
        await tmp.rename(f.path);
      }
      onProgress(1);
    } finally {
      client.close();
    }
  }

  Future<void> remove(String k) async {
    await close();
    try {
      await Directory(await _dir(k)).delete(recursive: true);
    } catch (_) {}
  }

  /// Chooses the model; a loaded one of the other kind is let go.
  Future<void> use(String k) async {
    if (k == kind) return;
    await close();
    kind = k;
  }

  // ---------------- a listening session ----------------
  Isolate? _iso;
  SendPort? _to;
  ReceivePort? _from;
  final AudioRecorder _rec = AudioRecorder();
  StreamSubscription<Uint8List>? _mic;
  void Function(String text, bool isFinal, bool faint)? _onText;
  bool running = false;

  /// Two listeners: when both small models are on the phone, every finished stretch is written down by the other one
  /// as well, and a word is called a mistake only when both missed it (secondOpinion, in the matcher). Measured on 871
  /// recordings of ordinary people: the following stands still at 1.9% of the words instead of 3.1%.
  String? _other;

  /// Of the stretch that has just ended, set right before it is told: what the second listener wrote of it, and the
  /// sound itself (16 bits, 16 kHz, one channel), from which a mistake's own clip is kept.
  String? second;
  Uint8List? pcm;

  /// How loud the microphone hears him now, 0 to 1, for the small wave that shows he is heard.
  final ValueNotifier<double> level = ValueNotifier<double>(0);

  /// Another page goes on with the microphone that is already open: what is heard is told to it from now on.
  void handTo(void Function(String text, bool isFinal, bool faint) onText) => _onText = onText;

  /// A phone of little memory (three gigabytes or less; told by [Lite] as the app opens): it listens with one model
  /// alone. Two models at once filled such a phone's memory, and the system shut the app in the middle of a
  /// recitation (the faults of 2027-01-01: TECNO BG6, Infinix X612B).
  static bool tight = false;

  Future<String?> _otherFor(String k) async {
    if (!AppSettings.I.tasDuo || tight) return null;
    final o = k == 'ctc' ? 'pro' : (k == 'pro' || k == 'max' ? 'ctc' : null);
    return o != null && await installed(o) ? o : null;
  }

  /// True while a stretch of speech is being written down.
  final ValueNotifier<bool> busy = ValueNotifier<bool>(false);

  /// Loads the model (once) and opens the microphone. Each recognised stretch goes to [onText].
  /// Returns a message when it cannot start, null when it started.
  /// A stretch in which no voice was heard is told as [faint]: it is a whisper, or only the room's own sound,
  /// and counts only where its words are the very words expected.
  Future<String?> start(void Function(String text, bool isFinal, bool faint) onText) async {
    if (!supported) return 'التسميع بلا إنترنت يعمل في التطبيق، لا في الموقع.';
    if (!await installed(kind)) return 'حمّل نموذج الصوت أولًا.';
    if (!await _rec.hasPermission()) return 'اسمح للتطبيق باستخدام الميكروفون.';
    _onText = onText;
    final other = await _otherFor(kind);
    if (_iso != null && other != _other) await close();
    _other = other;
    if (_iso == null) {
      final d = await _dir(kind);
      final from = ReceivePort();
      _from = from;
      final ready = Completer<String?>();
      from.listen((m) {
        if (m is SendPort) {
          _to = m;
          if (!ready.isCompleted) ready.complete(null);
        } else if (m is List && m[0] == 'error') {
          if (!ready.isCompleted) ready.complete('تعذّر تشغيل نموذج الصوت على هذا الجهاز.');
        } else if (m is List && m[0] == 'busy') {
          busy.value = m[1] as bool;
        } else if (m is List && (m[0] == 'p' || m[0] == 'f')) {
          final t = (m[1] as String).trim();
          second = m.length > 3 ? m[3] as String? : null;
          pcm = m.length > 4 ? m[4] as Uint8List? : null;
          if (running && (t.isNotEmpty || m[0] == 'f')) _onText?.call(t, m[0] == 'f', m.length > 2 && m[2] == true);
        }
      });
      try {
        _iso = await Isolate.spawn(_worker, [from.sendPort, d, kind, if (other != null) await _dir(other)]);
      } catch (_) {
        return 'تعذّر تشغيل نموذج الصوت على هذا الجهاز.';
      }
      final e = await ready.future.timeout(const Duration(seconds: 60), onTimeout: () => 'تأخّر تحميل نموذج الصوت.');
      if (e != null) {
        await close();
        return e;
      }
    }
    try {
      final s = await _rec.startStream(const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1));
      _mic = s.listen((bytes) {
        final n = bytes.length ~/ 2;
        final bd = ByteData.sublistView(bytes);
        final f = Float32List(n);
        for (var i = 0; i < n; i++) {
          f[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
        }
        if (n > 0) {
          var e = 0.0;
          for (var i = 0; i < n; i += 4) {
            e += f[i] * f[i];
          }
          final now = sqrt(sqrt(e / ((n + 3) ~/ 4)) * 2).clamp(0.0, 1.0);
          level.value = level.value * 0.6 + now * 0.4;
        }
        _tapeAdd(bytes);
        _to?.send(f);
      });
    } catch (_) {
      return 'تعذّر فتح الميكروفون.';
    }
    running = true;
    return null;
  }

  // ---------------- his whole recitation, for the page of its result ----------------
  // The sound of the microphone is written to one file on the phone while a recitation is heard, and nowhere else:
  // it never leaves the phone. It is kept for the page of the result only, and the next recitation takes its place.
  IOSink? _tape;
  File? _tapeF;
  int _tapeN = 0, _tapeId = 0;
  String? _tapeWav;
  Future<void> _tapeWait = Future<void>.value();

  /// The most that is kept of one recitation: half an hour, and less on a phone with little room.
  int get _tapeMax => 32000 * 60 * (tight ? 12 : 30);
  bool get taping => _tape != null || _tapeOpening;
  bool _tapeOpening = false;
  static bool _tapeSwept = false;

  /// Where the recording has reached, in thousandths of a second of what he recited.
  int get tapeMs => _tapeN ~/ 32;

  void _tapeAdd(Uint8List bytes) {
    final s = _tape;
    if (s == null || _tapeN >= _tapeMax) return;
    try {
      s.add(bytes);
      _tapeN += bytes.length;
    } catch (_) {}
  }

  static Uint8List _wavHead(int n) {
    final h = ByteData(44);
    void tag(int at, String t) {
      for (var i = 0; i < t.length; i++) {
        h.setUint8(at + i, t.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    h.setUint32(4, 36 + n, Endian.little);
    tag(8, 'WAVEfmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, 16000, Endian.little);
    h.setUint32(28, 32000, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    h.setUint32(40, n, Endian.little);
    return h.buffer.asUint8List();
  }

  /// A new recitation begins: what the microphone hears from now on is kept.
  void tapeBegin() {
    tapeDrop();
    if (!supported && testDir == null) return;
    final id = ++_tapeId;
    _tapeOpening = true;
    _tapeWait = _tapeWait.then((_) async {
      try {
        final dir = testDir ?? (await getTemporaryDirectory()).path;
        if (!_tapeSwept) {
          _tapeSwept = true;
          // what an earlier run of the app left behind
          await for (final e in Directory(dir).list()) {
            final n = e.uri.pathSegments.last;
            if (e is File && (n.startsWith('tasmee_pcm_') || n.startsWith('tasmee_tape_'))) {
              try {
                await e.delete();
              } catch (_) {}
            }
          }
        }
        if (id != _tapeId) return;
        final f = File('$dir/tasmee_pcm_$id.pcm');
        _tapeF = f;
        _tapeN = 0;
        _tape = f.openWrite();
      } catch (_) {
      } finally {
        if (id == _tapeId) _tapeOpening = false;
      }
    });
  }

  /// The recording is let go of (a made file of it, on the page of a result, stays until the next one is made).
  void tapeDrop() {
    final s = _tape, f = _tapeF;
    _tape = null;
    _tapeF = null;
    _tapeN = 0;
    _tapeId++;
    _tapeOpening = false;
    if (s == null && f == null) return;
    _tapeWait = _tapeWait.then((_) async {
      try {
        await s?.close();
      } catch (_) {}
      try {
        if (f != null && await f.exists()) await f.delete();
      } catch (_) {}
    });
  }

  /// His recitation so far as a file that can be played, and its length; null when there is none. The recording
  /// goes on after it, so a recitation he returns to is kept whole.
  Future<(String, int)?> tapeSnap() {
    final s = _tape, f = _tapeF, n = _tapeN - (_tapeN % 2);
    if (s == null || f == null || n < 16000) return Future<(String, int)?>.value(null);
    final c = Completer<(String, int)?>();
    _tapeWait = _tapeWait.then((_) async {
      try {
        await s.flush();
        final was = _tapeWav;
        if (was != null) {
          try {
            await File(was).delete();
          } catch (_) {}
        }
        final out = File('${f.parent.path}/tasmee_tape_${DateTime.now().millisecondsSinceEpoch}.wav');
        final o = out.openWrite();
        o.add(_wavHead(n));
        await o.addStream(f.openRead(0, n));
        await o.close();
        _tapeWav = out.path;
        c.complete((out.path, n ~/ 32));
      } catch (_) {
        if (!c.isCompleted) c.complete(null);
      }
    });
    return c.future;
  }

  /// Closes the microphone; what was said last is still written down. The model stays loaded.
  Future<void> pause() async {
    running = false;
    await _mic?.cancel();
    _mic = null;
    try {
      await _rec.stop();
    } catch (_) {}
    _to?.send('reset');
    busy.value = false;
    level.value = 0;
  }

  /// Frees the model.
  Future<void> close() async {
    await pause();
    _to?.send('stop');
    _to = null;
    _from?.close();
    _from = null;
    _iso?.kill(priority: Isolate.beforeNextEvent);
    _iso = null;
  }
}

/// Runs away from the screen's thread: cuts the sound into stretches of speech and writes each down.
void _worker(List<dynamic> args) {
  final out = args[0] as SendPort;
  final dir = args[1] as String;
  final kind = args[2] as String;
  final ctc = kind == 'ctc' || kind == 'pro' || kind == 'max', fc = kind == 'fc';
  // the fast model writes what is being said three times a second
  final minStep = ctc ? 4800 : (fc ? 6400 : 9600), minLen = ctc || fc ? 6400 : 11200;
  late so.OfflineRecognizer rec;
  try {
    so.initBindings();
    rec = so.OfflineRecognizer(so.OfflineRecognizerConfig(
      model: fc
          ? so.OfflineModelConfig(
              nemoCtc: so.OfflineNemoEncDecCtcModelConfig(model: '$dir/model.int8.onnx'),
              tokens: '$dir/tokens.txt',
              numThreads: 4,
              debug: false,
            )
          : ctc
          ? so.OfflineModelConfig(
              zipformerCtc: so.OfflineZipformerCtcModelConfig(model: '$dir/model.int8.onnx'),
              tokens: '$dir/tokens.txt',
              numThreads: 2,
              debug: false,
            )
          : so.OfflineModelConfig(
              whisper: so.OfflineWhisperModelConfig(
                  encoder: '$dir/encoder.int8.onnx', decoder: '$dir/decoder.int8.onnx', language: 'ar', task: 'transcribe'),
              tokens: '$dir/tokens.txt',
              modelType: 'whisper',
              numThreads: 4,
              debug: false,
            ),
    ));
  } catch (e) {
    out.send(['error', '$e']);
    return;
  }
  // the second listener; a phone that cannot carry it goes on with the one
  so.OfflineRecognizer? two;
  if (args.length > 3) {
    try {
      two = so.OfflineRecognizer(so.OfflineRecognizerConfig(
        model: so.OfflineModelConfig(
          zipformerCtc: so.OfflineZipformerCtcModelConfig(model: '${args[3]}/model.int8.onnx'),
          tokens: '${args[3]}/tokens.txt',
          numThreads: 2,
          debug: false,
        ),
      ));
    } catch (_) {
      two = null;
    }
  }
  const win = 512;
  var pending = Float32List(0);
  final gate = VoiceGate();
  var lastPartial = 0, step = minStep; // samples

  String write(Float32List samples, [so.OfflineRecognizer? by]) {
    final r = by ?? rec;
    final st = r.createStream();
    st.acceptWaveform(samples: samples, sampleRate: 16000);
    r.decode(st);
    final text = r.getResult(st).text;
    st.free();
    return text;
  }

  Uint8List pcmOf(Float32List f) {
    final b = ByteData(f.length * 2);
    for (var i = 0; i < f.length; i++) {
      b.setInt16(i * 2, (f[i] * 32767).round().clamp(-32768, 32767), Endian.little);
    }
    return b.buffer.asUint8List();
  }

  void finish(Float32List seg) {
    lastPartial = 0;
    if (seg.length < 4000) {
      out.send(['f', '']);
      return;
    }
    out.send(['busy', true]);
    try {
      final t = write(seg);
      String? t2;
      if (two != null && gate.wasVoice) {
        try {
          t2 = write(seg, two);
        } catch (_) {}
      }
      out.send(['f', t, !gate.wasVoice, t2, pcmOf(seg)]);
    } catch (_) {}
    out.send(['busy', false]);
  }

  // the stretch being said now is written down before it ends
  void partial() {
    final n = gate.cur.length * win;
    // nothing is written while no voice has been heard in it yet: the model makes words out of a room's hum
    if (!gate.on || !gate.voice || n < minLen || n - lastPartial < step) return;
    lastPartial = n;
    final t0 = DateTime.now();
    try {
      out.send(['p', write(gate.samples())]);
    } catch (_) {}
    // a slow phone writes less often, so it never falls behind the reciter
    final ms = DateTime.now().difference(t0).inMilliseconds;
    step = (ms * 16 * 1.4).round().clamp(minStep, 48000);
  }

  final port = ReceivePort();
  port.listen((m) {
    if (m is Float32List) {
      final all = Float32List(pending.length + m.length)
        ..setAll(0, pending)
        ..setAll(pending.length, m);
      var i = 0;
      while (i + win <= all.length) {
        for (final seg in gate.feed(Float32List.fromList(all.sublist(i, i + win)))) {
          finish(seg);
        }
        i += win;
      }
      pending = Float32List.fromList(all.sublist(i));
      partial();
    } else if (m == 'reset') {
      for (final seg in gate.flush()) {
        finish(seg);
      }
      pending = Float32List(0);
    } else if (m == 'stop') {
      try {
        rec.free();
        two?.free();
      } catch (_) {}
      port.close();
    }
  });
  out.send(port.sendPort);
}

/// Finds the stretches of recitation in the microphone's sound by loudness. The usual voice
/// detector (Silero) was made for talking: on long melodic recitation it went deaf for minutes
/// (measured on whole pages by 16 reciters). The same rules are in tool/gate.py, which the
/// measurements run on.
///
/// Loudness alone took a room's own sound (a fan, a touch, the air) for recitation, and the model wrote words out
/// of it that nobody said («الرحمن الرحيم»), which then uncovered words on the page. So each stretch also tells
/// whether a voice was heard in it ([VoiceEar]): measured, no room sound has one, and every one of the 385
/// stretches of ordinary people reciting into their phones has it.
class VoiceGate {
  final VoiceEar _ear = VoiceEar();
  int _n = 0, _at = 0;

  /// A voice was heard in the stretch being said now; and in the stretch that has just ended.
  bool get voice => on && _ear.last >= _at;
  bool wasVoice = false;
  static const start = 2, stop = 11, preN = 8, maxF = 280, look = 78;
  static const ratio = 2.0, low = 0.0015, under = 0.05;
  double? floor;
  double peak = 0;
  bool on = false;
  int run = 0, quiet = 0;
  List<Float32List> pre = [], cur = [];
  List<double> lv = [];

  Float32List _join(List<Float32List> parts) {
    final all = Float32List(parts.fold<int>(0, (a, b) => a + b.length));
    var o = 0;
    for (final c in parts) {
      all.setAll(o, c);
      o += c.length;
    }
    return all;
  }

  Float32List samples() => _join(cur);

  /// Takes one frame of 512 samples; returns the stretches that ended with it (usually none).
  List<Float32List> feed(Float32List w) {
    _ear.feed(w, _n++);
    var sum = 0.0;
    for (final x in w) {
      sum += x * x;
    }
    final e = sqrt(sum / w.length);
    final f = floor;
    if (f == null) {
      floor = e;
    } else if (e < f) {
      floor = f * 0.9 + e * 0.1;
    } else {
      floor = f * 1.0005;
    }
    peak = max(e, peak * 0.9995);
    final loud = e > max(max(floor! * ratio, low), peak * under);
    final out = <Float32List>[];
    if (!on) {
      pre.add(w);
      if (pre.length > preN) pre.removeAt(0);
      run = loud ? run + 1 : 0;
      if (run >= start) {
        on = true;
        quiet = 0;
        _at = _n - pre.length;
        cur = List.of(pre);
        lv = List.filled(pre.length, 0.0, growable: true);
        pre = [];
        run = 0;
      }
      return out;
    }
    cur.add(w);
    lv.add(e);
    quiet = loud ? 0 : quiet + 1;
    if (quiet >= stop) {
      out.add(_join(cur));
      wasVoice = voice;
      on = false;
      cur = [];
      lv = [];
    } else if (cur.length >= maxF) {
      // a long stretch is cut at the quietest moment of its last 2.5 seconds
      final n = cur.length;
      var k = n - look;
      var best = double.infinity;
      for (var i = n - look; i < n - 3; i++) {
        final v = lv[i] + lv[i + 1] + lv[i + 2];
        if (v < best) {
          best = v;
          k = i;
        }
      }
      k++;
      out.add(_join(cur.sublist(0, k)));
      wasVoice = _ear.any(_at, _n - n + k);
      _at = _n - n + k;
      cur = cur.sublist(k);
      lv = lv.sublist(k);
    }
    return out;
  }

  List<Float32List> flush() {
    final out = on && cur.isNotEmpty ? [_join(cur)] : <Float32List>[];
    wasVoice = voice;
    on = false;
    cur = [];
    lv = [];
    return out;
  }
}

/// Hears whether there is a voice: the vowels of a human voice, spoken or recited, repeat themselves some seventy to
/// five hundred times a second, and the sounds of a room do not. Each frame of 512 samples (at 16 kHz) is freed of
/// the deep rumble and brought to 8 kHz, and compared with itself a little later; three frames in a row that agree
/// (a tenth of a second) are a voice.
class VoiceEar {
  static const _w = 512, _hop = 256, _lag0 = 16, _lag1 = 115;
  static const need = 0.6;

  // a band of 140 to 3400 Hz (Butterworth, second order each side)
  static const _b = [
    [0.21266543273443872, 0.42533086546887744, 0.21266543273443872],
    [1.0, -2.0, 1.0],
  ];
  static const _a = [
    [-0.31978901550005423, 0.2077391901158419],
    [-1.9224681540340671, 0.9255784293263465],
  ];
  final List<List<double>> _z = [
    [0, 0],
    [0, 0],
  ];
  final Float64List _buf = Float64List(_w + _lag1);
  int _have = 0, _run = 0;

  /// The last frame in which a voice was heard, and the frames before it, for a stretch that is cut in two.
  int last = -1;
  final List<int> _seen = [];
  bool any(int from, int to) => _seen.any((k) => k >= from && k < to);

  void feed(Float32List w, int frame) {
    // the older sound moves back, the new one takes its place at the end
    _buf.setRange(0, _buf.length - _hop, _buf, _hop);
    var o = _buf.length - _hop;
    for (var i = 0; i < w.length; i++) {
      var x = w[i].toDouble();
      for (var s = 0; s < 2; s++) {
        final z = _z[s], b = _b[s], a = _a[s];
        final y = b[0] * x + z[0];
        z[0] = b[1] * x - a[0] * y + z[1];
        z[1] = b[2] * x - a[1] * y;
        x = y;
      }
      if (i.isEven && o < _buf.length) _buf[o++] = x;
    }
    _have += _hop;
    if (_have < _buf.length) return;
    _run = _agree() > need ? _run + 1 : 0;
    if (_run >= 3) {
      last = frame;
      _seen.add(frame);
      if (_seen.length > 600) _seen.removeRange(0, 200);
    }
  }

  /// How well the sound agrees with itself a little later: 1 for a pure tone, near 0 for a hiss.
  double _agree() {
    var ea = 0.0;
    for (var i = 0; i < _w; i++) {
      ea += _buf[i] * _buf[i];
    }
    if (ea < 1e-10) return 0;
    var e = 0.0;
    for (var i = _lag0; i < _lag0 + _w; i++) {
      e += _buf[i] * _buf[i];
    }
    var best = 0.0;
    for (var l = _lag0; l < _lag1; l++) {
      var c = 0.0;
      for (var i = 0; i < _w; i++) {
        c += _buf[i] * _buf[i + l];
      }
      if (c > 0 && e > 1e-12) {
        final v = c / sqrt(ea * e);
        if (v > best) best = v;
      }
      e += (l + _w < _buf.length ? _buf[l + _w] * _buf[l + _w] : 0) - _buf[l] * _buf[l];
    }
    return best;
  }
}
