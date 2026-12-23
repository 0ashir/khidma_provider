import '../app/generalImports.dart';

String _label(BuildContext context, String key, String en, String ar) {
  final String v = key.translate(context: context);
  final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
  final bool missing = v.isEmpty || v == key;
  if (!missing && (!isAr || RegExp('[\u0600-\u06FF]').hasMatch(v))) {
    return v;
  }
  return isAr ? ar : en;
}

/// "Online Payment" label shown for card gateways (Stripe). Uses the
/// server's `onlinePayment` translation, falling back to built-in text.
String onlinePaymentLabel(BuildContext context) => _label(context,
    'onlinePayment', 'Online Payment', 'دفع أونلاين');

/// "Cash Payment" label for cash (cod) payments.
String cashPaymentLabel(BuildContext context) => _label(context,
    'cashPayment', 'Cash Payment', 'الدفع نقداً');

/// Label for a raw payment method code; null when it's neither cash nor card.
String? paymentMethodLabel(BuildContext context, String? method) {
  switch ((method ?? '').trim().toLowerCase()) {
    case 'cod':
    case 'cash':
      return cashPaymentLabel(context);
    case 'stripe':
    case 'paymentonline':
      return onlinePaymentLabel(context);
  }
  return null;
}

extension PaymentTypeLabel on String {
  /// Translates a payment type key, with cash / online shown as
  /// "Cash Payment" / "Online Payment".
  String paymentLabel(BuildContext context) =>
      paymentMethodLabel(context, this) ?? translate(context: context);
}

/// Texts of the service add-ons. The server's translation wins when it exists.
String addonText(BuildContext context, String key) {
  final (String en, String ar) = _addonTexts[key]!;
  return _label(context, key, en, ar);
}

const Map<String, (String, String)> _addonTexts = {
  'linkedAddons': ('Linked Add-ons', 'الإضافات المرتبطة'),
  'noAddonsYet': (
    'No add-ons for this service yet.',
    'لا توجد إضافات لهذه الخدمة بعد.',
  ),
  'createAddon': ('Create your own add-on', 'أنشئ إضافتك الخاصة'),
  'editAddon': ('Edit', 'تعديل'),
  'deleteAddon': ('Delete', 'حذف'),
  'deleteAddonNote': (
    'Customers can no longer choose it. Past bookings keep it.',
    'لن يتمكن العملاء من اختيارها بعد الآن. تبقى في الحجوزات السابقة.',
  ),
  'addonName': ('Add-on name', 'اسم الإضافة'),
  'addonPrice': ('Price', 'السعر'),
  'addonPriceForService': ('Your price for this service', 'سعرك لهذه الخدمة'),
  'addonDefaultPrice': ('Default price', 'السعر الافتراضي'),
  'useDefaultPrice': ('Use default price', 'استخدم السعر الافتراضي'),
  'extraMinutesLbl': ('Extra minutes', 'دقائق إضافية'),
  'addonExtraMinutes': ('min', 'دقيقة'),
  'waitingApproval': ('Waiting for approval', 'بانتظار الموافقة'),
  'enterAddonName': ('Enter a name', 'أدخل اسماً'),
  'enterValidPrice': ('Enter a valid price', 'أدخل سعراً صحيحاً'),
  'enterValidMinutes': ('Enter 0 to 1440 minutes', 'أدخل من 0 إلى 1440 دقيقة'),
  'vehiclesAndServices': ('Vehicles & Services', 'المركبات والخدمات'),
  'addonServices': ('Add-on Services', 'الخدمات الإضافية'),
  'noAddonServices': ('No Add-on Services', 'لا توجد خدمات إضافية'),
  'servicesTotal': ('Services Total', 'إجمالي الخدمات'),
  'addonsTotal': ('Add-ons Total', 'إجمالي الإضافات'),
  'addonSubTotal': ('Subtotal', 'المجموع الفرعي'),
};
