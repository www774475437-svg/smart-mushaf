import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:play_install_referrer/play_install_referrer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'umrah_list.dart';

/// The place this phone had in the contest: whose, his name and land where he gave them, his number, and whether
/// it was without an account.
class Old {
  final String uid, name, land;
  final int no;
  final bool guest;
  const Old(this.uid, this.name, this.land, this.no, this.guest);
}

/// «الأجر بالنشر»: every reader has his own short mark in his link. Whoever opens the link is
/// counted on the page of the link; whoever installs the app on Android from it is counted when
/// the app first opens (Google Play hands the mark to the app). Nothing about the person is kept.
class Refs {
  static String? _code;

  /// This reader's own mark, made once and kept on the phone.
  static Future<String> code() async {
    if (_code != null) return _code!;
    final p = await SharedPreferences.getInstance();
    var c = p.getString('refCode');
    if (c == null || c.isEmpty) {
      const a = 'abcdefghjkmnpqrstuvwxyz23456789';
      final r = Random.secure();
      c = List.generate(8, (_) => a[r.nextInt(a.length)]).join();
      await p.setString('refCode', c);
    }
    return _code = c;
  }

  /// Whether this reader is in the contest: he pressed «انضم», and his name is his to add or not.
  static bool joined(SharedPreferences p) => p.getBool('umrahJoined') == true || (p.getString('umrahName') ?? '').isNotEmpty;

  /// The word that stands for one who gave no name: his number among those who joined.
  static String label(String n, int k) => n.trim().isNotEmpty ? n.trim() : (k > 0 ? 'المشارك $k' : 'مشارك');

  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> _place(String u) => _db.collection('umrah').doc(u);
  static DocumentReference<Map<String, dynamic>> _pts(String u) => _db.collection('umrahPts').doc(u);
  static DocumentReference<Map<String, dynamic>> _seat(String u) => _db.collection('umrahSeat').doc(u);

  /// What this phone knows of the place it had, before the app was deleted: found by the phone's own mark.
  static Old? peekOld;
  static Future<Old?> old() async {
    if (peekOld != null) return peekOld;
    try {
      if (!await Cloud.core()) return null;
      final mk = await _mark();
      if (mk.isEmpty) return null;
      final m = (await _db.collection('umrahPhone').doc(_print(mk)).get().timeout(const Duration(seconds: 8))).data();
      final u = '${m?['u'] ?? ''}';
      if (m == null || u.isEmpty) return null;
      return Old(u, '${m['n'] ?? ''}'.trim(), '${m['c'] ?? ''}'.trim(), (m['k'] as num?)?.toInt() ?? 0, m['g'] == true);
    } catch (_) {
      return null;
    }
  }

  /// The phone's own paper of its place, so that it is found again if the app is deleted. Where the paper is
  /// another account's it is left as it is.
  static Future<void> _keep(String n, String c, int k) async {
    try {
      final me = Cloud.I.part, mk = await _mark();
      if (me.isEmpty || mk.isEmpty) return;
      final d = _print(mk);
      final b = _db.batch()
        ..set(_db.collection('umrahPhone').doc(d), {'u': me, 'n': n, 'c': c, 'k': k, 'g': !Cloud.I.signedIn, 'at': DateTime.now().millisecondsSinceEpoch})
        ..set(_seat(me), {'d': d}, SetOptions(merge: true));
      await b.commit();
    } catch (_) {}
  }

  static Future<void> _learn(Map<String, dynamic> m) async {
    final p = await SharedPreferences.getInstance();
    final r = '${m['r'] ?? ''}'.trim();
    if (r.length >= 4) {
      await p.setString('refCode', r);
      _code = r;
    }
    await p.setString('umrahLand', '${m['c'] ?? ''}'.trim());
    await p.setString('umrahName', '${m['n'] ?? ''}'.trim());
    await p.setInt('umrahNo', (m['k'] as num?)?.toInt() ?? 0);
    await p.setBool('umrahJoined', true);
  }

  /// One press and he is in: no name, no land and no account asked. Returns an Arabic word of what went
  /// wrong, or null when he is in.
  static Future<String?> join() async {
    const bad = 'تعذّر الانضمام. تحقّق من الإنترنت ثم أعد المحاولة.';
    try {
      if (!await Cloud.core()) return bad;
      if (!await Cloud.I.asGuest()) return bad;
      final me = Cloud.I.part;
      if (me.isEmpty) return bad;
      // he is in already: his place comes back and no second one is made
      final had = (await _place(me).get().timeout(const Duration(seconds: 20))).data();
      if (had != null) {
        await _learn(had);
        return null;
      }
      final k = ((await _db.collection('umrah').count().get().timeout(const Duration(seconds: 20))).count ?? 0) + 1;
      final m = <String, dynamic>{'n': '', 'c': '', 'r': await code(), 'k': k, 'at': DateTime.now().millisecondsSinceEpoch};
      await _place(me).set(m).timeout(const Duration(seconds: 20));
      // his line goes into the list all read as one paper (the page opens on one read, not sixty)
      unawaited(UmrahList.came(UmrahEntry(me, k: k, at: m['at'] as int)));
      await _learn(m);
      await _keep('', '', k);
      return null;
    } catch (_) {
      return bad;
    }
  }

  /// His name and land, whenever he wishes to add, change or take them away. With a name he comes among the
  /// names once more, by it.
  static Future<bool> rename(String n, String c) async {
    try {
      final me = Cloud.I.part;
      if (me.isEmpty) return false;
      final p = await SharedPreferences.getInstance();
      final was = p.getString('umrahName') ?? '';
      final again = n.isNotEmpty && n != was, at = DateTime.now().millisecondsSinceEpoch;
      await _place(me).set({'n': n, 'c': c, if (again) 'at': at}, SetOptions(merge: true)).timeout(const Duration(seconds: 20));
      final line = UmrahEntry(me, n: n, c: c, k: p.getInt('umrahNo') ?? 0, at: again ? at : 0);
      unawaited(again ? UmrahList.came(line).then((_) => UmrahList.wrote(line)) : UmrahList.wrote(line));
      await p.setString('umrahName', n);
      await p.setString('umrahLand', c);
      await _keep(n, c, p.getInt('umrahNo') ?? 0);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// He leaves the contest: his place, his name and his points of use are taken away.
  static Future<bool> leave() async {
    try {
      final me = Cloud.I.part;
      if (me.isNotEmpty) {
        // while his place is still his (the server lets only one who takes part write the list)
        await UmrahList.left(me).timeout(const Duration(seconds: 10), onTimeout: () {});
        await _place(me).delete().timeout(const Duration(seconds: 20));
        try {
          await _pts(me).delete();
        } catch (_) {}
        await _drop();
      }
      await forget();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _drop() async {
    try {
      final mk = await _mark();
      if (mk.isNotEmpty) await _db.collection('umrahPhone').doc(_print(mk)).delete();
    } catch (_) {}
  }

  /// Nothing of the contest stays on this phone (what this phone was counted for stays counted).
  static Future<void> forget() async {
    await _drop();
    final p = await SharedPreferences.getInstance();
    for (final k in ['umrahJoined', 'umrahName', 'umrahLand', 'umrahNo', 'umrahPts', 'umrahS', 'umrahIn', 'umrahA', 'umrahT', 'umrahL', 'umrahQ', 'umrahX', 'umrahZ', 'umrahReach', 'umrahCnt']) {
      await p.remove(k);
    }
  }

  /// The place this phone had without an account goes over to the one who holds the phone now: his number,
  /// his name, his link and his points. Where he has a place already by his account, that one stays and
  /// the other is taken away, so no one stands twice.
  static Future<bool> take(Old o) async {
    try {
      if (!await Cloud.I.asGuest()) return false;
      final me = Cloud.I.part, mk = await _mark();
      if (me.isEmpty || mk.isEmpty || !o.guest) return false;
      if (o.uid != me) {
        final d = _print(mk);
        final a = _db.batch()
          ..set(_db.collection('umrahPhone').doc(d), {'u': me, 'n': o.name, 'c': o.land, 'k': o.no, 'g': !Cloud.I.signedIn, 'at': DateTime.now().millisecondsSinceEpoch})
          ..set(_seat(me), {'d': d, 'o': o.uid});
        await a.commit().timeout(const Duration(seconds: 20));
      }
      return await _move();
    } catch (_) {
      return false;
    }
  }

  /// The second half of it, also done again by itself if the first time was cut short.
  static Future<bool> _move() async {
    final me = Cloud.I.part;
    final from = '${(await _seat(me).get()).data()?['o'] ?? ''}';
    final mine = (await _place(me).get()).data();
    if (from.isEmpty || from == me) return mine != null;
    final was = (await _place(from).get()).data();
    if (was == null) return mine != null;
    Map<String, dynamic>? pts;
    try {
      pts = (await _pts(from).get()).data();
    } catch (_) {}
    final has = (await _pts(me).get()).exists;
    final b = _db.batch();
    if (mine == null) b.set(_place(me), was);
    if (pts != null) {
      if (!has && mine == null) b.set(_pts(me), pts);
      b.delete(_pts(from));
    }
    b.delete(_place(from));
    await b.commit().timeout(const Duration(seconds: 20));
    unawaited(UmrahList.went(from, me));
    await _learn(mine ?? was);
    final m = mine ?? was;
    await _keep('${m['n'] ?? ''}', '${m['c'] ?? ''}', (m['k'] as num?)?.toInt() ?? 0);
    return true;
  }

  /// His place comes back by itself where it can: by his account, or by the place his copy of the app has
  /// (the iPhone keeps it when the app is deleted). True only when it has just come back.
  static Future<bool> restore() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!await Cloud.core()) return false;
      await Cloud.I.init();
      // the service tells who is here a moment after it starts
      for (var i = 0; i < 10 && Cloud.I.part.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
      final me = Cloud.I.part;
      if (me.isEmpty) return false;
      final inn = joined(p);
      // he entered with an account after he had joined without one, and the account had a place of its own
      // to go to: his place goes with him
      if (Cloud.I.signedIn && p.getString('umrahOf') != me) {
        final o = await old();
        if (o != null && o.guest && o.uid != me) {
          final ok = await take(o);
          if (ok) await p.setString('umrahOf', me);
          return ok;
        }
      }
      if (inn) {
        // one who joined before the numbers were given, or whose account was tied just now
        if (Cloud.I.signedIn && p.getString('umrahOf') != me && (await _place(me).get()).exists) {
          await p.setString('umrahOf', me);
          await _keep(p.getString('umrahName') ?? '', p.getString('umrahLand') ?? '', p.getInt('umrahNo') ?? 0);
        }
        return false;
      }
      final m = (await _place(me).get()).data();
      if (m == null) return false;
      await _learn(m);
      if (Cloud.I.signedIn) await p.setString('umrahOf', me);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Who invited him, by the mark in the link: his name as it stands in the contest, or his number.
  static String? peekInviter;
  static Future<String> inviter() async {
    if (peekInviter != null) return peekInviter!;
    try {
      final f = await from();
      if (f.isEmpty) return '';
      if (f.startsWith('mutawwir')) return 'أبو عبد الرحمن الأثري';
      if (!await Cloud.core()) return '';
      final q = await _db.collection('umrah').where('r', isEqualTo: f).limit(1).get().timeout(const Duration(seconds: 10));
      if (q.docs.isEmpty) return '';
      final m = q.docs.first.data();
      return label('${m['n'] ?? ''}', (m['k'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return '';
    }
  }

  /// On the first open of the app on Android: if it came through someone's link, his mark is kept. It is
  /// counted for him at the first opening of the app, once for a phone (and only a phone new to the app);
  /// and where the reader has entered with his account, once for that account too.
  static Future<void> countInstall() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android && p.getBool('refChecked') != true) {
        await p.setBool('refChecked', true);
        final d = await PlayInstallReferrer.installReferrer;
        final raw = Uri.decodeComponent(d.installReferrer ?? '');
        final m = RegExp(r'(?:^|&)r=([A-Za-z0-9_-]{4,40})').firstMatch(raw);
        if (m != null && m.group(1) != await code()) await p.setString('refFrom', m.group(1)!);
      }
    } catch (_) {}
    await restore();
    await settle();
    await watch();
  }

  /// The mark of the one who invited this reader, if any.
  static Future<String> from() async {
    try {
      return (await SharedPreferences.getInstance()).getString('refFrom') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Whether this phone has already been counted for someone.
  static Future<bool> counted() async {
    try {
      return (await SharedPreferences.getInstance()).getBool('refCounted') == true;
    } catch (_) {
      return false;
    }
  }

  /// The reader wrote the mark of the one who invited him (the iPhone is not told of the link he came by).
  static Future<bool> setFrom(String mark) async {
    try {
      final m = mark.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9_-]'), '');
      final p = await SharedPreferences.getInstance();
      if (m.length < 4 || m.length > 40 || m == await code() || p.getBool('refCounted') == true || !await fresh()) return false;
      await p.setString('refFrom', m);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A mark of this phone that stays when the app is deleted and installed again (the keychain on the
  /// iPhone, the system's own mark on Android), so a phone is counted once whatever is done. Empty where there is none.
  static Future<String> _mark() async {
    try {
      if (kIsWeb) return '';
      final ch = defaultTargetPlatform == TargetPlatform.android ? 'tibyan/icon' : (defaultTargetPlatform == TargetPlatform.iOS ? 'tibyan/mosques' : '');
      if (ch.isEmpty) return '';
      final m = (await MethodChannel(ch).invokeMethod<String>('mark') ?? '').trim();
      return m.length < 8 ? '' : m;
    } catch (_) {
      return '';
    }
  }

  /// The mark is not kept as it is: only a short print of it.
  static String _print(String s) {
    var a = 0x811c9dc5, b = 0x1b873593;
    for (final c in s.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xffffffff;
      b = ((b * 0x01000193) ^ c) & 0xffffffff;
    }
    return 'd${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}${s.length}';
  }

  /// At the very start of the app, before anything of the reader's is written: is this phone new to the
  /// app? One that had the app before (its reading already on it) is never counted for anyone, whatever
  /// mark is written on it; so those who already have the app cannot count one another.
  static Future<void> stamp() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.containsKey('refFresh')) return;
      final had = p.containsKey('lastPage') || p.containsKey('refChecked') || p.containsKey('refCode') || p.getBool('seenWelcome') == true;
      await p.setBool('refFresh', !had);
      await p.setInt('refFirst', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// A phone new to the app, in its first week: only such a one can be counted for the one who invited it.
  static Future<bool> fresh() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('refFresh') != true) return false;
      final t = p.getInt('refFirst') ?? 0;
      return DateTime.now().millisecondsSinceEpoch - t < 7 * 86400000;
    } catch (_) {
      return false;
    }
  }

  static Timer? _t;
  // he asked that it be counted at once, at the first opening (2026-12-26); it was three minutes of use before
  static const int useSeconds = 0;

  /// A new phone that could not be counted at its first opening (no network) is tried again here, while
  /// the app is before the eyes.
  static Future<void> watch() async {
    try {
      if (_t != null) return;
      final p = await SharedPreferences.getInstance();
      if (p.getBool('refCounted') == true || !await fresh()) return;
      _t = Timer.periodic(const Duration(seconds: 30), (_) async {
        try {
          if (p.getBool('refCounted') == true) {
            _t?.cancel();
            return;
          }
          if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
          final u = (p.getInt('refUse') ?? 0) + 30;
          await p.setInt('refUse', u);
          if (u >= useSeconds) await settle();
        } catch (_) {}
      });
    } catch (_) {}
  }

  /// Counts the kept mark, once for a phone. Returns 1 when it is counted, 0 when there is nothing to count
  /// or it waits (no network yet), and -1 when this phone, or the account on it, was counted for someone
  /// before: then it is not counted again, and no other mark is taken on it.
  ///
  /// The phone's paper, the account's paper and the count are written together or not at all, and the
  /// two papers can be written once only; so deleting the app and installing it again, or writing one
  /// mark after another, never counts a phone twice.
  static bool _busy = false;
  static Future<int> settle() async {
    // two callers at one moment never count the same phone twice
    if (_busy) return 0;
    _busy = true;
    try {
      final p = await SharedPreferences.getInstance();
      final f = p.getString('refFrom') ?? '';
      if (f.isNotEmpty && p.getBool('refCounted') == true) {
        await _sign(p, f);
        return p.getBool('refTaken') == true ? -1 : 1;
      }
      if (f.isEmpty || p.getBool('refCounted') == true || !await fresh()) return 0;
      if ((p.getInt('refUse') ?? 0) < useSeconds) return 0;
      if (f == await code() || !await Cloud.core()) return 0;
      // a phone that cannot be told from another is not counted: without its mark it could be counted again and again
      final mk = await _mark();
      if (mk.isEmpty) return 0;
      final db = FirebaseFirestore.instance;
      final now = DateTime.now().millisecondsSinceEpoch;
      final signed = Cloud.I.signedIn;
      final b = db.batch()..set(db.collection('umrahDev').doc(_print(mk)), {'r': f, 'at': now});
      if (signed) b.set(db.collection('umrahBy').doc(Cloud.I.uid), {'r': f, 'at': now});
      b.set(db.collection('refs').doc(f), {'j': FieldValue.increment(1)}, SetOptions(merge: true));
      await b.commit().timeout(const Duration(seconds: 25));
      await p.setBool('refCounted', true);
      if (signed) {
        await p.setBool('refSigned', true);
      } else {
        await _sign(p, f);
      }
      return 1;
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') return 0;
      // a paper is there already: this phone (or this account) was counted for someone before
      try {
        final p = await SharedPreferences.getInstance();
        await p.setBool('refCounted', true);
        await p.setBool('refTaken', true);
        await p.setBool('refSigned', true);
      } catch (_) {}
      return -1;
    } catch (_) {
      return 0;
    } finally {
      _busy = false;
    }
  }

  /// The paper that says by whom this reader came (umrahBy), written once for him and never changed, and
  /// nothing is counted by it: it only lets the one who invited him, and the developer, know him by name.
  /// One who entered with his account has the account's paper (as before). One who joined without an
  /// account has a paper too, marked as a guest's (g), so the developer still tells the two apart.
  static Future<void> _sign(SharedPreferences p, String f) async {
    var signed = false;
    try {
      // a phone that had been counted for another before is no one's guest now
      if (p.getBool('refTaken') == true || !await Cloud.core()) return;
      await Cloud.I.init();
      final me = Cloud.I.part;
      if (me.isEmpty) return;
      signed = Cloud.I.signedIn;
      final now = DateTime.now().millisecondsSinceEpoch;
      final by = FirebaseFirestore.instance.collection('umrahBy').doc(me);
      if (signed) {
        if (p.getBool('refSigned') == true) return;
        await by.set({'r': f, 'at': now});
        await p.setBool('refSigned', true);
      } else {
        if (p.getString('refGuestAs') == me) return;
        // tried once a day at most, until it is written
        final day = now ~/ 86400000;
        if (p.getInt('refGuestTry') == day) return;
        await p.setInt('refGuestTry', day);
        await by.set({'r': f, 'at': now, 'g': true});
        await p.setString('refGuestAs', me);
      }
    } on FirebaseException catch (e) {
      // the account's paper is there already: it is written once and never changed
      if (e.code == 'permission-denied' && signed) await p.setBool('refSigned', true);
    } catch (_) {}
  }

  /// How many opened this reader's link, and how many joined through it.
  static Future<(int, int)?> mine() async {
    try {
      if (!await Cloud.core()) return null;
      final d = await FirebaseFirestore.instance.collection('refs').doc(await code()).get();
      final m = d.data() ?? const {};
      return ((m['o'] as num?)?.toInt() ?? 0, (m['j'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return null;
    }
  }
}
