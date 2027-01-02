import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher, AppLifecycleState;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/page_route.dart' as pr;
import 'cloud.dart';
import 'settings.dart';

/// One fault as the developer sees it: its key, what failed, where, on which phone, in which version, how
/// many times, and when last.
typedef ErrRow = (String, String, String, String, String, int, int);

/// The faults of the app, told to its developer so he can mend them before readers complain: what failed,
/// on which page, on which kind of phone, and how many times. Nothing of what a reader reads or writes is
/// sent. A fault that shuts the app while it is open is told the next time the app is opened.
class ErrLog with WidgetsBindingObserver {
  ErrLog._();
  static final ErrLog I = ErrLog._();

  /// Watches the pages as they open and close, so a fault can say where the reader was.
  static final NavigatorObserver nav = _Nav();

  static int _sent = 0;
  static String _device = '';
  static SharedPreferences? _p;
  static Route<dynamic>? _top;

  /// Faults that are the network's or the phone's, not the app's: they are not told.
  static const _skip = ['overflowed', 'SocketException', 'ClientException', 'HandshakeException', 'TimeoutException', 'Failed host lookup', 'HTTP request failed', 'Connection closed', 'Connection reset', 'Software caused connection abort', 'PlayerInterruptedException', 'Loading interrupted', 'unavailable', 'network', 'Exception: offline', 'wakelock requires a foreground activity', 'No space left on device', 'invalid selection start', 'recognizerNotAvailable'];

  /// The page in sight now, by its name in the code.
  static String get where {
    final r = _top;
    return r is pr.MaterialPageRoute ? (r.pageName ?? '') : '';
  }

  static Future<void> init() async {
    if (kIsWeb || AppSettings.shots) return;
    try {
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        old?.call(d);
        note(d.exceptionAsString(), d.stack);
      };
      final oldP = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (e, st) {
        note('$e', st);
        return oldP?.call(e, st) ?? false;
      };
      WidgetsBinding.instance.addObserver(I);
      final p = _p = await SharedPreferences.getInstance();
      // the last time, the app ended while it was open and in sight: it was shut by a fault
      final began = p.getInt('errBegan') ?? 0;
      if (p.getBool('errAlive') == true) {
        final at = p.getString('errWhere') ?? '';
        // what that opening knew before it ended, for a phone that does not say why it ended an app (Android 10
        // and older): its memory ran short, or the app hung for a while
        final before = [
          if (began > 0 && (p.getInt('errMem') ?? 0) >= began) 'ضاقت ذاكرة الهاتف قبله',
          if (began > 0 && (p.getInt('errHang') ?? 0) >= began) 'تجمّد قبله',
        ];
        Future.delayed(const Duration(seconds: 6), () async {
          final w = await _why();
          if (w != null) _send('died|$at', ['توقف التطبيق وهو مفتوح', if (w.isNotEmpty) w, ...before].join(' • '), at);
        });
      }
      await p.setInt('errBegan', DateTime.now().millisecondsSinceEpoch);
      _watchHangs();
      // alive only while the app is in sight. The phone also starts it unseen (for a widget, an alert, the
      // player), and when the system ends it then, nothing failed and no reader saw anything
      await p.setBool('errAlive', WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);
      await p.setString('errWhere', '');
    } catch (_) {}
  }

  /// Why the system says the app ended last time (Android 11 and later); null when it was no fault: the reader
  /// shut it himself, or a new version was being put in its place.
  static Future<String?> _why() async {
    if (defaultTargetPlatform != TargetPlatform.android) return '';
    try {
      final v = (await const MethodChannel('tibyan/web').invokeMethod<String>('why') ?? '').split('|');
      final n = int.tryParse(v.first) ?? 0;
      // 8: the reader changed one of the app's permissions in the phone's settings, and the system shuts the app for that
      if (const {8, 10, 11, 15, 16}.contains(n)) return null;
      // how the phone ranked the app when it ended: above 100 it was not the app in sight (it stood behind
      // another, or with its screen off), and the phone's own cleaner took it: no fault of the app
      final rank = v.length >= 4 ? int.tryParse(v.last.trim()) ?? 0 : 0;
      if (rank > 100) return null;
      const names = {2: 'أنهاه النظام', 3: 'امتلأت ذاكرة الهاتف', 4: 'خطأ في التطبيق', 5: 'خطأ في محرّك التطبيق', 6: 'توقف عن الاستجابة', 9: 'استهلك فوق المسموح', 12: 'توقف جزء يعتمد عليه'};
      final d = v.length > 1 ? v[1].trim() : '';
      // a reason with no name here is told by its number, so the developer can look it up
      return [if (names[n] != null) names[n]! else if (n > 0) 'سبب النظام $n', if (d.isNotEmpty) d.length > 120 ? d.substring(0, 120) : d].join(': ');
    } catch (_) {
      return '';
    }
  }

  @override
  void didHaveMemoryPressure() {
    _p?.setInt('errMem', DateTime.now().millisecondsSinceEpoch);
    // what the app keeps ready and can bring again is let go, before the phone shuts the app for its memory
    for (final f in [...onTight]) {
      try {
        f();
      } catch (_) {}
    }
  }

  /// Called when the phone says its memory is short: each lets go of what it can bring again.
  static final List<VoidCallback> onTight = [];

  /// The app's own clock, looked at once a second: where a second took more than five while the app was in
  /// sight, the app had hung, and no reader could touch anything. Told with the page it was on (twice in an
  /// opening at most), and kept, so an ending that follows it is known for what it was.
  static int _beatAt = 0, _hangs = 0;
  static final int _born = DateTime.now().millisecondsSinceEpoch;

  /// What the app is busy bringing now (a name in the code), said beside a hang; and the section in sight.
  static String busy = '';
  static String Function()? section;
  static bool _wasUp = false;
  static void _watchHangs() {
    Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final up = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      final gap = now - _beatAt;
      // only where it was in sight before and after: the phone stills an app that is behind another
      if (_beatAt > 0 && up && _wasUp && gap > 5000 && gap < 120000 && _hangs < 2) {
        _hangs++;
        _p?.setInt('errHang', now);
        // with what the app was busy with, where that is known, and how long after it opened: so the one who mends
        // knows what held it
        note('تجمّد التطبيق لحظات', null, more: ['${gap ~/ 1000} ث', if (busy.isNotEmpty) busy, if (section != null && where.isEmpty) section!(), 'بعد ${((now - _born) ~/ 1000).clamp(0, 99999)} ث من الفتح'].join(' • '));
      }
      _beatAt = now;
      _wasUp = up;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // leaving the app by the reader's own hand is not a fault
    _p?.setBool('errAlive', s == AppLifecycleState.resumed);
  }

  static void _moved() {
    final w = where;
    Future.delayed(const Duration(milliseconds: 600), () {
      final now = where;
      if (now == w || w.isEmpty) _p?.setString('errWhere', now);
    });
  }

  /// A fault caught: told once a day from a phone, and no more than a few in one opening.
  /// [more] is said beside the place, and is no part of what tells one fault from another.
  static void note(String msg, StackTrace? st, {String more = ''}) {
    try {
      if (_sent >= 4 || kIsWeb) return;
      final m = msg.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (m.isEmpty || _skip.any(m.contains)) return;
      var frame = '';
      for (final l in '$st'.split('\n')) {
        final i = l.indexOf('package:smart_mushaf/');
        if (i >= 0) {
          frame = l.substring(i + 21).replaceAll(')', '').trim();
          break;
        }
      }
      // the app as readers have it names no file in its faults, only places in its own code by number:
      // the first of them are kept, so the developer can read from them, with the build's own table, the
      // line that failed
      if (frame.isEmpty) {
        final text = '$st';
        final arch = RegExp(r'arch: (\w+)').firstMatch(text)?.group(1) ?? '';
        var offs = [for (final m in RegExp(r'_kDartIsolateSnapshotInstructions\+(0x[0-9a-f]+)').allMatches(text).take(7)) m.group(1)!];
        // a phone that names its places another way still gives their numbers (an iPhone's fault came with no place at all)
        if (offs.isEmpty) offs = [for (final m in RegExp(r'virt ([0-9a-f]{6,16})').allMatches(text).take(7)) 'v${m.group(1)!.replaceFirst(RegExp('^0+'), '')}'];
        if (offs.isNotEmpty) frame = [if (arch.isNotEmpty) arch, ...offs].join(' ');
      }
      final at = [if (where.isNotEmpty) where, if (frame.isNotEmpty) frame, if (more.isNotEmpty) more].join(' • ');
      _sent++;
      _send('${m.replaceAll(RegExp(r'[0-9]+'), '#')}|$frame|${frame.isEmpty ? where : ''}', m, at);
    } catch (_) {}
  }

  static String _key(String s) {
    // a short steady mark of the fault (FNV-1a), so the same fault from many phones is one line with a count
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return 'e${h.toRadixString(16).padLeft(8, '0')}';
  }

  /// The kind of phone and its system.
  static Future<String> phone() => _dev();

  static Future<String> _dev() async {
    if (_device.isNotEmpty) return _device;
    try {
      final ch = defaultTargetPlatform == TargetPlatform.android ? 'tibyan/icon' : (defaultTargetPlatform == TargetPlatform.iOS ? 'tibyan/mosques' : '');
      if (ch.isNotEmpty) _device = (await MethodChannel(ch).invokeMethod<String>('device') ?? '').trim();
    } catch (_) {}
    if (_device.isEmpty) {
      try {
        _device = '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
      } catch (_) {}
    }
    if (_device.length > 80) _device = _device.substring(0, 80);
    return _device;
  }

  static Future<void> _send(String id, String msg, String at) async {
    try {
      final k = _key(id);
      final p = _p ?? await SharedPreferences.getInstance();
      final day = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
      if (p.getInt('err_$k') == day) return;
      if (!await Cloud.core()) return;
      const ver = String.fromEnvironment('VER', defaultValue: '');
      String cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
      await FirebaseFirestore.instance.collection('errs').doc(k).set({
        'm': cut(msg, 320),
        'w': cut(at, 240),
        'd': await _dev(),
        'v': cut(ver, 24),
        'u': Cloud.I.signedIn ? Cloud.I.uid : '',
        'n': FieldValue.increment(1),
        'at': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      await p.setInt('err_$k', day);
    } catch (_) {}
  }

  /// For the developer: the account each fault last came from, where its reader had entered with one;
  /// by it he can write to him inside the app. Filled when the faults are listed.
  static final Map<String, String> who = {};

  /// For the developer: the faults, the latest first.
  static Future<List<ErrRow>?> list() async {
    try {
      final q = await FirebaseFirestore.instance.collection('errs').orderBy('at', descending: true).limit(200).get();
      final gone = [for (final d in q.docs) if (_over(d.id, d.data())) d.id];
      if (gone.isNotEmpty) unawaited(Future.wait([for (final id in gone) drop(id)]));
      final left = [for (final d in q.docs) if (!gone.contains(d.id)) d];
      who
        ..clear()
        ..addAll({for (final d in left) d.id: '${d.data()['u'] ?? ''}'.trim()});
      return [
        for (final d in left)
          (
            d.id,
            '${d.data()['m'] ?? ''}',
            '${d.data()['w'] ?? ''}',
            '${d.data()['d'] ?? ''}',
            '${d.data()['v'] ?? ''}',
            (d.data()['n'] as num?)?.toInt() ?? 1,
            (d.data()['at'] as num?)?.toInt() ?? 0,
          )
      ];
    } catch (_) {
      return null;
    }
  }

  /// The faults gone over on 2027-01-01, a second time (the 51 papers left, read in the Firebase console), told by
  /// 2027.1.5 or a version before it. Whatever such a version told until then is taken off the list; so is what an old
  /// version still tells of a fault that is mended ([_mended]), or of the drawing's lag. What comes from the versions
  /// after it, or is new, stays. (The going-over before it was the same morning, for 2027.1.1 and before; and on
  /// 2026-12-30, for 2026.12.90 and before.)
  ///
  /// Gone over a third time on 2027-01-02 (the 93 papers, read in the Firebase console), told by 2027.1.20 or a version
  /// before it: the thirteen grave ones were read to their lines with the builds' own tables and mended (see
  /// [_mended]); the hangs now say what held the app; and the lag of the drawing begins anew with the version after.
  static const _until = 1798903600000;
  static const _mended = {
    'e18d43196', 'eebe4c9dd', 'e658b3dec', 'edb754038', 'eec356acd', 'e23f40735', 'e93e4823b', 'e5c512c79', 'ec148f042', 'eac67a7cb', 'eec903cdd', 'e6bab8169',
    'eeed550d8', 'eb69bdfec',
    // 2027-01-01: the ayah after the last of the mushaf (طريقة الحفظ), and the phone with no speech service of its own
    'e70a82711', 'e91f3b852', 'ed3c86c83', 'e29c0d1f5', 'ea491acf7',
    // 2027-01-01, the second going-over: a phone of little memory shut while reciting or in a reciter's surahs (it now
    // listens with one model and keeps fewer pictures), the search page that held a weak phone still as it opened,
    // and «اسأل تبيان» on a phone with no internet
    'ead6ffb37', 'eb7dc1b2c', 'e77d513e2', 'eb5ff8d14',
    // 2027-01-02: «أعد المحاولة» in the arena from a card that had turned away (e33917e17); «تأكيد» pressed twice in
    // the children's road (e54e10b3d); the player on a phone where the service of the background did not rise, which
    // then could not sound at all (e0b89c767, ec92a657d, eeab9b84d); the ayah after the last, from 2026.12.95
    // (e5ab571c4, eca18dd6f); and a long book that held the page still as it opened (e04c3fb25)
    'e33917e17', 'e54e10b3d', 'e0b89c767', 'ec92a657d', 'eeab9b84d', 'e5ab571c4', 'eca18dd6f', 'e04c3fb25',
  };
  static bool _over(String id, Map<String, dynamic> x) => over(id, '${x['v'] ?? ''}', (x['at'] as num?)?.toInt() ?? 0, '${x['m'] ?? ''}');
  static bool over(String id, String ver, int at, String m) {
    final p = ver.split('.').map(int.tryParse).toList();
    final old = p.length != 3 || p.contains(null) || p[0]! * 10000 + p[1]! * 100 + p[2]! <= 2027 * 10000 + 1 * 100 + 20;
    // a phone whose clock runs ahead says a later hour than it is: its lag goes with the rest
    return old && (at <= _until || _mended.contains(id) || m.startsWith('تأخر الرسم'));
  }

  /// A fault that was mended is taken off the list.
  static Future<bool> drop(String id) async {
    try {
      await FirebaseFirestore.instance.collection('errs').doc(id).delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}

class _Nav extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) ErrLog._top = route;
    ErrLog._moved();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) ErrLog._top = previousRoute;
    ErrLog._moved();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (identical(route, ErrLog._top)) ErrLog._top = previousRoute;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (identical(oldRoute, ErrLog._top) || ErrLog._top == null) ErrLog._top = newRoute;
  }
}
