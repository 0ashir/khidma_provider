import '../../app/generalImports.dart';

/// "Owner works as technician" settings of the logged-in provider.
class OwnerTechnicianStatus {
  const OwnerTechnicianStatus({
    required this.enabled,
    required this.online,
    required this.gpsFresh,
  });

  final bool enabled;
  final bool online;
  final bool gpsFresh;

  factory OwnerTechnicianStatus.fromJson(Map<String, dynamic>? json) =>
      OwnerTechnicianStatus(
        enabled: json?['owner_works_as_technician']?.toString() == '1',
        online: json?['owner_is_online']?.toString() == '1',
        gpsFresh: json?['gps_fresh'] == true,
      );
}

class OwnerTechnicianRepository {
  Future<OwnerTechnicianStatus> fetch() =>
      _post(ApiUrl.getOwnerTechnicianStatus, {});

  Future<OwnerTechnicianStatus> setEnabled(bool enabled) =>
      _post(ApiUrl.setOwnerAsTechnician, {'enabled': enabled ? 1 : 0});

  Future<OwnerTechnicianStatus> setOnline(bool online) =>
      _post(ApiUrl.setOwnerOnline, {'is_online': online ? 1 : 0});

  Future<OwnerTechnicianStatus> _post(
    String url,
    Map<String, dynamic> params,
  ) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: url,
      parameter: params,
      useAuthToken: true,
    );
    if (response['error'] == true) {
      throw ApiException(
        response['message']?.toString() ?? 'somethingWentWrongTitle',
      );
    }
    final data = response['data'];
    return OwnerTechnicianStatus.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : null,
    );
  }
}
