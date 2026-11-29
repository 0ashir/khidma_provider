class LiveTrackingDataModel {
  final double? handymanLat;
  final double? handymanLng;
  final double orderLat;
  final double orderLng;

  /// Customer's live position (shared from the customer app while open, at
  /// most 2 minutes old). Null when not shared.
  final double? customerLat;
  final double? customerLng;

  /// Road route technician -> service address ([lat, lng] pairs) and its ETA.
  final List<List<double>> routePoints;
  final int? etaMinutes;
  final int? distanceMeters;

  const LiveTrackingDataModel({
    this.handymanLat,
    this.handymanLng,
    required this.orderLat,
    required this.orderLng,
    this.customerLat,
    this.customerLng,
    this.routePoints = const [],
    this.etaMinutes,
    this.distanceMeters,
  });

  bool get hasHandymanLocation => handymanLat != null && handymanLng != null;
  bool get hasCustomerLocation => customerLat != null && customerLng != null;
  bool get hasRoute => routePoints.length >= 2;

  /// Same data with fresher real-time positions (null keeps the current one).
  LiveTrackingDataModel withPositions({
    double? technicianLat,
    double? technicianLng,
    double? customerLatitude,
    double? customerLongitude,
  }) => LiveTrackingDataModel(
    handymanLat: technicianLat ?? handymanLat,
    handymanLng: technicianLng ?? handymanLng,
    orderLat: orderLat,
    orderLng: orderLng,
    customerLat: customerLatitude ?? customerLat,
    customerLng: customerLongitude ?? customerLng,
    routePoints: routePoints,
    etaMinutes: etaMinutes,
    distanceMeters: distanceMeters,
  );

  factory LiveTrackingDataModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    final handymanLoc = data['handyman_location'] as Map<String, dynamic>?;
    final orderLoc = data['order_location'] as Map<String, dynamic>;
    final customerLoc = data['customer_location'];
    final route = data['route'];
    final List<List<double>> points = [];
    if (route is Map && route['points'] is List) {
      for (final p in route['points'] as List) {
        if (p is List && p.length >= 2) {
          final double? lat = double.tryParse(p[0].toString());
          final double? lng = double.tryParse(p[1].toString());
          if (lat != null && lng != null) points.add([lat, lng]);
        }
      }
    }
    return LiveTrackingDataModel(
      handymanLat: handymanLoc != null
          ? double.tryParse(handymanLoc['latitude']?.toString() ?? '')
          : null,
      handymanLng: handymanLoc != null
          ? double.tryParse(handymanLoc['longitude']?.toString() ?? '')
          : null,
      orderLat: double.tryParse(orderLoc['latitude']?.toString() ?? '') ?? 0,
      orderLng: double.tryParse(orderLoc['longitude']?.toString() ?? '') ?? 0,
      customerLat: customerLoc is Map ? double.tryParse(customerLoc['latitude']?.toString() ?? '') : null,
      customerLng: customerLoc is Map ? double.tryParse(customerLoc['longitude']?.toString() ?? '') : null,
      routePoints: points,
      etaMinutes: route is Map ? int.tryParse(route['eta_minutes']?.toString() ?? '') : null,
      distanceMeters: route is Map ? int.tryParse(route['distance_meters']?.toString() ?? '') : null,
    );
  }
}
