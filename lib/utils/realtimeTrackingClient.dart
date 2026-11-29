import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../firebase_options.dart';
import 'api/apiClient.dart';
import 'api/apiUrl.dart';

/// Position pushed by the server to Firebase (live_tracking/<order>/<who>).
class RealtimePoint {
  const RealtimePoint(this.latitude, this.longitude, this.serverTimeMs);
  final double latitude;
  final double longitude;
  final int serverTimeMs;

  static RealtimePoint? fromValue(final Object? v) {
    if (v is! Map) return null;
    final double? lat = double.tryParse(v['lat']?.toString() ?? '');
    final double? lng = double.tryParse(v['lng']?.toString() ?? '');
    if (lat == null || lng == null) return null;
    return RealtimePoint(lat, lng, int.tryParse(v['t']?.toString() ?? '') ?? 0);
  }
}

class RealtimeTrackingUpdate {
  const RealtimeTrackingUpdate({this.technician, this.customer});
  final RealtimePoint? technician;
  final RealtimePoint? customer;
}

/// Real-time live map: listens to one order in Firebase Realtime Database.
///
/// Uses a separate Firebase app ("liveTracking") so this read-only session
/// never touches the Firebase Auth user of the app's own login. The server
/// hands out a token that can read only this order (get_live_tracking_token).
class RealtimeTrackingClient {
  RealtimeTrackingClient({required this.tokenUrl});

  final String tokenUrl;
  static const String _appName = 'liveTracking';

  StreamSubscription<DatabaseEvent>? _subscription;

  static Future<FirebaseApp> _app() async {
    for (final FirebaseApp app in Firebase.apps) {
      if (app.name == _appName) return app;
    }
    return Firebase.initializeApp(
      name: _appName,
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  /// Starts listening. Returns false when real-time is unavailable (the
  /// caller then keeps polling). [onError] fires if the stream drops later.
  Future<bool> start({
    required final String orderId,
    required final void Function(RealtimeTrackingUpdate update) onUpdate,
    required final void Function() onError,
  }) async {
    await stop();
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: tokenUrl,
        parameter: {'order_id': orderId},
        useAuthToken: true,
      );
      final data = response['data'];
      if (response['error'] == true || data is! Map || data['token'] == null)
        return false;

      final FirebaseApp app = await _app();
      await FirebaseAuth.instanceFor(
        app: app,
      ).signInWithCustomToken(data['token'].toString());
      final DatabaseReference ref = FirebaseDatabase.instanceFor(
        app: app,
        databaseURL: data['database_url'].toString(),
      ).ref(data['path'].toString());

      _subscription = ref.onValue.listen(
        (final DatabaseEvent event) {
          final Object? v = event.snapshot.value;
          if (v is! Map) return;
          onUpdate(
            RealtimeTrackingUpdate(
              technician: RealtimePoint.fromValue(v['technician']),
              customer: RealtimePoint.fromValue(v['customer']),
            ),
          );
        },
        onError: (_) => onError(),
        cancelOnError: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  static String get providerTokenUrl => ApiUrl.getLiveTrackingToken;
}
