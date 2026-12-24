import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:apple_maps_flutter/apple_maps_flutter.dart' as am;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../data/prayer.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

const _kaaba = LatLng(21.4225, 39.8262);

/// The light gold the dial turns to when the phone faces the qibla.
const _okGold = Color(0xFFE9C46A);

/// Within how many degrees the phone counts as facing the qibla.
const _okDeg = 4.0;

/// On the iPhone the map is Apple's, from the satellite; elsewhere the open street map.
bool get _apple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

double _rad(double d) => d * math.pi / 180;

/// Kilometres between two places on the globe.
double _km(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude), dLng = _rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 6371.0 * 2 * math.asin(math.min(1.0, math.sqrt(h.toDouble())));
}

class _Mosque {
  final String name;
  final LatLng at;
  final double km;
  const _Mosque(this.name, this.at, this.km);
}

/// The mosques near a place: on the iPhone from Apple's own maps; elsewhere from the open map of the
/// world, asking its servers one after another (one is often busy), and further out when none is near.
/// Kept for the session. Throws only when the phone is not on the net at all.
class _Mosques {
  static final Map<String, List<_Mosque>> _kept = {};
  static const _ch = MethodChannel('tibyan/mosques');
  static const _servers = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  static Future<List<_Mosque>> near(LatLng me) async {
    final key = '${me.latitude.toStringAsFixed(2)},${me.longitude.toStringAsFixed(2)}';
    final had = _kept[key];
    if (had != null) return had;
    var list = <_Mosque>[];
    if (_apple) {
      for (final r in const [8000.0, 25000.0]) {
        try {
          final got = await _ch.invokeMethod<List>('near', {'lat': me.latitude, 'lng': me.longitude, 'radius': r}).timeout(const Duration(seconds: 15));
          list = [
            for (final e in got ?? const [])
              () {
                final m = Map<String, dynamic>.from(e as Map);
                final at = LatLng((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble());
                final n = '${m['name'] ?? ''}'.trim();
                return _Mosque(n.isEmpty ? 'مسجد' : n, at, _km(me, at));
              }(),
          ];
        } catch (_) {}
        if (list.isNotEmpty) break;
      }
    }
    if (list.isEmpty) {
      Object? fail;
      var asked = false;
      for (final r in const [8000, 25000]) {
        try {
          list = await _osm(me, r);
          asked = true;
        } catch (e) {
          fail = e;
        }
        if (list.isNotEmpty) break;
      }
      if (!asked && list.isEmpty && fail != null) throw fail;
    }
    list.sort((a, b) => a.km.compareTo(b.km));
    return _kept[key] = list;
  }

  static Future<List<_Mosque>> _osm(LatLng me, int radius) async {
    final la = me.latitude, lo = me.longitude;
    final q = '[out:json][timeout:15];(node["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$la,$lo);'
        'way["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$la,$lo););out center 40;';
    Object? last;
    for (final u in _servers) {
      try {
        final r = await http.post(Uri.parse(u), body: {'data': q}, headers: {'User-Agent': 'TibyanQuran/1.0'}).timeout(const Duration(seconds: 14));
        if (r.statusCode != 200) {
          last = 'http ${r.statusCode}';
          continue;
        }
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
        return list;
      } catch (e) {
        last = e;
      }
    }
    throw Exception('no server: $last');
  }
}

/// Whether the phone reaches the net at all: a server that is only busy is not the phone being off it.
Future<bool> _online() async {
  try {
    final r = await http.head(Uri.parse('https://www.apple.com')).timeout(const Duration(seconds: 6));
    return r.statusCode < 500;
  } catch (_) {
    return false;
  }
}

String _dist(double km) => km < 1 ? '${ar((km * 1000).round())} م' : '${km.toStringAsFixed(1)} كم';

/// Opens the way to a mosque in the phone's own maps.
void _goTo(_Mosque m) {
  final la = m.at.latitude, lo = m.at.longitude;
  final u = _apple ? 'https://maps.apple.com/?daddr=$la,$lo' : 'https://www.google.com/maps/dir/?api=1&destination=$la,$lo';
  launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
}

/// The heading of the phone from its compass, where it has one. [turned] goes on past 360 and below 0,
/// so the map turns the short way round instead of spinning back.
class _Compass extends ChangeNotifier {
  StreamSubscription<CompassEvent>? _s;
  double? heading;
  double turned = 0;

  void start() {
    try {
      _s = FlutterCompass.events?.listen((e) {
        final h = e.heading;
        if (h == null) return;
        final v = (h + 360) % 360;
        if (heading == null) {
          heading = v;
          turned = v;
          notifyListeners();
          return;
        }
        final d = ((v - heading! + 540) % 360) - 180;
        if (d.abs() > 0.6) {
          heading = v;
          turned += d;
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

/// The dial over the map. The top of the phone is always up; the directions and the line to the
/// qibla turn round the reader as he turns. When the line stands straight up he faces the qibla,
/// and the dial turns from brown to light gold.
class _DialPainter extends CustomPainter {
  final double qibla, heading;
  final bool live, ok;
  final Color tone;
  final List<String> marks;
  const _DialPainter({required this.qibla, required this.heading, required this.live, required this.ok, required this.tone, required this.marks});

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = math.min(s.width, s.height) / 2 - 22;
    final col = ok ? _okGold : tone;
    Offset dir(double deg) => Offset(math.sin(_rad(deg)), -math.cos(_rad(deg)));
    final halo = Paint()..color = Colors.white.withValues(alpha: 0.75);

    // a soft glass disc, so the dial reads over any photo
    canvas.drawCircle(c, r, Paint()..color = Colors.white.withValues(alpha: 0.10));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = Colors.white.withValues(alpha: 0.55));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = col);

    // ticks every 30°, turning with the world
    for (var d = 0; d < 360; d += 30) {
      final a = d - heading;
      final big = d % 90 == 0;
      canvas.drawLine(c + dir(a) * (r - 5), c + dir(a) * (r - (big ? 15 : 10)),
          Paint()..strokeWidth = big ? 2.6 : 1.8..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: 0.9));
    }

    // the top of the phone: a fixed guide straight up, and a small mark above the ring
    if (live) {
      final dash = Paint()..strokeWidth = 2..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: 0.75);
      for (var y = 14.0; y < r - 18; y += 12) {
        canvas.drawLine(c - Offset(0, y), c - Offset(0, y + 5), dash);
      }
      final top = c - Offset(0, r + 4);
      final tri = Path()
        ..moveTo(top.dx, top.dy + 8)
        ..lineTo(top.dx - 9, top.dy - 7)
        ..lineTo(top.dx + 9, top.dy - 7)
        ..close();
      canvas.drawPath(tri, Paint()..color = Colors.white);
      canvas.drawPath(tri, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..strokeJoin = StrokeJoin.round..color = col);
    }

    // the line to the qibla
    final qa = qibla - heading;
    final tip = c + dir(qa) * r;
    if (ok) {
      canvas.drawLine(c, tip, Paint()..strokeWidth = 16..strokeCap = StrokeCap.round..color = _okGold.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
    // a strong line of gold to Makkah, edged in white so it stands out over any map
    canvas.drawLine(c, tip, Paint()..strokeWidth = 12..strokeCap = StrokeCap.round..color = Colors.black.withValues(alpha: 0.18)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    canvas.drawLine(c, tip, Paint()..strokeWidth = 11..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: 0.9));
    canvas.drawLine(c, tip, Paint()..strokeWidth = 6.5..strokeCap = StrokeCap.round..color = ok ? _okGold : const Color(0xFFC9A24A));

    // the four directions on the ring
    for (var i = 0; i < 4; i++) {
      final deg = i * 90.0;
      if ((((deg - qibla + 540) % 360) - 180).abs() < 14) continue;
      final p = c + dir(deg - heading) * r;
      canvas.drawCircle(p, 13, halo);
      canvas.drawCircle(p, 13, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = col.withValues(alpha: 0.7));
      final tp = TextPainter(
          text: TextSpan(
              text: marks[i],
              style: TextStyle(fontFamily: 'Tajawal', fontSize: 12.5, fontWeight: FontWeight.w800, color: i == 0 ? tone : const Color(0xFF1F1B14), height: 1.1)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }

    // the Kaaba where the line meets the ring
    canvas.drawCircle(tip, 19, Paint()..color = ok ? _okGold : Colors.white);
    canvas.drawCircle(tip, 19, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = col);
    final box = RRect.fromRectAndRadius(Rect.fromCenter(center: tip, width: 17, height: 17), const Radius.circular(2.5));
    canvas.drawRRect(box, Paint()..color = const Color(0xFF17140F));
    canvas.drawRect(Rect.fromLTWH(tip.dx - 8.5, tip.dy - 4, 17, 2.8), Paint()..color = const Color(0xFFD6B55E));

    // the reader himself
    canvas.drawCircle(c, 11, Paint()..color = Colors.white);
    canvas.drawCircle(c, 7, Paint()..color = col);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.qibla != qibla || o.heading != heading || o.ok != ok || o.tone != tone || o.live != live;
}

List<String> _marks() => uiRtl ? const ['ش', 'ق', 'ج', 'غ'] : const ['N', 'E', 'S', 'W'];

/// The map round the reader, turned so that where the phone points is up, with the mosques near him.
/// On the iPhone it is Apple's satellite map; elsewhere the open street map.
class _QiblaMap extends StatefulWidget {
  final LatLng me;
  final double zoom;
  final double heading;
  final List<_Mosque> mosques;
  final bool names;
  const _QiblaMap({super.key, required this.me, required this.zoom, required this.heading, required this.mosques, this.names = false});
  @override
  State<_QiblaMap> createState() => _QiblaMapState();
}

class _QiblaMapState extends State<_QiblaMap> {
  am.AppleMapController? _ac;
  final _osm = MapController();
  Set<am.Annotation> _ann = const {};
  List<_Mosque>? _annFor;
  double _sentH = -999, _sentZ = -1;
  DateTime _sentAt = DateTime(2000);

  @override
  void didUpdateWidget(_QiblaMap old) {
    super.didUpdateWidget(old);
    if (old.zoom != widget.zoom && !_apple) {
      try {
        _osm.move(widget.me, widget.zoom);
      } catch (_) {}
    }
    _sendApple();
  }

  /// Turns Apple's map with the phone; not more often than the map can follow.
  void _sendApple({bool force = false}) {
    final c = _ac;
    if (c == null) return;
    final h = (widget.heading % 360 + 360) % 360;
    final now = DateTime.now();
    if (!force && (h - _sentH).abs() < 0.6 && widget.zoom == _sentZ) return;
    if (!force && now.difference(_sentAt).inMilliseconds < 60 && widget.zoom == _sentZ) return;
    _sentH = h;
    _sentZ = widget.zoom;
    _sentAt = now;
    try {
      c.moveCamera(am.CameraUpdate.newCameraPosition(
          am.CameraPosition(target: am.LatLng(widget.me.latitude, widget.me.longitude), zoom: widget.zoom, heading: h)));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_apple) {
      if (!identical(_annFor, widget.mosques)) {
        _annFor = widget.mosques;
        _ann = {
          for (final (i, m) in widget.mosques.take(15).indexed)
            am.Annotation(
              annotationId: am.AnnotationId('m$i'),
              position: am.LatLng(m.at.latitude, m.at.longitude),
              infoWindow: am.InfoWindow(title: m.name, snippet: _dist(m.km), onTap: () => _goTo(m)),
            ),
        };
      }
      return am.AppleMap(
        initialCameraPosition: am.CameraPosition(
            target: am.LatLng(widget.me.latitude, widget.me.longitude), zoom: widget.zoom, heading: (widget.heading % 360 + 360) % 360),
        mapType: am.MapType.hybrid,
        compassEnabled: false,
        rotateGesturesEnabled: false,
        scrollGesturesEnabled: false,
        zoomGesturesEnabled: false,
        pitchGesturesEnabled: false,
        myLocationEnabled: false,
        onMapCreated: (c) {
          _ac = c;
          _sendApple(force: true);
        },
        annotations: _ann,
      );
    }
    // the open street map, turned as a whole; each mosque turned back so it stands upright
    final brown = brownOf(context);
    final a = -_rad(widget.heading);
    return LayoutBuilder(builder: (context, box) {
      final d = math.sqrt(box.maxWidth * box.maxWidth + box.maxHeight * box.maxHeight);
      return ClipRect(
        child: OverflowBox(
          minWidth: d,
          maxWidth: d,
          minHeight: d,
          maxHeight: d,
          child: Transform.rotate(
            angle: a,
            child: FlutterMap(
              mapController: _osm,
              options: MapOptions(
                initialCenter: widget.me,
                initialZoom: widget.zoom,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.tibyan.quran', maxZoom: 19),
                MarkerLayer(markers: [
                  for (final m in widget.mosques.take(12))
                    Marker(
                      point: m.at,
                      width: widget.names ? 190 : 34,
                      height: widget.names ? 190 : 34,
                      child: Transform.rotate(
                        angle: -a,
                        child: Center(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(color: brown, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                              child: const Icon(Sf.mosque_rounded, color: Colors.white, size: 17),
                            ),
                            if (widget.names) ...[
                              const SizedBox(width: 4),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                      color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x2A000000), blurRadius: 6)]),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                    Text(m.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1F1B14), height: 1.2)),
                                    Text(_dist(m.km), style: TextStyle(fontSize: 10.5, color: brown, height: 1.2)),
                                  ]),
                                ),
                              ),
                            ],
                          ]),
                        ),
                      ),
                    ),
                ]),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// The map is made only once its page has finished coming in, then shows softly: the page slides in light
/// and smooth, and the map does not hold it back.
class _AfterArrive extends StatefulWidget {
  final Widget child;
  final Widget placeholder;
  const _AfterArrive({required this.child, required this.placeholder});
  @override
  State<_AfterArrive> createState() => _AfterArriveState();
}

class _AfterArriveState extends State<_AfterArrive> {
  bool _ready = false;
  Animation<double>? _a;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.status == AnimationStatus.completed) {
      _go();
      return;
    }
    if (_a != a) {
      _a?.removeStatusListener(_on);
      _a = a..addStatusListener(_on);
    }
  }

  void _on(AnimationStatus s) {
    if (s == AnimationStatus.completed) _go();
  }

  void _go() {
    // one more frame, so the page is still before the map is made
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_ready) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _a?.removeStatusListener(_on);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        widget.placeholder,
        if (_ready)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOut,
            child: widget.child,
            builder: (context, t, child) => Opacity(opacity: t, child: child),
          ),
      ]);
}

/// The map and the dial together, turning smoothly with the phone.
class _QiblaView extends StatelessWidget {
  final LatLng me;
  final double qibla, zoom;
  final _Compass compass;
  final List<_Mosque> mosques;
  final bool names;
  final double dialPad;
  const _QiblaView({required this.me, required this.qibla, required this.zoom, required this.compass, required this.mosques, this.names = false, this.dialPad = 0});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return ListenableBuilder(
      listenable: compass,
      builder: (context, _) {
        final live = compass.heading != null;
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: live ? compass.turned : 0.0),
          duration: const Duration(milliseconds: 140),
          builder: (context, v, _) {
            final h = (v % 360 + 360) % 360;
            final ok = live && _turn(compass.heading!, qibla).abs() < _okDeg;
            return Stack(fit: StackFit.expand, children: [
              IgnorePointer(
                ignoring: !names,
                child: _AfterArrive(
                  placeholder: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B4A3E), Color(0xFF2A332C)]),
                    ),
                  ),
                  child: _QiblaMap(me: me, zoom: zoom, heading: v, mosques: mosques, names: names),
                ),
              ),
              IgnorePointer(
                child: Padding(
                  padding: EdgeInsets.all(dialPad),
                  child: CustomPaint(painter: _DialPainter(qibla: qibla, heading: h, live: live, ok: ok, tone: brown, marks: _marks())),
                ),
              ),
            ]);
          },
        );
      },
    );
  }
}

/// The words under the dial: turn right, turn left, or facing the qibla.
class _TurnLine extends StatelessWidget {
  final double qibla;
  final _Compass compass;
  final bool big;
  const _TurnLine({required this.qibla, required this.compass, this.big = false});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return ListenableBuilder(
      listenable: compass,
      builder: (context, _) {
        final h = compass.heading;
        final fs = big ? 22.0 : 13.5;
        if (h == null) {
          return Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Sf.screen_rotation_alt_rounded, size: fs + 2, color: softInk(context)),
            const SizedBox(width: 6),
            Flexible(child: Text(tr('حرّك الجوال لتعمل البوصلة'), style: TextStyle(fontSize: fs - 3, fontWeight: FontWeight.w700, color: softInk(context)))),
          ]);
        }
        final t = _turn(h, qibla);
        final ok = t.abs() < _okDeg;
        final col = ok ? const Color(0xFFB98A2E) : brown;
        return Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ok ? Sf.check_circle_rounded : (t > 0 ? Sf.rotate_right_rounded : Sf.rotate_left_rounded), size: fs + 4, color: col),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
                ok ? tr('متجه نحو القبلة') : '${tr(t > 0 ? 'استدر يمينًا' : 'استدر يسارًا')} ${ar(t.abs().round())}°',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fs, fontWeight: FontWeight.w800, color: col)),
          ),
        ]);
      },
    );
  }
}

/// A gentle tap on the hand the moment the phone comes to face the qibla.
class _Buzz {
  bool _was = false;
  void check(_Compass c, double qibla) {
    final h = c.heading;
    final ok = h != null && _turn(h, qibla).abs() < _okDeg;
    if (ok && !_was) HapticFeedback.mediumImpact();
    _was = ok;
  }
}

/// On the prayer page: a small live map with the dial; a press opens the whole map.
class QiblaMapCard extends StatefulWidget {
  final double lat, lng;
  const QiblaMapCard({super.key, required this.lat, required this.lng});
  @override
  State<QiblaMapCard> createState() => _QiblaMapCardState();
}

class _QiblaMapCardState extends State<QiblaMapCard> {
  final _compass = _Compass();
  final _buzz = _Buzz();
  List<_Mosque> _m = const [];

  @override
  void initState() {
    super.initState();
    _compass.start();
    _compass.addListener(_onTurn);
    _Mosques.near(LatLng(widget.lat, widget.lng)).then((l) {
      if (mounted) setState(() => _m = l);
    }).catchError((_) {});
  }

  void _onTurn() => _buzz.check(_compass, PrayerTimes.qibla(widget.lat, widget.lng));

  @override
  void dispose() {
    _compass.removeListener(_onTurn);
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
            height: 230,
            child: IgnorePointer(child: _QiblaView(me: me, qibla: q, zoom: 15, compass: _compass, mosques: _m, dialPad: 4)),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _TurnLine(qibla: q, compass: _compass)),
          if (_m.isNotEmpty) Text('${countAr(_m.length, 'مسجد', 'مسجدان', 'مساجد', 'مسجدًا')} ${_m.length == 1 ? tr('قريب') : (_m.length == 2 ? tr('قريبان') : tr('قريبة'))}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
        ]),
      ]),
    );
  }
}

/// «القبلة والمساجد»: the map round the reader turning with his phone, the dial whose line to Makkah
/// stands straight up when he faces the qibla, and the mosques near him.
class QiblaScreen extends StatefulWidget {
  final double lat, lng;
  const QiblaScreen({super.key, required this.lat, required this.lng});
  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  final _compass = _Compass();
  final _buzz = _Buzz();
  List<_Mosque> _m = const [];
  bool _loading = true;
  double _zoom = 16;

  LatLng get me => LatLng(widget.lat, widget.lng);
  double get _q => PrayerTimes.qibla(widget.lat, widget.lng);

  @override
  void initState() {
    super.initState();
    _compass.start();
    _compass.addListener(_onTurn);
    _loadMosques();
  }

  Future<void> _loadMosques() async {
    try {
      final l = await _Mosques.near(me);
      if (mounted) {
        setState(() {
          _m = l;
          _loading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      // the notice of the network only when the phone is truly off it
      if (!await _online() && mounted) showNetNotice(context);
    }
  }

  void _onTurn() => _buzz.check(_compass, _q);

  @override
  void dispose() {
    _compass.removeListener(_onTurn);
    _compass.dispose();
    super.dispose();
  }

  void _list() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 20), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
          child: Text(tr('المساجد القريبة'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Text(tr('اضغط المسجد ليفتح لك الطريق إليه في الخرائط.'), style: TextStyle(fontSize: 12.5, color: softInk(ctx))),
        ),
        for (final m in _m)
          ListTile(
            leading: IconSquare(Sf.mosque_rounded, brownOf(ctx)),
            title: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_dist(m.km)),
            trailing: Icon(Sf.directions_rounded, color: brownOf(ctx)),
            onTap: () {
              Navigator.pop(ctx);
              _goTo(m);
            },
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final brown = brownOf(context);
    final km = _km(me, _kaaba);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Glass(
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(tr('القبلة والمساجد'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
      body: Stack(children: [
        Positioned.fill(
          child: LayoutBuilder(builder: (context, box) {
            final pad = math.max(18.0, (box.maxWidth - math.min(box.maxWidth, box.maxHeight * 0.62)) / 2);
            return _QiblaView(me: me, qibla: q, zoom: _zoom, compass: _compass, mosques: _m, names: true, dialPad: pad);
          }),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: bottom + 14,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              // nearer and farther in one pane of glass, as the iPhone's maps have them
              Pulse(
                low: 0.94,
                child: Glass(
                  radius: kTopH / 2,
                  child: SizedBox(
                    height: kTopH + 4,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox(width: 4),
                      for (final z in [(Sf.add_rounded, 'تكبير', 1.0), (Sf.remove_rounded, 'تصغير', -1.0)])
                        Tooltip(
                          message: tr(z.$2),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _zoom = (_zoom + z.$3).clamp(12.0, 18.5));
                            },
                            child: SizedBox(width: 46, height: kTopH + 4, child: Icon(z.$1, size: 22, color: isDark(context) ? Colors.white : const Color(0xFF1F1B14))),
                          ),
                        ),
                      const SizedBox(width: 4),
                    ]),
                  ),
                ),
              ),
              const Spacer(),
              Pulse(
                low: 0.94,
                child: GestureDetector(
                  onTap: _m.isEmpty ? null : _list,
                  child: Glass(
                    radius: 25,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Sf.mosque_rounded, color: brown, size: 19),
                        const SizedBox(width: 7),
                        Text(_loading ? tr('جارٍ البحث عن المساجد…') : (_m.isEmpty ? tr('لم تُعرف مساجد قريبة') : '${countAr(_m.length, 'مسجد', 'مسجدان', 'مساجد', 'مسجدًا')} ${_m.length == 1 ? tr('قريب') : (_m.length == 2 ? tr('قريبان') : tr('قريبة'))}'),
                            style: TextStyle(fontWeight: FontWeight.w800, color: brown, fontSize: 13.5)),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Glass(
              radius: 26,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _TurnLine(qibla: q, compass: _compass, big: true),
                  const SizedBox(height: 6),
                  Text('${tr('القبلة')} ${ar(q.round())}°  •  ${tr('مكة')} ${ar(km.round())} كم',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: softInk(context))),
                  const SizedBox(height: 2),
                  Text(tr('أمسك الجوال مستويًا، واستدر حتى يقف الخط مستقيمًا إلى الأعلى.'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: softInk(context), height: 1.6)),
                ]),
              ),
            ),
          ]),
        ),
        if (!_apple)
          Positioned(
            bottom: bottom + 2,
            left: 6,
            child: Text('© OpenStreetMap', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 9.5, color: Colors.black.withValues(alpha: 0.6))),
          ),
      ]),
    );
  }
}
