import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether the store holds a newer version than the one on this phone, so a reader on an old version is
/// told to update. Asked of the store itself, so it is true only when the update is really there for him:
/// Google Play answers on Android, and the App Store's own page on the iPhone.
class NewVer {
  NewVer._();

  static final ValueNotifier<bool> has = ValueNotifier<bool>(false);

  /// The number of the version the store holds, where the store tells it (the App Store does); else empty.
  static String store = '';

  /// The store answered in this opening of the app.
  static bool asked = false;
  static const _mine = String.fromEnvironment('VER', defaultValue: '');

  static Future<void> check() async {
    if (kIsWeb) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final i = await InAppUpdate.checkForUpdate().timeout(const Duration(seconds: 10));
        asked = true;
        has.value = i.updateAvailability == UpdateAvailability.updateAvailable;
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final day = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
        final r = await http.get(Uri.parse('https://itunes.apple.com/lookup?id=6840276566&d=$day')).timeout(const Duration(seconds: 10));
        if (r.statusCode != 200) return;
        final l = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['results'];
        if (l is! List || l.isEmpty) return;
        asked = true;
        final v = '${(l.first as Map)['version'] ?? ''}'.trim();
        if (newer(v, _mine)) store = v;
        has.value = newer(v, _mine);
      }
    } catch (_) {}
  }

  /// Whether the store's version is after this one: 2026.12.63 is after 2026.12.59. A version that cannot
  /// be read is never called newer.
  static bool newer(String store, String mine) {
    List<int>? nums(String s) {
      final p = s.trim().split('.');
      if (s.trim().isEmpty) return null;
      final out = <int>[];
      for (final x in p) {
        final n = int.tryParse(x);
        if (n == null) return null;
        out.add(n);
      }
      return out;
    }

    final a = nums(store), b = nums(mine);
    if (a == null || b == null) return false;
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// The app's own page in the store of this phone; with [rate], where a reader writes what he thinks of it.
  static Future<void> open({bool rate = false}) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final ok = await launchUrl(Uri.parse('market://details?id=com.abualathari.smart_mushaf'), mode: LaunchMode.externalApplication).catchError((_) => false);
        if (!ok) await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.abualathari.smart_mushaf'), mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(Uri.parse('https://apps.apple.com/app/id6840276566${rate ? '?action=write-review' : ''}'), mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  /// The reminder in the middle of the screen comes no more than once in three days.
  static Future<bool> due() async {
    try {
      final p = await SharedPreferences.getInstance();
      final day = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
      if (day - (p.getInt('newVerAsked') ?? 0) < 3) return false;
      await p.setInt('newVerAsked', day);
      return true;
    } catch (_) {
      return false;
    }
  }
}
