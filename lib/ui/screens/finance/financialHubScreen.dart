import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.map((e) => Map<String, dynamic>.from(e as Map)).toList() : <Map<String, dynamic>>[];

/// Financial hub: period, Net Earnings, Settlement Balance and links to
/// Transactions, Settlements and Financial Reports.
class FinancialHubScreen extends StatelessWidget {
  const FinancialHubScreen({super.key});

  static Route<FinancialHubScreen> route(RouteSettings routeSettings) {
    return CupertinoPageRoute(
      builder: (_) => BlocProvider<FinanceReportCubit>(
        create: (_) => FinanceReportCubit()..load(),
        child: const FinancialHubScreen(),
      ),
    );
  }

  /// Opens a child screen sharing the hub's report cubit.
  static void open(BuildContext context, Widget screen) {
    final cubit = context.read<FinanceReportCubit>();
    Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => BlocProvider.value(value: cubit, child: screen)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FinanceReportCubit>();
    return Scaffold(
      backgroundColor: context.colorScheme.primaryColor,
      appBar: Fin.appBar(context, 'financial'),
      body: BlocBuilder<FinanceReportCubit, FinanceReportState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () => cubit.load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(15, 4, 15, 30),
              children: [
                FinanceTopBar(period: cubit.period, onChanged: cubit.load, pdf: true),
                _RefreshBar(state: state),
                if (state is FinanceReportLoading)
                  Fin.loading()
                else if (state is FinanceReportFailure)
                  Fin.error(context, state.message, () => cubit.load())
                else if (state is FinanceReportSuccess) ...[
                  _earningsCard(context, state.report),
                  _balanceCard(context, state.report),
                ],
                _links(context),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _earningsCard(BuildContext context, Map<String, dynamic> r) {
    final s = _map(r['summary']);
    const white70 = TextStyle(color: Colors.white70, fontSize: 12);
    const whiteBold = TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(colors: [
          AppColors.splashScreenGradientTopColor,
          AppColors.splashScreenGradientBottomColor,
        ]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(FinanceText.t('netEarnings'),
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(Fin.money(r, s['net_earnings']),
                          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.bar_chart_rounded, color: Colors.white.withValues(alpha: 0.35), size: 44),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(FinanceText.t('totalSales'), style: white70),
                  Text(Fin.money(r, s['total_sales']), style: whiteBold),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(FinanceText.t('totalDeductions'), style: white70),
                  Text(Fin.money(r, s['provider_deductions']), style: whiteBold),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _balanceCard(BuildContext context, Map<String, dynamic> r) {
    final b = _map(r['balance']);
    return Fin.card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(FinanceText.t('settlementBalance'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Fin.pill((b['status'] ?? 'settled').toString()),
            ],
          ),
          const SizedBox(height: 6),
          Fin.label(context, FinanceText.t('dueToYou'), size: 13),
          Fin.amount(Fin.money(r, b['due_to_provider']), color: Fin.green, size: 22),
          const SizedBox(height: 8),
          Fin.label(context, FinanceText.t('dueToKhidma'), size: 13),
          Fin.amount(Fin.money(r, b['due_to_platform']), size: 18),
          const SizedBox(height: 8),
          OutlinedButton(
            style: Fin.outlineButton(context).copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(42))),
            onPressed: () => open(context, const FinanceSettlementsScreen()),
            child: Text(FinanceText.t('settlementDetails')),
          ),
        ],
      ),
    );
  }

  Widget _links(BuildContext context) {
    Widget tile(IconData icon, String title, String hint, Widget screen) => ListTile(
          onTap: () => open(context, screen),
          leading: Icon(icon, color: context.colorScheme.blackColor),
          title: Text(FinanceText.t(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Text(FinanceText.t(hint), style: const TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.chevron_right_rounded),
          dense: true,
          visualDensity: const VisualDensity(vertical: -3),
        );
    final divider = Divider(height: 1, color: context.colorScheme.lightGreyColor.withValues(alpha: 0.15));
    return Fin.card(
      context,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          tile(Icons.receipt_long_outlined, 'transactions', 'transactionsHint', const FinanceTransactionsScreen()),
          divider,
          tile(Icons.account_balance_outlined, 'settlements', 'settlementsHint', const FinanceSettlementsScreen()),
          divider,
          tile(Icons.bar_chart_rounded, 'financialReports', 'financialReportsHint', const FinanceReportScreen()),
        ],
      ),
    );
  }
}

/// Thin bar while a saved copy is on screen and fresh data loads.
class _RefreshBar extends StatelessWidget {
  const _RefreshBar({required this.state});
  final FinanceReportState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return SizedBox(
      height: 12,
      child: s is FinanceReportSuccess && s.refreshing
          ? const Center(child: LinearProgressIndicator(minHeight: 2))
          : null,
    );
  }
}

/// Every booking payment in the period, filterable by online / cash, paged.
class FinanceTransactionsScreen extends StatefulWidget {
  const FinanceTransactionsScreen({super.key});

  @override
  State<FinanceTransactionsScreen> createState() => _FinanceTransactionsScreenState();
}

class _FinanceTransactionsScreenState extends State<FinanceTransactionsScreen> {
  static const int _page = 20;
  String _type = 'all';
  late FinancePeriod _period;
  Map<String, dynamic>? _data;
  final List<Map<String, dynamic>> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _period = context.read<FinanceReportCubit>().period;
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final cached = more ? null : FinanceRepository().cachedTransactions(_period, paymentType: _type, limit: _page);
    setState(() {
      if (more) {
        _loadingMore = true;
      } else if (cached != null) {
        // Show the saved first page at once; the fresh one replaces it below.
        _data = cached;
        _items
          ..clear()
          ..addAll(_list(cached['transactions']));
        _total = Fin.d(cached['total']).toInt();
        _loading = false;
        _error = null;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final res = await FinanceRepository().transactions(
        _period,
        paymentType: _type,
        limit: _page,
        offset: more ? _items.length : 0,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        if (!more) _items.clear();
        _items.addAll(_list(res['transactions']));
        _total = Fin.d(res['total']).toInt();
      });
    } catch (e) {
      if (mounted && (more || cached == null)) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colorScheme.primaryColor,
      appBar: Fin.appBar(context, 'transactions'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(15, 4, 15, 30),
        children: [
          FinanceTopBar(
            period: _period,
            onChanged: (p) {
              _period = p;
              _load();
            },
          ),
          const SizedBox(height: 8),
          if (_data != null)
            Row(
              children: [
                Expanded(child: _totalTile(context, Icons.credit_card, 'online', _data!['online_total'])),
                const SizedBox(width: 10),
                Expanded(child: _totalTile(context, Icons.payments_outlined, 'cash', _data!['cash_total'])),
              ],
            ),
          FinanceSegments(
            keys: const ['all', 'online', 'cash'],
            selected: _type,
            onChanged: (v) {
              _type = v;
              _load();
            },
          ),
          const SizedBox(height: 8),
          if (_loading)
            Fin.loading()
          else if (_error != null)
            Fin.error(context, _error!, _load)
          else if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Center(child: Text(FinanceText.t('noTransactions'))),
            )
          else ...[
            Fin.card(
              context,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (int i = 0; i < _items.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: context.colorScheme.lightGreyColor.withValues(alpha: 0.15)),
                    _TransactionRow(report: _data, order: _items[i]),
                  ],
                ],
              ),
            ),
            if (_items.length < _total)
              Center(
                child: _loadingMore
                    ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
                    : TextButton(onPressed: () => _load(more: true), child: Text(FinanceText.t('loadMore'))),
              ),
          ],
        ],
      ),
    );
  }

  Widget _totalTile(BuildContext context, IconData icon, String key, dynamic amount) {
    return Fin.card(
      context,
      color: Fin.greenBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Fin.green),
          const SizedBox(height: 6),
          Text(FinanceText.t(key), style: const TextStyle(fontSize: 13, color: Colors.black87)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Fin.amount(Fin.money(_data, amount), color: Fin.green, size: 17),
          ),
        ],
      ),
    );
  }
}

/// "KP-1201 / Online / Completed ..... AED 1,330.00 >" — tap for the breakdown.
class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.report, required this.order});

  final Map<String, dynamic>? report;
  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final cash = o['payment_type'] == 'cash';
    final completed = o['status'] == 'completed';
    return InkWell(
      onTap: () => _details(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(cash ? Icons.payments_outlined : Icons.credit_card,
                        size: 15, color: context.colorScheme.lightGreyColor),
                    const SizedBox(width: 5),
                    Fin.label(context, FinanceText.t(cash ? 'cash' : 'online'), size: 13),
                  ]),
                  const SizedBox(height: 4),
                  Fin.pill((o['status'] ?? '').toString(), icon: true),
                ],
              ),
            ),
            Text(Fin.money(report, o['customer_paid']),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: completed ? Fin.green : context.colorScheme.lightGreyColor,
                )),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }

  void _details(BuildContext context) {
    final o = order;
    final completed = o['status'] == 'completed';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colorScheme.secondaryColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Fin.row(sheet, '${o['code']}  •  ${o['date']}', Fin.pill((o['status'] ?? '').toString()), bold: true),
              Fin.row(sheet, FinanceText.t('payment'),
                  Fin.value(sheet, FinanceText.t(o['payment_type'] == 'cash' ? 'cash' : 'online'))),
              Fin.row(sheet, FinanceText.t('customerPaid'), Fin.value(sheet, Fin.money(report, o['customer_paid']))),
              if (completed) ...[
                Fin.row(sheet, FinanceText.t('commission'),
                    Fin.value(sheet, Fin.money(report, -Fin.d(o['commission'])), color: Fin.red)),
                if (Fin.d(o['payment_fee']) > 0)
                  Fin.row(sheet, FinanceText.t('payment_fees'),
                      Fin.value(sheet, Fin.money(report, -Fin.d(o['payment_fee'])), color: Fin.red)),
                Fin.row(sheet, FinanceText.t('youEarn'),
                    Fin.value(sheet, Fin.money(report, o['provider_earnings']), bold: true, color: Fin.green)),
                Fin.row(sheet, FinanceText.t('settlement'), Fin.pill((o['settle_status'] ?? 'unsettled').toString())),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Due to you / due to Khidma, net settlement, details / history / requests
/// and the Request Payout button.
class FinanceSettlementsScreen extends StatefulWidget {
  const FinanceSettlementsScreen({super.key});

  @override
  State<FinanceSettlementsScreen> createState() => _FinanceSettlementsScreenState();
}

class _FinanceSettlementsScreenState extends State<FinanceSettlementsScreen> {
  String _tab = 'details';

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FinanceReportCubit>();
    return Scaffold(
      backgroundColor: context.colorScheme.primaryColor,
      appBar: Fin.appBar(context, 'settlements'),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 6, 15, 10),
          child: ElevatedButton.icon(
            style: Fin.primaryButton(context),
            icon: const Icon(Icons.download_rounded),
            label: Text(FinanceText.t('requestPayout')),
            onPressed: () => Navigator.of(context).pushNamed(Routes.withdrawalRequests).then((_) => cubit.load()),
          ),
        ),
      ),
      body: BlocBuilder<FinanceReportCubit, FinanceReportState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () => cubit.load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(15, 4, 15, 20),
              children: [
                FinanceTopBar(period: cubit.period, onChanged: cubit.load),
                _RefreshBar(state: state),
                if (state is FinanceReportFailure)
                  Fin.error(context, state.message, () => cubit.load())
                else if (state is! FinanceReportSuccess)
                  Fin.loading()
                else
                  ..._body(context, state.report),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> r) {
    final b = _map(r['balance']);
    final s = _map(r['summary']);
    Widget tile(String key, dynamic v, Color? c) => Fin.card(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Fin.label(context, FinanceText.t(key), size: 13),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Fin.amount(Fin.money(r, v), color: c, size: 18)),
            ],
          ),
        );
    return [
      Row(children: [
        Expanded(child: tile('dueToYou', b['due_to_provider'], Fin.green)),
        const SizedBox(width: 10),
        Expanded(child: tile('dueToKhidma', b['due_to_platform'], null)),
      ]),
      Fin.card(
        context,
        color: Fin.greenBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(FinanceText.t('netSettlement'),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.black87)),
              ),
              Fin.pill((b['status'] ?? 'settled').toString()),
            ]),
            const SizedBox(height: 4),
            Fin.amount(Fin.money(r, s['net_settlement']), color: Fin.green, size: 24),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(FinanceText.t('confirmedSettled'), style: const TextStyle(fontSize: 12, color: Colors.black87)),
                  Text(Fin.money(r, b['confirmed_settled']),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black87)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(FinanceText.t('remaining_balance'), style: const TextStyle(fontSize: 12, color: Colors.black87)),
                Text(Fin.money(r, b['remaining']), style: const TextStyle(fontWeight: FontWeight.w800, color: Fin.green)),
              ]),
            ]),
          ],
        ),
      ),
      FinanceSegments(
        keys: const ['details', 'history', 'requests'],
        selected: _tab,
        onChanged: (v) => setState(() => _tab = v),
      ),
      const SizedBox(height: 8),
      if (_tab == 'details') _details(context, r),
      if (_tab == 'history') _history(context, r),
      if (_tab == 'requests') _requests(context, r),
    ];
  }

  Widget _details(BuildContext context, Map<String, dynamic> r) {
    final lines = _list(r['settlement_lines'])
        .where((l) => l['total'] != true && l['info'] != true)
        .where((l) => !['previous_balance', 'confirmed_transfers'].contains(l['key']))
        .toList();
    return Fin.card(
      context,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: lines.map((l) {
          final v = Fin.d(l['amount']);
          final first = l['key'] == 'online_payments_received';
          return Fin.row(
            context,
            FinanceText.t(l['key'].toString()),
            Fin.value(context, Fin.money(r, v, signed: !first),
                color: first ? null : (v < 0 ? Fin.red : Fin.green), bold: !first),
          );
        }).toList(),
      ),
    );
  }

  Widget _history(BuildContext context, Map<String, dynamic> r) {
    final items = _list(r['history']);
    if (items.isEmpty) return _empty(context, 'noHistory');
    return Fin.card(
      context,
      padding: EdgeInsets.zero,
      child: Column(
        children: items
            .map((h) => ListTile(
                  title: Text('${h['code']}  •  ${h['date']}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text(
                    [FinanceText.t(h['direction'].toString()), h['method'], h['reference']]
                        .where((e) => e != null && e.toString().isNotEmpty)
                        .join('  •  '),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(Fin.money(r, h['amount']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Fin.pill(h['status'].toString()),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _requests(BuildContext context, Map<String, dynamic> r) {
    final items = _list(r['requests']);
    if (items.isEmpty) return _empty(context, 'noRequests');
    return Fin.card(
      context,
      padding: EdgeInsets.zero,
      child: Column(
        children: items
            .map((q) => ListTile(
                  title: Text('${q['code']}  •  ${q['date']}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: (q['remarks'] ?? '').toString().isEmpty
                      ? null
                      : Text(q['remarks'].toString(), style: const TextStyle(fontSize: 12)),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(Fin.money(r, q['amount']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Fin.pill(q['status'].toString()),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _empty(BuildContext context, String key) =>
      Fin.card(context, child: Center(child: Fin.label(context, FinanceText.t(key), size: 13)));
}

/// Financial Summary: earnings hero card, payment summary, settlement summary
/// and a Download Detailed PDF button (layout from the client mockup).
class FinanceReportScreen extends StatelessWidget {
  const FinanceReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FinanceReportCubit>();
    return Scaffold(
      backgroundColor: context.colorScheme.primaryColor,
      appBar: AppBar(
        backgroundColor: context.colorScheme.primaryColor,
        foregroundColor: context.colorScheme.blackColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 44,
      ),
      body: BlocBuilder<FinanceReportCubit, FinanceReportState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () => cubit.load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 30),
              children: [
                Text(FinanceText.t('financialSummary'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: context.colorScheme.blackColor)),
                const SizedBox(height: 2),
                Text(FinanceText.t('financialSummarySub'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: context.colorScheme.lightGreyColor)),
                const SizedBox(height: 10),
                FinanceTopBar(period: cubit.period, onChanged: cubit.load),
                _RefreshBar(state: state),
                if (state is FinanceReportFailure)
                  Fin.error(context, state.message, () => cubit.load())
                else if (state is! FinanceReportSuccess)
                  Fin.loading()
                else ...[
                  const SizedBox(height: 4),
                  _hero(context, state.report),
                  _paymentSummary(context, state.report),
                  _settlementSummary(context, state.report),
                ],
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: BlocBuilder<FinanceReportCubit, FinanceReportState>(
        builder: (context, state) {
          if (state is! FinanceReportSuccess) return const SizedBox.shrink();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 6, 15, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _exportButton(context, 'downloadDetailedPdf', () => Fin.export(context, cubit.period, 'pdf')),
                  const SizedBox(height: 8),
                  _exportButton(context, 'exportCsv', () => Fin.export(context, cubit.period, 'csv'), outlined: true),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Big rounded export button with the boxed down-arrow icon (PDF and CSV).
  Widget _exportButton(BuildContext context, String labelKey, VoidCallback onPressed, {bool outlined = false}) {
    final Color fg = outlined ? context.colorScheme.accentColor : Colors.white;
    final shape = WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)));
    const size = WidgetStatePropertyAll(Size.fromHeight(52));
    final icon = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(color: fg, width: 1.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(Icons.arrow_downward_rounded, size: 16, color: fg),
    );
    final label = Text(FinanceText.t(labelKey));
    if (outlined) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: fg, width: 1.5),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ).copyWith(minimumSize: size, shape: shape),
        icon: icon,
        label: label,
        onPressed: onPressed,
      );
    }
    return ElevatedButton.icon(
      style: Fin.primaryButton(context).copyWith(minimumSize: size, shape: shape),
      icon: icon,
      label: label,
      onPressed: onPressed,
    );
  }

  /// Amount of one entry of the server's settlement_lines list.
  static dynamic _lineAmount(Map<String, dynamic> r, String key) {
    for (final l in _list(r['settlement_lines'])) {
      if (l['key'] == key) return l['amount'];
    }
    return 0;
  }

  Widget _hero(BuildContext context, Map<String, dynamic> r) {
    final s = _map(r['summary']);
    Widget iconCircle(IconData icon, double size, double pad) => Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: size),
        );
    Widget stat(IconData icon, String key, dynamic v) => Expanded(
          child: Row(
            children: [
              iconCircle(icon, 18, 7),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(FinanceText.t(key), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(Fin.money(r, v),
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: [
          AppColors.splashScreenGradientTopColor,
          AppColors.splashScreenGradientBottomColor,
        ]),
      ),
      child: Column(
        children: [
          Row(
            children: [
              iconCircle(Icons.savings_outlined, 30, 10),
              const SizedBox(width: 14),
              Container(width: 1, height: 44, color: Colors.white30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(FinanceText.t('netEarnings'),
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(Fin.money(r, s['net_earnings']),
                          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: Colors.white24),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                stat(Icons.layers_outlined, 'totalSales', s['total_sales']),
                const VerticalDivider(color: Colors.white30, width: 20),
                stat(Icons.percent_rounded, 'totalDeductions', s['provider_deductions']),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardTitle(BuildContext context, IconData icon, String key, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(icon, size: 26, color: context.colorScheme.accentColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(FinanceText.t(key),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.colorScheme.blackColor)),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _paymentSummary(BuildContext context, Map<String, dynamic> r) {
    final s = _map(r['summary']);
    final b = _map(r['balance']);
    final divider = Divider(height: 1, color: context.colorScheme.lightGreyColor.withValues(alpha: 0.2));
    Widget line(IconData icon, String key, dynamic v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 20, color: context.colorScheme.accentColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(FinanceText.t(key),
                    style: TextStyle(fontSize: 14, color: context.colorScheme.blackColor)),
              ),
              Text(Fin.money(r, v),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.colorScheme.blackColor)),
            ],
          ),
        );
    return Fin.card(
      context,
      bottom: 10,
      child: Column(
        children: [
          _cardTitle(context, Icons.account_balance_wallet_outlined, 'paymentSummary'),
          divider,
          line(Icons.payments_outlined, 'cashCollected', s['cash_payments']),
          line(Icons.credit_card_outlined, 'onlinePayments', _lineAmount(r, 'online_payments_received')),
          line(Icons.history_rounded, 'previousBalance', _lineAmount(r, 'previous_balance')),
          line(Icons.check_circle_outline_rounded, 'confirmedSettlements', b['confirmed_settled']),
        ],
      ),
    );
  }

  Widget _settlementSummary(BuildContext context, Map<String, dynamic> r) {
    final b = _map(r['balance']);
    const orange = Color(0xffEA580C);
    const orangeBg = Color(0xffFFF1E6);
    Widget due(IconData icon, String key, dynamic v, Color color, Color bg) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(FinanceText.t(key),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87)),
              ),
              Text(Fin.money(r, v), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
        );
    return Fin.card(
      context,
      bottom: 10,
      child: Column(
        children: [
          _cardTitle(context, Icons.handshake_outlined, 'settlementSummary',
              trailing: Fin.pill((b['status'] ?? 'settled').toString())),
          due(Icons.arrow_downward_rounded, 'dueToYou', b['due_to_provider'], Fin.green, Fin.greenBg),
          due(Icons.arrow_upward_rounded, 'dueToKhidma', b['due_to_platform'], orange, orangeBg),
        ],
      ),
    );
  }
}
