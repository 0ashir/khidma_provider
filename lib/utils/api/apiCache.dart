import 'dart:convert';

import '../../app/generalImports.dart';

/// Thrown by a repository asked for cached data when nothing is cached.
class CacheMissException implements Exception {
  const CacheMissException();
}

/// Last good responses of screens that should open instantly (bookings list,
/// summary, drivers, booking details). Kept in the user-details box, so it
/// is wiped on logout. Keys include the signed-in token and the language, so
/// one user's or one language's data is never shown for another.
class ApiCache {
  static const String _prefix = 'apiCache:';

  static String _key(String url, Map<String, dynamic> params) {
    final String lang = HiveRepository.getCurrentLanguage()?.languageCode ?? '';
    final String user = HiveRepository.getUserToken.hashCode.toString();
    final List<String> keys = params.keys.toList()..sort();
    final String query = keys.map((k) => '$k=${params[k]}').join('&');
    return '$_prefix$user|$lang|$url?$query';
  }

  static Map<String, dynamic>? read(String url, Map<String, dynamic> params) {
    try {
      final dynamic raw = Hive.box(
        HiveRepository.userDetailBoxKey,
      ).get(_key(url, params));
      if (raw is! String) return null;
      final dynamic decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  /// Stores [response]; returns false when it is the same as what was stored.
  static bool write(
    String url,
    Map<String, dynamic> params,
    Map<String, dynamic> response,
  ) {
    try {
      if (response['error'] == true) return true;
      final String key = _key(url, params);
      final String encoded = jsonEncode(response);
      final Box box = Hive.box(HiveRepository.userDetailBoxKey);
      if (box.get(key) == encoded) return false;
      box.put(key, encoded);
    } catch (_) {}
    return true;
  }
}
