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
