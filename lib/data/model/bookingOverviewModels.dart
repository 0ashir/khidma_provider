/// Models for the bookings overview screen (provider and technician):
/// the per-booking delay, the list filter and the summary cards.
library;

/// "Category › Subcategory" for a booked service, in the app language (the
/// backend sends the translated names). Just the category when it has no
/// parent; empty when the backend sent nothing.
String bookingCategoryLabel(Map<String, dynamic> json) {
  String pick(String translated, String plain) {
    final String t = json[translated]?.toString().trim() ?? '';
    return t.isNotEmpty ? t : (json[plain]?.toString().trim() ?? '');
  }

  final String sub = pick('translated_category_name', 'category_name');
  final String parent = pick(
    'translated_parent_category_name',
    'parent_category_name',
  );
  if (sub.isEmpty) return parent;
  if (parent.isEmpty) return sub;
  return '$parent › $sub';
}

/// The one delay the backend is timing for a booking right now.
/// The app counts up from [deadline] on its own, so the badge stays live
/// without reloading.
class BookingDelay {
  const BookingDelay({required this.type, required this.deadline});

  static const String assignment = 'assignment';
  static const String start = 'start';
  static const String completion = 'completion';

  final String type;

  /// UTC.
  final DateTime deadline;

  static BookingDelay? fromJson(dynamic json) {
    if (json is! Map) return null;
    final String type = json['type']?.toString() ?? '';
    final DateTime? deadline = DateTime.tryParse(
      json['deadline']?.toString() ?? '',
    );
    if (type.isEmpty || deadline == null) return null;
    return BookingDelay(type: type, deadline: deadline.toUtc());
  }

  bool isDelayedAt(DateTime now) => now.toUtc().isAfter(deadline);

  /// Whole minutes past the deadline (0 before it).
  int minutesLateAt(DateTime now) {
    final Duration late = now.toUtc().difference(deadline);
    return late.isNegative ? 0 : late.inMinutes;
  }

  /// Translation key of the badge label.
  String get labelKey {
    switch (type) {
      case assignment:
        return 'assignmentDelayed';
      case completion:
        return 'completionDelayed';
      default:
        return 'startDelayed';
    }
  }
}

/// Status tabs, mapped to booking statuses on the backend.
enum BookingStatusGroup { all, newBookings, queued, active, completed }

extension BookingStatusGroupX on BookingStatusGroup {
  /// Value sent as `status_group`; null for All.
  String? get apiValue {
    switch (this) {
      case BookingStatusGroup.all:
        return null;
      case BookingStatusGroup.newBookings:
        return 'new';
      case BookingStatusGroup.queued:
        return 'queued';
      case BookingStatusGroup.active:
        return 'active';
      case BookingStatusGroup.completed:
        return 'completed';
    }
  }

  /// Key in the summary `counts` map.
  String get countKey => apiValue ?? 'all';

  String get labelKey {
    switch (this) {
      case BookingStatusGroup.all:
        return 'all';
      case BookingStatusGroup.newBookings:
        return 'newBookingsTab';
      case BookingStatusGroup.queued:
        return 'queuedBookingsTab';
      case BookingStatusGroup.active:
        return 'activeBookingsTab';
      case BookingStatusGroup.completed:
        return 'completed';
    }
  }
}

enum BookingDateFilter { all, today, yesterday, custom }

/// Filters of the bookings overview. Times go to the backend as UTC.
class BookingListQuery {
  const BookingListQuery({
    this.statusGroup = BookingStatusGroup.all,
    this.dateFilter = BookingDateFilter.all,
    this.customDate,
    this.customEndDate,
    this.handymanId,
  });

  final BookingStatusGroup statusGroup;
  final BookingDateFilter dateFilter;
  final DateTime? customDate;

  /// Last day (inclusive) of a custom range; null or equal to [customDate]
  /// means a single day.
  final DateTime? customEndDate;
  final String? handymanId;

  /// Local calendar day being shown (today when no date filter is set).
  DateTime get day {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    switch (dateFilter) {
      case BookingDateFilter.yesterday:
        return today.subtract(const Duration(days: 1));
      case BookingDateFilter.all:
      case BookingDateFilter.today:
        return today;
      case BookingDateFilter.custom:
        final DateTime d = customDate ?? today;
        return DateTime(d.year, d.month, d.day);
    }
  }

  /// Last local calendar day shown (inclusive). Same as [day] unless a
  /// custom range is picked.
  DateTime get endDay {
    if (dateFilter != BookingDateFilter.custom || customEndDate == null) {
      return day;
    }
    final DateTime e = DateTime(
      customEndDate!.year,
      customEndDate!.month,
      customEndDate!.day,
    );
    return e.isBefore(day) ? day : e;
  }

  bool get isRange => endDay != day;

  /// `date_from` / `date_to` covering the local day(s), sent as UTC.
  /// Empty for [BookingDateFilter.all]: the backend then returns every date.
  Map<String, String> get dateParams {
    if (dateFilter == BookingDateFilter.all) return const {};
    final DateTime from = day;
    final DateTime last = endDay;
    final DateTime to = DateTime(last.year, last.month, last.day + 1);
    return {
      'date_from': from.toUtc().toIso8601String(),
      'date_to': to.toUtc().toIso8601String(),
    };
  }

  BookingListQuery copyWith({
    BookingStatusGroup? statusGroup,
    BookingDateFilter? dateFilter,
    DateTime? customDate,
    DateTime? customEndDate,
    String? handymanId,
    bool clearHandyman = false,
  }) {
    return BookingListQuery(
      statusGroup: statusGroup ?? this.statusGroup,
      dateFilter: dateFilter ?? this.dateFilter,
      customDate: customDate ?? this.customDate,
      customEndDate: customEndDate ?? this.customEndDate,
      handymanId: clearHandyman ? null : (handymanId ?? this.handymanId),
    );
  }

  /// Parameters for the provider `get_orders` (v2) call.
  Map<String, dynamic> toProviderParams() {
    return {
      'filters_v2': 1,
      if (statusGroup.apiValue != null) 'status_group': statusGroup.apiValue,
      ...dateParams,
      if (handymanId != null && handymanId!.isNotEmpty)
        'handyman_id': handymanId,
    };
  }

  /// Parameters for the summary call (no status tab: it returns every count).
  Map<String, dynamic> toSummaryParams() {
    return {
      ...dateParams,
      if (handymanId != null && handymanId!.isNotEmpty)
        'handyman_id': handymanId,
    };
  }
}

/// Tab counts and summary cards.
class BookingsSummary {
  const BookingsSummary({
    required this.counts,
    required this.completedAmount,
    required this.inProgressAmount,
    required this.completedServices,
    required this.currency,
    required this.currencyDecimalPlaces,
  });

  final Map<String, int> counts;
  final double completedAmount;
  final double inProgressAmount;
  final int completedServices;
  final String currency;
  final int currencyDecimalPlaces;

  int countOf(BookingStatusGroup group) => counts[group.countKey] ?? 0;

  factory BookingsSummary.fromJson(Map<String, dynamic> json) {
    final Map<String, int> counts = {};
    final dynamic raw = json['counts'];
    if (raw is Map) {
      raw.forEach((key, value) {
        counts[key.toString()] = int.tryParse(value.toString()) ?? 0;
      });
    }
    return BookingsSummary(
      counts: counts,
      completedAmount:
          double.tryParse(json['completed_amount']?.toString() ?? '') ?? 0,
      inProgressAmount:
          double.tryParse(json['in_progress_amount']?.toString() ?? '') ?? 0,
      completedServices:
          int.tryParse(json['completed_services']?.toString() ?? '') ?? 0,
      currency: json['currency']?.toString() ?? '',
      currencyDecimalPlaces:
          int.tryParse(json['currency_decimal_places']?.toString() ?? '') ?? 2,
    );
  }
}
