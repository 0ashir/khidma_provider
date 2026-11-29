import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constant.dart';
import 'workerLocationCore.dart';

/// Shares the live GPS position of a technician (handyman session) or of a
/// provider owner who works as a technician, while they are Online.
///
/// Android: a foreground service (with a permanent notification) in its own
/// isolate. It keeps running when the app is swiped away and starts again
/// after a reboot.
/// iOS: background location updates from the app itself, plus iOS
/// "significant location change" monitoring (native, AppDelegate) that wakes
/// the app after it was swiped away or the phone restarted, on moves of
/// about 500 m; [resumeIfEnabled] then restarts the updates.
class WorkerLocationService {
  WorkerLocationService._();

  static const MethodChannel _iosChannel = MethodChannel('khidma/significant_location');
  static WorkerLocationEngine? _iosEngine;
  static bool _androidConfigured = false;

  static String get _heartbeatHandyman => '${baseUrl}update_my_location';
  static String get _heartbeatOwner => '${baseUrl}update_owner_location';
  static String get _liveHandyman => '${baseUrl}update_handyman_location';
  static String get _liveOwner => '${baseUrl}update_location';

  /// Starts sharing. The caller must have checked the permission
  /// ([LocationPermissionHelper]); without it this does nothing.
  static Future<void> start({
    required String token,
    required bool isHandyman,
    required String languageCode,
    required String notificationTitle,
    required String notificationText,
  }) async {
    try {
      await _start(token, isHandyman, languageCode, notificationTitle, notificationText);
    } catch (e) {
      if (kDebugMode) print('WorkerLocationService.start: $e');
    }
  }

  static Future<void> _start(
    String token,
    bool isHandyman,
    String languageCode,
    String notificationTitle,
    String notificationText,
  ) async {
    if (token.isEmpty) return;
    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
      return;
    }
    // The dashboard calls this again on every launch: keep the "On the way"
    // order of the same session, otherwise reopening the app would stop the
    // customer's live map.
    final WorkerTrackingConfig? previous = await WorkerTrackingConfig.load();
    final WorkerTrackingConfig config = WorkerTrackingConfig(
      enabled: true,
      heartbeatUrl: isHandyman ? _heartbeatHandyman : _heartbeatOwner,
      liveUrl: isHandyman ? _liveHandyman : _liveOwner,
      token: token,
      isHandyman: isHandyman,
      languageCode: languageCode,
      notificationTitle: notificationTitle,
      notificationText: notificationText,
      liveOrderId: previous?.token == token ? previous?.liveOrderId : null,
    );
    await config.save();
    await _run(config);
  }

  /// Stops sharing (Offline, logout, owner-technician switched off).
  static Future<void> stop() async {
    try {
      await WorkerTrackingConfig.disable();
      if (Platform.isAndroid) {
        final service = FlutterBackgroundService();
        if (await service.isRunning()) service.invoke('stop');
      } else if (Platform.isIOS) {
        await _iosEngine?.stop();
        _iosEngine = null;
        unawaited(_iosChannel.invokeMethod('stop').catchError((_) => null));
      }
    } catch (e) {
      if (kDebugMode) print('WorkerLocationService.stop: $e');
    }
  }

  static Future<void> clearOnLogout() async {
    await stop();
    try {
      await WorkerTrackingConfig.clear();
      await ActiveLiveJob.clear();
    } catch (_) {}
  }

  /// Order the background service is feeding to the live map, if any.
  static Future<String?> get liveOrderId async =>
      (await WorkerTrackingConfig.load())?.liveOrderId;

  /// "On the way" order: also feed the live map (in the background too).
  /// Pass null when the order is no longer on the way.
  static Future<void> setLiveOrder(String? orderId) async {
    try {
      await _setLiveOrder(orderId);
    } catch (e) {
      if (kDebugMode) print('WorkerLocationService.setLiveOrder: $e');
    }
  }

  static Future<void> _setLiveOrder(String? orderId) async {
    final WorkerTrackingConfig? c = await WorkerTrackingConfig.load();
    if (c == null || !c.enabled) return;
    final WorkerTrackingConfig next = WorkerTrackingConfig(
      enabled: true,
      heartbeatUrl: c.heartbeatUrl,
      liveUrl: c.liveUrl,
      token: c.token,
      isHandyman: c.isHandyman,
      languageCode: c.languageCode,
      notificationTitle: c.notificationTitle,
      notificationText: c.notificationText,
      liveOrderId: orderId,
    );
    await next.save();
    await _run(next);
  }

  /// App start (and iOS relaunch after a significant location change):
  /// continue sharing if it was on.
  static Future<void> resumeIfEnabled() async {
    try {
      final WorkerTrackingConfig? c = await WorkerTrackingConfig.load();
      if (c == null || !c.enabled) return;
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) return;
      await _run(c);
    } catch (e) {
      if (kDebugMode) print('WorkerLocationService.resume: $e');
    }
  }

  static Future<bool> get isEnabled async => (await WorkerTrackingConfig.load())?.enabled ?? false;

  static Future<void> _run(WorkerTrackingConfig config) async {
    if (Platform.isAndroid) {
      final service = FlutterBackgroundService();
      await _configureAndroid(config);
      if (await service.isRunning()) {
        service.invoke('reload');
      } else {
        await service.startService();
      }
    } else if (Platform.isIOS) {
      _iosEngine ??= WorkerLocationEngine(onStopRequested: () {
        _iosEngine?.stop();
        _iosEngine = null;
        _iosChannel.invokeMethod('stop').catchError((_) => null);
      });
      await _iosEngine!.start(config, _iosSettings);
      unawaited(_iosChannel.invokeMethod('start').catchError((_) => null));
    }
  }

  static Future<void> _configureAndroid(WorkerTrackingConfig config) async {
    if (_androidConfigured) return;
    await FlutterBackgroundService().configure(
      androidConfiguration: AndroidConfiguration(
        onStart: workerLocationServiceMain,
        autoStart: false,
        autoStartOnBoot: true,
        isForegroundMode: true,
        initialNotificationTitle: config.notificationTitle,
        initialNotificationContent: config.notificationText,
        foregroundServiceNotificationId: 4512,
        foregroundServiceTypes: [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );
    _androidConfigured = true;
  }

  static LocationSettings _iosSettings(bool live) => AppleSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: live ? 5 : 25,
    activityType: ActivityType.automotiveNavigation,
    pauseLocationUpdatesAutomatically: false,
    allowBackgroundLocationUpdates: true,
    showBackgroundLocationIndicator: true,
  );
}

LocationSettings _androidSettings(bool live) => AndroidSettings(
  accuracy: LocationAccuracy.high,
  distanceFilter: live ? 5 : 25,
  intervalDuration: Duration(seconds: live ? 2 : 30),
  forceLocationManager: kForceLocationManager,
);

/// The job a technician (or working owner) is driving to ("On the way" with
/// live tracking). Saved independently of Online/Offline so that reopening the
/// app goes straight back to that job, like ride-hailing driver apps.
class ActiveLiveJob {
  ActiveLiveJob._();

  static const String _key = 'active_live_job_order_id';
  static bool _resumeHandled = false;

  static Future<void> set(String orderId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, orderId);
  }

  static Future<String?> get() async {
    final prefs = await SharedPreferences.getInstance();
    final String? id = prefs.getString(_key);
    return (id == null || id.isEmpty) ? null : id;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Clears the record only when it belongs to [orderId] (that job is no
  /// longer on the way).
  static Future<void> clearIf(String orderId) async {
    if (await get() == orderId) await clear();
  }

  /// Once per app launch: the saved job, if any, for the home screen to open.
  static Future<String?> takeForResume() async {
    if (_resumeHandled) return null;
    _resumeHandled = true;
    return get();
  }
}

/// Test builds only (`--dart-define=FORCE_LOCATION_MANAGER=true`): read
/// location from Android directly, which honours adb's fake GPS. Google's
/// fused location (the default, best for real use) ignores it.
const bool kForceLocationManager = bool.fromEnvironment('FORCE_LOCATION_MANAGER');

/// Entry point of the Android background service isolate (also after boot).
@pragma('vm:entry-point')
Future<void> workerLocationServiceMain(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  WorkerLocationEngine? engine;
  Future<void> shutdown() async {
    await engine?.stop();
    await service.stopSelf();
  }

  engine = WorkerLocationEngine(onStopRequested: () => shutdown());

  Future<void> reload() async {
    final WorkerTrackingConfig? c = await WorkerTrackingConfig.load();
    if (c == null || !c.enabled) {
      await shutdown();
      return;
    }
    if (service is AndroidServiceInstance) {
      await service.setForegroundNotificationInfo(title: c.notificationTitle, content: c.notificationText);
    }
    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
      await shutdown();
      return;
    }
    await engine!.start(c, _androidSettings);
  }

  service.on('stop').listen((_) => shutdown());
  service.on('reload').listen((_) => reload());
  await reload();
}
