import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/generalImports.dart';

/// Shared look of the finance screens (matches the client mockup).
class Fin {
  static const Color green = Color(0xff16A34A);
  static const Color red = Color(0xffDC2626);
  static const Color amber = Color(0xffB45309);
  static const Color amberBg = Color(0xffFEF3C7);
  static const Color greenBg = Color(0xffEAF7EE);

  static double d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  /// "AED 3,298.93" — always two decimals, like the wallet and the mockup.
  static String money(Map<String, dynamic>? report, dynamic value, {bool signed = false}) {
    final cur = (report?['currency'] as Map?) ?? const {};
    final code = (cur['code'] ?? cur['symbol'] ?? '').toString();
    final n = d(value);
    final text = NumberFormat('#,##0.00').format(n.abs());
    final sign = n < 0 ? '-' : (signed && n > 0 ? '+' : '');
    return '$sign$code $text'.trim();
  }

  static Color statusColor(String status) {
    switch (status) {
      case 'settled':
      case 'completed':
      case 'to_provider':
        return green;
      case 'processing':
      case 'partially_settled':
      case 'unsettled':
        return amber;
      default:
        return red;
    }
  }

  /// Account status shown as the mockup's "Pending" pill.
  static String statusKey(String status) =>
      (status == 'unsettled' || status == 'partially_settled') ? 'pending' : status;

  static Widget pill(String status, {bool icon = false}) {
    final key = statusKey(status);
    final c = statusColor(status);
    final bg = c == green ? greenBg : (c == amber ? amberBg : red.withValues(alpha: 0.1));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon) ...[
            Icon(c == green ? Icons.check_circle : Icons.schedule, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Text(
            FinanceText.t('status_$key'),
            style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// White rounded card. A Material, so ListTile ink inside stays visible.
  static Widget card(BuildContext context,
      {required Widget child, EdgeInsets? padding, Color? color, double bottom = 8}) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Material(
        color: color ?? context.colorScheme.secondaryColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: context.colorScheme.lightGreyColor.withValues(alpha: 0.15)),
        ),
        child: SizedBox(
          width: double.infinity,
          child: Padding(padding: padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: child),
        ),
      ),
    );
  }

  static Widget label(BuildContext context, String text, {double size = 12}) =>
      Text(text, style: TextStyle(fontSize: size, color: context.colorScheme.lightGreyColor));

  static Widget amount(String text, {Color? color, double size = 18}) =>
      Text(text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color));

  /// One "label ..... value" row. [highlight] gives the tinted total row.
  static Widget row(BuildContext context, String label, Widget value,
      {bool bold = false, Color? highlight}) {
    return Container(
      color: highlight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: context.colorScheme.blackColor,
                )),
          ),
          value,
        ],
      ),
    );
  }

  static Widget value(BuildContext context, String text, {bool bold = false, Color? color}) => Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          color: color ?? context.colorScheme.blackColor,
        ),
      );

  static Widget error(BuildContext context, String message, VoidCallback onRetry) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomText(message.translate(context: context), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton(onPressed: onRetry, child: Text(FinanceText.t('retry'))),
            ],
          ),
        ),
      );

  static Widget loading() =>
      const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));

  /// Big bold page title under a back arrow, like the mockup.
  static PreferredSizeWidget appBar(BuildContext context, String key) => AppBar(
        backgroundColor: context.colorScheme.primaryColor,
        foregroundColor: context.colorScheme.blackColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 92,
        titleSpacing: 0,
        automaticallyImplyLeading: false,
        title: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
                visualDensity: VisualDensity.compact,
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Text(FinanceText.t(key),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );

  static ButtonStyle primaryButton(BuildContext context) => ElevatedButton.styleFrom(
        backgroundColor: context.colorScheme.accentColor,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      );

  static ButtonStyle outlineButton(BuildContext context) => OutlinedButton.styleFrom(
        foregroundColor: context.colorScheme.accentColor,
        backgroundColor: context.colorScheme.accentColor.withValues(alpha: 0.06),
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: context.colorScheme.accentColor.withValues(alpha: 0.4)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      );

  /// Downloads the statement in [format] and opens it.
  static Future<void> export(BuildContext context, FinancePeriod period, String format) async {
    UiUtils.showMessage(context, FinanceText.t('downloading'), ToastificationType.info);
    try {
      final file = await FinanceRepository().statement(period, format);
      await OpenFile.open(file.path);
    } catch (_) {
      if (context.mounted) {
        UiUtils.showMessage(context, FinanceText.t('downloadFailed'), ToastificationType.error);
      }
    }
  }

  /// Square PDF button shown next to the period selector.
  static Widget pdfButton(BuildContext context, FinancePeriod period) => Material(
        color: context.colorScheme.secondaryColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: context.colorScheme.lightGreyColor.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => export(context, period, 'pdf'),
          child: const SizedBox(
            width: 46,
            height: 46,
            child: Icon(Icons.picture_as_pdf_outlined, color: red),
          ),
        ),
      );
}

/// "📅 December 2026 ⌄" selector. Opens a sheet with Today, This week,
/// the last 12 months and a custom range.
class FinancePeriodPicker extends StatelessWidget {
  const FinancePeriodPicker({super.key, required this.period, required this.onChanged});

  final FinancePeriod period;
  final ValueChanged<FinancePeriod> onChanged;

  static String labelOf(FinancePeriod p) {
    final loc = FinanceText.languageCode;
    final now = DateTime.now();
    switch (p.key) {
      case 'today':
        return FinanceText.t('today');
      case 'week':
        return FinanceText.t('week');
      case 'month':
        return DateFormat('MMMM yyyy', loc).format(now);
    }
    final f = p.from, t = p.to;
    if (f == null || t == null) return FinanceText.t('custom');
    final lastDay = DateTime(f.year, f.month + 1, 0);
    final isWholeMonth = f.day == 1 &&
        t.year == f.year &&
        t.month == f.month &&
        (t.day == lastDay.day || (t.year == now.year && t.month == now.month));
    if (isWholeMonth) return DateFormat('MMMM yyyy', loc).format(f);
    final d = DateFormat('d MMM yyyy', loc);
    return '${d.format(f)} - ${d.format(t)}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colorScheme.secondaryColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: context.colorScheme.lightGreyColor.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _open(context),
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 18, color: context.colorScheme.blackColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(labelOf(period),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: context.colorScheme.blackColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final now = DateTime.now();
    final options = <FinancePeriod>[
      FinancePeriod.today,
      FinancePeriod.week,
      FinancePeriod.month,
      for (int i = 1; i < 12; i++)
        FinancePeriod(
          'custom',
          from: DateTime(now.year, now.month - i, 1),
          to: DateTime(now.year, now.month - i + 1, 0),
        ),
    ];
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: context.colorScheme.secondaryColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              const SizedBox(height: 8),
              for (final o in options)
                ListTile(
                  title: Text(labelOf(o)),
                  trailing: labelOf(o) == labelOf(period)
                      ? Icon(Icons.check, color: sheet.colorScheme.accentColor)
                      : null,
                  onTap: () => Navigator.pop(sheet, o),
                ),
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: Text(FinanceText.t('customRange')),
                onTap: () => Navigator.pop(sheet, 'range'),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked is FinancePeriod) {
      onChanged(picked);
    } else if (picked == 'range' && context.mounted) {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        initialDateRange: period.from != null && period.to != null
            ? DateTimeRange(start: period.from!, end: period.to!)
            : DateTimeRange(start: now.subtract(const Duration(days: 30)), end: now),
      );
      if (range != null) onChanged(FinancePeriod('custom', from: range.start, to: range.end));
    }
  }
}

/// Selector + PDF button row used at the top of the finance screens.
class FinanceTopBar extends StatelessWidget {
  const FinanceTopBar({super.key, required this.period, required this.onChanged, this.pdf = false});

  final FinancePeriod period;
  final ValueChanged<FinancePeriod> onChanged;
  final bool pdf;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: FinancePeriodPicker(period: period, onChanged: onChanged)),
        if (pdf) ...[const SizedBox(width: 10), Fin.pdfButton(context, period)],
      ],
    );
  }
}

/// Pill-shaped segmented tabs (All / Online / Cash, Details / History / Requests).
class FinanceSegments extends StatelessWidget {
  const FinanceSegments({super.key, required this.keys, required this.selected, required this.onChanged});

  final List<String> keys;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.colorScheme.accentColor;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.colorScheme.lightGreyColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final k in keys)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: k == selected ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    FinanceText.t(k),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: k == selected ? Colors.white : context.colorScheme.blackColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
