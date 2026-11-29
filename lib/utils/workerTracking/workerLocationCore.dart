import 'dart:async';

import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../ui/screens/map/appMap/appMapTypes.dart';
import '../../ui/widgets/liveTrackMotion.dart';

/// Settings the tracker needs, stored in SharedPreferences so the Android
/// background service can read them in its own isolate (Hive is single
/// isolate) and after a phone reboot.
class WorkerTrackingConfig {
  const WorkerTrackingConfig({
    required this.enabled,
    required this.heartbeatUrl,
    required this.liveUrl,
    required this.token,
    required this.isHandyman,
    required this.languageCode,
    required this.notificationTitle,
    required this.notificationText,
    this.liveOrderId,
  });

  final bool enabled;

  /// update_my_location (handyman) or update_owner_location (working owner).
  final String heartbeatUrl;

  /// update_handyman_location / update_location, used while [liveOrderId] is set.
  final String liveUrl;
  final String token;
  final bool isHandyman;
  final String languageCode;
  final String notificationTitle;
  final String notificationText;

  /// Order that is "On the way": positions also go to the live tracking map.
  final String? liveOrderId;

  static const String _prefix = 'worker_tracking_';

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}enabled', enabled);
    await prefs.setString('${_prefix}heartbeat_url', heartbeatUrl);
    await prefs.setString('${_prefix}live_url', liveUrl);
    await prefs.setString('${_prefix}token', token);
    await prefs.setBool('${_prefix}is_handyman', isHandyman);
    await prefs.setString('${_prefix}lang', languageCode);
    await prefs.setString('${_prefix}title', notificationTitle);
    await prefs.setString('${_prefix}text', notificationText);
    if (liveOrderId == null) {
      await prefs.remove('${_prefix}live_order');
    } else {
      await prefs.setString('${_prefix}live_order', liveOrderId!);
    }
  }

  static Future<WorkerTrackingConfig?> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final String? url = prefs.getString('${_prefix}heartbeat_url');
    final String? token = prefs.getString('${_prefix}token');
    if (url == null || token == null || token.isEmpty) return null;
    return WorkerTrackingConfig(
      enabled: prefs.getBool('${_prefix}enabled') ?? false,
      heartbeatUrl: url,
      liveUrl: prefs.getString('${_prefix}live_url') ?? '',
      token: token,
      isHandyman: prefs.getBool('${_prefix}is_handyman') ?? false,
      languageCode: prefs.getString('${_prefix}lang') ?? 'en',
      notificationTitle: _withAppName(
        prefs.getString('${_prefix}title') ?? 'Khidma Provider: You are Online',
      ),
      notificationText:
          prefs.getString('${_prefix}text') ?? 'Sharing your location',
      liveOrderId: prefs.getString('${_prefix}live_order'),
    );
  }

  /// Titles saved by older builds named the customer app ("Khidma Plus");
  /// this is the provider app, so fix them without the worker going offline.
  static String _withAppName(String title) => title
      .replaceAll('Khidma Plus: you are online', 'Khidma Provider: You are Online')
      .replaceAll('Khidma Plus', 'Khidma Provider')
      .replaceAll('خدمة بلس', 'Khidma Provider');

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}enabled', false);
    await prefs.remove('${_prefix}live_order');
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
      await prefs.remove(key);
    }
  }
}

/// Decides when to send a position, and sends it. Shared by the Android
/// background service and the iOS in-app tracker.
///
/// Free (Online, no live order): a position after moving ~50 m (at most every
/// 30 s), otherwise a heartbeat every 2 min; after 10 min without moving the
/// heartbeat slows to 3 min (the server ignores positions older than 5 min).
/// Live order ("On the way"): every update (~10 m) goes to the live map too.
class WorkerLocationEngine {
  WorkerLocationEngine({required this.onStopRequested});

  /// Server says tracking is no longer allowed (offline / logged out).
  final void Function() onStopRequested;

  static const Duration movingHeartbeat = Duration(minutes: 2);
  // 3 min (not 4): a 1 min timer tick + GPS fix time must stay under the
  // server's 5 min freshness limit (seen 4:45 gaps with 4 min on device).
  static const Duration stillHeartbeat = Duration(minutes: 3);
  static const Duration stillAfter = Duration(minutes: 10);
  static const Duration minMovingGap = Duration(seconds: 30);
  static const double movedMeters = 50;

  WorkerTrackingConfig? _config;
  StreamSubscription<Position>? _sub;
  Timer? _timer;
  Position? _lastSentPosition;
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastMovedAt = DateTime.now();
  bool _sending = false;
  final LiveJumpFilter _jump = LiveJumpFilter();

  bool get isRunning => _sub != null;

  Future<void> start(WorkerTrackingConfig config, LocationSettings Function(bool live) settings) async {
    final bool restartStream = _config?.liveOrderId != config.liveOrderId || _sub == null;
    _config = config;
    if (restartStream) {
      await _sub?.cancel();
      _sub = Geolocator.getPositionStream(
        locationSettings: settings(config.liveOrderId != null),
      ).listen(_onPosition, onError: (_) {});
    }
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) => _onTick());
    unawaited(_onTick(force: true));
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _timer?.cancel();
    _timer = null;
  }

  void _onPosition(Position p) {
    final DateTime now = DateTime.now();
    final bool live = _config?.liveOrderId != null;
    // Live map: skip GPS glitches (very inaccurate fixes, impossible jumps).
    if (live &&
        (p.accuracy > 100 ||
            !_jump.accept(AppLatLng(p.latitude, p.longitude), at: now))) {
      return;
    }
    final double moved = _lastSentPosition == null
        ? double.infinity
        : Geolocator.distanceBetween(
            _lastSentPosition!.latitude,
            _lastSentPosition!.longitude,
            p.latitude,
            p.longitude,
          );
    if (moved >= movedMeters) _lastMovedAt = now;
    final Duration sinceSent = now.difference(_lastSentAt);
    if (live || (moved >= movedMeters && sinceSent >= minMovingGap) || sinceSent >= _heartbeat(now)) {
      unawaited(_send(p));
    }
  }

  Duration _heartbeat(DateTime now) =>
      now.difference(_lastMovedAt) >= stillAfter ? stillHeartbeat : movingHeartbeat;

  Future<void> _onTick({bool force = false}) async {
    final DateTime now = DateTime.now();
    if (!force && now.difference(_lastSentAt) < _heartbeat(now)) return;
    try {
      final Position p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
      await _send(p);
    } catch (_) {
      // No fix right now (indoors, GPS off). Online status is never changed
      // because of this; the server just stops counting the old position.
    }
  }

  Future<void> _send(Position p) async {
    final WorkerTrackingConfig? c = _config;
    if (c == null || _sending) return;
    _sending = true;
    try {
      final Dio dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          headers: {
            'Authorization': 'Bearer ${c.token}',
            'Content-Language': c.languageCode,
            if (c.isHandyman) 'User-type': 'handyman',
          },
        ),
      );
      final String lat = p.latitude.toStringAsFixed(8);
      final String lng = p.longitude.toStringAsFixed(8);

      if (c.liveOrderId != null && c.liveUrl.isNotEmpty) {
        final r = await dio.post(
          c.liveUrl,
          data: FormData.fromMap({'order_id': c.liveOrderId, 'latitude': lat, 'longitude': lng, 'accuracy': p.accuracy.toStringAsFixed(1)}),
        );
        final bool liveOk = !(r.data is Map && r.data['error'] == true);
        if (liveOk) {
          // The live endpoint also refreshes the worker position on the server.
          _lastSentPosition = p;
          _lastSentAt = DateTime.now();
          return;
        } else {
          // Order is no longer "On the way": back to normal heartbeats.
          _config = WorkerTrackingConfig(
            enabled: c.enabled,
            heartbeatUrl: c.heartbeatUrl,
            liveUrl: c.liveUrl,
            token: c.token,
            isHandyman: c.isHandyman,
            languageCode: c.languageCode,
            notificationTitle: c.notificationTitle,
            notificationText: c.notificationText,
          );
          await _config!.save();
        }
      }

      final r = await dio.post(
        c.heartbeatUrl,
        data: FormData.fromMap({'latitude': lat, 'longitude': lng, 'accuracy': p.accuracy.toStringAsFixed(1)}),
      );
      _lastSentPosition = p;
      _lastSentAt = DateTime.now();
      final data = r.data;
      if (data is Map && data['data'] is Map && data['data']['tracking_allowed'] == false) {
        await WorkerTrackingConfig.disable();
        onStopRequested();
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await WorkerTrackingConfig.disable();
        onStopRequested();
      }
    } catch (_) {
    } finally {
      _sending = false;
    }
  }
}
