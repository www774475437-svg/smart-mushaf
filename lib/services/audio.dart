import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle, MethodChannel;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart' show kLibraryUrl;
import 'ayah_times.dart';
import 'settings.dart';
import 'storage_map.dart';
import 'surah_dur.dart';
import 'word_timing.dart';
import '../ui/app_icon.dart' show AppIconSwitch, kAppIcons;

/// What is shown runs this many ms ahead of the file, as the sound reaches the ear a little after the
/// player says it is there (as the Chroma site shows it).
const int kSoundLead = 70;

/// Said when the phone has no room left for what was asked to be kept on it.
const String kNoRoom = 'مساحة الهاتف لا تكفي. احذف شيئًا من جهازك ثم حاول';

class AudioCtl extends ChangeNotifier {
  AudioCtl._();
  static final AudioCtl I = AudioCtl._();

  // On a weak network the recitation is brought well ahead of what is heard, and after a break it waits for a few
  // seconds more of it before it goes on, so it does not break again and again.
  final AudioPlayer player = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 90),
        maxBufferDuration: Duration(seconds: 240),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 6),
      ),
    ),
  );
  String _docs = '';
  List<int> _queue = [];
  int? currentG;
  int? surahPlaying;
  bool active = false;
  String? error;
  int _lastG = -1;
  bool _continue = false;
  Reciter? playingReciter;

  // Continuous (whole surah) playback with ayah timings.
  List<List<int>>? _timing; // [ayah, startMs, endMs]
  int _timedSurah = 0;
  int? _stopAtMs;
  int? _loopFromMs;
  final Map<String, List<List<int>>> _timingCache = {};
  Map<String, dynamic>? _mukhtasar;

  /// Download progress per key "reciterId|surah" (0..1).
  final Map<String, double> downloads = {};

  bool get playing => player.playing;

  // Each opening of a recording has its number: one that was left (another surah asked for, or the player
  // closed while it loaded) neither plays when it comes nor speaks of a fault.
  int _open = 0;
  bool _opening = false;
  int _begin() {
    _opening = true;
    _heard = 0;
    _wanted = null;
    _heldG = null;
    return ++_open;
  }

  /// What comes after the surah now recited is made ready while it is recited, so one follows the other with
  /// no waiting. The way he chose is kept to: heard from the network, only the times of the next one's ayahs
  /// are asked for (a small thing); brought to the phone, the next one is brought too, and then the one after it.
  int _heard = 0, _lastSec = -1;
  bool _readying = false;
  final Map<String, int> _tried = {};

  void _tick(Duration pos) {
    if (pos.inSeconds == _lastSec) return;
    _lastSec = pos.inSeconds;
    if (!active || _opening || !player.playing || customTitle != null) return;
    // it is truly being listened to: a surah opened and closed at once brings nothing
    if (++_heard >= 8 && _heard % 4 == 0) unawaited(_readyNext());
  }

  Future<void> _readyNext() async {
    final r = playingReciter, s = nowSurah;
    if (_readying || !_continue || kIsWeb || _docs.isEmpty || r == null || s == null || _part) return;
    _readying = true;
    try {
      var n = s;
      for (var i = 0; i < 2; i++) {
        n++;
        while (n <= 114 && !r.hasSurah(n)) {
          n++;
        }
        if (n > 114) return;
        final key = '${r.id}|$n';
        final now = DateTime.now().millisecondsSinceEpoch;
        // what did not come is asked for again after two minutes, not at every moment
        final free = now - (_tried[key] ?? 0) > 120000;
        if (way == 1) {
          if (isSurahDownloaded(r, n)) continue;
          // the surah heard now comes first
          if (!free || downloads.isNotEmpty || !isSurahDownloaded(r, s)) return;
          _tried[key] = now;
          unawaited(dropHeard());
          await downloadSurah(r, n, quiet: true);
          return;
        }
        if (i > 0) return;
        if (r.timed && free && !_timingCache.containsKey(key)) {
          _tried[key] = now;
          await _loadTiming(r, n);
        }
        return;
      }
    } catch (_) {
    } finally {
      _readying = false;
    }
  }

  /// A recitation was asked for and its sound has not come yet: it is being opened or brought, or the
  /// network fell behind it.
  bool get waiting =>
      active && (_opening || (player.playing && (player.processingState == ProcessingState.loading || player.processingState == ProcessingState.buffering)));

  /// The surah now recited, however it is played.
  int? get nowSurah =>
      customTitle != null ? null : (currentG != null && currentG! >= 0 && currentG! < QuranData.I.ayahs.length ? QuranData.I.ayahs[currentG!].s : surahPlaying);

  /// It is brought from the network, not read from the phone.
  bool get fromNet {
    final s = nowSurah, r = playingReciter;
    if (customTitle != null) return true;
    return s != null && r != null && !isSurahDownloaded(r, s);
  }

  /// How much of the surah now waited for has come to the phone, when it is being kept there.
  double? get bringing {
    final s = nowSurah, r = playingReciter;
    return s == null || r == null ? null : downloads['${r.id}|$s'];
  }

  /// The way of listening is fixed: asked no more, and followed by itself.
  bool get wayFixed => AppSettings.I.numOf('listenWayFixed', 0) == 1;

  /// The way he chose last. 0: from the network, 1: brought to the phone first and heard from there.
  int get way => AppSettings.I.numOf('listenWay', 0);

  /// The playing now beginning follows the surah before it by itself: it asks nothing, and goes the way of that one.
  bool _auto = false;

  /// The reciters whose listening was already asked about: from the network, or kept on the phone.
  Set<String>? _asked;

  /// Set when the two ways should be put to the reader for what plays now; the app shows them and clears it.
  bool askWay = false;

  /// The next playing asks nothing (a sample heard while choosing a reciter).
  bool noAsk = false;

  /// A recitation that is not on the phone has begun. With the way fixed (or when it only follows the
  /// surah before it) his way is taken without a question; otherwise the two ways are put to him, each time.
  Future<void> _maybeAsk(Reciter r, int s, bool goesOn) async {
    final skip = noAsk, auto = _auto;
    noAsk = false;
    _auto = false;
    if (skip || !goesOn || kIsWeb || _docs.isEmpty || isSurahDownloaded(r, s)) return;
    final k = _open;
    if (wayFixed || auto) {
      if (way == 1) {
        Future.microtask(() {
          if (k != _open || !active) return;
          // going on from one surah to the next nothing is waited for: it is heard from the network at once,
          // and brought to the phone beside that
          if (auto) {
            if (!downloads.containsKey('${r.id}|$s')) unawaited(downloadSurah(r, s, quiet: true));
          } else {
            bringThenPlay();
          }
        });
      }
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (k != _open || !active) return;
    askWay = true;
    notifyListeners();
  }

  Future<void> wayAsked(Reciter r) async {
    final p = await SharedPreferences.getInstance();
    _asked ??= (p.getStringList('listenWays') ?? const <String>[]).toSet();
    if (_asked!.add(r.name)) await p.setStringList('listenWays', _asked!.toList());
  }

  /// Brings what is asked for to the phone, then recites it from there, from the same ayah.
  Future<void> bringThenPlay() async {
    final s = nowSurah, r = playingReciter, g = currentG;
    if (s == null || r == null) return;
    final to = _reqTo, cont = _reqCont;
    final k = _begin();
    _timing = null;
    notifyListeners();
    await player.stop();
    await downloadSurah(r, s);
    while (downloads.containsKey('${r.id}|$s') && k == _open) {
      await Future.delayed(const Duration(milliseconds: 300));
    }
    if (k != _open) return;
    if (!isSurahDownloaded(r, s)) {
      _opening = false;
      error ??= 'تعذّر تنزيل السورة. حاول مرة أخرى بعد قليل';
      active = false;
      currentG = null;
      surahPlaying = null;
      notifyListeners();
      return;
    }
    if (g != null) {
      await playRange(g, to >= g ? to : QuranData.I.surahEndG(s), continueAfter: cont, reciter: r);
    } else {
      await playSurah(s, reciter: r);
    }
  }

  /// The app's icon, as the picture of what plays on the lock screen and in the control centre, like every
  /// other app that plays; the icon the reader chose for his home screen, if he chose one.
  Uri? _art;

  /// The name of the app's icon now on his home screen, to show it small where the app signs its work.
  String artKey = 'goldbook';
  Future<void> prepArt() async {
    if (kIsWeb || _docs.isEmpty) return;
    try {
      final cur = await AppIconSwitch.current();
      var key = 'goldbook';
      for (final i in kAppIcons) {
        if (i.$1 == cur) key = i.$2;
      }
      artKey = key;
      final f = File('$_docs/now_art_$key.png');
      if (!f.existsSync()) {
        final data = await rootBundle.load('assets/images/icon_$key.png');
        await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
      _art = Uri.file(f.path);
    } catch (_) {}
  }

  Future<void> init() async {
    try {
      _docs = (await getApplicationDocumentsDirectory()).path;
    } catch (_) {}
    await _dropSwappedHajuri();
    await prepArt();
    player.currentIndexStream.listen((i) {
      // while another recitation is being opened, the sound still in the player is the one being left:
      // where it stands says nothing of the ayah he asked for
      if (_opening) return;
      if (i != null && i >= 0 && i < _queue.length) {
        currentG = _queue[i];
        notifyListeners();
      }
    });
    Reciters.I.addListener(_onReciterChanged);
    // the place in the file every few hundredths of a second, so the next ayah lights the moment it begins
    // (the default stream of the player may wait a fifth of a second on a long surah)
    player
        .createPositionStream(steps: 1 << 20, minPeriod: const Duration(milliseconds: 30), maxPeriod: const Duration(milliseconds: 50))
        .listen((pos) {
      _tick(pos);
      final t = _timing;
      // while another recitation is being opened (its file and timings are on their way), the old sound
      // still runs: its place must not light its ayah again, nor carry the mushaf back to its page
      if (t == null || !active || _opening) return;
      final ms = pos.inMilliseconds + kSoundLead;
      if (_stopAtMs != null && ms - kSoundLead >= _stopAtMs!) {
        if (_loopFromMs != null) {
          player.seek(Duration(milliseconds: _loopFromMs!));
        } else {
          stop();
        }
        return;
      }
      // a reciter's timings may name an ayah past the surah's last (a closing stretch numbered as one more): it is
      // no ayah. At the end of الناس it named the 6237th of 6236, and the watch page broke on it (seen on 2026.12.95)
      final count = _timedSurah >= 1 && _timedSurah <= 114 ? QuranData.I.surahCount[_timedSurah] : 0;
      for (final e in t) {
        if (e[0] >= 1 && e[0] <= count && ms >= e[1] && ms < e[2]) {
          final g = QuranData.I.gOf(_timedSurah, e[0]);
          if (g != currentG) {
            currentG = g;
            notifyListeners();
          }
          break;
        }
      }
    });
    // «completed» is reported again when the player is stopped to load what comes next; counting it
    // twice made the listening jump over a surah (الفاتحة then آل عمران), so only the first one counts.
    var wasDone = false;
    player.playerStateStream.listen((st) {
      final done = st.processingState == ProcessingState.completed;
      if (done && !wasDone) {
        wasDone = true;
        _onCompleted();
      } else if (!done) {
        wasDone = false;
      }
      notifyListeners();
    });
  }

  /// The first store held الأعراف and الأنفال of الشيخ يحيى الحجوري under each other's numbers.
  /// What a phone brought of the two then is removed, once, and comes again from the right files;
  /// their remembered lengths go with them.
  Future<void> _dropSwappedHajuri() async {
    if (kIsWeb || _docs.isEmpty) return;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('hajuri78') == true) return;
      final r = Reciters.I.hajuri;
      for (final s in const [7, 8]) {
        final f = File(localSurah(r, s));
        if (await f.exists()) await f.delete();
      }
      await p.remove('sd:${r.id}');
      await p.setBool('hajuri78', true);
    } catch (_) {}
  }

  /// The room left on the phone, in bytes; null where it cannot be known.
  Future<int?> freeRoom() async {
    try {
      if (kIsWeb) return null;
      final ch = defaultTargetPlatform == TargetPlatform.android ? 'tibyan/icon' : (defaultTargetPlatform == TargetPlatform.iOS ? 'tibyan/mosques' : '');
      if (ch.isEmpty) return null;
      final n = await MethodChannel(ch).invokeMethod<num>('free');
      return n == null || n < 0 ? null : n.toInt();
    } catch (_) {
      return null;
    }
  }

  static bool _isFull(Object e) => e is FileSystemException && (e.osError?.errorCode == 28 || '$e'.contains('No space'));
  static FileSystemException _full() => const FileSystemException('No space left on device', '', OSError('No space left on device', 28));

  /// Whether the network answers now; true where that cannot be asked.
  Future<bool> _online() async {
    if (kIsWeb) return true;
    try {
      final l = await InternetAddress.lookup('cdn.mp3quran.net').timeout(const Duration(seconds: 5));
      return l.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// What went wrong, said as it is: the phone is full, the network is away, or the recording did not open.
  Future<String> _why(Object e, String what) async {
    if (_isFull(e)) return kNoRoom;
    if (!await _online()) return '$what، تأكد من الاتصال بالإنترنت';
    return '$what. حاول مرة أخرى بعد قليل';
  }

  /// Opens a recording for the asking number [k]. When one reciter is chosen upon another, the stopping of the one
  /// left can reach the player late and cut short the opening of the one asked for: that is no fault of the
  /// recording, and it is opened again. (Taken for a fault, it left the player closed, with no sound.)
  Future<Duration?> _load(int k, AudioSource Function() src, {Duration? at, int? index}) async {
    for (var i = 0;; i++) {
      try {
        return await player.setAudioSource(src(), initialPosition: at, initialIndex: index);
      } on PlayerInterruptedException {
        if (k != _open || i >= 4) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 60 * (i + 1)));
        if (k != _open) rethrow;
      }
    }
  }

  /// A playing that did not open: nothing is left as if it played, and its true reason is said.
  Future<void> _failed(int k, Object e, String what, void Function() clear) async {
    // what was asked for is remembered a little: another reciter chosen now takes it up from the same place
    if (customTitle == null) _wanted = (g: currentG, to: _reqTo, cont: _reqCont, s: surahPlaying, at: DateTime.now());
    _opening = false;
    active = false;
    clear();
    notifyListeners();
    // the recitation that was being left does not go on sounding behind a player that is closed
    unawaited(player.stop().catchError((_) {}));
    final w = await _why(e, what);
    if (k != _open) return;
    error = w;
    notifyListeners();
  }

  /// A recording kept on the phone and whole enough to be one: a file left empty by a full phone is as none.
  bool _kept(String path) {
    try {
      final f = File(path);
      return f.existsSync() && f.lengthSync() > 1024;
    } catch (_) {
      return false;
    }
  }

  /// Written whole or not at all: under another name first, then given its own.
  Future<void> _put(File f, List<int> bytes) async {
    final t = File('${f.path}.tmp');
    try {
      await t.writeAsBytes(bytes, flush: true);
      await t.rename(f.path);
    } catch (_) {
      try {
        if (await t.exists()) await t.delete();
      } catch (_) {}
      rethrow;
    }
  }

  /// Whether the recording's files are of a bitrate that changes: there a jump into the middle lands
  /// seconds off unless the phone reads the file's real timing first (الشيخ يحيى الحجوري, and what the Chroma site keeps).
  bool _loose(Reciter r) => r.id == Reciters.I.hajuri.id || (r.readId ?? 0) >= 90000;

  String _safe(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
  String _dir(Reciter r) => '$_docs/audio/${_safe(r.id)}';
  String localAyah(Reciter r, int s, int a) => '${_dir(r)}/${pad3(s)}${pad3(a)}.mp3';
  String localSurah(Reciter r, int s) => '${_dir(r)}/${pad3(s)}.mp3';

  int _tagN = 0;

  /// Every source carries a title so it shows on the lock screen and in the notification.
  ///
  /// [precise]: a whole surah whose words are lit by their times. Such files are of variable bitrate, and
  /// a phone that jumps into the middle of one only guesses where it landed (seconds off, deep in a long
  /// surah), so the lit word ran behind the voice. Here the phone reads the file's real timing instead:
  /// when the file is on the phone, always; from the network only on the iPhone and only for the files that
  /// need it ([fromNet]), since it reads the whole file before the first sound and a long surah then waits long.
  AudioSource _src(String local, String url, String title, String artist, {bool precise = false, bool fromNet = true}) {
    final tag = MediaItem(id: '${_tagN++}:$url', title: title, artist: artist, album: 'تبيان القرآن', artUri: _art);
    final here = _docs.isNotEmpty && _kept(local);
    if (precise && (here || fromNet)) {
      return ProgressiveAudioSource(here ? Uri.file(local) : Uri.parse(url),
          tag: tag,
          options: ProgressiveAudioSourceOptions(
            darwinAssetOptions: const DarwinAssetOptions(preferPreciseDurationAndTiming: true),
            // 4: the extractor's index seeking (a time-to-byte map built as the file is read)
            androidExtractorOptions: here ? const AndroidExtractorOptions(mp3Flags: 4) : null,
          ));
    }
    if (here) return AudioSource.file(local, tag: tag);
    return AudioSource.uri(Uri.parse(url), tag: tag);
  }

  bool isSurahDownloaded(Reciter r, int s) {
    if (_docs.isEmpty) return false;
    if (r.perAyah) {
      final q = QuranData.I;
      return _kept(localAyah(r, s, q.surahCount[s])) && _kept(localAyah(r, s, 1));
    }
    return _kept(localSurah(r, s));
  }

  /// Plays ayahs [fromG..toG] with the current reciter.
  /// [reciter]: a recitation for this playing only (the guided memorizing), the chosen one untouched.
  Future<void> playRange(int fromG, int toG, {bool continueAfter = false, bool forceAyah = false, Reciter? reciter}) async {
    // asked for from a reciter who has not recorded this surah: it is said, and whatever plays goes on
    {
      final a = reciter ?? Reciters.I.current;
      if (a.timed && !forceAyah && !a.hasSurah(QuranData.I.ayahs[fromG].s)) return _lacks();
    }
    customTitle = null;
    _selId = Reciters.I.currentId;
    _reqTo = toG;
    _reqCont = continueAfter;
    var r = reciter ?? Reciters.I.current;
    if (reciter == null && !forceAyah && r.perAyah && AppSettings.I.repeatAyah <= 1) {
      // Prefer the continuous recording of the same reciter so the recitation sounds natural.
      final t = Reciters.I.timedFor(r);
      final s = QuranData.I.ayahs[fromG].s;
      // unless what he brought to his phone is this one, ayah by ayah: that is what plays, with no network
      if (t != null && t.hasSurah(s) && (!isSurahDownloaded(r, s) || isSurahDownloaded(t, s))) {
        await _playTimed(t, fromG, toG, continueAfter, fallback: true);
        return;
      }
    }
    final q = QuranData.I;
    error = null;
    if (r.timed) {
      if (forceAyah) {
        r = Reciters.I.perAyah.first;
      } else {
        await _playTimed(r, fromG, toG, continueAfter);
        return;
      }
    }
    _timing = null;
    if (!r.perAyah) {
      await playSurah(q.ayahs[fromG].s);
      return;
    }
    final st = AppSettings.I;
    final rep = st.repeatAyah.clamp(1, 100);
    final rng = st.repeatRange;
    final rounds = rng == 0 ? 1 : rng.clamp(1, 100);
    final children = <AudioSource>[];
    final queue = <int>[];
    for (var k = 0; k < rounds; k++) {
      for (var g = fromG; g <= toG; g++) {
        final ay = q.ayahs[g];
        if (ay.a == 1 && ay.s != 1 && ay.s != 9 && k == 0) {
          // basmala before the surah
          children.add(_src(localAyah(r, 1, 1), r.ayahUrl(1, 1), '${surahName(ay.s)}: ${ay.a}', r.name));
          queue.add(g);
        }
        for (var i = 0; i < rep; i++) {
          children.add(_src(localAyah(r, ay.s, ay.a), r.ayahUrl(ay.s, ay.a), '${surahName(ay.s)}: ${ay.a}', r.name));
          queue.add(g);
        }
      }
    }
    _queue = queue;
    _lastG = toG;
    _continue = continueAfter && rng == 1 && st.continueNext;
    surahPlaying = null;
    playingReciter = r;
    active = true;
    currentG = fromG;
    final k = _begin();
    notifyListeners();
    _maybeAsk(r, q.ayahs[fromG].s, continueAfter);
    try {
      await player.stop();
      await player.setLoopMode(rng == 0 ? LoopMode.all : LoopMode.off);
      await player.setSpeed(st.speed);
      if (k != _open) return;
      await _load(k, () => ConcatenatingAudioSource(children: children), index: 0);
      if (k != _open) return;
      _opening = false;
      player.play();
    } catch (e) {
      if (k != _open) return;
      await _failed(k, e, 'تعذّر تشغيل التلاوة', () => currentG = null);
    }
  }

  Future<void> playSurah(int s, {Reciter? reciter, bool again = false}) async {
    final r = reciter ?? Reciters.I.current;
    _selId = r.id;
    final q = QuranData.I;
    if (!r.hasSurah(s)) return _lacks();
    error = null;
    if (r.perAyah || r.timed) {
      if (reciter != null && Reciters.I.currentId != r.id) Reciters.I.select(r.id);
      await playRange(q.surahStart[s], q.surahEndG(s), continueAfter: true);
      return;
    }
    _timing = null;
    _queue = [];
    currentG = null;
    surahPlaying = s;
    playingReciter = r;
    _continue = AppSettings.I.continueNext;
    active = true;
    final k = _begin();
    notifyListeners();
    _maybeAsk(r, s, true);
    try {
      await player.stop();
      await player.setLoopMode(AppSettings.I.repeatRange == 0 ? LoopMode.one : LoopMode.off);
      await player.setSpeed(AppSettings.I.speed);
      if (k != _open) return;
      final len = await _load(k, () => _src(localSurah(r, s), r.surahUrl(s), 'سورة ${surahName(s)}', r.name, precise: WordTiming.I.has(r), fromNet: _loose(r)));
      if (len != null) SurahDur.I.record(r, s, len);
      if (k != _open) return;
      _opening = false;
      player.play();
    } catch (e) {
      if (k != _open) return;
      if (!again && e is PlayerException && _dropBroken(r, s)) {
        // the copy on the phone did not open: it is dropped, and the surah comes from the network
        noAsk = true;
        return playSurah(s, reciter: reciter, again: true);
      }
      await _failed(k, e, 'تعذّر تشغيل السورة', () => surahPlaying = null);
    }
  }

  /// A whole surah kept on the phone that did not open is removed, so the next try takes it from the network.
  bool _dropBroken(Reciter r, int s) {
    try {
      if (_docs.isEmpty || r.perAyah) return false;
      final f = File(localSurah(r, s));
      if (!f.existsSync()) return false;
      f.deleteSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Where each ayah of a surah starts and ends in this reciter's whole-surah recording ([ayah, startMs, endMs]).
  Future<List<List<int>>?> timingFor(Reciter r, int s) => _loadTiming(r, s);

  Future<List<List<int>>?> _loadTiming(Reciter r, int s) async {
    final key = '${r.id}|$s';
    if (_timingCache.containsKey(key)) return _timingCache[key];
    if (r.id == kMukhtasarId) {
      // the starts of the ayahs inside the recorded tafsir come with the app
      try {
        _mukhtasar ??= jsonDecode(await rootBundle.loadString('assets/gharib/mukhtasar_times.json')) as Map<String, dynamic>;
        final l = _mukhtasar!['$s'] as List?;
        if (l == null || l.isEmpty) return null;
        final out = <List<int>>[];
        for (var i = 0; i < l.length; i++) {
          final st = ((l[i] as num) * 1000).round();
          final en = i + 1 < l.length ? ((l[i + 1] as num) * 1000).round() : 1 << 30;
          out.add([i + 1, st, en]);
        }
        return _timingCache[key] = out;
      } catch (_) {
        return null;
      }
    }
    // the times of all the reciters are inside the app: nothing is asked of the network for them
    final inside = await AyahTimes.of(r.readId, s);
    if (inside != null) return _timingCache[key] = inside;
    File? f;
    if (_docs.isNotEmpty) f = File('$_docs/timing_${_safe(r.id)}_$s.json');
    List<List<int>>? read(String body) {
      try {
        final j = jsonDecode(body);
        final list = j is List ? j : ((j as Map)['data'] ?? j['timing'] ?? []) as List;
        final out = <List<int>>[];
        for (final e in list) {
          final m = e as Map<String, dynamic>;
          out.add([
            (m['ayah'] as num).toInt(),
            (m['start_time'] as num).toInt(),
            (m['end_time'] as num).toInt(),
          ]);
        }
        return out.isEmpty ? null : out;
      } catch (_) {
        return null;
      }
    }

    try {
      if (f != null && await f.exists()) {
        final out = read(await f.readAsString());
        if (out != null) return _timingCache[key] = out;
        // what was kept is not whole (a phone that was full, a write cut short): it is dropped and brought again
        await f.delete();
      }
    } catch (_) {}
    try {
      final res = await http
          .get(Uri.parse((r.readId ?? 0) >= 90000
              // a recitation the Chroma site keeps itself: its ayah times are there
              ? 'https://chromaquran.com/rt/${r.id.split(':').last}/${pad3(s)}.json'
              : 'https://mp3quran.net/api/v3/ayat_timing?surah=$s&read=${r.readId}'))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) return null;
      final body = utf8.decode(res.bodyBytes);
      final out = read(body);
      if (out == null) return null;
      try {
        if (f != null) await _put(f, utf8.encode(body));
      } catch (_) {}
      return _timingCache[key] = out;
    } catch (_) {
      return null;
    }
  }

  Future<void> _playTimed(Reciter r, int fromG, int toG, bool continueAfter, {bool fallback = false, bool again = false}) async {
    final q = QuranData.I;
    final st = AppSettings.I;
    final s = q.ayahs[fromG].s;
    final a1 = q.ayahs[fromG].a;
    final a2 = q.ayahs[toG].s == s ? q.ayahs[toG].a : q.surahCount[s];
    _queue = [];
    surahPlaying = null;
    playingReciter = r;
    active = true;
    currentG = fromG;
    _lastG = q.gOf(s, a2);
    _continue = continueAfter && st.repeatRange == 1 && st.continueNext;
    final k = _begin();
    notifyListeners();
    final t = await _loadTiming(r, s);
    if (k != _open) return;
    // the surah is on the phone but its ayah times are not (brought before they were kept with it), and there
    // is no network to ask for them: it is heard whole, as it is, rather than not at all
    final kept = t == null && isSurahDownloaded(r, s);
    final away = kept && !await _online();
    if (k != _open) return;
    if (t == null && fallback && !away) {
      await playRange(fromG, toG, continueAfter: continueAfter, forceAyah: true);
      return;
    }
    if (t == null) _heldG = fromG;
    if (kept) return _playKept(r, s, k);
    // no one has timed this surah of his: asked for to its end, it is heard whole, without the light on its ayahs
    if (t == null && a2 >= q.surahCount[s]) {
      _maybeAsk(r, s, continueAfter);
      return _playKept(r, s, k);
    }
    if (t == null) {
      await _failed(k, Exception('timing'), 'تعذّر تحميل توقيت الآيات لهذا القارئ', () => currentG = null);
      return;
    }
    _maybeAsk(r, s, continueAfter);
    int startOf(int a) {
      for (final e in t) {
        if (e[0] == a) return e[1];
      }
      return 0;
    }

    int endOf(int a) {
      for (final e in t) {
        if (e[0] == a) return e[2];
      }
      return 1 << 30;
    }

    final whole = a2 >= q.surahCount[s];
    final from = a1 <= 1 ? 0 : startOf(a1);
    try {
      await player.stop();
      _timing = null;
      await player.setLoopMode(st.repeatRange == 0 && whole && a1 <= 1 ? LoopMode.one : LoopMode.off);
      await player.setSpeed(st.speed);
      if (k != _open) return;
      final len = await _load(k, () => _src(localSurah(r, s), r.surahUrl(s), 'سورة ${surahName(s)}', r.name, precise: true, fromNet: _loose(r)), at: Duration(milliseconds: from));
      if (len != null) SurahDur.I.record(r, s, len);
      if (k != _open) return;
      _opening = false;
      _timedSurah = s;
      _stopAtMs = whole ? null : endOf(a2);
      _loopFromMs = st.repeatRange == 0 && !whole ? from : null;
      _timing = t;
      player.play();
    } catch (e) {
      if (k != _open) return;
      if (!again && e is PlayerException && _dropBroken(r, s)) {
        noAsk = true;
        return _playTimed(r, fromG, toG, continueAfter, fallback: fallback, again: true);
      }
      await _failed(k, e, 'تعذّر تشغيل التلاوة', () {
        currentG = null;
        _timing = null;
      });
    }
  }

  /// A surah kept on the phone (or one no one has timed), from its beginning, without the light that follows its ayahs.
  Future<void> _playKept(Reciter r, int s, int k) async {
    _timing = null;
    currentG = null;
    surahPlaying = s;
    notifyListeners();
    try {
      await player.stop();
      await player.setLoopMode(AppSettings.I.repeatRange == 0 ? LoopMode.one : LoopMode.off);
      await player.setSpeed(AppSettings.I.speed);
      if (k != _open) return;
      final len = await _load(k, () => _src(localSurah(r, s), r.surahUrl(s), 'سورة ${surahName(s)}', r.name, precise: true, fromNet: false));
      if (len != null) SurahDur.I.record(r, s, len);
      if (k != _open) return;
      _opening = false;
      player.play();
    } catch (e) {
      if (k != _open) return;
      await _failed(k, e, 'تعذّر تشغيل السورة', () => surahPlaying = null);
    }
  }

  Future<void> _seekAyah(int delta) async {
    final t = _timing;
    if (t == null) return;
    final cur = currentG == null ? 1 : QuranData.I.ayahs[currentG!].a;
    final target = cur + delta;
    for (final e in t) {
      if (e[0] == target) {
        await player.seek(Duration(milliseconds: e[1]));
        return;
      }
    }
  }

  /// A short sound of the app's own (tasmee beginning or ending). Returns when it has sounded.
  Future<void> chime(String name) async {
    if (active) return; // a recitation is playing: leave it alone
    try {
      _queue = [];
      _continue = false;
      _timing = null;
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(
          AudioSource.asset('assets/sounds/$name.wav', tag: MediaItem(id: 'chime:${_tagN++}', title: 'تسميع', album: 'تبيان القرآن')));
      await player.play().timeout(const Duration(seconds: 2));
      await player.stop();
    } catch (_) {}
  }

  /// A short recording kept inside the app, by its path (the letters of «وضع الأطفال»). Returns when it
  /// has sounded; false when it could not be played.
  Future<bool> clip(String asset) async {
    try {
      if (active) await stop();
      _queue = [];
      _continue = false;
      _timing = null;
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(AudioSource.asset(asset, tag: MediaItem(id: 'clip:${_tagN++}', title: 'وضع الأطفال', album: 'تبيان القرآن')));
      await player.play().timeout(const Duration(seconds: 4));
      await player.stop();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool _clipOn = false;

  /// A recording kept on the phone (the children's lessons), heard to its end. False when it could not be, or when
  /// something else took its place.
  Future<bool> clipFile(String path, {Duration limit = const Duration(seconds: 40)}) async {
    try {
      if (active) await stop();
      _queue = [];
      _continue = false;
      _timing = null;
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(AudioSource.uri(Uri.file(path), tag: MediaItem(id: 'clip:${_tagN++}', title: 'وضع الأطفال', album: 'تبيان القرآن')));
      _clipOn = true;
      await player.play().timeout(limit);
      final whole = _clipOn;
      _clipOn = false;
      await player.stop();
      return whole;
    } catch (_) {
      _clipOn = false;
      return false;
    }
  }

  Future<void> clipStop() async {
    if (!_clipOn) return;
    _clipOn = false;
    try {
      await player.stop();
    } catch (_) {}
  }

  /// The clip of his own voice that is in the player now (its path), for the bar that shows it.
  final ValueNotifier<String?> mine = ValueNotifier<String?>(null);

  /// His own voice at a mistake, kept on the phone. It is not a recitation: nothing of the mushaf follows it.
  Future<void> playMine(String path, {Duration? from}) async {
    try {
      if (active) await stop();
      _queue = [];
      _continue = false;
      _timing = null;
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(AudioSource.uri(Uri.file(path), tag: MediaItem(id: 'mine:${_tagN++}', title: 'أخطائي', album: 'تبيان القرآن')), initialPosition: from);
      mine.value = path;
      await player.play();
      if (mine.value == path && player.processingState == ProcessingState.completed) {
        mine.value = null;
        await player.stop();
      }
    } catch (_) {
      mine.value = null;
    }
  }

  /// The whole adhan of a muezzin, from the library, for hearing him before choosing him.
  Future<bool> playAdhan(String id, String name) async {
    try {
      _queue = [];
      _continue = false;
      _timing = null;
      surahPlaying = null;
      currentG = null;
      customTitle = 'الأذان • $name';
      await player.stop();
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(AudioSource.uri(Uri.parse('$kLibraryUrl/adhan/$id.mp3'),
          tag: MediaItem(id: 'adhan:$id:${_tagN++}', title: 'الأذان', artist: name, album: 'تبيان القرآن', artUri: _art)));
      player.play();
      notifyListeners();
      return true;
    } catch (_) {
      customTitle = null;
      return false;
    }
  }

  /// One ayah by the given reciter and nothing after it (the prompter in tasmee). Returns when
  /// it has been read to its end; false when it could not be played.
  Future<bool> promptAyah(Reciter r, int g) async {
    final ay = QuranData.I.ayahs[g];
    customTitle = null;
    _timing = null;
    _queue = [g];
    _lastG = g;
    _continue = false;
    surahPlaying = null;
    playingReciter = r;
    active = true;
    currentG = g;
    error = null;
    notifyListeners();
    try {
      await player.stop();
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      await player.setAudioSource(_src(localAyah(r, ay.s, ay.a), r.ayahUrl(ay.s, ay.a), '${surahName(ay.s)}: ${ay.a}', r.name));
      await player.play();
      return true;
    } catch (_) {
      active = false;
      currentG = null;
      notifyListeners();
      return false;
    }
  }

  void _onCompleted() {
    mine.value = null;
    final cont = _continue;
    final r = playingReciter;
    final q = QuranData.I;
    if (cont && r != null) {
      if (surahPlaying != null) {
        var next = surahPlaying! + 1;
        while (next <= 114 && !r.hasSurah(next)) {
          next++;
        }
        if (next <= 114) {
          _auto = true;
          playSurah(next, reciter: r);
          return;
        }
      } else if (_lastG >= 0 && _lastG < 6235) {
        var nextG = _lastG + 1;
        var s = q.ayahs[nextG].s;
        // a surah the reciter has not recorded is passed over
        final now = Reciters.I.current;
        if (now.timed) {
          while (s <= 114 && !now.hasSurah(s)) {
            s++;
            if (s <= 114) nextG = q.surahStart[s];
          }
        }
        if (s <= 114) {
          _auto = true;
          playRange(nextG, q.surahEndG(s), continueAfter: true);
          return;
        }
      }
    }
    active = false;
    currentG = null;
    surahPlaying = null;
    player.stop();
    notifyListeners();
  }

  /// Plays any single recording (e.g. a recorded tafsir lesson).
  String? customTitle, customSub;
  /// [backup] is a second copy of the same recording: it is used by itself, without
  /// asking, when the first address does not answer.
  Future<void> playUrl(String url, String title, String sub, {String? backup}) async {
    error = null;
    _timing = null;
    _queue = [];
    _continue = false;
    currentG = null;
    surahPlaying = null;
    customTitle = title;
    customSub = sub;
    active = true;
    final k = _begin();
    notifyListeners();
    try {
      await player.stop();
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(AppSettings.I.speed);
      Future<void> open(String u) => _load(k, () => AudioSource.uri(Uri.parse(u.replaceFirst('http://', 'https://')),
              tag: MediaItem(id: '${_tagN++}:$u', title: sub, artist: title, album: 'تبيان القرآن', artUri: _art)))
          .timeout(const Duration(seconds: 25));
      try {
        await open(url);
      } catch (_) {
        if (backup == null || k != _open) rethrow;
        await player.stop();
        await open(backup);
      }
      if (k != _open) return;
      _opening = false;
      player.play();
    } catch (e) {
      if (k != _open) return;
      await _failed(k, e, 'تعذّر تشغيل التسجيل', () => customTitle = null);
    }
  }

  /// The ayah asked for of a surah that is heard whole because no one has timed it: a reciter chosen after
  /// this one begins from it.
  int? _heldG;

  /// What was asked for and did not come, and when.
  ({int? g, int to, bool cont, int? s, DateTime at})? _wanted;

  /// The reciter asked for has not recorded this surah: it is said, and nothing that plays is touched.
  Future<void> _lacks() async {
    noAsk = false;
    _auto = false;
    error = null;
    notifyListeners();
    error = 'هذه السورة غير متوفرة بصوت هذا القارئ';
    notifyListeners();
  }

  String _selId = '';
  int _reqTo = 0;
  bool _reqCont = false;

  /// Changing the reciter while listening continues from the same ayah in the new voice.
  void _onReciterChanged() {
    final id = Reciters.I.currentId;
    if (id == _selId) return;
    final was = _selId;
    _selId = id;
    if (customTitle != null) return;
    final q = QuranData.I;
    if (!active) {
      // the one before him did not open: what was asked for goes on with this one
      final w = _wanted;
      if (w == null || DateTime.now().difference(w.at).inMinutes >= 2) return;
      if (w.g != null) {
        playRange(w.g!, w.to >= w.g! ? w.to : q.surahEndG(q.ayahs[w.g!].s), continueAfter: w.cont);
      } else if (w.s != null) {
        playSurah(w.s!);
      }
      return;
    }
    // he has not recorded the surah now heard: the voice heard goes on, and stays the chosen one
    final now = nowSurah;
    if (now != null && !Reciters.I.current.hasSurah(now)) {
      if (was.isNotEmpty && Reciters.I.byId(was) != null) {
        _selId = was;
        Reciters.I.select(was);
      }
      _lacks();
      return;
    }
    if (currentG != null) {
      final g = currentG!;
      final to = _reqTo >= g ? _reqTo : q.surahEndG(q.ayahs[g].s);
      playRange(g, to, continueAfter: _reqCont);
    } else if (surahPlaying != null) {
      final s = surahPlaying!;
      final r = Reciters.I.current;
      if (r.perAyah || r.timed) {
        final h = _heldG;
        playRange(h != null && q.ayahs[h].s == s ? h : q.surahStart[s], q.surahEndG(s), continueAfter: true);
      } else {
        playSurah(s);
      }
    }
  }

  Timer? _sleep;
  /// The file being played holds the whole surah (a continuous recitation timed by ayah).
  bool get wholeFile => _timing != null;

  /// Where the current ayah lies in the file being played (ms), when it is known.
  (int, int)? ayahSpan() {
    final g = currentG;
    if (g == null) return null;
    final t = _timing;
    if (t != null) {
      final a = QuranData.I.ayahs[g].a;
      for (final e in t) {
        if (e[0] == a) return (e[1], e[2]);
      }
      return null;
    }
    final d = player.duration?.inMilliseconds ?? 0;
    return d > 0 ? (0, d) : null;
  }

  /// How far the reciter is through the ayah he is reading (0 to 1), as well as it can be known.
  double ayahProgress() {
    final ms = player.position.inMilliseconds;
    final t = _timing;
    final g = currentG;
    if (t != null && g != null) {
      final a = QuranData.I.ayahs[g].a;
      for (final e in t) {
        if (e[0] == a && e[2] > e[1]) return ((ms - e[1]) / (e[2] - e[1])).clamp(0.0, 1.0).toDouble();
      }
      return 0;
    }
    final d = player.duration?.inMilliseconds ?? 0;
    return d <= 0 ? 0 : (ms / d).clamp(0.0, 1.0).toDouble();
  }

  DateTime? sleepAt;

  /// Stops the recitation after [minutes] (0 cancels).
  void setSleep(int minutes) {
    _sleep?.cancel();
    sleepAt = null;
    if (minutes > 0) {
      sleepAt = DateTime.now().add(Duration(minutes: minutes));
      _sleep = Timer(Duration(minutes: minutes), () {
        sleepAt = null;
        stop();
      });
    }
    notifyListeners();
  }

  bool get looping => player.loopMode != LoopMode.off || _loopFromMs != null;

  /// Repeat what is playing without end, or play it once.
  Future<void> toggleLoop() async {
    final on = !looping;
    AppSettings.I.repeatRange = on ? 0 : 1;
    if (!on) _loopFromMs = null;
    if (_timing != null && _stopAtMs != null) {
      // a part of a surah: loop by seeking back to its start
      if (on) {
        final a = currentG == null ? 1 : QuranData.I.ayahs[currentG!].a;
        _loopFromMs = _timing!.firstWhere((e) => e[0] == a, orElse: () => _timing!.first)[1];
      }
    } else {
      await player.setLoopMode(!on ? LoopMode.off : (_queue.isEmpty ? LoopMode.one : LoopMode.all));
    }
    if (on) _continue = false;
    notifyListeners();
  }

  Future<void> toggle() async {
    if (player.playing) {
      await player.pause();
    } else {
      player.play();
    }
    notifyListeners();
  }

  Future<void> stop() async {
    mine.value = null;
    customTitle = null;
    _continue = false;
    _timing = null;
    _open++;
    _opening = false;
    _wanted = null;
    askWay = false;
    await player.stop();
    active = false;
    currentG = null;
    surahPlaying = null;
    notifyListeners();
  }

  /// Two presses on the earphones (or the arrows of the locked screen): the next surah of the same reciter;
  /// three presses: the one before. While a few ayat alone are heard, to be memorized, it moves by the ayah.
  bool canStepSurah(int d) => active && customTitle == null && playingReciter != null && _stepTo(d) != null;

  bool get _part => surahPlaying == null && !_reqCont;

  int? _stepTo(int d) {
    final s = nowSurah, r = playingReciter;
    if (s == null || r == null) return null;
    if (_part) return s;
    var n = s + d;
    while (n >= 1 && n <= 114 && !r.hasSurah(n)) {
      n += d;
    }
    return n >= 1 && n <= 114 ? n : null;
  }

  Future<void> stepSurah(int d) async {
    final n = canStepSurah(d) ? _stepTo(d) : null;
    if (n == null) return;
    if (_part) return d > 0 ? next() : previous();
    final q = QuranData.I;
    _auto = true;
    if (surahPlaying != null) return playSurah(n, reciter: playingReciter);
    await playRange(q.surahStart[n], q.surahEndG(n), continueAfter: true);
  }

  Future<void> next() async {
    if (_timing != null) {
      await _seekAyah(1);
      return;
    }
    if (surahPlaying != null) {
      final n = _stepTo(1);
      if (n != null) await playSurah(n, reciter: playingReciter);
      return;
    }
    if (player.hasNext) {
      final cur = currentG;
      // skip repeats of the same ayah
      var idx = player.currentIndex ?? 0;
      while (idx < _queue.length - 1 && _queue[idx] == cur) {
        idx++;
      }
      await player.seek(Duration.zero, index: idx);
    }
  }

  Future<void> previous() async {
    if (_timing != null) {
      await _seekAyah(-1);
      return;
    }
    if (surahPlaying != null) {
      final n = _stepTo(-1);
      if (n != null) await playSurah(n, reciter: playingReciter);
      return;
    }
    if (_queue.isEmpty) return;
    final cur = currentG;
    var idx = (player.currentIndex ?? 0).clamp(0, _queue.length - 1);
    while (idx > 0 && _queue[idx] == cur) {
      idx--;
    }
    final target = _queue[idx];
    while (idx > 0 && _queue[idx - 1] == target) {
      idx--;
    }
    await player.seek(Duration.zero, index: idx);
  }

  Future<void> setSpeed(double v) async {
    AppSettings.I.speed = v;
    await player.setSpeed(v);
    notifyListeners();
  }

  /// [quiet]: brought by the app itself ahead of its time; if it does not come, nothing is said of it.
  Future<void> downloadSurah(Reciter r, int s, {bool quiet = false}) async {
    final key = '${r.id}|$s';
    if (downloads.containsKey(key) || _docs.isEmpty) return;
    // in the place of a surah he has not recorded the site gives another reciter's: it is never kept under his name
    if (!r.hasSurah(s)) return quiet ? null : _lacks();
    // brought by the app itself, it is let go once heard; asked for by him, it stays
    if (!quiet) {
      await _mark(key, false);
    } else if (!isSurahDownloaded(r, s)) {
      await _mark(key, true);
    }
    if (!quiet) error = null;
    downloads[key] = 0;
    notifyListeners();
    try {
      // a phone nearly full is told so before anything is brought
      final room = await freeRoom();
      if (room != null && room < 30 * 1024 * 1024) throw _full();
      await Directory(_dir(r)).create(recursive: true);
      if (r.perAyah) {
        final n = QuranData.I.surahCount[s];
        for (var a = 1; a <= n; a++) {
          final f = File(localAyah(r, s, a));
          if (!_kept(f.path)) {
            final res = await http.get(Uri.parse(r.ayahUrl(s, a))).timeout(const Duration(seconds: 60));
            if (res.statusCode != 200) throw Exception('http');
            await _put(f, res.bodyBytes);
          }
          downloads[key] = a / n;
          notifyListeners();
        }
        final b = File(localAyah(r, 1, 1));
        if (!_kept(b.path)) {
          final res = await http.get(Uri.parse(r.ayahUrl(1, 1))).timeout(const Duration(seconds: 60));
          if (res.statusCode == 200) await _put(b, res.bodyBytes);
        }
      } else {
        final f = File(localSurah(r, s));
        if (!_kept(f.path)) {
          // written as it comes, so how far it has come is known; it takes its name only when whole.
          // What came before a cut stays, and the next try goes on from there.
          final part = File('${f.path}.part');
          var had = 0;
          try {
            if (await part.exists()) had = await part.length();
          } catch (_) {}
          final client = http.Client();
          IOSink? out;
          var keep = false;
          try {
            final req = http.Request('GET', Uri.parse(r.surahUrl(s)));
            if (had > 0) req.headers['Range'] = 'bytes=$had-';
            final res = await client.send(req).timeout(const Duration(seconds: 60));
            if (res.statusCode != 200 && res.statusCode != 206) throw Exception('http');
            final on = res.statusCode == 206 && had > 0;
            if (!on) had = 0;
            final rest = res.contentLength ?? 0;
            final all = rest > 0 ? had + rest : 0;
            if (room != null && rest > 0 && room < rest + 20 * 1024 * 1024) throw _full();
            var got = had, told = -1;
            out = part.openWrite(mode: on ? FileMode.append : FileMode.write);
            keep = true;
            await for (final b in res.stream.timeout(const Duration(seconds: 60))) {
              out.add(b);
              got += b.length;
              final c = all > 0 ? got * 100 ~/ all : 0;
              if (c != told) {
                told = c;
                if (all > 0) downloads[key] = (got / all).clamp(0.0, 1.0);
                notifyListeners();
              }
            }
            await out.flush();
            await out.close();
            out = null;
            if (got == 0 || (all > 0 && got < all)) throw Exception('cut');
            await part.rename(f.path);
            keep = false;
          } catch (e) {
            // a full phone keeps nothing half-brought: the room goes back to the reader
            if (_isFull(e)) keep = false;
            rethrow;
          } finally {
            try {
              await out?.close();
            } catch (_) {}
            try {
              if (!keep && await part.exists()) await part.delete();
            } catch (_) {}
            client.close();
          }
        }
        // the times of its ayahs are kept beside it, so that without a network it follows them as it does with one
        if (r.timed) await _loadTiming(r, s);
      }
      // and the times of its words, where they are known, so they light with no network too
      await WordTiming.I.keep(r, s).timeout(const Duration(seconds: 40), onTimeout: () {});
    } catch (e) {
      if (!quiet) error = await _why(e, 'تعذّر تنزيل السورة');
    }
    downloads.remove(key);
    notifyListeners();
  }

  // ---------------- what came by itself ----------------

  /// The surahs the app brought by itself, going on from one to the next: "reciter|surah" -> when.
  Map<String, int>? _auto0;
  Future<Map<String, int>> _marks() async {
    final have = _auto0;
    if (have != null) return have;
    final p = await SharedPreferences.getInstance();
    final m = <String, int>{};
    for (final e in p.getStringList('autoBrought') ?? const <String>[]) {
      final i = e.lastIndexOf('|');
      if (i > 0) m[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
    }
    return _auto0 = m;
  }

  Future<void> _mark(String key, bool on) async {
    try {
      final m = await _marks();
      if (on ? m.containsKey(key) : !m.containsKey(key)) return;
      on ? m[key] = DateTime.now().millisecondsSinceEpoch : m.remove(key);
      final p = await SharedPreferences.getInstance();
      await p.setStringList('autoBrought', [for (final e in m.entries) '${e.key}|${e.value}']);
    } catch (_) {}
  }

  /// Lets go of what the app brought by itself, as he chose: once it was heard (the surahs behind the one before
  /// this), after a week, or never. [opening]: the app has just opened, and what is more than a day old was heard.
  Future<void> dropHeard({bool opening = false}) async {
    if (!kStorageOn) return;
    try {
      final days = StorageMap.I.autoDays;
      if (days < 0) return;
      final m = await _marks();
      final now = DateTime.now().millisecondsSinceEpoch;
      final r = playingReciter, s = active ? nowSurah : null;
      for (final e in [...m.entries]) {
        final i = e.key.lastIndexOf('|');
        final id = e.key.substring(0, i), n = int.tryParse(e.key.substring(i + 1)) ?? 0;
        if (downloads.containsKey(e.key)) continue;
        // the one heard now, the one before it and what is made ready after it stay
        if (s != null && r?.id == id && n >= s - 1) continue;
        final old = now - e.value;
        final go = days == 0 ? (old > 86400000 || (!opening && s != null && r?.id == id && n < s - 1)) : old > days * 86400000;
        if (!go) continue;
        for (final x in Reciters.I.everything) {
          if (x.id == id) {
            await deleteSurah(x, n);
            break;
          }
        }
        await _mark(e.key, false);
      }
    } catch (_) {}
  }

  /// The files of a reciter ([safe] is the name of his folder) are leaving the phone: a playing that reads them ends.
  Future<void> leaveFiles(String safe) async {
    final r = playingReciter;
    if (active && r != null && _safe(r.id) == safe && !fromNet) await stop();
    for (final k in [...(await _marks()).keys]) {
      if (_safe(k.substring(0, k.lastIndexOf('|'))) == safe) await _mark(k, false);
    }
  }

  /// What is kept on the phone has changed: the pages that show it are drawn anew.
  void touch() => notifyListeners();

  Future<void> deleteSurah(Reciter r, int s) async {
    unawaited(_mark('${r.id}|$s', false));
    try {
      if (r.perAyah) {
        final n = QuranData.I.surahCount[s];
        for (var a = 1; a <= n; a++) {
          final f = File(localAyah(r, s, a));
          if (await f.exists()) await f.delete();
        }
      } else {
        final f = File(localSurah(r, s));
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    notifyListeners();
  }
}
