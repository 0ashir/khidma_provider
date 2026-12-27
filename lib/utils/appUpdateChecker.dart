import '../app/generalImports.dart';

enum AppUpdateKind { none, optional, force }

/// Compares the installed version with the one set in the admin panel, and
/// checks again whenever the app comes back from the background so a forced
/// update is not missed by people who never fully close the app.
class AppUpdateChecker {
  AppUpdateChecker._();

  static AppLifecycleListener? _listener;
  static DateTime? _lastCheck;
  static bool _forceShown = false;

  /// Reads "8.2.7", "8.2", "v8.2.7", " 8.2.7+12 " and the like. Anything that
  /// cannot be read gives 0.0.0, so a typo in the panel never blocks the app.
  static Version parseVersion(String? raw) {
    final List<int> parts = RegExp(r'\d+')
        .allMatches((raw ?? '').split('+').first)
        .map((m) => int.tryParse(m.group(0)!) ?? 0)
        .take(3)
        .toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return Version(parts[0], parts[1], parts[2]);
  }

  static Future<AppUpdateKind> evaluate(AppSetting? setting) async {
    try {
      if (setting == null) return AppUpdateKind.none;
      final Version installed = parseVersion(
        (await PackageInfo.fromPlatform()).version,
      );
      final Version latest = parseVersion(
        Platform.isIOS
            ? setting.providerCurrentVersionIosApp
            : setting.providerCurrentVersionAndroidApp,
      );
      if (latest <= installed) return AppUpdateKind.none;
      return setting.providerCompulsaryUpdateForceUpdate?.trim() == '1'
          ? AppUpdateKind.force
          : AppUpdateKind.optional;
    } catch (_) {
      return AppUpdateKind.none;
    }
  }

  /// Starts the resume check (safe to call more than once).
  static void watchResume() {
    _listener ??= AppLifecycleListener(onResume: _onResume);
  }

  static Future<void> _onResume() async {
    if (_forceShown) return;
    final DateTime now = DateTime.now();
    if (_lastCheck != null &&
        now.difference(_lastCheck!) < const Duration(minutes: 5)) {
      return;
    }
    _lastCheck = now;
    try {
      final result = await SettingsRepository().getSystemSettings(
        isAnonymous: HiveRepository.getUserToken.isEmpty,
      );
      final AppSetting setting = AppSetting.fromJson(
        Map<String, dynamic>.from(result?['app_settings'] ?? {}),
      );
      if (await evaluate(setting) != AppUpdateKind.force) return;
      final NavigatorState? navigator = UiUtils.rootNavigatorKey.currentState;
      if (navigator == null || _forceShown) return;
      _forceShown = true;
      navigator.pushNamedAndRemoveUntil(
        Routes.appUpdateScreen,
        (_) => false,
        arguments: {'isForceUpdate': true},
      );
    } catch (_) {
      // No connection or bad response: try again on a later resume.
    }
  }
}
