import '../../app/generalImports.dart';
import '../../data/repository/handyman/handymanLiveTrackingRepository.dart';
import '../../ui/screens/map/appMap/appMapTypes.dart';
import '../../ui/widgets/liveTrackMotion.dart';

abstract class HandymanLiveTrackingState {
  const HandymanLiveTrackingState();
}

class HandymanLiveTrackingInitial extends HandymanLiveTrackingState {
  const HandymanLiveTrackingInitial();
}

class HandymanLiveTrackingActive extends HandymanLiveTrackingState {
  final double? latitude;
  final double? longitude;
  bool get hasPosition => latitude != null && longitude != null;
  const HandymanLiveTrackingActive({this.latitude, this.longitude});
}

class HandymanLiveTrackingStopped extends HandymanLiveTrackingState {
  const HandymanLiveTrackingStopped();
}

class HandymanLiveTrackingFailure extends HandymanLiveTrackingState {
  final String errorMessage;
  HandymanLiveTrackingFailure(this.errorMessage);
}

class HandymanLiveTrackingCubit extends Cubit<HandymanLiveTrackingState>
    with WidgetsBindingObserver {
  HandymanLiveTrackingCubit() : super(const HandymanLiveTrackingInitial()) {
    WidgetsBinding.instance.addObserver(this);
  }

  final HandymanLiveTrackingRepository _repository =
      HandymanLiveTrackingRepository();

  StreamSubscription<Position>? _positionSubscription;
  final LiveJumpFilter _jump = LiveJumpFilter();
  static const double _maxAccuracyMeters = 100;
  Timer? _firstFixTimer;
  String? _activeBookingId;
  bool _pausedByLifecycle = false;

  /// Booking whose live position is being shared, if any.
  String? get activeBookingId =>
      state is HandymanLiveTrackingActive ? _activeBookingId : null;

  Future<void> startTracking({required String bookingId}) async {
    if (state is HandymanLiveTrackingActive) {
      if (_activeBookingId == bookingId) return;
      stopTracking();
    }

    _activeBookingId = bookingId;
    unawaited(ActiveLiveJob.set(bookingId));
    // Emit active immediately (no position yet) so UI switches to "tracking"
    // mode, and so a second call while awaiting below returns early.
    if (!isClosed) emit(const HandymanLiveTrackingActive());
    // After a relaunch the background service may still feed this order;
    // the in-app stream takes over so positions are not sent twice.
    if (await WorkerLocationService.liveOrderId != null) {
      unawaited(WorkerLocationService.setLiveOrder(null));
    }
    if (_activeBookingId != bookingId || isClosed) return;
    _beginStream(bookingId);
  }

  void _beginStream(String bookingId) {
    // No foregroundNotificationConfig: tracking stays foreground-only and
    // stops automatically once the app is backgrounded, see didChangeAppLifecycleState.
    final LocationSettings settings = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            // Real-time map: about every 2 s / 5 m while on the way.
            distanceFilter: 5,
            intervalDuration: const Duration(seconds: 2),
            forceLocationManager: kForceLocationManager,
          )
        : AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
            activityType: ActivityType.automotiveNavigation,
            pauseLocationUpdatesAutomatically: false,
            // iPhone: the job's stream itself keeps running with the app in the
            // background / screen locked (blue location pill), see
            // didChangeAppLifecycleState.
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
          );

    // Fail visibly instead of waiting forever when no position ever arrives.
    _firstFixTimer?.cancel();
    _firstFixTimer = Timer(const Duration(seconds: 30), () {
      final current = state;
      if (current is HandymanLiveTrackingActive && !current.hasPosition) {
        _halt();
        if (!isClosed) emit(HandymanLiveTrackingFailure('noLocationFound'));
      }
    });

    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: settings).listen(
          (Position position) async {
            _firstFixTimer?.cancel();
            // Don't feed the customer's map with GPS glitches: very inaccurate
            // fixes and impossible jumps (km in seconds) are skipped.
            if (position.accuracy > _maxAccuracyMeters ||
                !_jump.accept(AppLatLng(position.latitude, position.longitude))) {
              return;
            }
            try {
              await _repository.updateLocation(
                bookingId: bookingId,
                latitude: position.latitude,
                longitude: position.longitude,
              );
              // Update state with latest position for mini map
              if (!isClosed) {
                emit(
                  HandymanLiveTrackingActive(
                    latitude: position.latitude,
                    longitude: position.longitude,
                  ),
                );
              }
            } catch (e) {
              _halt();
              if (!isClosed) emit(HandymanLiveTrackingFailure(e.toString()));
            }
          },
          onError: (Object e) {
            _halt();
            if (!isClosed) emit(HandymanLiveTrackingFailure(e.toString()));
          },
        );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    // iPhone: an app can't start location updates once it is in the
    // background, so the running stream (background-enabled) is kept instead
    // of handing over to the background service as on Android.
    if (Platform.isIOS) return;
    if (lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.detached) {
      if (state is HandymanLiveTrackingActive && _activeBookingId != null) {
        _pausedByLifecycle = true;
        _firstFixTimer?.cancel();
        _positionSubscription?.cancel();
        _positionSubscription = null;
        // The background location service (when the user is online) keeps
        // feeding the customer's live map while the app is in the background.
        WorkerLocationService.setLiveOrder(_activeBookingId);
      }
    } else if (lifecycleState == AppLifecycleState.resumed) {
      if (_pausedByLifecycle && _activeBookingId != null) {
        _pausedByLifecycle = false;
        WorkerLocationService.setLiveOrder(null);
        _beginStream(_activeBookingId!);
      }
    }
  }

  /// Ends the job's tracking (Arrived, Stop sharing, status moved on).
  void stopTracking() {
    final String? id = _activeBookingId;
    if (id != null) unawaited(ActiveLiveJob.clearIf(id));
    _halt();
  }

  /// Stops the stream after an error but keeps the job saved, so the next
  /// visit to the booking (or the next launch) starts tracking again.
  void _halt() {
    if (_activeBookingId != null) WorkerLocationService.setLiveOrder(null);
    _activeBookingId = null;
    _pausedByLifecycle = false;
    _firstFixTimer?.cancel();
    _positionSubscription?.cancel();
    _positionSubscription = null;
    if (!isClosed) emit(const HandymanLiveTrackingStopped());
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    _firstFixTimer?.cancel();
    _positionSubscription?.cancel();
    return super.close();
  }
}
