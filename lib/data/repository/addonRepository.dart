import 'dart:convert';

import '../../app/generalImports.dart';

class AddonRepository {
  Future<Map<String, dynamic>> _post(
    final String url,
    final Map<String, dynamic> parameter,
  ) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: url,
      parameter: parameter,
      useAuthToken: true,
    );
    if (response['error'] == true) {
      throw ApiException(response['message']?.toString() ?? '');
    }
    return response;
  }

  /// Switches an add-on on or off for one service. [price] null keeps the
  /// price, '' goes back to the default one. Returns the service's add-ons.
  Future<List<ServiceAddon>> setForService({
    required final String serviceId,
    required final int addonId,
    required final bool isEnabled,
    final String? price,
  }) async {
    final response = await _post(ApiUrl.setServiceAddon, {
      'service_id': serviceId,
      'addon_id': addonId,
      'is_enabled': isEnabled ? 1 : 0,
      if (price != null) 'price': price,
    });
    return ServiceAddon.listFrom(response['data']);
  }

  /// Creates the provider's own add-on, or edits it when [addonId] is given.
  /// A new one gets the service's category and is switched on for it.
  Future<({List<ServiceAddon> addons, String message})> save({
    required final String serviceId,
    required final Map<String, String> names,
    required final String price,
    required final String extraMinutes,
    final int? addonId,
  }) async {
    final response = await _post(ApiUrl.manageAddon, {
      if (addonId != null) 'addon_id': addonId,
      'service_id': serviceId,
      'names': jsonEncode(names),
      'price': price,
      'extra_minutes': extraMinutes,
    });
    return (
      addons: ServiceAddon.listFrom((response['data'] as Map?)?['addons']),
      message: response['message']?.toString() ?? '',
    );
  }

  Future<void> delete(final int addonId) =>
      _post(ApiUrl.deleteAddon, {'addon_id': addonId});

  /// Services of the provider the signed-in handyman works for.
  Future<({List<ServiceModel> services, int total})> fetchTeamServices({
    required final int offset,
  }) async {
    final response = await _post(ApiUrl.getTeamServices, {
      ApiParam.limit: UiUtils.limit,
      ApiParam.offset: offset,
    });
    return (
      services: [
        for (final dynamic e in response['data'] as List? ?? const [])
          ServiceModel.fromJson(Map<String, dynamic>.from(e as Map)),
      ],
      total: int.tryParse(response['total']?.toString() ?? '') ?? 0,
    );
  }
}
