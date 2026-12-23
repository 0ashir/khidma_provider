import 'package:edemand_partner/app/generalImports.dart';
import 'package:edemand_partner/ui/screens/services/enum/statusEnum.dart';
import 'package:edemand_partner/utils/responsive_size.dart';
import 'package:flutter/material.dart';

import '../../home/widgets/providerTeamStatusSection.dart'
    show StatusPillSwitch;
import 'serviceAddonsSection.dart';

/// "Active / Inactive" line of a service card with the provider's ON/OFF
/// switch. OFF hides the service from customers (server side).
class _ServiceStatusRow extends StatefulWidget {
  const _ServiceStatusRow({
    required this.service,
    required this.initial,
    this.onChanged,
  });

  final ServiceModel service;
  final StateStatus initial;

  /// Lets the card redraw its "Active / Deactive" label after a change.
  final VoidCallback? onChanged;

  @override
  State<_ServiceStatusRow> createState() => _ServiceStatusRowState();
}

class _ServiceStatusRowState extends State<_ServiceStatusRow> {
  late StateStatus _status = widget.initial;
  bool _busy = false;

  @override
  void didUpdateWidget(covariant _ServiceStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_busy) _status = widget.initial;
  }

  String _t(String key, String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final bool goActive = _status != StateStatus.active;
    setState(() => _busy = true);
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: ApiUrl.setServiceStatus,
        parameter: {
          'service_id': widget.service.id ?? '',
          'status': goActive ? 1 : 0,
        },
        useAuthToken: true,
      );
      if (response['error'] == true) {
        throw ApiException(response['message'].toString());
      }
      final StateStatus next = goActive
          ? StateStatus.active
          : StateStatus.deactive;
      widget.service.status = goActive ? 'active' : 'deactive';
      widget.service.translatedStatus = goActive
          ? _t('active', 'Active')
          : _t('deactive', 'Deactive');
      if (!mounted) return;
      setState(() => _status = next);
      widget.onChanged?.call();
      UiUtils.showMessage(
        context,
        response['message']?.toString() ?? '',
        ToastificationType.success,
      );
    } catch (e) {
      if (!mounted) return;
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool active = _status == StateStatus.active;
    // Own tap target (full width), so toggling doesn't open the service details.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _busy ? null : _toggle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(
            height: 24,
            thickness: 0.8,
            color: context.colorScheme.lightGreyColor.withAlpha(60),
          ),
          Row(
            children: [
              Icon(
                active
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                size: 20,
                color: active
                    ? AppColors.greenColor
                    : context.colorScheme.lightGreyColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomText(
                  active
                      ? _t('serviceVisibleLbl', 'Visible to customers')
                      : _t('serviceHiddenLbl', 'Hidden from customers'),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? context.colorScheme.blackColor
                      : context.colorScheme.lightGreyColor,
                  maxLines: 1,
                ),
              ),
              StatusPillSwitch(
                value: active,
                width: 52,
                height: 28,
                onText: _t('onToggleLbl', 'ON'),
                offText: _t('offToggleLbl', 'OFF'),
                isBusy: _busy,
                onTap: _toggle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ServiceContainer extends StatelessWidget {
  final ServiceModel service;
  final VoidCallback? onTap;
  final bool listingUI;

  /// Handyman: shows the service without the provider's switches.
  final bool readOnly;

  const ServiceContainer({
    Key? key,
    required this.service,
    this.onTap,
    required this.listingUI,
    this.readOnly = false,
  }) : super(key: key);

  Widget setImage({required String imageURL}) {
    return CustomContainer(
      borderRadius: UiUtils.borderRadiusOf10,
      color: Colors.transparent,
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf10),
          child: CustomCachedNetworkImage(imageUrl: imageURL, fit: BoxFit.fill),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
      builder: (context, setCard) => _buildCard(context, () => setCard(() {})),
    );
  }

  Widget _buildCard(BuildContext context, VoidCallback refresh) {
    final StateStatus status = StateStatus.fromApi(service.status!);
    return GestureDetector(
      onTap: onTap,
      child: CustomContainer(
        border: listingUI
            ? Border.all(color: context.colorScheme.primaryColor)
            : null,
        padding: const EdgeInsets.all(15),
        color: context.colorScheme.secondaryColor,
        borderRadius: listingUI ? UiUtils.borderRadiusOf10 : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                !listingUI
                    ? SizedBox(
                        height: 120.rh(context),
                        width: 100.rw(context),
                        child: setImage(imageURL: service.imageOfTheService!),
                      )
                    : const SizedBox.shrink(),
                !listingUI
                    ? const SizedBox(width: 10)
                    : const SizedBox.shrink(),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      listingUI
                          ? Row(
                              children: [
                                CustomSvgPicture(
                                  svgImage: status.svgImage,
                                  color: status.getStatusColor(context),
                                ),
                                const SizedBox(width: 5),
                                CustomText(
                                  service.translatedStatus.toString(),
                                  fontSize: 14,
                                  color: status.getTextColor(context),
                                  fontWeight: FontWeight.w400,
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                      const SizedBox(height: 5),
                      CustomText(
                        service.getTranslatedTitle(
                              HiveRepository.getCurrentLanguage()
                                      ?.languageCode ??
                                  'en',
                            ) ??
                            service.title ??
                            '',
                        fontSize: 16,
                        color: context.colorScheme.blackColor,
                        fontWeight: FontWeight.w600,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 5),
                      if (double.parse(service.rating!).toStringAsFixed(1) !=
                          '0.0')
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              const CustomSvgPicture(
                                svgImage: AppAssets.star,
                                height: 16,
                                width: 16,
                                color: AppColors.starRatingColor,
                              ),
                              const SizedBox(width: 5),
                              CustomText(
                                double.parse(
                                  service.rating!,
                                ).toStringAsFixed(1),
                                fontSize: 14,
                                color: context.colorScheme.blackColor,
                                fontWeight: FontWeight.w600,
                              ),
                              VerticalDivider(
                                color: context.colorScheme.lightGreyColor,
                                thickness: 0.2,
                              ),
                              CustomText(
                                '${service.numberOfRatings!} ${'reviewsTitleLbl'.translate(context: context)}',
                                fontSize: 14,
                                color: context.colorScheme.blackColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CustomSvgPicture(
                                svgImage: AppAssets.group,
                                height: 16,
                                width: 16,
                                color: context.colorScheme.accentColor,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: CustomText(
                                  "${service.numberOfMembersRequired} ${'persons'.translate(context: context)}",
                                  fontSize: 12,
                                  color: context.colorScheme.blackColor,
                                  fontWeight: FontWeight.w600,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),

                          // const SizedBox(width: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CustomSvgPicture(
                                svgImage: AppAssets.duration,
                                height: 16,
                                width: 16,
                                color: context.colorScheme.accentColor,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: CustomText(
                                  "${service.duration} ${service.durationTypeLabelKey.translate(context: context)}",
                                  fontSize: 12,
                                  color: context.colorScheme.blackColor,
                                  fontWeight: FontWeight.w600,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        children: [
                          if (service.discountedPrice != '0') ...[
                            CustomText(
                              (service.discountedPrice ?? "0")
                                  .replaceAll(',', '')
                                  .toString()
                                  .providerPriceFormat(context),
                              color: context.colorScheme.blackColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                            CustomText(
                              (service.price ?? "0")
                                  .replaceAll(',', '')
                                  .toString()
                                  .providerPriceFormat(context),
                              color: context.colorScheme.accentColor,
                              underlineOrLineColor:
                                  context.colorScheme.accentColor,
                              showLineThrough: true,
                              fontSize: 12,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                            ),
                          ] else ...[
                            CustomText(
                              (service.price ?? "0")
                                  .replaceAll(',', '')
                                  .toString()
                                  .providerPriceFormat(context),
                              color: context.colorScheme.blackColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                listingUI
                    ? SizedBox(
                        height: 120.rh(context),
                        width: 100.rw(context),
                        child: setImage(imageURL: service.imageOfTheService!),
                      )
                    : const SizedBox.shrink(),
              ],
            ),
            if (listingUI && !readOnly)
              _ServiceStatusRow(
                service: service,
                initial: status,
                onChanged: refresh,
              ),
            if (listingUI && service.addons != null)
              ServiceAddonsSection(service: service, readOnly: readOnly),
          ],
        ),
      ),
    );
  }
}
