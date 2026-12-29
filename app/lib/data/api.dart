import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../services/auth.dart';

class ApiError implements Exception {
  final String message;
  final int code;
  const ApiError(this.message, [this.code = 0]);
  bool get offline => code == 0;
  @override
  String toString() => message;
}

typedef Json = Map<String, dynamic>;
List<Json> rows(dynamic v) => [for (final x in v as List? ?? const []) Json.from(x as Map)];

/// كل ما بين التطبيق والخادم. ما يُقرأ يُحفظ في الجهاز، فيفتح بلا إنترنت كما قُرئ آخر مرة.
class Api {
  Api._();
  static final I = Api._();
  http.Client client = http.Client();

  Uri _uri(String path, [Map<String, String>? q]) => Uri.parse('${AppConfig.api}/api$path').replace(queryParameters: q == null || q.isEmpty ? null : q);

  Future<Json> _send(String method, Uri uri, {Object? body, bool auth = false}) async {
    try {
      final t = auth ? await Auth.I.token() : null;
      final r = http.Request(method, uri)..headers['accept'] = 'application/json';
      if (t != null) r.headers['authorization'] = 'Bearer $t';
      if (body != null) {
        r.headers['content-type'] = 'application/json; charset=utf-8';
        r.body = jsonEncode(body);
      }
      final res = await http.Response.fromStream(await client.send(r).timeout(const Duration(seconds: 25)));
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode >= 400) throw ApiError('${(j as Map)['error'] ?? 'حدث خطأ، حاول مرة أخرى'}', res.statusCode);
      return Json.from(j as Map);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw const ApiError('تأكد من اتصال الشبكة، ثم أعد المحاولة');
    }
  }

  static const _keep = 160;
  Future<void> _store(String k, Json j) async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = (p.getStringList('cacheKeys') ?? [])..remove(k);
      l.add(k);
      while (l.length > _keep) {
        await p.remove('c:${l.removeAt(0)}');
      }
      await p.setString('c:$k', jsonEncode(j));
      await p.setStringList('cacheKeys', l);
    } catch (_) {}
  }

  Future<Json?> kept(String path, [Map<String, String>? q]) async {
    try {
      final s = (await SharedPreferences.getInstance()).getString('c:${_uri(path, q)}');
      return s == null ? null : Json.from(jsonDecode(s) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearKept() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getStringList('cacheKeys') ?? const <String>[]) {
      await p.remove('c:$k');
    }
    await p.remove('cacheKeys');
  }

  /// ما هو للجميع: من الخادم، وإن انقطعت الشبكة فمن الجهاز.
  Future<Json> open(String path, [Map<String, String>? q]) async {
    final u = _uri(path, q);
    try {
      final j = await _send('GET', u);
      unawaited(_store('$u', j));
      return j;
    } on ApiError catch (e) {
      if (!e.offline) rethrow;
      final k = await kept(path, q);
      if (k != null) return k..['kept'] = true;
      rethrow;
    }
  }

  Future<Json> get(String path, [Map<String, String>? q]) => _send('GET', _uri(path, q), auth: true);
  Future<Json> post(String path, [Object body = const {}]) => _send('POST', _uri(path), body: body, auth: true);
  Future<Json> delete(String path, [Object? body]) => _send('DELETE', _uri(path), body: body, auth: true);
  void ping(String path, [Object body = const {}]) => unawaited(_send('POST', _uri(path), body: body).then((_) {}, onError: (_) {}));
}

String link(int id) => '${AppConfig.api}/f/$id';
String sheikhOf(Json f) => '${f['sheikh_title'] ?? ''} ${f['sheikh'] ?? ''}'.trim();
String nameOf(Json s) => '${s['title'] ?? ''} ${s['name'] ?? ''}'.trim();
String countF(int n) => n == 0
    ? 'لا فتاوى بعد'
    : n == 1
        ? 'فتوى واحدة'
        : n == 2
            ? 'فتويان'
            : '$n ${n % 100 >= 3 && n % 100 <= 10 ? 'فتاوى' : 'فتوى'}';
String ago(num? ms) {
  if (ms == null || ms == 0) return '';
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms.toInt()));
  if (d.inMinutes < 2) return 'الآن';
  if (d.inMinutes < 60) return 'قبل ${d.inMinutes} دقيقة';
  if (d.inHours < 24) return d.inHours == 1 ? 'قبل ساعة' : d.inHours == 2 ? 'قبل ساعتين' : 'قبل ${d.inHours} ${d.inHours < 11 ? 'ساعات' : 'ساعة'}';
  if (d.inDays == 1) return 'أمس';
  if (d.inDays == 2) return 'قبل يومين';
  if (d.inDays < 30) return 'قبل ${d.inDays} ${d.inDays < 11 ? 'أيام' : 'يومًا'}';
  final t = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  return '${t.day}/${t.month}/${t.year}';
}
