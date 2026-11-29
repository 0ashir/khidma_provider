import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'
    show BitmapDescriptor;

import '../../../app/generalImports.dart';
import '../../../cubits/getLiveTrackingDataCubit.dart';
import '../../../data/model/liveTracking/liveTrackingDataModel.dart';
import '../map/appMap/appMapController.dart';
import '../map/appMap/appMapTypes.dart';
import '../map/appMap/appMapView.dart';
import '../../widgets/liveMapStyle.dart';
import '../../widgets/liveTrackMotion.dart';

class LiveTrackingScreen extends StatefulWidget {
  const LiveTrackingScreen({
    super.key,
    required this.orderId,
    this.orderLat,
    this.orderLng,
    this.isHandymanMode = false,
  });

  final String orderId;
  final double? orderLat;
  final double? orderLng;
  final bool isHandymanMode;

  static Route route(RouteSettings settings) {
    final args = settings.arguments;
    String orderId;
    double? orderLat;
    double? orderLng;
    bool isHandymanMode;

    if (args is Map) {
      orderId = args['orderId'] as String;
      orderLat = args['orderLat'] as double?;
      orderLng = args['orderLng'] as double?;
      isHandymanMode = true;
    } else {
      orderId = args as String;
      isHandymanMode = false;
    }

    return CupertinoPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => GetLiveTrackingDataCubit(),
        child: LiveTrackingScreen(
          orderId: orderId,
          orderLat: orderLat,
          orderLng: orderLng,
          isHandymanMode: isHandymanMode,
        ),
      ),
    );
  }

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen>
    with TickerProviderStateMixin {
  AppMapController? _mapController;

  /// Google Maps-like motion: glitches dropped, car slides, line only ahead.
  final LiveJumpFilter _jump = LiveJumpFilter();
  final LiveRouteProgress _progress = LiveRouteProgress();
  late final LiveMarkerMotion _motion = LiveMarkerMotion(
    vsync: this,
    onFrame: (AppLatLng car) {
      final AppLatLng? dest = _lastOrderPos;
      if (mounted && dest != null) _updateMapWithPositions(car, dest);
    },
  );

  /// New technician position: ignore glitches, otherwise glide the car there.
  void _moveCar(AppLatLng target, AppLatLng orderPos) {
    _lastOrderPos = orderPos;
    if (_jump.accept(target)) _motion.moveTo(target);
  }
  final List<AppMapMarker> _markers = [];
  final List<AppMapPolyline> _polylines = [];
  GetLiveTrackingDataCubit? _cubit;
  bool _iconsLoaded = false;

  BitmapDescriptor? _handymanIcon;
  BitmapDescriptor? _orderIcon;

  /// Latest server data: road route, ETA and the customer's live position.
  LiveTrackingDataModel? _server;
  AppLatLng? _lastHandymanPos;
  AppLatLng? _lastOrderPos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iconsLoaded) {
      _iconsLoaded = true;
      _loadMarkerIcons();
    }
  }

  @override
  void initState() {
    super.initState();
    {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _cubit = context.read<GetLiveTrackingDataCubit>();
        _cubit!.startPolling(orderId: widget.orderId);
        _cubit!.onTransientError = () {
          if (!context.mounted) return;
          UiUtils.showMessage(
            context,
            'locationUpdateFailed'.translate(context: context),
            ToastificationType.warning,
          );
        };
      });
    }
  }

  static const double _techSize = 56;
  static const double _destSize = 44;

  Color get _accent => Theme.of(context).colorScheme.accentColor;

  Future<void> _loadMarkerIcons() async {
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final results = await Future.wait([
      LiveMapStyle.technicianIcon(
        accent: _accent,
        size: _techSize,
        pixelRatio: ratio,
      ),
      LiveMapStyle.destinationIcon(
        accent: _accent,
        size: _destSize,
        pixelRatio: ratio,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _handymanIcon = results[0];
      _orderIcon = results[1];
    });
    // Markers built before the icons were ready: redraw them.
    final AppLatLng? pos = _lastHandymanPos;
    final AppLatLng? dest = _lastOrderPos;
    if (pos != null && dest != null) _updateMapWithPositions(pos, dest);
  }

  AppMapMarker _destinationMarker(AppLatLng orderPos) => AppMapMarker(
    id: 'order_location',
    position: orderPos,
    infoWindowTitle: 'serviceLocation'.translate(context: context),
    googleIcon:
        _orderIcon ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
    osmChild: LiveMapStyle.destinationWidget(_accent, _destSize),
  );

  AppMapMarker _technicianMarker(AppLatLng pos) => AppMapMarker(
    id: 'handyman_location',
    position: pos,
    anchor: const Offset(0.5, 0.5),
    infoWindowTitle: 'handymanLocation'.translate(context: context),
    googleIcon:
        _handymanIcon ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
    osmChild: LiveMapStyle.technicianWidget(_accent, _techSize),
  );

  @override
  void dispose() {
    _cubit?.onTransientError = null;
    _cubit?.stopPolling();
    _motion.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _updateMapWithPositions(AppLatLng handymanPos, AppLatLng orderPos) {
    _lastHandymanPos = handymanPos;
    _lastOrderPos = orderPos;
    final LiveTrackingDataModel? server = _server;
    final bool hasRoute = server != null && server.hasRoute;
    final List<AppLatLng> routeAhead = hasRoute
        ? (_progress..setRoute(server.routePoints)).ahead(handymanPos)
        : [handymanPos, orderPos];
    // Like Google Maps: draw the car on the road, not beside it.
    final AppLatLng carOnMap = hasRoute
        ? (_progress.snappedCar ?? handymanPos)
        : handymanPos;
    final markers = <AppMapMarker>[
      _destinationMarker(orderPos),
      _technicianMarker(carOnMap),
    ];

    if (server != null && server.hasCustomerLocation) {
      markers.add(
        AppMapMarker(
          id: 'customer_live_location',
          position: AppLatLng(server.customerLat!, server.customerLng!),
          infoWindowTitle: _t('customerLiveLocation', 'Customer (live)'),
          googleIcon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          osmChild: const Icon(
            Icons.person_pin_circle,
            color: Color(0xFF22A447),
            size: 40,
          ),
        ),
      );
    }

    final polylines = LiveMapStyle.route(
      id: 'tracking_line',
      points: routeAhead,
      accent: _accent,
    );

    _fitBounds(handymanPos, orderPos);

    setState(() {
      _markers
        ..clear()
        ..addAll(markers);
      _polylines
        ..clear()
        ..addAll(polylines);
    });
  }

  String _t(String key, String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  /// "Arriving in ~8 min · 4.4 km" (+ whether the customer shares their position).
  Widget _etaBanner() {
    final LiveTrackingDataModel? d = _server;
    if (d == null || (d.etaMinutes == null && !d.hasCustomerLocation))
      return const SizedBox.shrink();
    final List<String> parts = [
      if (d.etaMinutes != null)
        '${_t('arrivingIn', 'Arriving in')} ~${d.etaMinutes} ${_t('minLbl', 'min')}',
      if (d.distanceMeters != null)
        '${(d.distanceMeters! / 1000).toStringAsFixed(1)} ${_t('kmLbl', 'km')}',
    ];
    return PositionedDirectional(
      top: 12,
      start: 12,
      end: 12,
      child: CustomContainer(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        borderRadius: 12,
        color: context.colorScheme.secondaryColor,
        child: Row(
          children: [
            Icon(
              Icons.directions_car_rounded,
              color: Theme.of(context).colorScheme.accentColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (parts.isNotEmpty)
                    CustomText(
                      parts.join(' \u00B7 '),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  CustomText(
                    d.hasCustomerLocation
                        ? _t(
                            'customerSharingLocation',
                            'Customer is sharing their live location',
                          )
                        : _t(
                            'customerNotSharingLocation',
                            'Customer location: service address',
                          ),
                    fontSize: 12,
                    color: context.colorScheme.lightGreyColor,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _updateMap(LiveTrackingDataModel data) {
    _server = data;
    final orderPos = AppLatLng(data.orderLat, data.orderLng);

    if (data.hasHandymanLocation) {
      _moveCar(AppLatLng(data.handymanLat!, data.handymanLng!), orderPos);
      // New route / ETA / customer position: redraw where the car is shown.
      final AppLatLng? shown = _motion.position;
      if (shown != null) _updateMapWithPositions(shown, orderPos);
    } else {
      setState(() {
        _markers
          ..clear()
          ..add(_destinationMarker(orderPos));
        _polylines.clear();
      });
      _mapController?.animateTo(orderPos, zoom: 14);
    }
  }

  /// Frames both points once; later real-time moves keep the user's zoom.
  bool _framed = false;

  void _fitBounds(AppLatLng a, AppLatLng b) {
    if (_framed || _mapController == null) return;
    _framed = true;
    _mapController!.fitBounds(a, b, padding: 80);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: UiUtils.getSystemUiOverlayStyle(context: context),
      child: Scaffold(
        backgroundColor: context.colorScheme.primaryColor,
        appBar: UiUtils.getSimpleAppBar(
          context: context,
          title: 'liveTracking'.translate(context: context),
        ),
        body: Hero(
          tag: 'live-tracking-map-${widget.orderId}',
          flightShuttleBuilder: (_, animation, direction, fromCtx, __) =>
              AnimatedBuilder(
                animation: animation,
                builder: (ctx, _) => Container(
                  decoration: BoxDecoration(
                    color: Theme.of(fromCtx).colorScheme.secondaryColor,
                    borderRadius: BorderRadius.lerp(
                      BorderRadius.circular(12),
                      BorderRadius.zero,
                      direction == HeroFlightDirection.push
                          ? animation.value
                          : 1 - animation.value,
                    ),
                  ),
                ),
              ),
          child: widget.isHandymanMode
              ? _buildHandymanMap()
              : _buildProviderMap(),
        ),
      ),
    );
  }

  Widget _buildHandymanMap() {
    final hasOrderPos = widget.orderLat != null && widget.orderLng != null;
    final orderPos = hasOrderPos
        ? AppLatLng(widget.orderLat!, widget.orderLng!)
        : null;

    return BlocListener<GetLiveTrackingDataCubit, GetLiveTrackingDataState>(
      listener: (context, serverState) {
        if (serverState is! GetLiveTrackingDataSuccess) return;
        setState(() => _server = serverState.data);
        final AppLatLng? pos = _motion.position;
        if (pos != null && orderPos != null)
          _updateMapWithPositions(pos, orderPos);
      },
      child: BlocConsumer<HandymanLiveTrackingCubit, HandymanLiveTrackingState>(
        listener: (context, state) {
          if (state is HandymanLiveTrackingActive && state.hasPosition) {
            final handymanPos = AppLatLng(state.latitude!, state.longitude!);
            if (orderPos != null) {
              _moveCar(handymanPos, orderPos);
            } else {
              _updateHandymanOnly(handymanPos);
            }
          }
        },
        builder: (context, state) {
          final hasPosition =
              state is HandymanLiveTrackingActive && state.hasPosition;

          final initialCenter = hasPosition
              ? AppLatLng(state.latitude!, state.longitude!)
              : orderPos ?? const AppLatLng(0, 0);
          final initialZoom = hasPosition || orderPos != null ? 14.0 : 2.0;

          return Stack(
            children: [
              AppMapView(
                initialCenter: initialCenter,
                initialZoom: initialZoom,
                markers: _markers,
                polylines: _polylines,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: true,
                onMapReady: (controller) {
                  _mapController = controller;
                  if (hasPosition) {
                    final handymanPos = AppLatLng(
                      state.latitude!,
                      state.longitude!,
                    );
                    if (orderPos != null) {
                      _moveCar(handymanPos, orderPos);
                    } else {
                      _updateHandymanOnly(handymanPos);
                    }
                  }
                },
              ),
              if (!hasPosition)
                Positioned(
                  bottom: 20,
                  left: 20,
                  right: 20,
                  child: CustomContainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    borderRadius: 8,
                    color: context.colorScheme.secondaryColor,
                    child: Row(
                      children: [
                        const Icon(Icons.location_searching, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CustomText(
                            'waitingForLocation'.translate(context: context),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              _etaBanner(),
            ],
          );
        },
      ),
    );
  }

  void _updateHandymanOnly(AppLatLng handymanPos) {
    setState(() {
      _markers
        ..clear()
        ..add(_technicianMarker(handymanPos));
      _polylines.clear();
    });
    _mapController?.animateTo(handymanPos, zoom: 14);
  }

  Widget _buildProviderMap() {
    return BlocConsumer<GetLiveTrackingDataCubit, GetLiveTrackingDataState>(
      listener: (context, state) {
        if (state is GetLiveTrackingDataSuccess) {
          _updateMap(state.data);
        }
      },
      builder: (context, state) {
        if (state is GetLiveTrackingDataFailure) {
          return Center(
            child: ErrorContainer(
              errorMessage: state.errorMessage.translate(context: context),
              onTapRetry: () => context
                  .read<GetLiveTrackingDataCubit>()
                  .startPolling(orderId: widget.orderId),
            ),
          );
        }

        final LiveTrackingDataModel? data = state is GetLiveTrackingDataSuccess
            ? state.data
            : null;

        final initialCenter = data != null
            ? AppLatLng(data.orderLat, data.orderLng)
            : const AppLatLng(0, 0);
        final initialZoom = data != null ? 14.0 : 2.0;

        return Stack(
          children: [
            AppMapView(
              initialCenter: initialCenter,
              initialZoom: initialZoom,
              markers: _markers,
              polylines: _polylines,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              onMapReady: (controller) {
                _mapController = controller;
                if (data != null) _updateMap(data);
              },
            ),
            if (state is GetLiveTrackingDataLoading)
              CustomCircularProgressIndicator(
                color: Theme.of(context).colorScheme.accentColor,
              ),
            _etaBanner(),
            if (state is GetLiveTrackingDataSuccess &&
                !state.data.hasHandymanLocation)
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: CustomContainer(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  borderRadius: 8,
                  color: context.colorScheme.secondaryColor,
                  child: Row(
                    children: [
                      const Icon(Icons.location_searching, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CustomText(
                          'waitingForLocation'.translate(context: context),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
