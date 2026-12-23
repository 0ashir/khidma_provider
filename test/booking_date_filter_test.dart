import 'package:edemand_partner/data/model/bookingOverviewModels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('All is the default and sends no dates', () {
    const query = BookingListQuery();
    expect(query.dateFilter, BookingDateFilter.all);
    expect(query.toSummaryParams(), isEmpty);
    expect(query.toProviderParams(), {'filters_v2': 1});
  });

  test('Today still sends one day, and All clears it again', () {
    final today = const BookingListQuery().copyWith(
      dateFilter: BookingDateFilter.today,
    );
    expect(today.dateParams.keys, ['date_from', 'date_to']);
    expect(
      today.copyWith(dateFilter: BookingDateFilter.all).dateParams,
      isEmpty,
    );
  });
}
