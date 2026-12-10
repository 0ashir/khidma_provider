import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';
import '../../../cubits/bookingsSummaryCubit.dart';
import '../../../data/repository/handyman/handymanBookingsRepository.dart';
import '../booking/widgets/bookingsOverviewWidgets.dart';

class HandymanBookingListScreen extends StatefulWidget {
  const HandymanBookingListScreen({super.key, required this.scrollController});

  final ScrollController scrollController;

  @override
  State<HandymanBookingListScreen> createState() =>
      _HandymanBookingListScreenState();
}

class _HandymanBookingListScreenState extends State<HandymanBookingListScreen>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  BookingListQuery _query = const BookingListQuery();

  late final BookingsSummaryCubit _summaryCubit = BookingsSummaryCubit(
    HandymanBookingsRepository().fetchBookingsSummary,
    cachedLoader: (q) => HandymanBookingsRepository().fetchBookingsSummary(q, cachedOnly: true),
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
      if (context.read<HandymanProfileCubit>().state
          is! HandymanProfileSuccess) {
        context.read<HandymanProfileCubit>().fetchProfile();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _summaryCubit.close();
    super.dispose();
  }

  void _reload() {
    context.read<HandymanBookingsCubit>().fetchBookings(query: _query);
    _summaryCubit.load(_query);
  }

  void _apply(BookingListQuery query) {
    setState(() => _query = query);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: UiUtils.getSystemUiOverlayStyle(context: context),
      child: SafeArea(
        child: Scaffold(
          backgroundColor: context.colorScheme.primaryColor,
          body: NestedScrollView(
            controller: widget.scrollController,
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(child: _header(context)),
            ],
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildList()),
                const SizedBox(height: 60),
              ],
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
              'bookingsTitleLbl'.translate(context: context),
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: context.colorScheme.blackColor,
            ),
            const SizedBox(height: 2),
            if (summary == null)
              const ShimmerLoadingContainer(
                child: CustomShimmerContainer(height: 14, width: 90),
              )
            else
              CustomText(
                '${summary.countOf(BookingStatusGroup.all)} ${'bookingsTitleLbl'.translate(context: context)}',
                fontSize: 14,
                color: context.colorScheme.lightGreyColor,
              ),
            const SizedBox(height: 12),
            _profileHeader(context),
            BookingStatusTabs(
              selected: _query.statusGroup,
              summary: summary,
              onSelected: (group) {
                if (group == _query.statusGroup) return;
                setState(() => _query = _query.copyWith(statusGroup: group));
                context.read<HandymanBookingsCubit>().fetchBookings(
                  query: _query,
                );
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

  /// Photo with online dot, name and phone of the signed-in technician.
  Widget _profileHeader(BuildContext context) {
    return BlocBuilder<HandymanProfileCubit, HandymanProfileState>(
      builder: (context, state) {
        final HandymanProfileModel? profile = state is HandymanProfileSuccess
            ? state.profile
            : null;
        if (profile == null) {
          if (state is! HandymanProfileInProgress &&
              state is! HandymanProfileInitial) {
            return const SizedBox.shrink();
          }
          return const Padding(
            padding: EdgeInsets.fromLTRB(15, 0, 15, 12),
            child: ShimmerLoadingContainer(
              child: Row(
                children: [
                  CustomShimmerContainer(height: 64, width: 64, borderRadius: 32),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomShimmerContainer(height: 16, width: 140),
                      SizedBox(height: 8),
                      CustomShimmerContainer(height: 12, width: 100),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(15, 0, 15, 12),
          child: Row(
            children: [
              BookingAvatar(
                imageUrl: profile.image,
                isOnline: profile.isAvailable == 1,
                size: 64,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      profile.username,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      maxLines: 1,
                    ),
                    if (profile.phone.isNotEmpty)
                      CustomText(
                        '${profile.countryCode} ${profile.phone}'.trim(),
                        fontSize: 13,
                        color: context.colorScheme.lightGreyColor,
                        maxLines: 1,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildList() {
    return CustomRefreshIndicator(
      onRefresh: _reload,
      child: BlocBuilder<HandymanBookingsCubit, HandymanBookingsState>(
        builder: (context, state) {
          if (state is HandymanBookingsInProgress ||
              state is HandymanBookingsInitial) {
            return const BookingListShimmer();
          }

          if (state is HandymanBookingsFailure) {
            return Center(
              child: ErrorContainer(
                errorMessage: state.errorMessage.translate(context: context),
                onTapRetry: _reload,
              ),
            );
          }

          if (state is HandymanBookingsSuccess) {
            if (state.bookings.isEmpty) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.6,
                  child: NoDataContainer(
                    title: 'noDataFound'.translate(context: context),
                  ),
                ),
              );
            }
            final showExtra = state.isLoadingMore || state.loadingMoreError;
            return NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollEndNotification &&
                    notification.metrics.extentAfter == 0) {
                  context.read<HandymanBookingsCubit>().fetchMoreBookings();
                }
                return false;
              },
              child: ListView.separated(
                padding: const EdgeInsetsDirectional.fromSTEB(15, 10, 15, 20),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: state.bookings.length + (showExtra ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index >= state.bookings.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: CustomLoadingMoreContainer(
                          isError: state.loadingMoreError,
                          onErrorButtonPressed: () {
                            context
                                .read<HandymanBookingsCubit>()
                                .fetchMoreBookings();
                          },
                        ),
                      ),
                    );
                  }
                  final b = state.bookings[index];
                  return BlocProvider(
                    create: (_) => UpdateBookingStatusCubit(),
                    child: BookingCardContainer(
                      isLead: b.isLead,
                      bookingModel: BookingsModel(
                        id: b.id,
                        customer: b.customer,
                        customerId: b.customerId,
                        customerNo: b.customerNo,
                        customerEmail: b.customerEmail,
                        profileImage: b.profileImage,
                        address: b.address,
                        addressId: b.address.isNotEmpty ? '1' : '0',
                        dateOfService: b.dateOfService,
                        startingTime: b.startingTime,
                        endingTime: b.endingTime,
                        finalTotal: b.finalTotal,
                        currencySymbol: b.currency,
                        currencyDecimalPlaces: b.currencyDecimalPlaces,
                        paymentMethod: b.paymentMethod,
                        status: b.orderStatus,
                        translatedStatus: b.transalatedOrderStatus,
                        invoiceNo: b.invoiceNo,
                        assignedHandymen: b.assignedHandymen,
                        services: const [],
                        delay: b.delay,
                      ),
                      onTap: () async {
                        await Navigator.pushNamed(
                          context,
                          Routes.handymanBookingDetails,
                          arguments: b.id,
                        );
                        // Status changes there move the tab counts and delays.
                        if (mounted) _reload();
                      },
                    ),
                  );
                },
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}
