import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

/// The services (with their add-ons) of the provider the handyman works for.
/// View only.
class HandymanServicesScreen extends StatefulWidget {
  const HandymanServicesScreen({super.key});

  @override
  State<HandymanServicesScreen> createState() => _HandymanServicesScreenState();

  static Route route(RouteSettings routeSettings) =>
      CupertinoPageRoute(builder: (_) => const HandymanServicesScreen());
}

class _HandymanServicesScreenState extends State<HandymanServicesScreen> {
  final ScrollController _scrollController = ScrollController();

  /// Null until the first page is here.
  List<ServiceModel>? _services;
  int _total = 0;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.isEndReached() &&
        (_services?.length ?? 0) < _total) {
      _load(more: true);
    }
  }

  Future<void> _load({final bool more = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<ServiceModel> loaded = more
          ? _services ?? <ServiceModel>[]
          : <ServiceModel>[];
      final result = await AddonRepository().fetchTeamServices(
        offset: loaded.length,
      );
      _services = [...loaded, ...result.services];
      _total = result.total;
    } catch (e) {
      // A failed refresh or next page keeps what is already on screen.
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedSafeArea(
      isAnnotated: true,
      child: Scaffold(
        backgroundColor: context.colorScheme.primaryColor,
        appBar: UiUtils.getSimpleAppBar(
          statusBarColor: context.colorScheme.secondaryColor,
          context: context,
          title: 'serviceTab'.translate(context: context),
        ),
        body: CustomRefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(15),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final List<ServiceModel>? services = _services;
    if (services == null) {
      if (_error != null) {
        return Center(
          child: ErrorContainer(
            onTapRetry: _load,
            errorMessage: _error!.translate(context: context),
          ),
        );
      }
      return Column(
        children: [
          for (int i = 0; i < 5; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: ShimmerLoadingContainer(
                child: CustomShimmerContainer(height: 150),
              ),
            ),
        ],
      );
    }
    if (services.isEmpty) {
      return NoDataContainer(
        title: 'noDataFound'.translate(context: context),
        subTitle: 'noDataFoundSubTitle'.translate(context: context),
      );
    }
    return Column(
      children: [
        for (final ServiceModel service in services)
          Padding(
            key: ValueKey(service.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: ServiceContainer(
              service: service,
              listingUI: true,
              readOnly: true,
            ),
          ),
        if (_loading && services.length < _total)
          CustomCircularProgressIndicator(
            color: context.colorScheme.accentColor,
          ),
      ],
    );
  }
}
