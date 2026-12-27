import 'package:edemand_partner/app/generalImports.dart';
import 'dart:convert';

import 'package:flutter/material.dart';

// Ladies Cleaning – Quick Service, company side: settings the company may
// change, and the requests sent to it (first company to accept wins).

int _int(final dynamic v, [final int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

double _double(final dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

String _str(final dynamic v) => v?.toString() ?? '';

class QuickServiceSummary {
  QuickServiceSummary.fromJson(final Map<String, dynamic> j)
    : enrolled = _int(j['enrolled']) == 1,
      suspended = _str(j['admin_status']) == 'suspended',
      isEnabled = _int(j['is_enabled']) == 1,
      cleaners = _int(j['cleaners']),
      maxCleaners = _int(j['max_cleaners']),
      hasMaterials = _int(j['has_materials']) == 1,
      workingDays = [
        for (final d in (j['working_days'] as List? ?? const [])) _int(d),
      ],
      startTime = _str(j['start_time']),
      endTime = _str(j['end_time']),
      areas = [for (final a in (j['areas'] as List? ?? const [])) _str(a)],
      rateWithout = _double(j['rate_without_materials']),
      rateWith = _double(j['rate_with_materials']),
      minHours = _int(j['min_hours'], 2),
      currency = _str(j['currency_symbol']),
      commission = _double(j['commission_percentage']),
      isOnline = _int(j['is_online']) == 1,
      received = _int((j['stats_30_days'] as Map?)?['received']),
      accepted = _int((j['stats_30_days'] as Map?)?['accepted']),
      missed = _int((j['stats_30_days'] as Map?)?['missed']),
      pending = _int(j['pending_requests']),
      quickServiceOnly = _int(j['quick_service_only']) == 1;

  final bool enrolled;
  final bool suspended;
  final bool isEnabled;
  final int cleaners;
  final int maxCleaners;
  final bool hasMaterials;

  /// 0 = Sunday … 6 = Saturday.
  final List<int> workingDays;
  final String startTime;
  final String endTime;
  final List<String> areas;
  final double rateWithout;
  final double rateWith;
  final int minHours;
  final String currency;
  final double commission;
  final bool isOnline;
  final int received;
  final int accepted;
  final int missed;
  final int pending;

  /// Added by the admin to Ladies Cleaning (provides only this): the home page
  /// shows one "Receive Bookings" card instead of the Instant/Scheduled switches.
  final bool quickServiceOnly;

  /// Receives requests right now (as far as the company's own switches go).
  bool get live => enrolled && !suspended && isEnabled && cleaners > 0;

  String money(final double v) => '$currency ${v.toStringAsFixed(2)}';
}

class QuickServiceJob {
  QuickServiceJob.fromJson(final Map<String, dynamic> j)
    : id = _str(j['id']),
      status = _str(j['status']),
      myStatus = _str(j['my_status']),
      cleaners = _int(j['cleaners']),
      hours = _int(j['hours']),
      withMaterials = _int(j['with_materials']) == 1,
      bookingType = _str(j['booking_type']),
      date = _str(j['date']),
      time = _str(j['time']),
      area = _str(j['area']),
      distanceKm = j['distance_km'] == null ? null : _double(j['distance_km']),
      notes = _str(j['notes']),
      paymentMethod = _str(j['payment_method']),
      earnings = _double(j['earnings']),
      currency = _str(j['currency_symbol']),
      secondsLeft = _int(j['seconds_left']),
      orderId = j['order_id'] == null ? null : _str(j['order_id']);

  final String id;
  final String status;
  final String myStatus;
  final int cleaners;
  final int hours;
  final bool withMaterials;
  final String bookingType;
  final String date;
  final String time;
  final String area;
  final double? distanceKm;
  final String notes;
  final String paymentMethod;
  final double earnings;
  final String currency;
  final int secondsLeft;
  final String? orderId;

  bool get open =>
      status == 'searching' &&
      (myStatus == 'sent' || myStatus == 'seen') &&
      secondsLeft > 0;

  String money(final double v) => '$currency ${v.toStringAsFixed(2)}';
}

/// Result of "Accept": won (order id) or taken by another company.
class QuickServiceAcceptResult {
  QuickServiceAcceptResult({required this.won, required this.message, this.orderId});

  final bool won;
  final String message;
  final String? orderId;
}

class QuickServiceRepository {
  Future<Map<String, dynamic>> _post(
    final String url, [
    final Map<String, dynamic> params = const {},
  ]) => ApiClient.post(url: url, parameter: params, useAuthToken: true);

  Future<QuickServiceSummary> summary() async {
    final r = await _post(ApiUrl.getQuickService);
    return _publish(r);
  }

  Future<QuickServiceSummary> update({
    final bool? isEnabled,
    final int? cleaners,
    final bool? hasMaterials,
    final List<int>? workingDays,
    final String? startTime,
    final String? endTime,
  }) async {
    final r = await _post(ApiUrl.updateQuickService, {
      if (isEnabled != null) 'is_enabled': isEnabled ? '1' : '0',
      if (cleaners != null) 'cleaners': '$cleaners',
      if (hasMaterials != null) 'has_materials': hasMaterials ? '1' : '0',
      if (workingDays != null) 'working_days': jsonEncode(workingDays),
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
    });
    return _publish(r);
  }

  /// Parses a summary reply and, when it is a real one, tells the home page
  /// whether the company is Quick Service only.
  QuickServiceSummary _publish(final Map<String, dynamic> r) {
    final s = QuickServiceSummary.fromJson(Map<String, dynamic>.from(r['data'] as Map? ?? {}));
    if (r['error'] != true) {
      QuickServiceEvents.summary.value = s;
    }
    return s;
  }

  Future<List<QuickServiceJob>> requests() async {
    final r = await _post(ApiUrl.getQuickServiceRequests);
    return [
      for (final j in (r['data'] as List? ?? const []))
        if (j is Map) QuickServiceJob.fromJson(Map<String, dynamic>.from(j)),
    ];
  }

  /// Also tells the server the company has seen it.
  Future<QuickServiceJob> request(final String id) async {
    final r = await _post(ApiUrl.getQuickServiceRequest, {'request_id': id});
    return QuickServiceJob.fromJson(Map<String, dynamic>.from(r['data'] as Map));
  }

  Future<QuickServiceAcceptResult> accept(final String id) async {
    final r = await _post(ApiUrl.acceptQuickServiceRequest, {'request_id': id});
    final Map data = r['data'] as Map? ?? {};
    return QuickServiceAcceptResult(
      won: data['status'] != 'taken' && data['order_id'] != null,
      message: _str(r['message']),
      orderId: data['order_id'] == null ? null : _str(data['order_id']),
    );
  }

  Future<void> decline(final String id) =>
      _post(ApiUrl.declineQuickServiceRequest, {'request_id': id});
}

/// Pushes of the company's Quick Service: a new request bumps [incoming];
/// `quick_service_closed` puts the request id in [closed].
class QuickServiceEvents {
  static final ValueNotifier<int> incoming = ValueNotifier<int>(0);
  static final ValueNotifier<String?> closed = ValueNotifier<String?>(null);

  /// Latest Quick Service summary from the server (null until known). The home
  /// page shows the "Receive Bookings" card from it for Ladies Cleaning companies.
  static final ValueNotifier<QuickServiceSummary?> summary = ValueNotifier<QuickServiceSummary?>(null);

  /// The popup shown now, so a second push for it does not open another.
  static String? showing;
}

const Color qsPink = Color(0xFFE64980);

/// Ladies Cleaning companies may not add or edit other services: shows why and
/// returns true (the caller stops).
bool qsBlocksServices(final BuildContext context) {
  if (QuickServiceEvents.summary.value?.quickServiceOnly != true) return false;
  UiUtils.showMessage(context, qsText(context, 'qsOnlyNoServices'), ToastificationType.warning);
  return true;
}

/// Built-in English/Arabic; the server's language file wins when it has the key.
String qsText(final BuildContext context, final String key) {
  final (String en, String ar) = _texts[key] ?? (key, key);
  final String v = key.translate(context: context);
  final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
  final bool missing = v.isEmpty || v == key;
  if (!missing && (!isAr || RegExp('[\u0600-\u06FF]').hasMatch(v))) return v;
  return isAr ? ar : en;
}

String qsFormat(final BuildContext context, final String key, final Map<String, Object> values) {
  String text = qsText(context, key);
  values.forEach((final k, final v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

const Map<String, (String, String)> _texts = {
  'qsTitle': ('Ladies Cleaning', 'تنظيف بأيدٍ نسائية'),
  'qsSubtitle': ('Quick Service', 'الخدمة السريعة'),
  'qsReceiveBookings': ('Receive Bookings', 'استقبال الحجوزات'),
  'qsOnlyNoServices': (
    'Your company provides Ladies Cleaning only. Other services cannot be added or changed.',
    'شركتك تقدم خدمة التنظيف بأيدٍ نسائية فقط. لا يمكن إضافة خدمات أخرى أو تعديلها.',
  ),
  'qsReceiveBookingsHint': ('Accept new Ladies Cleaning requests', 'قبول طلبات التنظيف الجديدة'),
  'qsTag': ('QUICK SERVICE', 'خدمة سريعة'),
  'qsReceiving': ('Receiving requests', 'تستقبل الطلبات'),
  'qsPaused': ('Paused – no new requests', 'متوقفة – لن تصلك طلبات'),
  'qsSuspended': ('Suspended by admin', 'موقوفة من الإدارة'),
  'qsSuspendedBody': (
    'Quick Service is suspended for your company. Contact support.',
    'الخدمة السريعة موقوفة لشركتك. تواصل مع الدعم.',
  ),
  'qsOffline': (
    'You are offline. Go online to receive requests.',
    'أنت غير متصل. فعّل وضع الاتصال لتستقبل الطلبات.',
  ),
  'qsNoCleaners': (
    'Set at least 1 available cleaner to receive requests.',
    'حدّد عاملة واحدة متاحة على الأقل لتستقبل الطلبات.',
  ),
  'qsAvailableCleaners': ('Available cleaners', 'العاملات المتاحات'),
  'qsOfMax': ('of {max} max', 'من أصل {max}'),
  'qsWorkingDays': ('Working days', 'أيام العمل'),
  'qsWorkingHours': ('Working hours', 'ساعات العمل'),
  'qsFrom': ('From', 'من'),
  'qsTo': ('To', 'إلى'),
  'qsSave': ('Save changes', 'حفظ التغييرات'),
  'qsSaved': ('Saved', 'تم الحفظ'),
  'qsSetByAdmin': ('Set by Khidma', 'تحددها الإدارة'),
  'qsCoverage': ('Coverage areas', 'مناطق التغطية'),
  'qsAllAreas': ('All areas of your country', 'كل مناطق دولتك'),
  'qsMaterials': ('Cleaning materials', 'مواد التنظيف'),
  'qsMaterialsYes': ('You can take jobs with materials', 'يمكنك قبول طلبات مع المواد'),
  'qsMaterialsNo': ('Jobs without materials only', 'طلبات بدون مواد فقط'),
  'qsRates': ('Customer price per cleaner / hour', 'سعر العميل لكل عاملة / ساعة'),
  'qsWithout': ('Without materials', 'بدون مواد'),
  'qsWith': ('With materials', 'مع المواد'),
  'qsCommission': ('Commission {p}% is deducted from your earnings.', 'تُخصم عمولة {p}% من أرباحك.'),
  'qsLast30': ('Last 30 days', 'آخر 30 يوماً'),
  'qsReceived': ('Received', 'المستلمة'),
  'qsAccepted': ('Won', 'المقبولة'),
  'qsMissed': ('Missed', 'الفائتة'),
  'qsOpenRequests': ('Open requests', 'طلبات مفتوحة'),
  'qsNoOpen': ('No open requests right now.', 'لا توجد طلبات مفتوحة الآن.'),
  'qsManage': ('Manage', 'إدارة'),
  'qsPendingBadge': ('{n} new', '{n} جديد'),
  'qsNewRequest': ('New cleaning request', 'طلب تنظيف جديد'),
  'qsFirstWins': ('First company to accept gets the booking', 'أول شركة تقبل تحصل على الحجز'),
  'qsCleaners': ('Cleaners', 'العاملات'),
  'qsHours': ('Hours', 'الساعات'),
  'qsHrs': ('{n} hrs', '{n} ساعات'),
  'qsMaterialsShort': ('Materials', 'المواد'),
  'qsYes': ('Yes', 'نعم'),
  'qsNo': ('No', 'لا'),
  'qsWhen': ('When', 'الموعد'),
  'qsNow': ('Now – as soon as possible', 'الآن – في أقرب وقت'),
  'qsArea': ('Area', 'المنطقة'),
  'qsAway': ('{km} km away', 'على بعد {km} كم'),
  'qsNotes': ('Customer notes', 'ملاحظات العميل'),
  'qsYouEarn': ('You earn', 'أرباحك'),
  'qsPayment': ('Payment', 'الدفع'),
  'qsCash': ('Cash after the service', 'نقداً بعد الخدمة'),
  'qsOnline': ('Paid online', 'دفع إلكتروني'),
  'qsAccept': ('Accept', 'قبول'),
  'qsDecline': ('Decline', 'رفض'),
  'qsWonTitle': ("It's yours!", 'الحجز لك!'),
  'qsWonBody': ('Booking #{id} is confirmed for your company.', 'تم تأكيد الحجز رقم {id} لشركتك.'),
  'qsWaitingPayment': (
    'The customer is paying online now. The booking shows in your list once it is paid.',
    'العميل يدفع إلكترونياً الآن. سيظهر الحجز في قائمتك بعد الدفع.',
  ),
  'qsOpenBooking': ('Open booking', 'فتح الحجز'),
  'qsTakenTitle': ('Already taken', 'الطلب محجوز'),
  'qsTakenBody': ('Another company accepted this request first.', 'قبلت شركة أخرى هذا الطلب أولاً.'),
  'qsClosedTitle': ('Request closed', 'تم إغلاق الطلب'),
  'qsClosedBody': ('This request is no longer available.', 'هذا الطلب لم يعد متاحاً.'),
  'qsClose': ('Close', 'إغلاق'),
  'qsExpiresIn': ('Expires in', 'ينتهي خلال'),
};

const List<(String, String)> qsDayNames = [
  ('Sun', 'أحد'),
  ('Mon', 'إثنين'),
  ('Tue', 'ثلاثاء'),
  ('Wed', 'أربعاء'),
  ('Thu', 'خميس'),
  ('Fri', 'جمعة'),
  ('Sat', 'سبت'),
];

/// Pink "QUICK SERVICE" tag with "2 × 3 hrs · with materials" for booking cards.
class QsBookingStrip extends StatelessWidget {
  const QsBookingStrip({required this.info, super.key});

  final Map<String, dynamic> info;

  @override
  Widget build(final BuildContext context) {
    final bool materials = _int(info['with_materials']) == 1;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: qsPink.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.bolt_rounded, size: 13, color: qsPink),
              const SizedBox(width: 2),
              Text(
                qsText(context, 'qsTag'),
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: qsPink, letterSpacing: 0.4),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '${_int(info['cleaners'])} ${qsText(context, 'qsCleaners')} · ${qsFormat(context, 'qsHrs', {'n': _int(info['hours'])})}${materials ? ' · ${qsText(context, 'qsWith')}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: qsPink),
          ),
        ),
      ],
    );
  }
}
