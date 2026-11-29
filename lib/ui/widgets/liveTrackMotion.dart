import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../screens/map/appMap/appMapTypes.dart';

/// Distance in metres (flat projection; fine for city distances).
double liveMeters(AppLatLng a, AppLatLng b) {
  final double kx = 111320.0 * math.cos(a.latitude * math.pi / 180);
  const double ky = 110540.0;
  final double dx = (b.longitude - a.longitude) * kx;
  final double dy = (b.latitude - a.latitude) * ky;
  return math.sqrt(dx * dx + dy * dy);
}

/// Drops GPS glitches: a position that would need an impossible speed from
/// the last good one (a jump of kilometres in seconds) is ignored, unless
/// several readings in a row agree on the new place (then it is real, e.g.
/// tracking resumed after a long gap).
class LiveJumpFilter {
  LiveJumpFilter({this.maxSpeedMps = 55, this.confirmReadings = 3});

  /// ~200 km/h. Anything faster is a glitch for a technician's car.
  final double maxSpeedMps;
  final int confirmReadings;

  /// Small moves are always fine (GPS noise, snapping on the route).
  static const double _alwaysOkMeters = 150;
  static const double _agreeMeters = 300;
  static const Duration _restartAfter = Duration(minutes: 2);

  AppLatLng? _last;
  DateTime? _lastAt;
  final List<AppLatLng> _pending = [];

  AppLatLng? get last => _last;

  /// True when [p] is a believable next position (and becomes the new last).
  bool accept(AppLatLng p, {DateTime? at}) {
    final DateTime now = at ?? DateTime.now();
    final AppLatLng? last = _last;
    if (last == null || now.difference(_lastAt!) > _restartAfter) {
      _take(p, now);
      return true;
    }
    final double d = liveMeters(last, p);
    final double secs = math.max(
      1.0,
      now.difference(_lastAt!).inMilliseconds / 1000,
    );
    if (d <= _alwaysOkMeters || d / secs <= maxSpeedMps) {
      _take(p, now);
      return true;
    }
    _pending.add(p);
    if (_pending.length > confirmReadings) _pending.removeAt(0);
    if (_pending.length >= confirmReadings &&
        _pending.every((q) => liveMeters(q, p) <= _agreeMeters)) {
      _take(p, now);
      return true;
    }
    return false;
  }

  void reset() {
    _last = null;
    _lastAt = null;
    _pending.clear();
  }

  void _take(AppLatLng p, DateTime now) {
    _last = p;
    _lastAt = now;
    _pending.clear();
  }
}

/// Keeps the technician's progress along the road route, like Google Maps:
/// the line starts under the car, the driven part disappears, and progress
/// only moves forward. A reading off the line keeps the last line instead of
/// flashing the whole original route.
class LiveRouteProgress {
  static const double offRouteMeters = 75;

  List<AppLatLng> _route = const [];
  String _signature = '';
  int _seg = 0;
  List<AppLatLng>? _lastAhead;
  AppLatLng? _snapped;

  bool get hasRoute => _route.length >= 2;

  /// Where to draw the car: on the road (like Google Maps) when the last
  /// position was near the route, otherwise null (use the raw position).
  AppLatLng? get snappedCar => _snapped;

  /// New road route from the server (often already trimmed by it).
  void setRoute(List<List<double>> serverPoints) {
    if (serverPoints.length < 2) return;
    final String sig =
        '${serverPoints.length}:${serverPoints.first}:${serverPoints.last}';
    if (sig == _signature) return;
    _signature = sig;
    _route = serverPoints.map((p) => AppLatLng(p[0], p[1])).toList();
    _seg = 0;
    _lastAhead = null;
    _snapped = null;
  }

  /// The part of the route still ahead of [car].
  List<AppLatLng> ahead(AppLatLng car) {
    if (_route.length < 2) return _route;
    final double kx = 111320.0 * math.cos(car.latitude * math.pi / 180);
    const double ky = 110540.0;
    int bestSeg = -1;
    double bestT = 0;
    double bestD = double.infinity;
    // Forward only (small slack for GPS noise): never jump back to an
    // earlier pass of the same road.
    for (int i = math.max(0, _seg - 1); i < _route.length - 1; i++) {
      final double ax = (_route[i].longitude - car.longitude) * kx;
      final double ay = (_route[i].latitude - car.latitude) * ky;
      final double dx = (_route[i + 1].longitude - car.longitude) * kx - ax;
      final double dy = (_route[i + 1].latitude - car.latitude) * ky - ay;
      final double len2 = dx * dx + dy * dy;
      final double t = len2 > 0
          ? (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0).toDouble()
          : 0.0;
      final double px = ax + t * dx;
      final double py = ay + t * dy;
      final double d = math.sqrt(px * px + py * py);
      if (d < bestD) {
        bestD = d;
        bestSeg = i;
        bestT = t;
      }
    }
    if (bestSeg < 0 || bestD > offRouteMeters) {
      _snapped = null;
      return _lastAhead ?? _route;
    }
    _seg = bestSeg;
    final AppLatLng a = _route[bestSeg];
    final AppLatLng b = _route[bestSeg + 1];
    final AppLatLng onRoute = AppLatLng(
      a.latitude + bestT * (b.latitude - a.latitude),
      a.longitude + bestT * (b.longitude - a.longitude),
    );
    _snapped = onRoute;
    return _lastAhead = [onRoute, ..._route.sublist(bestSeg + 1)];
  }
}

/// Slides the car marker to each new position instead of jumping, like
/// Google Maps. Calls [onFrame] about 20 times a second while moving.
class LiveMarkerMotion {
  LiveMarkerMotion({required TickerProvider vsync, required this.onFrame}) {
    _ticker = vsync.createTicker(_tick);
  }

  final void Function(AppLatLng position) onFrame;

  /// Real-time positions arrive about every 2 s; gliding a bit less than
  /// that keeps the car moving smoothly without lagging behind.
  static const Duration duration = Duration(milliseconds: 1600);
  static const Duration _frameEvery = Duration(milliseconds: 50);

  /// Farther than this the car is placed directly (no long slide across town).
  static const double _teleportMeters = 1000;

  late final Ticker _ticker;
  AppLatLng? _from;
  AppLatLng? _to;
  AppLatLng? _shown;
  Duration _startedAt = Duration.zero;
  Duration _now = Duration.zero;
  Duration _lastFrame = Duration.zero;

  AppLatLng? get position => _shown;

  void moveTo(AppLatLng target) {
    final AppLatLng? shown = _shown;
    if (shown == null || liveMeters(shown, target) > _teleportMeters) {
      _ticker.stop();
      _shown = _from = _to = target;
      onFrame(target);
      return;
    }
    if (liveMeters(shown, target) < 0.5) return;
    _from = shown;
    _to = target;
    if (_ticker.isActive) {
      _startedAt = _now;
    } else {
      _startedAt = Duration.zero;
      _now = Duration.zero;
      _lastFrame = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    final AppLatLng? from = _from;
    final AppLatLng? to = _to;
    if (from == null || to == null) return;
    final double t =
        ((elapsed - _startedAt).inMicroseconds / duration.inMicroseconds)
            .clamp(0.0, 1.0)
            .toDouble();
    if (t < 1 && elapsed - _lastFrame < _frameEvery) return;
    _lastFrame = elapsed;
    _shown = AppLatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );
    onFrame(_shown!);
    if (t >= 1) _ticker.stop();
  }

  void dispose() => _ticker.dispose();
}
