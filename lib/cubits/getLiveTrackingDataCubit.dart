import '../app/generalImports.dart';
import '../data/model/liveTracking/liveTrackingDataModel.dart';
import '../data/repository/liveTrackingDataRepository.dart';
import '../utils/realtimeTrackingClient.dart';

abstract class GetLiveTrackingDataState {}

class GetLiveTrackingDataInitial extends GetLiveTrackingDataState {}

class GetLiveTrackingDataLoading extends GetLiveTrackingDataState {}

class GetLiveTrackingDataSuccess extends GetLiveTrackingDataState {
  final LiveTrackingDataModel data;

  /// True while positions arrive in real time (Firebase).
  final bool isRealtime;
  GetLiveTrackingDataSuccess(this.data, {this.isRealtime = false});
}

class GetLiveTrackingDataFailure extends GetLiveTrackingDataState {
  final String errorMessage;
  GetLiveTrackingDataFailure(this.errorMessage);
}

/// Live map data of one order (provider owner or assigned technician).
///
/// Real time first: technician and customer positions are pushed by Firebase
/// the moment the server receives them. The REST API is still polled for the
/// road route and ETA (every 15 s while real-time works, every 5 s when not).
class GetLiveTrackingDataCubit extends Cubit<GetLiveTrackingDataState> {
  GetLiveTrackingDataCubit() : super(GetLiveTrackingDataInitial());

  final GetLiveTrackingDataRepository _repository =
      GetLiveTrackingDataRepository();
  final RealtimeTrackingClient _realtime = RealtimeTrackingClient(
    tokenUrl: RealtimeTrackingClient.providerTokenUrl,
  );

  static const Duration _fastPoll = Duration(seconds: 5);
  static const Duration _slowPoll = Duration(seconds: 15);
  static const Duration _realtimeRetry = Duration(seconds: 30);

  /// Customer positions older than this are not shown.
  static const int _customerMaxAgeMs = 120000;

  Timer? _timer;
  LiveTrackingDataModel? _lastKnownData;
  VoidCallback? onTransientError;
  bool _fetching = false;
  int _consecutiveFailures = 0;
  DateTime? _lastWarningAt;
  bool _isRealtime = false;
  bool _connecting = false;
  DateTime _lastRealtimeAttempt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _orderId;

  void startPolling({required String orderId}) {
    _orderId = orderId;
    _fetch(orderId);
    _restartPollTimer();
  }

  void _restartPollTimer() {
    final String? orderId = _orderId;
    if (orderId == null) return;
    _timer?.cancel();
    _timer = Timer.periodic(
      _isRealtime ? _slowPoll : _fastPoll,
      (_) => _fetch(orderId),
    );
  }

  Future<void> _fetch(String orderId) async {
    if (_fetching || isClosed) return;
    _fetching = true;
    if (_lastKnownData == null && state is! GetLiveTrackingDataLoading) {
      if (!isClosed) emit(GetLiveTrackingDataLoading());
    }
    try {
      final data = await _repository.getLiveTrackingData(orderId: orderId);
      _consecutiveFailures = 0;
      final LiveTrackingDataModel? previous = _lastKnownData;
      // Real time is usually ahead of the poll: keep its newer positions.
      _lastKnownData = _isRealtime && previous != null
          ? data.withPositions(
              technicianLat: previous.handymanLat,
              technicianLng: previous.handymanLng,
              customerLatitude: previous.customerLat,
              customerLongitude: previous.customerLng,
            )
          : data;
      if (!isClosed)
        emit(
          GetLiveTrackingDataSuccess(_lastKnownData!, isRealtime: _isRealtime),
        );
      _maybeConnectRealtime(orderId);
    } catch (e) {
      if (_lastKnownData == null && !isClosed) {
        emit(GetLiveTrackingDataFailure(e.toString()));
      } else {
        _consecutiveFailures++;
        final now = DateTime.now();
        if (!isClosed &&
            _consecutiveFailures >= 3 &&
            (_lastWarningAt == null ||
                now.difference(_lastWarningAt!) >=
                    const Duration(minutes: 1))) {
          _lastWarningAt = now;
          onTransientError?.call();
        }
      }
    } finally {
      _fetching = false;
    }
  }

  void _maybeConnectRealtime(String orderId) {
    if (_isRealtime || _connecting || isClosed) return;
    if (DateTime.now().difference(_lastRealtimeAttempt) < _realtimeRetry)
      return;
    _lastRealtimeAttempt = DateTime.now();
    _connecting = true;
    _realtime
        .start(
          orderId: orderId,
          onUpdate: (update) {
            final LiveTrackingDataModel? current = _lastKnownData;
            if (current == null || isClosed) return;
            final RealtimePoint? t = update.technician;
            final RealtimePoint? c = update.customer;
            final bool customerFresh =
                c != null &&
                DateTime.now().millisecondsSinceEpoch - c.serverTimeMs <
                    _customerMaxAgeMs;
            _lastKnownData = current.withPositions(
              technicianLat: t?.latitude,
              technicianLng: t?.longitude,
              customerLatitude: customerFresh ? c.latitude : null,
              customerLongitude: customerFresh ? c.longitude : null,
            );
            emit(GetLiveTrackingDataSuccess(_lastKnownData!, isRealtime: true));
          },
          onError: _onRealtimeLost,
        )
        .then((ok) {
          _connecting = false;
          if (isClosed) {
            _realtime.stop();
            return;
          }
          if (ok) {
            _isRealtime = true;
            _restartPollTimer();
          }
        });
  }

  void _onRealtimeLost() {
    _isRealtime = false;
    _realtime.stop();
    if (!isClosed) _restartPollTimer();
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
    _isRealtime = false;
    _realtime.stop();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _realtime.stop();
    return super.close();
  }
}
