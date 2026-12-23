double _toDouble(final dynamic value) =>
    double.tryParse(value?.toString().replaceAll(',', '') ?? '') ?? 0;

int _toInt(final dynamic value, [final int fallback = 0]) =>
    int.tryParse(value?.toString() ?? '') ?? fallback;

/// An optional extra a customer can add to a service.
class ServiceAddon {
  ServiceAddon.fromJson(final Map<String, dynamic> json)
    : id = _toInt(json['id']),
      name = json['name']?.toString() ?? '',
      names = {
        if (json['names'] is Map)
          for (final MapEntry e in (json['names'] as Map).entries)
            e.key.toString(): e.value?.toString() ?? '',
      },
      price = _toDouble(json['price']),
      defaultPrice = _toDouble(json['default_price']),
      extraMinutes = _toInt(json['extra_minutes']),
      approved = _toInt(json['approved'], 1) == 1,
      isEnabled = _toInt(json['is_enabled']) == 1,
      isOwn = _toInt(json['is_own']) == 1;

  final int id;

  /// In the app language.
  final String name;

  /// By language code.
  final Map<String, String> names;

  /// What this provider charges for it with this service.
  final double price;

  /// Charged when the provider sets no price of their own.
  final double defaultPrice;
  final int extraMinutes;

  /// Customers see it only after the admin approved it.
  final bool approved;

  /// Switched on for this service.
  final bool isEnabled;

  /// Created by this provider, who may edit and delete it.
  final bool isOwn;

  static List<ServiceAddon> listFrom(final dynamic json) => [
    for (final dynamic e in json is List ? json : const [])
      if (e is Map) ServiceAddon.fromJson(Map<String, dynamic>.from(e)),
  ];
}

/// One car (unit) of a booked service: its plate and its add-ons as booked.
class BookedUnit {
  BookedUnit.fromJson(final Map<String, dynamic> json)
    : unitNo = _toInt(json['unit_no'], 1),
      plate = json['car_plate_number']?.toString() ?? '',
      addons = ServiceAddon.listFrom(json['addons']);

  final int unitNo;
  final String plate;
  final List<ServiceAddon> addons;

  static List<BookedUnit> listFrom(final dynamic json) => [
    for (final dynamic e in json is List ? json : const [])
      if (e is Map) BookedUnit.fromJson(Map<String, dynamic>.from(e)),
  ];
}

/// A booked service as both booking detail screens show it.
class BookedService {
  const BookedService({
    required this.title,
    required this.categoryLabel,
    required this.image,
    required this.unitPrice,
    required this.quantity,
    required this.units,
  });

  final String title;
  final String categoryLabel;
  final String image;

  /// Tax included, without add-ons.
  final double unitPrice;
  final int quantity;

  /// One per car. Empty for bookings without plates and add-ons.
  final List<BookedUnit> units;

  static bool hasUnits(final List<BookedService> services) =>
      services.any((final s) => s.units.isNotEmpty);

  static bool hasPlates(final List<BookedService> services) =>
      services.any((final s) => s.units.any((final u) => u.plate.isNotEmpty));

  static double addonsTotal(final List<BookedService> services) {
    double total = 0;
    for (final BookedService service in services) {
      for (final BookedUnit unit in service.units) {
        for (final ServiceAddon addon in unit.addons) {
          total += addon.price;
        }
      }
    }
    return total;
  }

  /// Price of one unit out of the line total, or [fallback] for a server that
  /// does not send the line total.
  static double unitPriceOf(
    final dynamic lineTotal,
    final int quantity,
    final dynamic fallback,
  ) {
    final double total = _toDouble(lineTotal);
    return total > 0 && quantity > 0 ? total / quantity : _toDouble(fallback);
  }
}
