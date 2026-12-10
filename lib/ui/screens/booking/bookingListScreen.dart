import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';
import '../../../cubits/bookingsSummaryCubit.dart';
import 'widgets/bookingsOverviewWidgets.dart';

/// Provider bookings overview: technician strip, status tabs with counts,
/// day filter, summary cards and the booking list (custom bookings included).
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  BookingScreenState createState() => BookingScreenState();
}

class BookingScreenState extends State<BookingScreen>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  BookingListQuery _query = const BookingListQuery();

  late final BookingsSummaryCubit _summaryCubit = BookingsSummaryCubit(
    BookingsRepository().fetchBookingsSummary,
    cachedLoader: (q) => BookingsRepository().fetchBookingsSummary(q, cachedOnly: true),
  );

  /// Own list cubit: the home screen's shared one is filtered differently.
  final FetchBookingsCubit _bookingsCubit = FetchBookingsCubit();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
      if (context.read<FetchHandymenCubit>().state is! FetchHandymenSuccess) {
        context.read<FetchHandymenCubit>().fetchHandymen();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Counts and delays move on while the app is in the background.
    if (state == AppLifecycleState.resumed && mounted) _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _summaryCubit.close();
    _bookingsCubit.close();
    widget.scrollController.dispose();
    super.dispose();
  }

  void _reload() {
    _bookingsCubit.fetchBookings(query: _query);
    _summaryCubit.load(_query);
  }

  void _apply(BookingListQuery query) {
    setState(() => _query = query);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocProvider<FetchBookingsCubit>.value(
      value: _bookingsCubit,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    return BlocListener<LanguageDataCubit, LanguageDataState>(
      listener: (context, state) {
        if (state is GetLanguageDataSuccess) _reload();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: UiUtils.getSystemUiOverlayStyle(context: context),
        child: SafeArea(
          child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.primaryColor,
            body: NestedScrollView(
              controller: widget.scrollController,
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(child: _header(context)),
              ],
              body: BookingsTabContent(
                onRefresh: _reload,
                // Status changes on the details screen don't reach this cubit.
                reloadAfterDetails: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return BlocBuilder<BookingsSummaryCubit, BookingsSummaryState>(
      bloc: _summaryCubit,
      builder: (context, summaryState) {
        final BookingsSummary? summary = summaryState.summary;
        return Column(
          children: [
            const SizedBox(height: 12),
            CustomText(
              'bookingTab'.translate(context: context),
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.blackColor,
            ),
            const SizedBox(height: 2),
            if (summary == null)
              const ShimmerLoadingContainer(
                child: CustomShimmerContainer(height: 14, width: 90),
              )
            else
              CustomText(
                '${summary.countOf(BookingStatusGroup.all)} ${'bookingTab'.translate(context: context)}',
                fontSize: 14,
                color: context.colorScheme.lightGreyColor,
              ),
            const SizedBox(height: 12),
            BlocBuilder<FetchHandymenCubit, FetchHandymenState>(
              builder: (context, state) {
                if (state is FetchHandymenInProgress ||
                    state is FetchHandymenInitial) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: BookingDriverStripShimmer(),
                  );
                }
                if (state is! FetchHandymenSuccess || state.handymen.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BookingDriverStrip(
                    handymen: state.handymen,
                    selectedId: _query.handymanId,
                    onSelected: (h) => _apply(
                      _query.copyWith(
                        handymanId: h?.id,
                        clearHandyman: h == null,
                      ),
                    ),
                  ),
                );
              },
            ),
            BookingStatusTabs(
              selected: _query.statusGroup,
              summary: summary,
              onSelected: (group) {
                if (group == _query.statusGroup) return;
                // Counts and cards don't depend on the tab: reload the list only.
                setState(() => _query = _query.copyWith(statusGroup: group));
                _bookingsCubit.fetchBookings(query: _query);
              },
            ),
            const SizedBox(height: 12),
            BookingDateBar(query: _query, onChanged: _apply),
            const SizedBox(height: 12),
            BookingSummaryCards(summary: summary),
            const SizedBox(height: 4),
          ],
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
