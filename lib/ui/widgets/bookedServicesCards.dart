import 'package:flutter/material.dart';

import '../../app/generalImports.dart';

/// "Vehicles & Services" of a booking: one card per car with its plate,
/// service, price and add-ons.
class BookedServicesCards extends StatelessWidget {
  const BookedServicesCards({
    super.key,
    required this.services,
    this.currencySymbol,
    this.decimalPlaces,
  });

  final List<BookedService> services;
  final String? currencySymbol;
  final int? decimalPlaces;

  String _money(final BuildContext context, final double amount) =>
      amount.toString().priceFormat(
        context,
        currencySymbol: currencySymbol,
        decimalPlaces: decimalPlaces,
      );

  @override
  Widget build(BuildContext context) {
    // Bookings with plates only need no "No Add-on Services" on every car.
    final bool showEmpty = BookedService.addonsTotal(services) > 0;
    return Column(
      children: [
        for (final BookedService service in services)
          if (service.units.isEmpty)
            _buildCard(context, service, null, showEmpty: false)
          else
            for (final BookedUnit unit in service.units)
              _buildCard(context, service, unit, showEmpty: showEmpty),
      ],
    );
  }

  Widget _buildCard(
    BuildContext context,
    BookedService service,
    BookedUnit? unit, {
    required bool showEmpty,
  }) {
    final String plate = unit?.plate ?? '';
    final List<ServiceAddon> addons = unit?.addons ?? const [];
    final Color text = context.colorScheme.blackColor;
    final Color muted = context.colorScheme.lightGreyColor;
    return CustomContainer(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      borderRadius: UiUtils.borderRadiusOf10,
      border: Border.all(color: muted.withAlpha(60)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plate.isNotEmpty) ...[
            Row(
              children: [
                Icon(
                  Icons.directions_car_outlined,
                  size: 20,
                  color: context.colorScheme.accentColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CustomText(
                    plate,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomContainer(
                height: 40,
                width: 40,
                borderRadius: UiUtils.borderRadiusOf5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf5),
                  child: service.image.isNotEmpty
                      ? CustomCachedNetworkImage(
                          imageUrl: service.image,
                          height: 40,
                          width: 40,
                          fit: BoxFit.cover,
                        )
                      : Icon(
                          Icons.home_repair_service,
                          color: context.colorScheme.accentColor,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      service.title,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      maxLines: 2,
                      color: text,
                    ),
                    if (service.categoryLabel.isNotEmpty)
                      CustomText(
                        service.categoryLabel,
                        fontSize: 12,
                        maxLines: 1,
                        color: context.colorScheme.accentColor,
                      ),
                    if (unit == null)
                      CustomText(
                        '${"qtyLbl".translate(context: context)} ${service.quantity}',
                        fontSize: 12,
                        color: muted,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CustomText(
                _money(context, service.unitPrice),
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: text,
              ),
            ],
          ),
          if (addons.isNotEmpty) ...[
            Divider(height: 20, thickness: 0.6, color: muted.withAlpha(60)),
            CustomText(
              '${addonText(context, 'addonServices')} (${addons.length})',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: text,
            ),
            for (final ServiceAddon addon in addons)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.add_circle_outline,
                      size: 16,
                      color: context.colorScheme.accentColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: CustomText(
                        addon.name,
                        fontSize: 13,
                        maxLines: 2,
                        color: text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    CustomText(
                      '+ ${_money(context, addon.price)}',
                      fontSize: 13,
                      color: text,
                    ),
                  ],
                ),
              ),
          ] else if (showEmpty) ...[
            const SizedBox(height: 8),
            CustomText(
              addonText(context, 'noAddonServices'),
              fontSize: 12,
              color: muted,
            ),
          ],
        ],
      ),
    );
  }
}
