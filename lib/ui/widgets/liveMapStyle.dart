import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'
    show BitmapDescriptor;

import '../screens/map/appMap/appMapTypes.dart';

/// Shared look of the live tracking maps (small booking map + full screen):
/// a navigation-style route line and the technician / destination markers.
class LiveMapStyle {
  LiveMapStyle._();

  /// Road route (server points) or, until it arrives, a straight fallback.
  static List<AppMapPolyline> route({
    required String id,
    required List<AppLatLng> points,
    required Color accent,
    bool compact = false,
  }) {
    if (points.length < 2) return const [];
    return [
      AppMapPolyline(
        id: id,
        points: points,
        color: accent,
        width: compact ? 4 : 6,
        borderColor: Color.lerp(accent, Colors.black, 0.35),
        borderWidth: compact ? 1.5 : 2,
      ),
    ];
  }

  static List<AppLatLng> routePoints(List<List<double>> serverPoints) =>
      serverPoints.map((p) => AppLatLng(p[0], p[1])).toList();

  /// Same as the server's snapping distance: farther than this the technician
  /// left the route, and the server sends a new one.
  static const double offRouteMeters = 75;

  /// Road route from the server, with the part the technician has already
  /// driven cut off at their current position (like Google Maps / Careem).
  /// Positions arrive every ~2 s in real time while the route comes with the
  /// slower server refresh, so this keeps the line starting under the car.
  /// Returns the route unchanged when the technician is off it.
  static List<AppLatLng> routeAhead(
    List<List<double>> serverPoints,
    AppLatLng technician,
  ) {
    final List<AppLatLng> pts = routePoints(serverPoints);
    if (pts.length < 2) return pts;
    final double kx = 111320.0 * math.cos(technician.latitude * math.pi / 180);
    const double ky = 110540.0;
    int bestSeg = -1;
    double bestT = 0;
    double bestD = double.infinity;
    for (int i = 0; i < pts.length - 1; i++) {
      final double ax = (pts[i].longitude - technician.longitude) * kx;
      final double ay = (pts[i].latitude - technician.latitude) * ky;
      final double dx = (pts[i + 1].longitude - technician.longitude) * kx - ax;
      final double dy = (pts[i + 1].latitude - technician.latitude) * ky - ay;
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
    if (bestSeg < 0 || bestD > offRouteMeters) return pts;
    final AppLatLng a = pts[bestSeg];
    final AppLatLng b = pts[bestSeg + 1];
    final AppLatLng onRoute = AppLatLng(
      a.latitude + bestT * (b.latitude - a.latitude),
      a.longitude + bestT * (b.longitude - a.longitude),
    );
    return [onRoute, ...pts.sublist(bestSeg + 1)];
  }

  // ---------------------------------------------------------------- markers

  static final Map<String, BitmapDescriptor> _cache = {};

  /// Technician: car in a round badge with a soft "live" halo. Anchor centre.
  static Future<BitmapDescriptor> technicianIcon({
    required Color accent,
    required double size,
    required double pixelRatio,
  }) => _cached('tech_${accent.toARGB32()}_${size}_$pixelRatio', () {
    return _render(size, size, pixelRatio, (c) {
      final Offset o = Offset(size / 2, size / 2);
      final double r = size / 2;
      c.drawCircle(o, r, Paint()..color = accent.withValues(alpha: 0.22));
      c.drawCircle(
        o.translate(0, 1),
        r * 0.70,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.30)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      c.drawCircle(o, r * 0.70, Paint()..color = Colors.white);
      c.drawCircle(o, r * 0.58, Paint()..color = accent);
      _glyph(c, Icons.directions_car_filled_rounded, o, r * 0.72, Colors.white);
    });
  }, pixelRatio, size, size);

  /// Destination: pin with a house. Anchor bottom-centre.
  static Future<BitmapDescriptor> destinationIcon({
    required Color accent,
    required double size,
    required double pixelRatio,
  }) {
    final double h = size * 1.25;
    return _cached('dest_${accent.toARGB32()}_${size}_$pixelRatio', () {
      return _render(size, h, pixelRatio, (c) {
        final Path pin = _pinPath(size, h);
        c.drawPath(
          pin.shift(const Offset(0, 1)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
        c.drawPath(pin, Paint()..color = accent);
        c.drawPath(
          pin,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.06,
        );
        final Offset o = Offset(size / 2, size * 0.45);
        c.drawCircle(o, size * 0.27, Paint()..color = Colors.white);
        _glyph(c, Icons.home_rounded, o, size * 0.36, accent);
      });
    }, pixelRatio, size, h);
  }

  /// Same designs as Flutter widgets for the OpenStreetMap path.
  static Widget technicianWidget(Color accent, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: accent.withValues(alpha: 0.22),
    ),
    alignment: Alignment.center,
    child: Container(
      width: size * 0.70,
      height: size * 0.70,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent,
        border: Border.all(color: Colors.white, width: size * 0.06),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)],
      ),
      child: Icon(
        Icons.directions_car_filled_rounded,
        color: Colors.white,
        size: size * 0.36,
      ),
    ),
  );

  static Widget destinationWidget(Color accent, double size) => SizedBox(
    width: size,
    height: size * 1.25,
    child: CustomPaint(
      painter: _PinPainter(accent),
      child: Align(
        alignment: const Alignment(0, -0.28),
        child: Container(
          width: size * 0.54,
          height: size * 0.54,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          child: Icon(Icons.home_rounded, color: accent, size: size * 0.36),
        ),
      ),
    ),
  );

  // ---------------------------------------------------------------- helpers

  static Path _pinPath(double w, double h) {
    final double r = w * 0.42;
    final Offset c = Offset(w / 2, r + w * 0.05);
    final double a = math.asin((r * 0.55) / r);
    return Path()
      ..moveTo(w / 2, h - w * 0.04)
      ..lineTo(c.dx - r * math.cos(a), c.dy + r * math.sin(a))
      ..arcTo(
        Rect.fromCircle(center: c, radius: r),
        math.pi - a,
        math.pi + 2 * a,
        false,
      )
      ..close();
  }

  static void _glyph(Canvas c, IconData icon, Offset centre, double size, Color color) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, centre - Offset(tp.width / 2, tp.height / 2));
  }

  static Future<BitmapDescriptor> _cached(
    String key,
    Future<ui.Image> Function() draw,
    double pixelRatio,
    double width,
    double height,
  ) async {
    final BitmapDescriptor? hit = _cache[key];
    if (hit != null) return hit;
    final ui.Image image = await draw();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return _cache[key] = BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: width,
      height: height,
    );
  }

  static Future<ui.Image> _render(
    double w,
    double h,
    double pixelRatio,
    void Function(Canvas c) paint,
  ) {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder)..scale(pixelRatio);
    paint(canvas);
    return recorder.endRecording().toImage(
      (w * pixelRatio).ceil(),
      (h * pixelRatio).ceil(),
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Path pin = LiveMapStyle._pinPath(size.width, size.height);
    canvas.drawShadow(pin, Colors.black, 2, false);
    canvas.drawPath(pin, Paint()..color = accent);
    canvas.drawPath(
      pin,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.06,
    );
  }

  @override
  bool shouldRepaint(covariant _PinPainter old) => old.accent != accent;
}
