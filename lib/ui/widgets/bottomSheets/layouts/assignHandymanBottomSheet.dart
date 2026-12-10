import 'package:flutter/material.dart';
import '../../../../app/generalImports.dart';

class AssignHandymanBottomSheet extends StatefulWidget {
  const AssignHandymanBottomSheet({
    super.key,
    required this.orderId,
    required this.assignableHandymen,
    required this.alreadyAssignedIds,
    this.isInstant = false,
  });

  final String orderId;
  final List<AssignedHandymanModel> assignableHandymen;
  final List<String> alreadyAssignedIds;

  /// Instant orders also show an ETA alongside the distance.
  final bool isInstant;

  @override
  State<AssignHandymanBottomSheet> createState() =>
      _AssignHandymanBottomSheetState();
}

class _AssignHandymanBottomSheetState extends State<AssignHandymanBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = {};
  String _searchQuery = '';
  List<AssignedHandymanModel>? _freshHandymen;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _refreshHandymen();
  }

  Future<void> _refreshHandymen() async {
    try {
      final booking = await BookingsRepository().fetchSingleBookingById(
        bookingId: widget.orderId,
      );
      if (!mounted || booking == null) return;
      setState(() {
        _freshHandymen =
            booking.techniciansForAssignment ?? booking.assignableHandymen;
      });
    } catch (_) {
      // Keep the candidates already visible when a refresh fails.
    }
  }

  void _onSearchChanged() {
    setState(() => _searchQuery = _searchController.text);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  String _t(String key, String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  String _name(AssignedHandymanModel h) =>
      h.isOwner ? _t('meOwnerLbl', 'Me (Owner)') : h.username;

  /// Status text + colour for the live list.
  (String, Color)? _status(AssignedHandymanModel h) {
    switch (h.workerStatus) {
      case 'free':
        return (_t('statusFree', 'Available'), const Color(0xFF22A447));
      case 'busy':
        return (_t('statusBusy', 'Busy'), Colors.orange);
      case 'no_gps':
        return (_t('statusNoGps', 'No live location'), const Color(0xFF6B7280));
      case 'offline':
        return (_t('offlineLbl', 'Offline'), const Color(0xFF9CA3AF));
    }
    return null;
  }

  double? _distance(AssignedHandymanModel h) {
    final value = double.tryParse(h.distanceKm?.trim() ?? '');
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  String _distanceEta(AssignedHandymanModel h) {
    final distance = _distance(h);
    final List<String> parts = [
      distance == null
          ? _t('distanceUnavailableLbl', 'Distance unavailable')
          : '${distance.toStringAsFixed(1)} ${_t('kmLbl', 'km')}',
      if (widget.isInstant && h.hasEta)
        '${h.etaMin}–${h.etaMax} ${_t('minLbl', 'min')}',
    ];
    return parts.join(' · ');
  }

  List<AssignedHandymanModel> get _filtered {
    final String query = _searchQuery.toLowerCase();
    final rows = (_freshHandymen ?? widget.assignableHandymen)
        .asMap()
        .entries
        .where(
          (entry) =>
              query.isEmpty || _name(entry.value).toLowerCase().contains(query),
        )
        .toList();
    rows.sort((a, b) {
      final aDistance = _distance(a.value);
      final bDistance = _distance(b.value);
      if (aDistance == null)
        return bDistance == null ? a.key.compareTo(b.key) : 1;
      if (bDistance == null) return -1;
      final byDistance = aDistance.compareTo(bDistance);
      return byDistance == 0 ? a.key.compareTo(b.key) : byDistance;
    });
    return rows.map((entry) => entry.value).toList();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final handymen = _filtered;
    final nearestId = handymen.isNotEmpty && _distance(handymen.first) != null
        ? handymen.first.id
        : null;
    return BlocListener<AssignHandymanCubit, AssignHandymanState>(
      listener: (context, state) {
        if (state is AssignHandymanSuccess) {
          Navigator.pop(context);
        } else if (state is AssignHandymanFailure) {
          UiUtils.showMessage(
            context,
            state.errorMessage,
            ToastificationType.error,
          );
        }
      },
      child: BottomSheetLayout(
        title: 'assignHandyman'.translate(context: context),
        child: CustomContainer(
          margin: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextFormField(
                controller: _searchController,
                bottomPadding: 0,
                hintText: 'search'.translate(context: context),
                prefix: const Icon(Icons.search, size: 20),
              ),
              CustomContainer(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.45,
                ),
                child: handymen.isEmpty
                    ? Center(
                        child: CustomText(
                          'noDataFound'.translate(context: context),
                          color: context.colorScheme.lightGreyColor,
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          children: handymen.map((h) {
                            final bool alreadyAssigned = widget
                                .alreadyAssignedIds
                                .contains(h.id);
                            final bool disabled =
                                alreadyAssigned || !h.canBeAssigned;
                            final bool isSelected = _selectedIds.contains(h.id);
                            final (String, Color)? status = _status(h);
                            final String distanceEta = _distanceEta(h);
                            return Opacity(
                              opacity: disabled ? 0.4 : 1.0,
                              child: CustomInkWellContainer(
                                onTap: disabled
                                    ? null
                                    : () => _toggleSelection(h.id),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: Theme.of(
                                        context,
                                      ).colorScheme.accentColor,
                                      child: CustomText(
                                        _name(h).isNotEmpty
                                            ? _name(h)[0].toUpperCase()
                                            : '?',
                                        color: AppColors.whiteColors,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: CustomText(
                                                  _name(h),
                                                  color: context
                                                      .colorScheme
                                                      .blackColor,
                                                  fontSize: 14,
                                                  maxLines: 1,
                                                ),
                                              ),
                                              if (widget.isInstant &&
                                                  _distance(h) != null &&
                                                  h.id == nearestId) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF22A447,
                                                    ).withValues(alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: CustomText(
                                                    _t('nearestLbl', 'Nearest'),
                                                    color: const Color(
                                                      0xFF22A447,
                                                    ),
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: CustomText(
                                              [
                                                if (status != null) status.$1,
                                                distanceEta,
                                              ].join(' · '),
                                              color:
                                                  status?.$2 ??
                                                  context
                                                      .colorScheme
                                                      .lightGreyColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (h.hasConflict)
                                            CustomText(
                                              'handymanHasConflict'.translate(
                                                context: context,
                                              ),
                                              color: Colors.orange,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            ),
                                        ],
                                      ),
                                    ),
                                    CustomCheckBox(
                                      value: isSelected || alreadyAssigned,
                                      onChanged: (_) {
                                        if (!disabled) {
                                          _toggleSelection(h.id);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
              ),
              BlocBuilder<AssignHandymanCubit, AssignHandymanState>(
                builder: (context, state) {
                  final bool isLoading = state is AssignHandymanInProgress;
                  return Row(
                    children: [
                      Expanded(
                        child: CustomRoundedButton(
                          showBorder: true,
                          buttonTitle: 'cancel'.translate(context: context),
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.secondaryColor,
                          titleColor: Theme.of(context).colorScheme.blackColor,
                          borderColor: Theme.of(context).colorScheme.blackColor,
                          widthPercentage: 1,
                          height: 50,
                          textSize: 14,
                          onTap: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomRoundedButton(
                          showBorder: false,
                          buttonTitle: isLoading
                              ? ''
                              : 'assign'.translate(context: context),
                          backgroundColor: (_selectedIds.isEmpty || isLoading)
                              ? Theme.of(
                                  context,
                                ).colorScheme.accentColor.withValues(alpha: 0.5)
                              : Theme.of(context).colorScheme.accentColor,
                          widthPercentage: 1,
                          height: 50,
                          textSize: 14,
                          onTap: (_selectedIds.isEmpty || isLoading)
                              ? () {}
                              : () {
                                  context.read<AssignHandymanCubit>().assign(
                                    orderId: widget.orderId,
                                    handymanIds: _selectedIds.toList(),
                                  );
                                },
                          child: isLoading
                              ? CustomCircularProgressIndicator(
                                  color: AppColors.whiteColors,
                                )
                              : null,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
