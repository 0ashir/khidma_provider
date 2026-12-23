import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/generalImports.dart';

/// Translates [key], falling back to [fallback] until the backend language
/// file has the key.
/// Arabic used when the server language file has no (or an English) value.
const Map<String, String> _arabicFallback = {
  'all': 'الكل',
  'yesterday': 'أمس',
  'today': 'اليوم',
  'customDate': 'تاريخ مخصص',
  'selectDateRange': 'اختر الفترة',
  'apply': 'تطبيق',
  'allDrivers': 'كل السائقين',
  'completedAmount': 'المبلغ المكتمل',
  'inProgressAmount': 'المبلغ قيد التنفيذ',
  'completedServices': 'الخدمات المكتملة',
  'customBookingTag': 'مخصص',
  'minShort': 'د',
  'hourShort': 'ساعة',
  'dayShort': 'يوم',
  'assignmentDelayed': 'تأخر التعيين',
  'startDelayed': 'تأخر البدء',
  'completionDelayed': 'تأخر الإنجاز',
  // Booking statuses.
  'awaiting': 'بانتظار التأكيد',
  'assigned': 'تم التعيين',
  'accepted': 'مقبول',
  'confirmed': 'مؤكد',
  'on_the_way': 'في الطريق',
  'arrived': 'وصل',
  'started': 'بدأ',
  'rescheduled': 'أعيدت جدولته',
  'booking_ended': 'انتهى الحجز',
  'completed': 'مكتمل',
  'rejected': 'مرفوض',
  'cancelled': 'ملغي',
};

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

bool _hasArabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

String bookingsText(BuildContext context, String key, String fallback) {
  final String value = key.translate(context: context);
  final bool missing = value.isEmpty || value == key;
  if (_isArabic(context) && (missing || !_hasArabic(value))) {
    return _arabicFallback[key] ?? (missing ? fallback : value);
  }
  return missing ? fallback : value;
}

/// Status label for a booking: the API's translated status, or Arabic from
/// the app when the API sent it in English.
String bookingStatusText(BuildContext context, String? status, String? apiText) {
  final String api = (apiText ?? '').trim();
  final String key = (status ?? '').toLowerCase();
  if (_isArabic(context) && !_hasArabic(api) && _arabicFallback[key] != null) {
    return _arabicFallback[key]!;
  }
  if (api.isNotEmpty) return api.capitalize();
  return key.replaceAll('_', ' ').capitalize();
}

/// Red "Start Delayed: 10 min" badge. Counts up every 30 seconds from the
/// deadline the backend sent, and shows nothing before the deadline passes.
class BookingDelayBadge extends StatefulWidget {
  const BookingDelayBadge({
    super.key,
    required this.delay,
    this.showAssignment = true,
    this.topSpacing = 0,
  });

  final BookingDelay? delay;

  /// Space above the badge, added only while it is visible.
  final double topSpacing;

  /// Technicians never see the assignment delay.
  final bool showAssignment;

  @override
  State<BookingDelayBadge> createState() => _BookingDelayBadgeState();
}

class _BookingDelayBadgeState extends State<BookingDelayBadge> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static const Map<String, String> _fallback = {
    'assignmentDelayed': 'Assignment Delayed',
    'startDelayed': 'Start Delayed',
    'completionDelayed': 'Completion Delayed',
  };

  /// 18 min · 2 h 5 min · 3 d 4 h
  static String _formatLate(BuildContext context, int minutes) {
    final String m = bookingsText(context, 'minShort', 'min');
    final String h = bookingsText(context, 'hourShort', 'h');
    final String d = bookingsText(context, 'dayShort', 'd');
    if (minutes < 60) return '$minutes $m';
    if (minutes < 1440) {
      final int mins = minutes % 60;
      return '${minutes ~/ 60} $h${mins > 0 ? ' $mins $m' : ''}';
    }
    final int hours = (minutes % 1440) ~/ 60;
    return '${minutes ~/ 1440} $d${hours > 0 ? ' $hours $h' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final BookingDelay? delay = widget.delay;
    if (delay == null) return const SizedBox.shrink();
    if (!widget.showAssignment && delay.type == BookingDelay.assignment) {
      return const SizedBox.shrink();
    }
    final DateTime now = DateTime.now();
    if (!delay.isDelayedAt(now)) return const SizedBox.shrink();

    final String label = bookingsText(
      context,
      delay.labelKey,
      _fallback[delay.labelKey] ?? 'Delayed',
    );
    final String late = _formatLate(context, delay.minutesLateAt(now));
    final Widget badge = CustomContainer(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      borderRadius: UiUtils.borderRadiusOf5,
      color: AppColors.redColor.withValues(alpha: 0.1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 14, color: AppColors.redColor),
          const SizedBox(width: 4),
          Flexible(
            child: CustomText(
              '$label: $late',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.redColor,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
    return widget.topSpacing > 0
        ? Padding(
            padding: EdgeInsets.only(top: widget.topSpacing),
            child: badge,
          )
        : badge;
  }
}

/// Small "Custom" tag for bookings that came from a custom request.
class CustomBookingTag extends StatelessWidget {
  const CustomBookingTag({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomContainer(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      borderRadius: UiUtils.borderRadiusOf5,
      color: context.colorScheme.accentColor.withValues(alpha: 0.1),
      child: CustomText(
        bookingsText(context, 'customBookingTag', 'Custom'),
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: context.colorScheme.accentColor,
      ),
    );
  }
}

/// Status tabs with count badges.
class BookingStatusTabs extends StatelessWidget {
  const BookingStatusTabs({
    super.key,
    required this.selected,
    required this.onSelected,
    this.summary,
  });

  final BookingStatusGroup selected;
  final ValueChanged<BookingStatusGroup> onSelected;
  final BookingsSummary? summary;

  static const Map<BookingStatusGroup, String> _fallback = {
    BookingStatusGroup.all: 'All',
    BookingStatusGroup.newBookings: 'New',
    BookingStatusGroup.queued: 'Queued',
    BookingStatusGroup.active: 'Active',
    BookingStatusGroup.completed: 'Completed',
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        itemCount: BookingStatusGroup.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final BookingStatusGroup group = BookingStatusGroup.values[index];
          final bool isSelected = group == selected;
          final int? count = summary?.countOf(group);
          final Color badgeColor = group == BookingStatusGroup.active
              ? AppColors.redColor
              : group == BookingStatusGroup.newBookings
              ? AppColors.redColor
              : context.colorScheme.accentColor;
          return CustomInkWellContainer(
            borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf50),
            onTap: () => onSelected(group),
            child: CustomContainer(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              borderRadius: UiUtils.borderRadiusOf50,
              color: isSelected
                  ? context.colorScheme.accentColor
                  : context.colorScheme.secondaryColor,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomText(
                    bookingsText(
                      context,
                      group.labelKey,
                      _fallback[group] ?? '',
                    ),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? AppColors.whiteColors
                        : context.colorScheme.blackColor,
                  ),
                  if (count == null) ...[
                    const SizedBox(width: 6),
                    const ShimmerLoadingContainer(
                      child: CustomShimmerContainer(
                        height: 16,
                        width: 20,
                        borderRadius: UiUtils.borderRadiusOf50,
                      ),
                    ),
                  ],
                  if (count != null) ...[
                    const SizedBox(width: 6),
                    if (group == BookingStatusGroup.all)
                      CustomText(
                        '($count)',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? AppColors.whiteColors
                            : context.colorScheme.blackColor,
                      )
                    else
                      CustomContainer(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        borderRadius: UiUtils.borderRadiusOf50,
                        color: isSelected ? AppColors.whiteColors : badgeColor,
                        child: CustomText(
                          '$count',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? context.colorScheme.accentColor
                              : AppColors.whiteColors,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// All | Today | Yesterday | Custom.
class BookingDateBar extends StatelessWidget {
  const BookingDateBar({
    super.key,
    required this.query,
    required this.onChanged,
  });

  final BookingListQuery query;
  final ValueChanged<BookingListQuery> onChanged;

  Future<void> _pickDate(BuildContext context) async {
    final DateTime now = DateTime.now();
    final DateTime first = DateTime(now.year - 2);
    final DateTime last = DateTime(now.year + 1, 12, 31);
    final bool isCustom = query.dateFilter == BookingDateFilter.custom;
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange:
          isCustom ? DateTimeRange(start: query.day, end: query.endDay) : null,
      currentDate: now,
      helpText: bookingsText(context, 'selectDateRange', 'Select date range'),
      saveText: bookingsText(context, 'apply', 'Apply'),
    );
    if (picked == null) return;
    onChanged(
      query.copyWith(
        dateFilter: BookingDateFilter.custom,
        customDate: picked.start,
        customEndDate: picked.end,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateFormat fmt = DateFormat(
      'd MMM',
      Localizations.localeOf(context).languageCode,
    );
    final DateFormat fmtYear = DateFormat(
      'd MMM yyyy',
      Localizations.localeOf(context).languageCode,
    );
    final String customLabel;
    if (query.dateFilter != BookingDateFilter.custom) {
      customLabel = bookingsText(context, 'customBookingTag', 'Custom');
    } else if (!query.isRange) {
      customLabel = fmtYear.format(query.day);
    } else if (query.day.year == query.endDay.year &&
        query.day.year == DateTime.now().year) {
      customLabel = '${fmt.format(query.day)} – ${fmt.format(query.endDay)}';
    } else {
      customLabel =
          '${fmtYear.format(query.day)} – ${fmtYear.format(query.endDay)}';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: CustomContainer(
        padding: const EdgeInsets.all(4),
        borderRadius: UiUtils.borderRadiusOf10,
        color: context.colorScheme.secondaryColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        child: Row(
          children: [
            _segment(
              context,
              label: bookingsText(context, 'all', 'All'),
              flex: 2,
              selected: query.dateFilter == BookingDateFilter.all,
              onTap: () => onChanged(
                query.copyWith(dateFilter: BookingDateFilter.all),
              ),
            ),
            _segment(
              context,
              label: bookingsText(context, 'today', 'Today'),
              flex: 3,
              selected: query.dateFilter == BookingDateFilter.today,
              onTap: () => onChanged(
                query.copyWith(dateFilter: BookingDateFilter.today),
              ),
            ),
            _segment(
              context,
              label: bookingsText(context, 'yesterday', 'Yesterday'),
              flex: 4,
              selected: query.dateFilter == BookingDateFilter.yesterday,
              onTap: () => onChanged(
                query.copyWith(dateFilter: BookingDateFilter.yesterday),
              ),
            ),
            _segment(
              context,
              label: customLabel,
              icon: Icons.calendar_month_outlined,
              flex: query.dateFilter == BookingDateFilter.custom ? 6 : 4,
              selected: query.dateFilter == BookingDateFilter.custom,
              onTap: () => _pickDate(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required int flex,
    IconData? icon,
  }) {
    final Color fg = selected
        ? AppColors.whiteColors
        : context.colorScheme.blackColor;
    return Expanded(
      flex: flex,
      child: CustomInkWellContainer(
        borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf10),
        onTap: onTap,
        child: CustomContainer(
          height: 36,
          borderRadius: UiUtils.borderRadiusOf10,
          color: selected ? AppColors.greenColor : Colors.transparent,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
              ],
              Flexible(
                // Long labels (date ranges) shrink instead of being cut.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CustomText(
                    label,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Completed Amount | In Progress Amount | Completed Services.
class BookingSummaryCards extends StatelessWidget {
  const BookingSummaryCards({super.key, this.summary});

  final BookingsSummary? summary;

  @override
  Widget build(BuildContext context) {
    final BookingsSummary? s = summary;
    if (s == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
          children: List.generate(
            3,
            (i) => Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 8),
                child: const _SummaryCardShimmer(),
              ),
            ),
          ),
        ),
      );
    }
    String money(double value) => value.toString().priceFormat(
      context,
      currencySymbol: s.currency,
      decimalPlaces: s.currencyDecimalPlaces,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Row(
        children: [
          _card(
            context,
            icon: Icons.check_circle_outline,
            color: AppColors.greenColor,
            label: bookingsText(context, 'completedAmount', 'Completed Amount'),
            value: money(s.completedAmount),
          ),
          const SizedBox(width: 8),
          _card(
            context,
            icon: Icons.autorenew,
            color: AppColors.redColor,
            label: bookingsText(
              context,
              'inProgressAmount',
              'In Progress Amount',
            ),
            value: money(s.inProgressAmount),
          ),
          const SizedBox(width: 8),
          _card(
            context,
            icon: Icons.layers_outlined,
            color: context.colorScheme.accentColor,
            label: bookingsText(
              context,
              'completedServices',
              'Completed Services',
            ),
            value: '${s.completedServices}',
          ),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: CustomContainer(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        borderRadius: UiUtils.borderRadiusOf10,
        color: color.withValues(alpha: 0.14),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            CustomText(
              label,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color.lerp(color, Colors.black, 0.15),
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            CustomText(
              value,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// "All Drivers" tile followed by each technician with an online dot.
class BookingDriverStrip extends StatelessWidget {
  const BookingDriverStrip({
    super.key,
    required this.handymen,
    required this.selectedId,
    required this.onSelected,
  });

  final List<HandymanModel> handymen;
  final String? selectedId;
  final ValueChanged<HandymanModel?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        itemCount: handymen.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == 0) return _allTile(context);
          final HandymanModel h = handymen[index - 1];
          return _driverTile(context, h);
        },
      ),
    );
  }

  Widget _allTile(BuildContext context) {
    final bool selected = selectedId == null;
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf10),
      onTap: () => onSelected(null),
      child: CustomContainer(
        width: 58,
        borderRadius: UiUtils.borderRadiusOf10,
        color: context.colorScheme.accentColor.withValues(alpha: 0.1),
        border: Border.all(
          color: selected
              ? context.colorScheme.accentColor
              : Colors.transparent,
          width: 1.5,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomContainer(
              height: 32,
              width: 32,
              borderRadius: 16,
              color: context.colorScheme.accentColor,
              child: Icon(Icons.groups, size: 18, color: AppColors.whiteColors),
            ),
            const SizedBox(height: 6),
            CustomText(
              bookingsText(context, 'allDrivers', 'All Drivers'),
              fontSize: 9,
              fontWeight: FontWeight.w600,
              maxLines: 1,
              color: context.colorScheme.accentColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _driverTile(BuildContext context, HandymanModel h) {
    final bool selected = selectedId == h.id;
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf10),
      onTap: () => onSelected(h),
      child: CustomContainer(
        width: 58,
        borderRadius: UiUtils.borderRadiusOf10,
        border: Border.all(
          color: selected
              ? context.colorScheme.accentColor
              : Colors.transparent,
          width: 1.5,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BookingAvatar(imageUrl: h.image, isOnline: h.isActive, size: 38),
            const SizedBox(height: 6),
            CustomText(
              h.usernameForLanguage(
                Localizations.localeOf(context).languageCode,
              ),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// Round photo with a green (online) or red (offline) dot.
class BookingAvatar extends StatelessWidget {
  const BookingAvatar({
    super.key,
    required this.imageUrl,
    required this.isOnline,
    this.size = 48,
  });

  final String imageUrl;
  final bool isOnline;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double dot = size * 0.26;
    return SizedBox(
      height: size,
      width: size,
      child: Stack(
        children: [
          ClipOval(
            child: imageUrl.isEmpty
                ? CustomContainer(
                    height: size,
                    width: size,
                    color: context.colorScheme.lightGreyColor.withValues(
                      alpha: 0.2,
                    ),
                    child: Icon(
                      Icons.person,
                      color: context.colorScheme.lightGreyColor,
                    ),
                  )
                : CustomCachedNetworkImage(
                    imageUrl: imageUrl,
                    height: size,
                    width: size,
                    fit: BoxFit.cover,
                  ),
          ),
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              height: dot,
              width: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline ? AppColors.greenColor : AppColors.redColor,
                border: Border.all(
                  color: context.colorScheme.secondaryColor,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Loading look of one summary card: the card shape with shimmering
/// icon, label and amount.
class _SummaryCardShimmer extends StatelessWidget {
  const _SummaryCardShimmer();

  @override
  Widget build(BuildContext context) {
    return CustomContainer(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      borderRadius: UiUtils.borderRadiusOf10,
      color: context.colorScheme.secondaryColor,
      child: const ShimmerLoadingContainer(
        child: Column(
          children: [
            CustomShimmerContainer(height: 22, width: 22, borderRadius: 11),
            SizedBox(height: 6),
            CustomShimmerContainer(height: 10, width: 70),
            SizedBox(height: 8),
            CustomShimmerContainer(height: 14, width: 50),
          ],
        ),
      ),
    );
  }
}

/// Loading look of the driver row: shimmering avatars and names.
class BookingDriverStripShimmer extends StatelessWidget {
  const BookingDriverStripShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, __) => const ShimmerLoadingContainer(
          child: SizedBox(
            width: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CustomShimmerContainer(height: 38, width: 38, borderRadius: 19),
                SizedBox(height: 6),
                CustomShimmerContainer(height: 8, width: 44),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Loading look of a booking card: the real card frame with shimmering
/// lines where invoice, address, date, service, price and customer go.
class BookingCardShimmer extends StatelessWidget {
  const BookingCardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: UiUtils.borderRadiusOf10,
      color: context.colorScheme.secondaryColor,
      border: Border.all(
        color: context.colorScheme.lightGreyColor.withValues(alpha: 0.2),
      ),
      child: const ShimmerLoadingContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CustomShimmerContainer(height: 14, width: 140),
                CustomShimmerContainer(height: 14, width: 70),
              ],
            ),
            SizedBox(height: 14),
            CustomShimmerContainer(height: 12),
            SizedBox(height: 10),
            Row(
              children: [
                CustomShimmerContainer(height: 12, width: 100),
                SizedBox(width: 16),
                CustomShimmerContainer(height: 12, width: 70),
              ],
            ),
            SizedBox(height: 12),
            CustomShimmerContainer(height: 12, width: 160),
            SizedBox(height: 12),
            CustomShimmerContainer(height: 20, width: 90),
            SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomShimmerContainer(height: 10, width: 60),
                      SizedBox(height: 6),
                      CustomShimmerContainer(height: 14, width: 130),
                    ],
                  ),
                ),
                CustomShimmerContainer(height: 36, width: 36),
                SizedBox(width: 10),
                CustomShimmerContainer(height: 36, width: 36),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// List of booking card placeholders shown while the first page loads.
class BookingListShimmer extends StatelessWidget {
  const BookingListShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => const BookingCardShimmer(),
    );
  }
}
