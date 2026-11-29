import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'
    show BitmapDescriptor;

import '../../app/generalImports.dart';
import '../../data/repository/liveTrackingDataRepository.dart';
import '../screens/map/appMap/appMapController.dart';
import '../screens/map/appMap/appMapTypes.dart';
import '../screens/map/appMap/appMapView.dart';
import 'liveMapStyle.dart';
import 'liveTrackMotion.dart';

class MiniMapWidget extends StatefulWidget {
  const MiniMapWidget({
    super.key,
    required this.orderId,
    required this.handymanLat,
    required this.handymanLng,
    this.orderLat,
    this.orderLng,
    this.routePoints,
    this.isHandymanMode = false,
  });

  final String orderId;
  final double handymanLat;
  final double handymanLng;
  final double? orderLat;
  final double? orderLng;

  /// Road route from the server ([lat, lng] pairs). When null the widget
  /// fetches it itself (get_live_tracking_data) and refreshes it as the
  /// technician moves.
  final List<List<double>>? routePoints;
  final bool isHandymanMode;

  @override
  State<MiniMapWidget> createState() => _MiniMapWidgetState();
}

class _MiniMapWidgetState extends State<MiniMapWidget> {
  static const double _mapHeight = 180;
  static const double _techSize = 40;
  static const double _destSize = 34;

  /// Edge room so the marker icons are fully inside the small map.
  static const double _fitPadding = 40;
  static const double _singlePointZoom = 15;
  static const double _maxFitZoom = 17;

  /// Own route refresh (when the parent does not pass one).
  static const double _refetchAfterMeters = 150;
  static const Duration _refetchAfter = Duration(seconds: 45);

  BitmapDescriptor? _handymanIcon;
  BitmapDescriptor? _orderIcon;
  bool _iconsLoaded = false;
  AppMapController? _mapController;

  List<List<double>> _fetchedRoute = const [];
  double? _fetchedAtLat;
  double? _fetchedAtLng;
  DateTime _fetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _fetching = false;

  bool get _hasOrder => widget.orderLat != null && widget.orderLng != null;

  /// Glitch-free car position and forward-only route (like the full map).
  final LiveJumpFilter _jump = LiveJumpFilter();
  final LiveRouteProgress _progress = LiveRouteProgress();
  late AppLatLng _car = AppLatLng(widget.handymanLat, widget.handymanLng);

  List<List<double>> get _route => widget.routePoints ?? _fetchedRoute;

  @override
  void initState() {
    super.initState();
    _jump.accept(_car);
    _maybeFetchRoute();
  }

  @override
  void didUpdateWidget(covariant MiniMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // initialCenter/initialZoom only apply on creation; keep both markers in
    // view as the handyman moves.
    if (oldWidget.handymanLat != widget.handymanLat ||
        oldWidget.handymanLng != widget.handymanLng ||
        oldWidget.orderLat != widget.orderLat ||
        oldWidget.orderLng != widget.orderLng) {
      final AppLatLng next = AppLatLng(widget.handymanLat, widget.handymanLng);
      if (_jump.accept(next)) _car = next;
      _focusMarkers();
      _maybeFetchRoute();
    }
  }

  Future<void> _maybeFetchRoute() async {
    if (widget.routePoints != null || !_hasOrder || _fetching) return;
    final bool movedFar = _fetchedAtLat == null ||
        Geolocator.distanceBetween(
              _fetchedAtLat!,
              _fetchedAtLng!,
              widget.handymanLat,
              widget.handymanLng,
            ) >=
            _refetchAfterMeters;
    final bool stale = DateTime.now().difference(_fetchedAt) >= _refetchAfter;
    if (!movedFar && !stale) return;

    _fetching = true;
    final double lat = widget.handymanLat;
    final double lng = widget.handymanLng;
    try {
      final data = await GetLiveTrackingDataRepository().getLiveTrackingData(
        orderId: widget.orderId,
      );
      _fetchedAtLat = lat;
      _fetchedAtLng = lng;
      _fetchedAt = DateTime.now();
      if (mounted && data.hasRoute) {
        setState(() => _fetchedRoute = data.routePoints);
      }
    } catch (_) {
      // Keep the straight fallback line; retry on the next move.
      _fetchedAt = DateTime.now();
    } finally {
      _fetching = false;
    }
  }

  void _focusMarkers() {
    final controller = _mapController;
    if (controller == null) return;
    final handymanPos = _car;
    if (_hasOrder) {
      controller.fitBounds(
        handymanPos,
        AppLatLng(widget.orderLat!, widget.orderLng!),
        padding: _fitPadding,
      );
    } else {
      controller.animateTo(handymanPos, zoom: _singlePointZoom);
    }
  }

  /// Web-Mercator zoom at which [a]–[b] fit in [size] minus [_fitPadding] on
  /// every side, so the very first frame already frames both markers.
  static double _zoomToFit(AppLatLng a, AppLatLng b, Size size) {
    double latRad(double lat) {
      final s = math.sin(lat * math.pi / 180);
      final radX2 = math.log((1 + s) / (1 - s)) / 2;
      return math.max(math.min(radX2, math.pi), -math.pi) / 2;
    }

    double zoomFor(double px, double fraction) =>
        fraction <= 0 ? _maxFitZoom : math.log(px / 256 / fraction) / math.ln2;

    final usableW = math.max(1.0, size.width - _fitPadding * 2);
    final usableH = math.max(1.0, size.height - _fitPadding * 2);
    final latFraction =
        (latRad(math.max(a.latitude, b.latitude)) -
            latRad(math.min(a.latitude, b.latitude))) /
        math.pi;
    final lngFraction = (a.longitude - b.longitude).abs() / 360;
    final zoom = math.min(
      zoomFor(usableH, latFraction),
      zoomFor(usableW, lngFraction),
    );
    return zoom.clamp(2.0, _maxFitZoom).toDouble();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iconsLoaded) {
      _iconsLoaded = true;
      _loadIcons();
    }
  }

  Future<void> _loadIcons() async {
    final Color accent = Theme.of(context).colorScheme.accentColor;
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final results = await Future.wait([
      LiveMapStyle.technicianIcon(
        accent: accent,
        size: _techSize,
        pixelRatio: ratio,
      ),
      LiveMapStyle.destinationIcon(
        accent: accent,
        size: _destSize,
        pixelRatio: ratio,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _handymanIcon = results[0];
      _orderIcon = results[1];
    });
  }

  static Widget _flightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          color: Theme.of(fromHeroContext).colorScheme.secondaryColor,
          borderRadius: BorderRadius.lerp(
            BorderRadius.circular(12),
            BorderRadius.zero,
            direction == HeroFlightDirection.push
                ? animation.value
                : 1 - animation.value,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.accentColor;
    final handymanPos = _car;
    final hasOrder = _hasOrder;
    final orderPos = hasOrder
        ? AppLatLng(widget.orderLat!, widget.orderLng!)
        : null;

    final initialCenter = hasOrder
        ? AppLatLng(
            (handymanPos.latitude + orderPos!.latitude) / 2,
            (handymanPos.longitude + orderPos.longitude) / 2,
          )
        : handymanPos;

    final List<List<double>> route = _route;
    final bool hasRoute = orderPos != null && route.length >= 2;
    final List<AppLatLng> ahead = hasRoute
        ? (_progress..setRoute(route)).ahead(handymanPos)
        : const [];
    final polylines = orderPos == null
        ? const <AppMapPolyline>[]
        : LiveMapStyle.route(
            id: 'mini_track',
            points: hasRoute ? ahead : [handymanPos, orderPos],
            accent: accent,
            compact: true,
          );
    // Like Google Maps: draw the car on the road, not beside it.
    final AppLatLng carOnMap = hasRoute
        ? (_progress.snappedCar ?? handymanPos)
        : handymanPos;

    final markers = <AppMapMarker>[
      if (orderPos != null)
        AppMapMarker(
          id: 'mini_order',
          position: orderPos,
          googleIcon:
              _orderIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          osmChild: LiveMapStyle.destinationWidget(accent, _destSize),
        ),
      AppMapMarker(
        id: 'mini_handyman',
        position: carOnMap,
        anchor: const Offset(0.5, 0.5),
        googleIcon:
            _handymanIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        osmChild: LiveMapStyle.technicianWidget(accent, _techSize),
      ),
    ];


    return Hero(
      tag: 'live-tracking-map-${widget.orderId}',
      flightShuttleBuilder: _flightShuttle,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: _mapHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: LayoutBuilder(
                    builder: (context, constraints) => AppMapView(
                      liteMode: true,
                      initialCenter: initialCenter,
                      initialZoom: hasOrder
                          ? _zoomToFit(
                              handymanPos,
                              orderPos!,
                              Size(constraints.maxWidth, _mapHeight),
                            )
                          : _singlePointZoom,
                      onMapReady: (controller) => _mapController = controller,
                      markers: markers,
                      polylines: polylines,
                      zoomControlsEnabled: false,
                      myLocationButtonEnabled: false,
                      scrollGesturesEnabled: false,
                      zoomGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      rotateGesturesEnabled: false,
                      showOsmAttribution: false,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pushNamed(
                    context,
                    Routes.liveTracking,
                    arguments: widget.isHandymanMode
                        ? {
                            'orderId': widget.orderId,
                            'orderLat': widget.orderLat,
                            'orderLng': widget.orderLng,
                          }
                        : widget.orderId,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
