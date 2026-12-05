import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;

import '../data/prayer.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

const _kaaba = LatLng(21.4225, 39.8262);
const _green = Color(0xFF2E8B63);

double _rad(double d) => d * math.pi / 180;

/// Kilometres between two places on the globe.
double _km(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude), dLng = _rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 6371.0 * 2 * math.asin(math.min(1.0, math.sqrt(h.toDouble())));
}

/// The shortest way over the globe from [a] to [b], as points to draw.
List<LatLng> _arc(LatLng a, LatLng b, [int n = 72]) {
  final la1 = _rad(a.latitude), lo1 = _rad(a.longitude), la2 = _rad(b.latitude), lo2 = _rad(b.longitude);
  final d = 2 *
      math.asin(math.sqrt(math.pow(math.sin((la2 - la1) / 2), 2) + math.cos(la1) * math.cos(la2) * math.pow(math.sin((lo2 - lo1) / 2), 2)));
  if (d == 0) return [a, b];
  final out = <LatLng>[];
  for (var i = 0; i <= n; i++) {
    final f = i / n;
    final x = math.sin((1 - f) * d) / math.sin(d), y = math.sin(f * d) / math.sin(d);
    final px = x * math.cos(la1) * math.cos(lo1) + y * math.cos(la2) * math.cos(lo2);
    final py = x * math.cos(la1) * math.sin(lo1) + y * math.cos(la2) * math.sin(lo2);
    final pz = x * math.sin(la1) + y * math.sin(la2);
    out.add(LatLng(math.atan2(pz, math.sqrt(px * px + py * py)) * 180 / math.pi, math.atan2(py, px) * 180 / math.pi));
  }
  return out;
}

class _Mosque {
  final String name;
  final LatLng at;
  final double km;
  const _Mosque(this.name, this.at, this.km);
}

/// The mosques near a place, from the open map of the world; kept for the session.
class _Mosques {
  static final Map<String, List<_Mosque>> _kept = {};

  static Future<List<_Mosque>> near(LatLng me) async {
    final key = '${me.latitude.toStringAsFixed(2)},${me.longitude.toStringAsFixed(2)}';
    final had = _kept[key];
    if (had != null) return had;
    final la = me.latitude, lo = me.longitude;
    final q = '[out:json][timeout:15];(node["amenity"="place_of_worship"]["religion"="muslim"](around:8000,$la,$lo);'
        'way["amenity"="place_of_worship"]["religion"="muslim"](around:8000,$la,$lo););out center 30;';
    final r = await http
        .post(Uri.parse('https://overpass-api.de/api/interpreter'), body: {'data': q}, headers: {'User-Agent': 'TibyanQuran/1.0'}).timeout(
            const Duration(seconds: 18));
    if (r.statusCode != 200) throw Exception('overpass ${r.statusCode}');
    final list = <_Mosque>[];
    for (final e in (jsonDecode(utf8.decode(r.bodyBytes))['elements'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      final c = m['center'] as Map<String, dynamic>?;
      final lat = (m['lat'] ?? c?['lat']) as num?, lon = (m['lon'] ?? c?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final tags = m['tags'] as Map<String, dynamic>? ?? const {};
      final name = '${tags['name:ar'] ?? tags['name'] ?? ''}'.trim();
      final at = LatLng(lat.toDouble(), lon.toDouble());
      list.add(_Mosque(name.isEmpty ? 'مسجد' : name, at, _km(me, at)));
    }
    list.sort((a, b) => a.km.compareTo(b.km));
    return _kept[key] = list;
  }
}

String _dist(double km) => km < 1 ? '${ar((km * 1000).round())} م' : '${km.toStringAsFixed(1)} كم';

/// The heading of the phone from its compass, where it has one.
class _Compass extends ChangeNotifier {
  StreamSubscription<CompassEvent>? _s;
  double? heading;

  void start() {
    try {
      _s = FlutterCompass.events?.listen((e) {
        final h = e.heading;
        if (h == null) return;
        final v = (h + 360) % 360;
        if (heading == null || (v - heading!).abs() > 0.8) {
          heading = v;
          notifyListeners();
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _s?.cancel();
    super.dispose();
  }
}

/// How far the phone must turn to face the qibla: negative to the left, positive to the right.
double _turn(double heading, double qibla) => ((qibla - heading + 540) % 360) - 180;

/// The ring round the reader's place: the four directions, the line to the qibla with the Kaaba on the
/// ring, and the wedge of where the phone points. It turns green when the phone faces the qibla.
class _RingPainter extends CustomPainter {
  final double qibla;
  final double? heading;
  final Color tone;
  const _RingPainter(this.qibla, this.heading, this.tone);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - 16;
    final ok = heading != null && _turn(heading!, qibla).abs() < 5;
    final col = ok ? _green : tone;
    Offset dir(double deg) => Offset(math.sin(_rad(deg)), -math.cos(_rad(deg)));
    // where the phone points
    if (heading != null) {
      final path = Path()..moveTo(c.dx, c.dy);
      path.arcTo(Rect.fromCircle(center: c, radius: r * 0.62), _rad(heading! - 90 - 22), _rad(44), false);
      path.close();
      canvas.drawPath(
          path,
          Paint()
            ..shader = RadialGradient(colors: [col.withValues(alpha: 0.55), col.withValues(alpha: 0.0)])
                .createShader(Rect.fromCircle(center: c, radius: r * 0.62)));
    }
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = col.withValues(alpha: 0.9));
    // the line to the qibla
    final tip = c + dir(qibla) * r;
    canvas.drawLine(c, tip, Paint()..strokeWidth = 4..strokeCap = StrokeCap.round..color = col);
    // the four directions on the ring
    const names = [(0, 'N'), (90, 'E'), (180, 'S'), (270, 'W')];
    for (final e in names) {
      if (((e.$1 - qibla + 540) % 360 - 180).abs() < 16) continue;
      final p = c + dir(e.$1.toDouble()) * r;
      canvas.drawCircle(p, 11, Paint()..color = Colors.white);
      canvas.drawCircle(p, 11, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.black12);
      final tp = TextPainter(
          text: TextSpan(text: e.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF1F1B14))),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
    // the Kaaba where the line meets the ring
    canvas.drawCircle(tip, 16, Paint()..color = ok ? _green : Colors.white);
    canvas.drawCircle(tip, 16, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = col.withValues(alpha: 0.5));
    final box = RRect.fromRectAndRadius(Rect.fromCenter(center: tip, width: 15, height: 15), const Radius.circular(2.5));
    canvas.drawRRect(box, Paint()..color = const Color(0xFF17140F));
    canvas.drawRect(Rect.fromLTWH(tip.dx - 7.5, tip.dy - 3.6, 15, 2.6), Paint()..color = const Color(0xFFD6B55E));
    // the reader himself
    canvas.drawCircle(c, 9, Paint()..color = Colors.white);
    canvas.drawCircle(c, 6, Paint()..color = col);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.qibla != qibla || o.heading != heading || o.tone != tone;
}

Widget _chip(BuildContext context, Widget child, {Color? color}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: color ?? (isDark(context) ? const Color(0xF21C1C1E) : const Color(0xF2FFFFFF)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: child,
    );

List<Widget> _layers(BuildContext context, LatLng me, double qibla, double? heading, double ring, List<_Mosque> mosques, {bool names = false}) {
  final brown = brownOf(context);
  final ok = heading != null && _turn(heading, qibla).abs() < 5;
  return [
    TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.tibyan.quran', maxZoom: 19),
    PolylineLayer(polylines: [Polyline(points: _arc(me, _kaaba), strokeWidth: 4, color: (ok ? _green : brown).withValues(alpha: 0.85))]),
    MarkerLayer(markers: [
      for (final m in mosques.take(12))
        Marker(
          point: m.at,
          width: names ? 190 : 34,
          height: 40,
          alignment: names ? Alignment.centerRight : Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: brown, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              child: const Icon(Icons.mosque_rounded, color: Colors.white, size: 18),
            ),
            if (names) ...[
              const SizedBox(width: 4),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x2A000000), blurRadius: 6)]),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1F1B14), height: 1.2)),
                    Text(_dist(m.km), style: TextStyle(fontSize: 10.5, color: brown, height: 1.2)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      Marker(point: me, width: ring, height: ring, child: IgnorePointer(child: CustomPaint(painter: _RingPainter(qibla, heading, brown)))),
    ]),
  ];
}

/// On the prayer page: a small live map with the line to Makkah; a press opens the whole map.
class QiblaMapCard extends StatefulWidget {
  final double lat, lng;
  const QiblaMapCard({super.key, required this.lat, required this.lng});
  @override
  State<QiblaMapCard> createState() => _QiblaMapCardState();
}

class _QiblaMapCardState extends State<QiblaMapCard> {
  final _compass = _Compass();
  List<_Mosque> _m = const [];

  @override
  void initState() {
    super.initState();
    _compass.start();
    _Mosques.near(LatLng(widget.lat, widget.lng)).then((l) {
      if (mounted) setState(() => _m = l);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _compass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = LatLng(widget.lat, widget.lng);
    final q = PrayerTimes.qibla(widget.lat, widget.lng);
    final brown = brownOf(context);
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => QiblaScreen(lat: widget.lat, lng: widget.lng)));
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
          child: Row(children: [
            Expanded(child: Text(tr('القبلة والمساجد'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            Text('${ar(q.round())}°', style: TextStyle(color: brown, fontWeight: FontWeight.w800)),
            FwdIcon(color: softInk(context)),
          ]),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 210,
            child: Stack(children: [
              IgnorePointer(
                child: ListenableBuilder(
                  listenable: _compass,
                  builder: (context, _) => FlutterMap(
                    options: MapOptions(initialCenter: me, initialZoom: 14, interactionOptions: const InteractionOptions(flags: InteractiveFlag.none)),
                    children: _layers(context, me, q, _compass.heading, 170, _m),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: ListenableBuilder(
                  listenable: _compass,
                  builder: (context, _) {
                    final h = _compass.heading;
                    final t = h == null ? null : _turn(h, q);
                    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      if (_m.isNotEmpty) _chip(context, Text('${ar(_m.length)} مساجد قريبة', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))) else const SizedBox(),
                      if (t != null)
                        _chip(
                            context,
                            Text(t.abs() < 5 ? tr('متجه نحو القبلة') : '${t > 0 ? '↷' : '↶'} ${ar(t.abs().round())}°',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: t.abs() < 5 ? Colors.white : brown)),
                            color: t.abs() < 5 ? _green : null),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// «القبلة والمساجد»: the map with the reader's place, the line to Makkah, the ring of directions that
/// turns green when the phone faces the qibla, and the mosques near him.
class QiblaScreen extends StatefulWidget {
  final double lat, lng;
  const QiblaScreen({super.key, required this.lat, required this.lng});
  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  final _compass = _Compass();
  final _map = MapController();
  List<_Mosque> _m = const [];
  bool _loading = true;

  LatLng get me => LatLng(widget.lat, widget.lng);

  @override
  void initState() {
    super.initState();
    _compass.start();
    _Mosques.near(me).then((l) {
      if (mounted) {
        setState(() {
          _m = l;
          _loading = false;
        });
      }
    }).catchError((_) {
      if (mounted) {
        setState(() => _loading = false);
        showNetNotice(context);
      }
    });
  }

  @override
  void dispose() {
    _compass.dispose();
    super.dispose();
  }

  void _list() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 20), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Text(tr('المساجد القريبة'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        for (final m in _m)
          ListTile(
            leading: IconSquare(Icons.mosque_rounded, brownOf(ctx)),
            title: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_dist(m.km)),
            onTap: () {
              Navigator.pop(ctx);
              _map.move(m.at, 16);
            },
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = PrayerTimes.qibla(widget.lat, widget.lng);
    final brown = brownOf(context);
    final km = _km(me, _kaaba);
    return Scaffold(
      appBar: AppBar(title: Text(tr('القبلة والمساجد'))),
      body: Stack(children: [
        ListenableBuilder(
          listenable: _compass,
          builder: (context, _) => FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: me,
              initialZoom: 14.5,
              minZoom: 3,
              maxZoom: 18,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: _layers(context, me, q, _compass.heading, 250, _m, names: true),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: ListenableBuilder(
            listenable: _compass,
            builder: (context, _) {
              final h = _compass.heading;
              final t = h == null ? null : _turn(h, q);
              final ok = t != null && t.abs() < 5;
              return Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                _chip(
                    context,
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${ar(km.round())} كم', style: TextStyle(fontWeight: FontWeight.w800, color: ok ? Colors.white : brown)),
                      Text('  •  ', style: TextStyle(color: ok ? Colors.white70 : softInk(context))),
                      Text(ok ? tr('متجه نحو القبلة') : 'القبلة ${ar(q.round())}°', style: TextStyle(fontWeight: FontWeight.w800, color: ok ? Colors.white : brown)),
                      if (ok) const Padding(padding: EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.check_rounded, color: Colors.white, size: 18)),
                    ]),
                    color: ok ? _green : null),
                if (t != null && !ok)
                  _chip(context, Text('${t > 0 ? '↷' : '↶'} ${ar(t.abs().round())}°', style: TextStyle(fontWeight: FontWeight.w800, color: brown))),
                if (h == null) _chip(context, Text(tr('حرّك الجوال لتعمل البوصلة'), style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600))),
              ]);
            },
          ),
        ),
        Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          left: 14,
          right: 14,
          child: Row(children: [
            Pulse(
              low: 0.9,
              child: GestureDetector(
                onTap: () => _map.move(me, 14.5),
                child: _chip(context, Icon(Icons.my_location_rounded, color: brown, size: 22)),
              ),
            ),
            const Spacer(),
            Pulse(
              low: 0.94,
              child: GestureDetector(
                onTap: _m.isEmpty ? null : _list,
                child: _chip(
                    context,
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.mosque_rounded, color: brown, size: 18),
                      const SizedBox(width: 6),
                      Text(_loading ? tr('جارٍ البحث عن المساجد…') : (_m.isEmpty ? tr('لم تُعرف مساجد قريبة') : '${ar(_m.length)} مساجد قريبة'),
                          style: TextStyle(fontWeight: FontWeight.w800, color: brown, fontSize: 13.5)),
                    ])),
              ),
            ),
            const Spacer(),
            const SizedBox(width: 48),
          ]),
        ),
        Positioned(
          bottom: 2,
          left: 6,
          child: Text('© OpenStreetMap', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 9.5, color: Colors.black.withValues(alpha: 0.6))),
        ),
      ]),
    );
  }
}
