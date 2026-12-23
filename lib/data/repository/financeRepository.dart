import 'package:intl/intl.dart';

import '../../app/generalImports.dart';

/// Reporting window sent to the finance API: today, week, month or custom.
class FinancePeriod {
  const FinancePeriod(this.key, {this.from, this.to});

  final String key;
  final DateTime? from;
  final DateTime? to;

  static const FinancePeriod today = FinancePeriod('today');
  static const FinancePeriod week = FinancePeriod('week');
  static const FinancePeriod month = FinancePeriod('month');

  Map<String, dynamic> toParams() {
    final f = DateFormat('yyyy-MM-dd');
    return {
      'period': key,
      if (key == 'custom' && from != null) 'from': f.format(from!),
      if (key == 'custom' && to != null) 'to': f.format(to!),
    };
  }
}

class FinanceRepository {
  static String get _base => baseUrl;
  static String get reportUrl => '${_base}get_financial_report';
  static String get transactionsUrl => '${_base}get_financial_transactions';
  static String get statementUrl => '${_base}download_financial_statement';

  /// Last report saved for [period], or null when nothing is cached.
  Map<String, dynamic>? cachedReport(FinancePeriod period) {
    final res = ApiCache.read(reportUrl, period.toParams());
    return res == null || res['error'] == true || res['data'] is! Map
        ? null
        : Map<String, dynamic>.from(res['data'] as Map);
  }

  Future<Map<String, dynamic>> report(FinancePeriod period) async {
    final res = await ApiClient.post(
      url: reportUrl,
      parameter: period.toParams(),
      useAuthToken: true,
      cache: true,
    );
    if (res['error'] == true) {
      throw ApiException((res['message'] ?? 'somethingWentWrongTitle').toString());
    }
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  Map<String, dynamic> _txParams(FinancePeriod period, String paymentType, int limit, int offset) => {
        ...period.toParams(),
        'payment_type': paymentType,
        'limit': limit,
        'offset': offset,
      };

  /// Last saved first page of transactions, or null when nothing is cached.
  Map<String, dynamic>? cachedTransactions(FinancePeriod period, {required String paymentType, int limit = 20}) {
    final res = ApiCache.read(transactionsUrl, _txParams(period, paymentType, limit, 0));
    if (res == null || res['error'] == true || res['data'] is! Map) return null;
    return {...Map<String, dynamic>.from(res['data'] as Map), 'total': res['total'] ?? 0};
  }

  Future<Map<String, dynamic>> transactions(
    FinancePeriod period, {
    required String paymentType,
    int limit = 20,
    int offset = 0,
  }) async {
    final res = await ApiClient.post(
      url: transactionsUrl,
      parameter: _txParams(period, paymentType, limit, offset),
      useAuthToken: true,
      // Only the first page is kept; later pages are loaded on demand.
      cache: offset == 0,
    );
    if (res['error'] == true) {
      throw ApiException((res['message'] ?? 'somethingWentWrongTitle').toString());
    }
    return {
      ...Map<String, dynamic>.from(res['data'] as Map),
      'total': res['total'] ?? 0,
    };
  }

  /// Downloads the statement and returns the saved file.
  Future<File> statement(FinancePeriod period, String format) async {
    final bytes = await ApiClient.downloadAPI(
      url: statementUrl,
      parameter: {
        ...period.toParams(),
        'format': format,
        'language': FinanceText.languageCode,
      },
      useAuthToken: true,
    );
    // An error comes back as JSON instead of the file.
    if (bytes.isNotEmpty && bytes.first == 0x7B && format != 'csv') {
      throw ApiException('somethingWentWrongTitle');
    }
    final dir = (await getApplicationDocumentsDirectory()).path;
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('$dir/Khidma_Plus_Statement_$stamp.$format');
    await file.writeAsBytes(bytes);
    return file;
  }
}

abstract class FinanceReportState {}

class FinanceReportLoading extends FinanceReportState {}

class FinanceReportFailure extends FinanceReportState {
  FinanceReportFailure(this.message);
  final String message;
}

class FinanceReportSuccess extends FinanceReportState {
  FinanceReportSuccess(this.report, {this.refreshing = false});
  final Map<String, dynamic> report;

  /// True while a saved copy is shown and the fresh one is being fetched.
  final bool refreshing;
}

/// Holds the selected period and the report for it; shared by the finance
/// hub and the screens opened from it.
class FinanceReportCubit extends Cubit<FinanceReportState> {
  FinanceReportCubit() : super(FinanceReportLoading());

  final FinanceRepository repository = FinanceRepository();
  FinancePeriod period = FinancePeriod.month;

  /// Shows the saved copy for the period at once (if any), then refreshes it.
  /// If the refresh fails, the saved copy stays on screen.
  Future<void> load([FinancePeriod? newPeriod]) async {
    if (newPeriod != null) period = newPeriod;
    final requested = period;
    final cached = repository.cachedReport(requested);
    emit(cached != null ? FinanceReportSuccess(cached, refreshing: true) : FinanceReportLoading());
    try {
      final fresh = await repository.report(requested);
      if (!isClosed && identical(requested, period)) emit(FinanceReportSuccess(fresh));
    } catch (e) {
      if (isClosed || !identical(requested, period)) return;
      emit(cached != null ? FinanceReportSuccess(cached) : FinanceReportFailure(e.toString()));
    }
  }
}
