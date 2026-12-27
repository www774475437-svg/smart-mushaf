import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'settings.dart';

/// The phone shaken five times, the app open before the reader: he wants to tell of a fault. Walking and
/// running are far weaker, and a single knock is one stroke, not five there and back. Nothing is listened to
/// while the app is away, and the reader can stop it for good.
class Shake with WidgetsBindingObserver {
  Shake._();
  static final Shake I = Shake._();

  static bool get on => AppSettings.I.numOf('shakeTell', 1) == 1;
  static set on(bool v) {
    AppSettings.I.setNum('shakeTell', v ? 1 : 0);
    I._set();
  }

  VoidCallback? _then;
  StreamSubscription<UserAccelerometerEvent>? _sub;

  static void start(VoidCallback then) {
    if (kIsWeb || AppSettings.shots || I._then != null) return;
    if (defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.android) return;
    I._then = then;
    WidgetsBinding.instance.addObserver(I);
    I._set();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => _set();

  void _set() {
    final st = WidgetsBinding.instance.lifecycleState;
    final want = on && _then != null && (st == null || st == AppLifecycleState.resumed);
    if (!want) {
      _sub?.cancel();
      _sub = null;
      _count.clear();
    } else if (_sub == null) {
      try {
        _sub = userAccelerometerEventStream(samplingPeriod: const Duration(milliseconds: 40)).listen((e) {
          if (_count.add(e.x, e.y, e.z, DateTime.now().millisecondsSinceEpoch)) {
            HapticFeedback.mediumImpact();
            _then?.call();
          }
        }, onError: (_) {
          _sub?.cancel();
        }, cancelOnError: true);
      } catch (_) {}
    }
  }

  final _count = ShakeCount();
}

/// Counts the strokes: each a strong push the other way from the one before it.
class ShakeCount {
  static const push = 14.0, need = 5, within = 3200;
  final _at = <int>[];
  double _x = 0, _y = 0, _z = 0;
  int _rest = 0;

  void clear() => _at.clear();

  bool add(double x, double y, double z, int ms) {
    if (ms < _rest) return false;
    final f = sqrt(x * x + y * y + z * z);
    if (f < push) return false;
    if (_at.isNotEmpty) {
      if (ms - _at.last > 900) {
        _at.clear();
      } else {
        // still the same stroke, or not against it
        if (x * _x + y * _y + z * _z > -0.3 * f * sqrt(_x * _x + _y * _y + _z * _z)) return false;
      }
    }
    _at.add(ms);
    _x = x;
    _y = y;
    _z = z;
    _at.removeWhere((t) => ms - t > within);
    // there and back is one shake
    if (_at.length < need * 2 - 1) return false;
    _at.clear();
    _rest = ms + 3000;
    return true;
  }
}
