import 'package:flutter_test/flutter_test.dart';

import 'package:edemand_partner/ui/screens/map/appMap/appMapTypes.dart';
import 'package:edemand_partner/ui/widgets/liveTrackMotion.dart';

void main() {
  final DateTime t0 = DateTime(2026, 11, 27, 10);
  DateTime at(int s) => t0.add(Duration(seconds: s));

  group('LiveJumpFilter', () {
    test('accepts normal driving, drops a jump to another country', () {
      final f = LiveJumpFilter();
      expect(f.accept(const AppLatLng(24.3450, 54.5200), at: at(0)), isTrue);
      // ~40 m in 2 s (72 km/h): fine.
      expect(f.accept(const AppLatLng(24.3446, 54.5202), at: at(2)), isTrue);
      // Pakistan 2 s later: glitch.
      expect(f.accept(const AppLatLng(33.9741, 73.0799), at: at(4)), isFalse);
      // Back on the road: fine, and the glitch did not become "last".
      expect(f.accept(const AppLatLng(24.3442, 54.5204), at: at(6)), isTrue);
      expect(f.last!.latitude, closeTo(24.3442, 1e-9));
    });

    test('accepts a real relocation once 3 readings agree', () {
      final f = LiveJumpFilter();
      f.accept(const AppLatLng(24.3450, 54.5200), at: at(0));
      expect(f.accept(const AppLatLng(25.2048, 55.2708), at: at(2)), isFalse);
      expect(f.accept(const AppLatLng(25.2049, 55.2709), at: at(4)), isFalse);
      expect(f.accept(const AppLatLng(25.2050, 55.2710), at: at(6)), isTrue);
    });

    test('accepts anything after a long gap', () {
      final f = LiveJumpFilter();
      f.accept(const AppLatLng(24.3450, 54.5200), at: at(0));
      expect(f.accept(const AppLatLng(25.2048, 55.2708), at: at(200)), isTrue);
    });
  });

  group('LiveRouteProgress', () {
    // A straight road east, then north (approx 1.1 km per 0.01 deg).
    final route = <List<double>>[
      [24.3000, 54.5000],
      [24.3000, 54.5100],
      [24.3000, 54.5200],
      [24.3100, 54.5200],
    ];

    test('line starts under the car and only shrinks', () {
      final p = LiveRouteProgress()..setRoute(route);
      final a = p.ahead(const AppLatLng(24.3001, 54.5050));
      expect(a.first.longitude, closeTo(54.5050, 1e-6));
      expect(a.length, 4);
      final b = p.ahead(const AppLatLng(24.3000, 54.5150));
      expect(b.length, 3);
    });

    test('off-route glitch keeps the last line (no flash of the full route)', () {
      final p = LiveRouteProgress()..setRoute(route);
      final a = p.ahead(const AppLatLng(24.3000, 54.5150));
      final glitch = p.ahead(const AppLatLng(33.9741, 73.0799));
      expect(glitch, same(a));
    });

    test('never jumps back to an earlier part of the road', () {
      final p = LiveRouteProgress()..setRoute(route);
      p.ahead(const AppLatLng(24.3050, 54.5200)); // on the north leg
      final back = p.ahead(const AppLatLng(24.3000, 54.5050)); // stale, first leg
      // Stays on the north leg's remaining part, not the whole route.
      expect(back.length, lessThanOrEqualTo(2));
    });

    test('car is drawn on the road when GPS is a bit off (like Google Maps)', () {
      final p = LiveRouteProgress()..setRoute(route);
      // ~30 m north of the first road.
      p.ahead(const AppLatLng(24.30027, 54.5050));
      expect(p.snappedCar!.latitude, closeTo(24.3000, 1e-6));
      expect(p.snappedCar!.longitude, closeTo(54.5050, 1e-6));
      // Far off the road: not snapped (raw position is used).
      p.ahead(const AppLatLng(24.3200, 54.5050));
      expect(p.snappedCar, isNull);
    });

    test('a new route from the server replaces the old one', () {
      final p = LiveRouteProgress()..setRoute(route);
      p.ahead(const AppLatLng(24.3050, 54.5200));
      p.setRoute([
        [24.3000, 54.5150],
        [24.3100, 54.5150],
      ]);
      final a = p.ahead(const AppLatLng(24.3020, 54.5150));
      expect(a.first.latitude, closeTo(24.3020, 1e-6));
    });
  });
}
