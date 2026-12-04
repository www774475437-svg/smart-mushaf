import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/prayer.dart';
import 'notify.dart';
import 'widget_bridge.dart';

/// A place found by its name.
class Place {
  final String name;
  final double lat, lng;
  const Place(this.name, this.lat, this.lng);
}

/// The voices of the adhan for the prayer alert, each muezzin under his name; then the phone's own sound.
/// وديع اليمني is the one the app starts with.
const Map<String, String> kAlertSounds = {
  'wadi': 'وديع اليمني',
  'mulla': 'علي بن أحمد ملا',
  'hadrawi': 'فاروق حضراوي',
  'fida': 'نايف فيده',
  'abbas': 'ماجد العباس',
  'afifi': 'حسين عفيفي',
  'kamal': 'عمر يوسف كمال',
  'najdi': 'كامل نجدي',
  'afasy': 'مشاري راشد العفاسي',
  'qatami': 'ناصر القطامي',
  'default': 'صوت تنبيهات الجوال',
};

/// Where each muezzin calls, shown under his name.
const Map<String, String> kAdhanPlace = {
  'mulla': 'المسجد الحرام',
  'hadrawi': 'المسجد الحرام',
  'fida': 'المسجد الحرام',
  'abbas': 'المسجد الحرام',
  'afifi': 'المسجد النبوي',
  'kamal': 'المسجد النبوي',
  'najdi': 'المسجد النبوي',
};

/// Everything the prayer times depend on, kept in one place for the card, the page, the widget and the alerts.
class PrayerCtl extends ChangeNotifier {
  PrayerCtl._();
  static final PrayerCtl I = PrayerCtl._();

  SharedPreferences? _p;
  double? lat, lng;
  String city = '';
  String _method = '';
  bool hanafi = false;
  String highLat = 'auto';
  double fajrAngle = 18, ishaAngle = 17;
  String sound = 'wadi';

  /// Minutes added to each time: fajr, sunrise, dhuhr, asr, maghrib, isha.
  List<int> adj = List.filled(6, 0);

  /// Which prayers sound an alert (sunrise never does).
  List<bool> alert = List.filled(6, false);

  bool get ready => lat != null && lng != null;

  Future<void> init() async {
    if (_p != null) return;
    final p = await SharedPreferences.getInstance();
    _p = p;
    lat = p.getDouble('prLat');
    lng = p.getDouble('prLng');
    city = p.getString('prCity') ?? '';
    _method = p.getString('prMethod') ?? '';
    hanafi = p.getBool('prHanafi') ?? false;
    highLat = p.getString('prHigh') ?? 'auto';
    fajrAngle = p.getDouble('prFajrA') ?? 18;
    ishaAngle = p.getDouble('prIshaA') ?? 17;
    sound = p.getString('prSound') ?? 'wadi';
    // the old tones are gone: whoever had one hears the adhan
    if (!kAlertSounds.containsKey(sound)) sound = 'wadi';
    for (var i = 0; i < 6; i++) {
      adj[i] = p.getInt('prAdj$i') ?? 0;
      // the five prayers alert from the start; sunrise never does
      alert[i] = p.getBool('prOn$i') ?? (i != 1);
    }
    notifyListeners();
  }

  /// The chosen way of reckoning; «تلقائي» follows the place.
  String get methodId => _method;
  String get autoMethodId => (lng != null && lng! < -30) ? 'isna' : 'mwl';
  PrayerMethod get method {
    if (_method == 'custom') return PrayerMethod('custom', 'زوايا مخصصة', fajrAngle, ishaAngle);
    final id = _method.isEmpty ? autoMethodId : _method;
    return kPrayerMethods.firstWhere((e) => e.id == id, orElse: () => kPrayerMethods[1]);
  }

  PrayerTimes? timesFor(DateTime d) {
    if (!ready) return null;
    final t = PrayerTimes.compute(d, lat!, lng!, method, hanafiAsr: hanafi, highLat: highLat);
    return PrayerTimes([for (var i = 0; i < 6; i++) t.times[i].add(Duration(minutes: adj[i]))]);
  }

  /// The coming prayer and its time (tomorrow's fajr after isha).
  (int, DateTime)? next(DateTime now) {
    final t = timesFor(now);
    if (t == null) return null;
    final i = t.nextIndex(now);
    if (i >= 0) return (i, t.times[i]);
    final t2 = timesFor(now.add(const Duration(days: 1)));
    return t2 == null ? null : (0, t2.times[0]);
  }

  void _changed() {
    notifyListeners();
    WidgetBridge.schedule();
    Notify.syncPrayers();
  }

  void setMethod(String id) {
    _method = id;
    _p?.setString('prMethod', id);
    _changed();
  }

  void setAngles(double f, double i) {
    fajrAngle = f;
    ishaAngle = i;
    _p?.setDouble('prFajrA', f);
    _p?.setDouble('prIshaA', i);
    _changed();
  }

  void setHanafi(bool v) {
    hanafi = v;
    _p?.setBool('prHanafi', v);
    _changed();
  }

  void setHighLat(String v) {
    highLat = v;
    _p?.setString('prHigh', v);
    _changed();
  }

  void setAdj(int i, int v) {
    adj[i] = v.clamp(-60, 60);
    _p?.setInt('prAdj$i', adj[i]);
    _changed();
  }

  void setSound(String v) {
    sound = v;
    _p?.setString('prSound', v);
    _changed();
  }

  Future<void> setAlert(int i, bool v) async {
    if (v) await Notify.ask();
    alert[i] = v;
    _p?.setBool('prOn$i', v);
    _changed();
  }

  void setPlace(double la, double ln, String name) {
    lat = la;
    lng = ln;
    city = name;
    _p?.setDouble('prLat', la);
    _p?.setDouble('prLng', ln);
    _p?.setString('prCity', name);
    _changed();
  }

  static const _ua = {'User-Agent': 'TibyanQuran/1.0 (github.com/www774475437-svg/smart-mushaf)'};

  /// Finds the phone's place. Returns null when it is found, or what went wrong.
  Future<String?> locate() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return 'لم يُسمح للتطبيق بمعرفة الموقع. اسمح له من إعدادات الجوال، أو اكتب اسم مدينتك.';
      }
      final pos = await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 25));
      setPlace(pos.latitude, pos.longitude, city);
      // the name of the place, when the internet answers
      final name = await _nameOf(pos.latitude, pos.longitude);
      if (name.isNotEmpty) setPlace(pos.latitude, pos.longitude, name);
      return null;
    } catch (_) {
      return 'تعذّر تحديد الموقع. تأكد من تشغيل خدمة الموقع، أو اكتب اسم مدينتك.';
    }
  }

  Future<String> _nameOf(double la, double ln) async {
    try {
      final r = await http
          .get(
              Uri.https('nominatim.openstreetmap.org', '/reverse', {
                'lat': la.toStringAsFixed(3),
                'lon': ln.toStringAsFixed(3),
                'format': 'jsonv2',
                'zoom': '10',
                'accept-language': 'ar',
              }),
              headers: _ua)
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return '';
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final a = (j['address'] as Map?)?.cast<String, dynamic>() ?? const {};
      final parts = <String>[
        for (final k in const ['city', 'town', 'village', 'county'])
          if (a[k] is String) a[k] as String,
      ];
      final out = <String>[
        if (parts.isNotEmpty) parts.first,
        if (a['state'] is String) a['state'] as String,
        if (a['country'] is String) a['country'] as String,
      ];
      return out.join('، ');
    } catch (_) {
      return '';
    }
  }

  /// Places whose name holds [q].
  Future<List<Place>> search(String q) async {
    final r = await http
        .get(
            Uri.https('nominatim.openstreetmap.org', '/search', {
              'q': q,
              'format': 'jsonv2',
              'limit': '8',
              'accept-language': 'ar',
            }),
            headers: _ua)
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    final l = jsonDecode(utf8.decode(r.bodyBytes)) as List;
    return [
      for (final e in l.cast<Map<String, dynamic>>())
        if (double.tryParse('${e['lat']}') != null && double.tryParse('${e['lon']}') != null)
          Place('${e['display_name'] ?? ''}', double.parse('${e['lat']}'), double.parse('${e['lon']}')),
    ];
  }
}

/// The time as people read it: ٥:٣٠ م.
String prayerHm(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}
