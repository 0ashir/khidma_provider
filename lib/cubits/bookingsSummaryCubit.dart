import '../app/generalImports.dart';

class BookingsSummaryState {
  const BookingsSummaryState({this.summary, this.isLoading = false});

  /// Last loaded summary; kept while reloading so the cards don't flash.
  final BookingsSummary? summary;
  final bool isLoading;
}

/// Tab counts and summary cards of the bookings overview. The loader decides
/// which endpoint is called (provider or technician).
class BookingsSummaryCubit extends Cubit<BookingsSummaryState> {
  BookingsSummaryCubit(this._loader, {this.cachedLoader})
    : super(const BookingsSummaryState());

  final Future<BookingsSummary> Function(BookingListQuery query) _loader;

  /// Saved summary for a query; throws when nothing is saved.
  final Future<BookingsSummary> Function(BookingListQuery query)?
  cachedLoader;
  int _request = 0;
  BookingListQuery? _lastQuery;

  Future<void> load(BookingListQuery query) async {
    final int request = ++_request;
    final bool sameQuery = _lastQuery != null && _sameQuery(_lastQuery!, query);
    _lastQuery = query;
    BookingsSummary? shown = sameQuery ? state.summary : null;
    if (!sameQuery && cachedLoader != null) {
      try {
        shown = await cachedLoader!(query);
        if (request != _request || isClosed) return;
      } catch (_) {}
    }
    // No saved numbers for another day / driver: show the loading cards
    // rather than the previous filter's numbers.
    emit(BookingsSummaryState(summary: shown, isLoading: true));
    try {
      final BookingsSummary summary = await _loader(query);
      if (request != _request || isClosed) return;
      emit(BookingsSummaryState(summary: summary));
    } catch (_) {
      if (request != _request || isClosed) return;
      emit(BookingsSummaryState(summary: state.summary));
    }
  }

  static bool _sameQuery(BookingListQuery a, BookingListQuery b) =>
      a.handymanId == b.handymanId &&
      a.dateParams['date_from'] == b.dateParams['date_from'] &&
      a.dateParams['date_to'] == b.dateParams['date_to'];
}
