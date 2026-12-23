import '../addonModel.dart';
import '../bookingOverviewModels.dart';

class HandymanBookingServiceItem {
  final String serviceId;
  final String image;
  final String title;
  final int quantity;
  final String price;

  /// "Category › Subcategory" in the app language.
  final String categoryLabel;

  /// Line total without add-ons, tax included. Empty from older servers.
  final String subTotal;

  /// One per car, with its plate and booked add-ons.
  final List<BookedUnit> units;

  const HandymanBookingServiceItem({
    required this.serviceId,
    required this.image,
    required this.title,
    required this.quantity,
    required this.price,
    this.categoryLabel = '',
    this.subTotal = '',
    this.units = const [],
  });

  BookedService get asBooked => BookedService(
    title: title,
    categoryLabel: categoryLabel,
    image: image,
    unitPrice: BookedService.unitPriceOf(subTotal, quantity, price),
    quantity: quantity,
    units: units,
  );

  factory HandymanBookingServiceItem.fromJson(Map<String, dynamic> json) {
    return HandymanBookingServiceItem(
      serviceId: json['service_id']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      quantity: int.tryParse(json['quantity']?.toString() ?? '') ?? 1,
      price: json['price']?.toString() ?? '',
      categoryLabel: bookingCategoryLabel(json),
      subTotal: json['sub_total']?.toString() ?? '',
      units: BookedUnit.listFrom(json['units']),
    );
  }
}
