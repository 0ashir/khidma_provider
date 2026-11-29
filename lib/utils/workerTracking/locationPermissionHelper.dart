
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/generalImports.dart';

/// Asks for the location access background sharing needs, with a short
/// explanation first, and starts / stops [WorkerLocationService].
class LocationPermissionHelper {
  LocationPermissionHelper._();

  static const String _batteryTipKey = 'worker_tracking_battery_tip_shown';

  static String _t(BuildContext context, String key, String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  /// Explains, requests "while using", then asks for "all the time / Always".
  /// Returns true when location can be shared (at least while using the app).
  static Future<bool> ensure(BuildContext context) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!context.mounted) return false;
      final bool open = await _dialog(
        context,
        title: _t(context, 'turnOnLocationTitle', 'Turn on location'),
        body: _t(context, 'turnOnLocationBody', 'Location is off on this phone. Turn it on so customers can see how fast you can arrive.'),
        action: _t(context, 'openSettings', 'Open settings'),
      );
      if (open) await Geolocator.openLocationSettings();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (!context.mounted) return false;
      final bool go = await _dialog(
        context,
        title: _t(context, 'shareLocationTitle', 'Share your location while online'),
        body: _t(
          context,
          'shareLocationBody',
          'While you are online, Khidma Provider uses your location to show customers how fast you can arrive and to help your company assign you the nearest jobs. Location is never shared while you are offline.',
        ),
        action: _t(context, 'continueLbl', 'Continue'),
      );
      if (!go) return false;
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      if (!context.mounted) return false;
      final bool open = await _dialog(
        context,
        title: _t(context, 'locationBlockedTitle', 'Location access is blocked'),
        body: _t(context, 'locationBlockedBody', 'Allow location for Khidma Provider in the phone settings to receive instant jobs.'),
        action: _t(context, 'openSettings', 'Open settings'),
      );
      if (open) await Geolocator.openAppSettings();
      return false;
    }
    if (permission == LocationPermission.denied) return false;

    if (permission == LocationPermission.whileInUse && context.mounted) {
      final bool upgrade = await _dialog(
        context,
        title: Platform.isIOS
            ? _t(context, 'allowAlwaysTitleIos', 'Choose "Always"')
            : _t(context, 'allowAlwaysTitleAndroid', 'Choose "Allow all the time"'),
        body: _t(
          context,
          'allowAlwaysBody',
          'So jobs keep reaching you when the app is closed or the screen is off, set location access for Khidma Provider to "Allow all the time" (Android) or "Always" (iPhone). Otherwise your location is only shared while the app is open.',
        ),
        action: _t(context, 'openSettings', 'Open settings'),
        cancel: _t(context, 'notNow', 'Not now'),
      );
      if (upgrade) {
        if (Platform.isIOS) {
          final LocationPermission p = await Geolocator.requestPermission();
          if (p == LocationPermission.whileInUse) await Geolocator.openAppSettings();
        } else {
          await Geolocator.openAppSettings();
        }
      }
    }

    if (Platform.isAndroid && context.mounted) await _batteryTipOnce(context);
    return true;
  }

  /// Turns sharing on for the current session (handyman, or working owner).
  static Future<void> startSharing(BuildContext context) async {
    if (!await ensure(context) || !context.mounted) return;
    await WorkerLocationService.start(
      token: HiveRepository.getUserToken,
      isHandyman: HiveRepository.isHandymanSession,
      languageCode: HiveRepository.getCurrentLanguage()?.languageCode ?? 'en',
      notificationTitle: _t(context, 'sharingLocationTitle', 'Khidma Provider: You are Online'),
      notificationText: _t(context, 'sharingLocationText', 'Sharing your location so you can receive nearby jobs'),
    );
  }

  /// Starts sharing only if permission was already granted (no dialogs), e.g.
  /// when the dashboard loads for a technician who is already online.
  static Future<void> startSharingSilently(BuildContext context) async {
    final LocationPermission p = await Geolocator.checkPermission();
    if (p != LocationPermission.always && p != LocationPermission.whileInUse) return;
    if (!await Geolocator.isLocationServiceEnabled() || !context.mounted) return;
    await WorkerLocationService.start(
      token: HiveRepository.getUserToken,
      isHandyman: HiveRepository.isHandymanSession,
      languageCode: HiveRepository.getCurrentLanguage()?.languageCode ?? 'en',
      notificationTitle: _t(context, 'sharingLocationTitle', 'Khidma Provider: You are Online'),
      notificationText: _t(context, 'sharingLocationText', 'Sharing your location so you can receive nearby jobs'),
    );
  }

  static Future<void> _batteryTipOnce(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_batteryTipKey) == true || !context.mounted) return;
    await prefs.setBool(_batteryTipKey, true);
    final bool open = await _dialog(
      context,
      title: _t(context, 'batteryTipTitle', 'Keep Khidma Provider running'),
      body: _t(
        context,
        'batteryTipBody',
        'Some phones (Xiaomi, Huawei, Oppo, Vivo, Samsung, itel, Tecno, Infinix) stop apps in the background. In the app settings open Battery and choose "Unrestricted" / "No restrictions", and turn on "Auto-start" / "App launch" so location sharing restarts after the phone restarts.',
      ),
      action: _t(context, 'openSettings', 'Open settings'),
      cancel: _t(context, 'notNow', 'Not now'),
    );
    if (open) await Geolocator.openAppSettings();
  }

  static Future<bool> _dialog(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
    String? cancel,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancel ?? _t(context, 'cancel', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
