import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// What the two stores show of the app to everyone: the stars and how many gave them. Each store shows them by
/// the land, so they are kept by it: nothing is added up here into a number no store says.
class StoreStars {
  /// The land's name, the average, and how many.
  final List<(String, double, int)> google, apple;
  final int at;
  const StoreStars({this.google = const [], this.apple = const [], this.at = 0});

  /// For the pictures only.
  static StoreStars? peek;

  static const _lands = [('eg', 'مصر'), ('ye', 'اليمن'), ('sa', 'السعودية'), ('us', 'أمريكا')];

  Map<String, dynamic> get _map => {
        'at': at,
        'g': [for (final x in google) [x.$1, x.$2, x.$3]],
        'a': [for (final x in apple) [x.$1, x.$2, x.$3]]
      };
  static StoreStars _from(Map m) {
    List<(String, double, int)> l(Object? v) => [for (final x in (v as List? ?? const [])) ('${x[0]}', (x[1] as num).toDouble(), (x[2] as num).toInt())];
    return StoreStars(google: l(m['g']), apple: l(m['a']), at: (m['at'] as num?)?.toInt() ?? 0);
  }

  /// From the store's own page.
  static (double, int)? google1(String html) {
    final m = RegExp(r'"ratingValue":"([0-9.]+)","ratingCount":"([0-9]+)"').firstMatch(html);
    final v = double.tryParse(m?.group(1) ?? ''), n = int.tryParse(m?.group(2) ?? '');
    return v == null || n == null || n == 0 ? null : (v, n);
  }

  static (double, int)? apple1(String json) {
    final l = (jsonDecode(json) as Map)['results'];
    if (l is! List || l.isEmpty) return null;
    final v = ((l.first as Map)['averageUserRating'] as num?)?.toDouble() ?? 0, n = ((l.first as Map)['userRatingCount'] as num?)?.toInt() ?? 0;
    return n == 0 ? null : (v, n);
  }

  /// Asked of the stores once in three hours at most; [force] when he asks for the numbers anew.
  static Future<StoreStars> read({bool force = false}) async {
    if (peek != null) return peek!;
    final p = await SharedPreferences.getInstance();
    var was = const StoreStars();
    try {
      was = _from(jsonDecode(p.getString('storeStars') ?? '{}') as Map);
    } catch (_) {}
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - was.at < (force ? 5 * 60000 : 3 * 3600000)) return was;
    Future<(String, double, int)?> one(String url, String land, (double, int)? Function(String) f) async {
      try {
        final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
        final x = r.statusCode == 200 ? f(utf8.decode(r.bodyBytes, allowMalformed: true)) : null;
        return x == null ? null : (land, x.$1, x.$2);
      } catch (_) {
        return null;
      }
    }

    final g = await Future.wait([for (final (c, n) in _lands) one('https://play.google.com/store/apps/details?id=com.abualathari.smart_mushaf&hl=en&gl=$c', n, google1)]);
    final a = await Future.wait([for (final (c, n) in _lands) one('https://itunes.apple.com/lookup?id=6840276566&country=$c&d=${now ~/ 3600000}', n, apple1)]);
    final gl = [for (final x in g) if (x != null) x], al = [for (final x in a) if (x != null) x];
    if (gl.isEmpty && al.isEmpty) return was;
    final s = StoreStars(google: gl.isEmpty ? was.google : gl, apple: al.isEmpty ? was.apple : al, at: now);
    await p.setString('storeStars', jsonEncode(s._map));
    return s;
  }
}
