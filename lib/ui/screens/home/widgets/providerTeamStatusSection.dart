import 'package:flutter/material.dart';

import '../../../../app/generalImports.dart';
import '../../../../cubits/providerOnlineStatusCubit.dart';
import '../../quickService/quickServiceData.dart';
import '../../quickService/quickServiceSettingsScreen.dart';

/// Home dashboard block: the provider's own online/offline switch and a
/// "Team status" strip with an ON/OFF switch per handyman.
///
/// Provider offline = hidden from customers, no new bookings (server side).
/// Handyman OFF = account inactive (existing toggle_handyman_status), which
/// the server refuses while the handyman still has an open booking.
class ProviderTeamStatusSection extends StatefulWidget {
  const ProviderTeamStatusSection({super.key});

  @override
  State<ProviderTeamStatusSection> createState() =>
      ProviderTeamStatusSectionState();
}

class ProviderTeamStatusSectionState extends State<ProviderTeamStatusSection>
    with WidgetsBindingObserver {
  /// Handymen can go online/offline from their own app, so the team strip
  /// re-reads their status periodically and when the app is resumed.
  static const Duration _teamRefreshInterval = Duration(seconds: 30);
  Timer? _teamRefreshTimer;
  Timer? _availabilityRefreshTimer;
  final SlotManagementRepository _slotRepository = SlotManagementRepository();
  SlotSettings? _cachedSlotSettings;
  final GlobalKey _scheduledTimeKey = GlobalKey();
  // ignore: unused_field (kept: the next-slot check still runs and is saved for other screens)
  DateTime? _nextScheduledSlot;
  // ignore: unused_field (kept: the next-slot check still runs and is saved for other screens)
  bool _availabilityLoaded = false;
  // ignore: unused_field (kept: the next-slot check still runs and is saved for other screens)
  bool _availabilityFailed = false;
  bool _checkingAvailability = false;
  bool _refreshNextAfterCurrent = false;
  bool _refreshingAfterSave = false;
  int _slotSettingsRevision = 0;
  late final String _providerId;

  static const Color _green = Color(0xFF22A447);
  static const Color _grey = Color(0xFF9CA3AF);

  final ProviderOnlineStatusCubit _statusCubit = ProviderOnlineStatusCubit();
  final ManageHandymanRepository _repository = ManageHandymanRepository();

  List<HandymanModel> _team = [];
  bool _teamLoaded = false;
  final Set<String> _togglingIds = {};

  /// "Owner works as technician" (null until loaded / older server).
  final OwnerTechnicianRepository _ownerRepository =
      OwnerTechnicianRepository();
  OwnerTechnicianStatus? _owner;
  bool _ownerBusy = false;
  static bool _ownerLocationAsked = false;

  @override
  void initState() {
    super.initState();
    _providerId =
        HiveRepository.getProviderDetails().providerInformation?.id ?? '';
    WidgetsBinding.instance.addObserver(this);
    refresh();
    _teamRefreshTimer = Timer.periodic(_teamRefreshInterval, (_) {
      if (_togglingIds.isEmpty) {
        _loadTeam();
        _refreshProviderStatus();
      }
    });
    _availabilityRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final settings = _cachedSlotSettings;
      if (settings == null) {
        unawaited(_loadNextScheduledSlot());
      } else if (mounted) {
        setState(() => _nextScheduledSlot = _minimumBookingTime(settings));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _togglingIds.isEmpty) {
      _loadTeam();
      _refreshProviderStatus();
      unawaited(_loadNextScheduledSlot());
    }
  }

  /// The server moves the provider Online/Offline with the team (a handyman
  /// going online, the last one going offline, the owner toggle), so the
  /// provider switch re-reads it after team changes.
  void _refreshProviderStatus() {
    if (!_statusCubit.state.isUpdating) _statusCubit.fetch();
  }

  @override
  void dispose() {
    _teamRefreshTimer?.cancel();
    _availabilityRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _statusCubit.close();
    super.dispose();
  }

  /// Reloads both the provider status and the team list.
  Future<void> refresh() async {
    _statusCubit.fetch();
    unawaited(_loadOwner());
    unawaited(_loadNextScheduledSlot());
    await _loadTeam();
  }

  DateTime _minimumBookingTime(SlotSettings settings) {
    final notice = switch (settings.minAdvanceBookingUnit) {
      'minutes' => Duration(minutes: settings.minAdvanceBookingValue),
      'days' => Duration(days: settings.minAdvanceBookingValue),
      _ => Duration(hours: settings.minAdvanceBookingValue),
    };
    return DateTime.now().add(notice);
  }

  Future<void> _loadNextScheduledSlot() async {
    if (_checkingAvailability) {
      _refreshNextAfterCurrent = true;
      return;
    }
    _checkingAvailability = true;
    final revision = _slotSettingsRevision;
    try {
      final configuration = await _slotRepository.getSlotConfigurations();
      final settings = configuration.slotSettings;
      if (revision == _slotSettingsRevision) _cachedSlotSettings = settings;
      final next = _minimumBookingTime(settings);
      if (!mounted || revision != _slotSettingsRevision) return;
      setState(() {
        _nextScheduledSlot = next;
        _availabilityLoaded = true;
        _availabilityFailed = false;
        _refreshingAfterSave = false;
      });
      try {
        await HiveRepository.storeNextScheduledSlot(_providerId, next);
      } catch (_) {
        // A failed disk write must not hide the freshly fetched slot.
      }
    } catch (_) {
      if (!mounted || revision != _slotSettingsRevision) return;
      setState(() {
        _availabilityLoaded = true;
        _availabilityFailed = true;
        _refreshingAfterSave = false;
      });
    } finally {
      _checkingAvailability = false;
      if (_refreshNextAfterCurrent && mounted) {
        _refreshNextAfterCurrent = false;
        unawaited(_loadNextScheduledSlot());
      }
    }
  }

  Future<void> _loadOwner() async {
    try {
      final OwnerTechnicianStatus status = await _ownerRepository.fetch();
      if (!mounted || _ownerBusy) return;
      setState(() => _owner = status);
      _syncOwnerSharing(status);
    } catch (_) {
      // Older server without the feature: the section simply stays hidden.
    }
  }

  void _syncOwnerSharing(OwnerTechnicianStatus status) {
    if (status.enabled && status.online) {
      if (!_ownerLocationAsked) {
        _ownerLocationAsked = true;
        unawaited(LocationPermissionHelper.startSharing(context));
      } else {
        unawaited(LocationPermissionHelper.startSharingSilently(context));
      }
    } else {
      unawaited(WorkerLocationService.stop());
    }
  }

  Future<void> _updateOwner(
    Future<OwnerTechnicianStatus> Function() call,
    String okMessage,
  ) async {
    if (_ownerBusy) return;
    setState(() => _ownerBusy = true);
    try {
      final OwnerTechnicianStatus status = await call();
      if (!mounted) return;
      setState(() => _owner = status);
      _refreshProviderStatus();
      if (status.enabled && status.online) {
        unawaited(LocationPermissionHelper.startSharing(context));
      } else {
        unawaited(WorkerLocationService.stop());
      }
      UiUtils.showMessage(context, okMessage, ToastificationType.success);
    } catch (e) {
      if (!mounted) return;
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    } finally {
      if (mounted) setState(() => _ownerBusy = false);
    }
  }

  /// The "Me (Owner)" switch: ON = the owner works as a technician and is
  /// online (keeps the provider online with no handyman), OFF = neither.
  void _toggleOwnerMe() {
    final bool enable = !(_owner?.enabled ?? false);
    _updateOwner(
      () => _ownerRepository.setEnabled(enable),
      enable
          ? _t('ownerNowOnline', 'You are now online as a technician')
          : _t('ownerNowOffline', 'You are now offline as a technician'),
    );
  }

  Future<void> _loadTeam() async {
    try {
      final result = await _repository.getHandymen(offset: 0, limit: 50);
      // A switch tapped while this was loading wins over the older data.
      if (!mounted || _togglingIds.isNotEmpty) return;
      setState(() {
        _team = result.modelList;
        _teamLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _teamLoaded = true);
    }
  }

  String _t(String key, String fallback) {
    final String value = key.translate(context: context);
    if (value.isNotEmpty && value != key) return value;
    if (Localizations.localeOf(context).languageCode == 'ar') {
      return _arFallback[key] ?? fallback;
    }
    return fallback;
  }

  /// Arabic for the "Receive Bookings" card until the server language file has it.
  static const Map<String, String> _arFallback = {
    'receiveBookingsLbl': 'استقبال الحجوزات',
    'receiveBookingsHint': 'قبول طلبات الحجز الجديدة',
    'preparationTimeLbl': 'وقت التحضير',
    'preparationTimeHint': 'أقل وقت مسبق للحجز',
    'minuteLbl': 'دقيقة',
    'minutesLbl': 'دقائق',
    'hourLbl': 'ساعة',
    'hoursLbl': 'ساعات',
    'dayLbl': 'يوم',
    'daysLbl': 'أيام',
    'saved': 'تم الحفظ',
  };

  void _setActiveLocally(String id, int active) {
    setState(() {
      _team = _team
          .map((e) => e.id == id ? e.copyWith(active: active) : e)
          .toList();
    });
  }

  void _setOnlineLocally(
    String id, {
    required int active,
    required int available,
  }) {
    setState(() {
      _team = _team
          .map(
            (e) => e.id == id
                ? e.copyWith(active: active, isAvailable: available)
                : e,
          )
          .toList();
    });
  }

  /// The switch shows the handyman's online status (account on AND online).
  /// ON sets them online (re-activating the account if needed), OFF sets them
  /// offline; either way it overrides the handyman's own dashboard switch.
  Future<void> _toggleHandyman(HandymanModel handyman) async {
    if (_togglingIds.contains(handyman.id)) return;
    final bool wasOnline = handyman.isActive && handyman.available;
    final bool goOnline = !wasOnline;
    _togglingIds.add(handyman.id);
    _setOnlineLocally(
      handyman.id,
      active: goOnline ? 1 : handyman.active,
      available: goOnline ? 1 : 0,
    );
    try {
      await _repository.setHandymanOnline(handyman.id, online: goOnline);
      if (!mounted) return;
      _refreshProviderStatus();
      if (goOnline && !handyman.isActive) {
        // Keep the Manage Handymen list in sync with the re-activation.
        context.read<FetchHandymenCubit>().setActive(handyman.id, 1);
      }
      UiUtils.showMessage(
        context,
        goOnline
            ? _t('handymanSetOnline', 'Handyman is now online')
            : _t('handymanSetOffline', 'Handyman is now offline'),
        ToastificationType.success,
      );
    } catch (e) {
      if (!mounted) return;
      _setOnlineLocally(
        handyman.id,
        active: handyman.active,
        available: handyman.isAvailable,
      );
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    } finally {
      _togglingIds.remove(handyman.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _editBookingNotice() async {
    final anchor =
        _scheduledTimeKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchor == null || overlay == null) return;
    final offset = anchor.localToGlobal(Offset.zero, ancestor: overlay);
    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + anchor.size.height + 4,
      overlay.size.width - offset.dx - anchor.size.width,
      0,
    );

    final settingsState = ValueNotifier<Object?>(_cachedSlotSettings);
    var menuOpen = true;
    if (_cachedSlotSettings == null) {
      unawaited(
        _slotRepository
            .getSlotConfigurations()
            .then((configuration) {
              _cachedSlotSettings = configuration.slotSettings;
              if (menuOpen) settingsState.value = configuration.slotSettings;
            })
            .catchError((Object error) {
              if (menuOpen) settingsState.value = error;
            }),
      );
    }
    final controller = TextEditingController(
      text: _cachedSlotSettings?.minAdvanceBookingValue.toString() ?? '',
    );
    var unit = _cachedSlotSettings?.minAdvanceBookingUnit ?? 'hours';
    var saving = false;
    var saved = false;
    final popupWidth = min(360.0, overlay.size.width - 32);
    final fieldColor = Color.alphaBlend(
      context.colorScheme.surfaceDim.withAlpha(20),
      context.colorScheme.primaryColor,
    );
    await showMenu<void>(
      context: context,
      position: position,
      color: context.colorScheme.primaryColor,
      constraints: BoxConstraints(minWidth: popupWidth, maxWidth: popupWidth),
      items: [
        PopupMenuItem<void>(
          enabled: false,
          padding: const EdgeInsets.all(16),
          child: StatefulBuilder(
            builder: (menuContext, updateMenu) => ValueListenableBuilder<Object?>(
              valueListenable: settingsState,
              builder: (menuContext, loadedSettings, _) {
                if (loadedSettings is! SlotSettings) {
                  return SizedBox(
                    width: popupWidth - 32,
                    height: 120,
                    child: Center(
                      child: loadedSettings == null
                          ? const CircularProgressIndicator()
                          : Text(loadedSettings.toString()),
                    ),
                  );
                }
                final settings = loadedSettings;
                if (controller.text.isEmpty) {
                  controller.text = settings.minAdvanceBookingValue.toString();
                  unit = settings.minAdvanceBookingUnit;
                }
                return SizedBox(
                  width: popupWidth - 32,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: _t(
                                'minAdvanceBooking',
                                'Minimum Advance Booking',
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: context.colorScheme.blackColor,
                              ),
                            ),
                            const TextSpan(
                              text: ' *',
                              style: TextStyle(color: AppColors.redColor),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextFormField(
                              controller: controller,
                              textInputType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              showFullBorder: true,
                              bottomPadding: 0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 100,
                            child: DropdownButtonFormField<String>(
                              initialValue: unit,
                              isExpanded: true,
                              isDense: true,
                              alignment: Alignment.center,
                              iconSize: 12,
                              icon: SizedBox(
                                width: 12,
                                height: 12,
                                child: CustomSvgPicture(
                                  svgImage: AppAssets.spDown,
                                  color: context.colorScheme.accentColor,
                                  height: 7,
                                  width: 7,
                                ),
                              ),
                              style: TextStyle(
                                color: context.colorScheme.accentColor,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: InputDecoration(
                                constraints: const BoxConstraints(
                                  minHeight: 55,
                                ),
                                contentPadding: const EdgeInsets.all(12),
                                isDense: true,
                                filled: true,
                                fillColor: fieldColor,
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    width: 0.5,
                                    color: context.colorScheme.blackColor
                                        .withAlpha(50),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: context.colorScheme.accentColor,
                                  ),
                                ),
                              ),
                              dropdownColor: fieldColor,
                              selectedItemBuilder: (context) =>
                                  ['hours', 'minutes', 'days']
                                      .map(
                                        (value) => Center(
                                          child: CustomText(
                                            _t(value, value),
                                            fontSize: 13,
                                          ),
                                        ),
                                      )
                                      .toList(),
                              items: ['hours', 'minutes', 'days'].map((value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: CustomText(
                                    _t(value, value),
                                    fontSize: 13,
                                  ),
                                );
                              }).toList(),
                              onChanged: saving
                                  ? null
                                  : (value) {
                                      if (value != null)
                                        updateMenu(() => unit = value);
                                    },
                            ),
                          ),
                        ],
                      ),
                      CustomText(
                        _t(
                          'minAdvanceBookingHint',
                          'Earliest a customer can book before service start.',
                        ),
                        fontSize: 12,
                        color: context.colorScheme.lightGreyColor,
                      ),
                      const SizedBox(height: 12),
                      CustomRoundedButton(
                        showBorder: false,
                        widthPercentage: 1,
                        width: popupWidth - 32,
                        backgroundColor: context.colorScheme.accentColor,
                        titleColor: AppColors.whiteColors,
                        onTap: () async {
                          if (saving) return;
                          final value = int.tryParse(controller.text.trim());
                          if (value == null || value < 1) {
                            UiUtils.showMessage(
                              context,
                              _t('enterValidTime', 'Enter a valid time'),
                              ToastificationType.warning,
                            );
                            return;
                          }
                          updateMenu(() => saving = true);
                          setState(() => _refreshingAfterSave = true);
                          try {
                            final result = await _slotRepository
                                .manageSlotConfigurations(
                                  parameters: {
                                    'type': 'slot_configurations',
                                    'slot_interval': settings.slotInterval,
                                    'allow_multiple_bookings':
                                        settings.allowMultipleBookings,
                                    'slot_capacity': settings.slotCapacity,
                                    'min_advance_booking_value': value,
                                    'min_advance_booking_unit': unit,
                                    'max_advance_booking_days':
                                        settings.maxAdvanceBookingDays,
                                    'same_day_booking': settings.sameDayBooking,
                                    'buffer_before': settings.bufferBefore,
                                    'buffer_after': settings.bufferAfter,
                                  },
                                );
                            if (result['error'] == true) {
                              throw StateError(
                                result['message']?.toString() ??
                                    'Something went wrong',
                              );
                            }
                            _cachedSlotSettings = SlotSettings(
                              slotInterval: settings.slotInterval,
                              allowMultipleBookings:
                                  settings.allowMultipleBookings,
                              slotCapacity: settings.slotCapacity,
                              minAdvanceBookingValue: value,
                              minAdvanceBookingUnit: unit,
                              maxAdvanceBookingDays:
                                  settings.maxAdvanceBookingDays,
                              sameDayBooking: settings.sameDayBooking,
                              bufferBefore: settings.bufferBefore,
                              bufferAfter: settings.bufferAfter,
                            );
                            if (!mounted || !menuContext.mounted) return;
                            saved = true;
                            _slotSettingsRevision++;
                            setState(() {
                              _nextScheduledSlot = _minimumBookingTime(
                                _cachedSlotSettings!,
                              );
                              _availabilityLoaded = true;
                              _availabilityFailed = false;
                              _refreshingAfterSave = false;
                            });
                            Navigator.pop(menuContext);
                            unawaited(_loadNextScheduledSlot());
                          } catch (error) {
                            if (!mounted || !menuContext.mounted) return;
                            updateMenu(() => saving = false);
                            setState(() => _refreshingAfterSave = false);
                            UiUtils.showMessage(
                              context,
                              error.toString(),
                              ToastificationType.error,
                            );
                          }
                        },
                        child: saving
                            ? CustomCircularProgressIndicator(
                                color: AppColors.whiteColors,
                              )
                            : CustomText(
                                _t('saveBtn', 'Save'),
                                color: AppColors.whiteColors,
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
    menuOpen = false;
    // showMenu completes when pop starts; its fields remain mounted during the
    // reverse animation, so keep their controllers alive until it finishes.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    controller.dispose();
    settingsState.dispose();
    if (saved && mounted) {
      UiUtils.showMessage(
        context,
        _t('saved', 'Saved'),
        ToastificationType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        // Toggles made on the Manage Handymen screen.
        BlocListener<HandymanToggleCubit, HandymanToggleState>(
          listener: (context, state) {
            if (state is HandymanToggleSuccess &&
                state.kind == HandymanToggleKind.status) {
              _setActiveLocally(state.id, state.value);
              _refreshProviderStatus();
            }
          },
        ),
        BlocListener<ProviderOnlineStatusCubit, ProviderOnlineStatusState>(
          bloc: _statusCubit,
          listenWhen: (a, b) => a.messageId != b.messageId,
          listener: (context, state) {
            final String message = state.message ?? '';
            if (message.isEmpty) return;
            UiUtils.showMessage(
              context,
              message,
              state.isError
                  ? ToastificationType.error
                  : ToastificationType.success,
            );
          },
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ladies Cleaning companies (added by the admin) get one "Receive
            // Bookings" card instead of the Instant/Scheduled switches.
            ValueListenableBuilder<QuickServiceSummary?>(
              valueListenable: QuickServiceEvents.summary,
              builder: (context, qs, _) => !kQsPreviewNormalHome && qs != null && qs.enrolled && qs.quickServiceOnly
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ReceiveBookingsCard(
                        summary: qs,
                        onChanged: () {
                          if (!_statusCubit.state.isUpdating) _statusCubit.fetch();
                        },
                      ),
                    )
                  : Column(
                      children: [
                        _buildProviderRow(),
                        const SizedBox(height: 12),
                      ],
                    ),
            ),
            _buildTeam(),
          ],
        ),
      ),
    );
  }

  /// Client design: one "Receive Bookings" switch (instant + scheduled
  /// together) and the "Preparation Time" (minimum advance booking) picker.
  Widget _buildProviderRow() {
    return BlocBuilder<ProviderOnlineStatusCubit, ProviderOnlineStatusState>(
      bloc: _statusCubit,
      builder: (context, state) {
        final ColorScheme cs = context.colorScheme;
        final Color accent = cs.accentColor;
        final bool known = state.instant != null || state.scheduled != null;
        final bool on = state.instant == true || state.scheduled == true;
        return Column(
          children: [
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [accent, Color.lerp(accent, Colors.black, 0.25)!],
                ),
              ),
              child: Row(
                children: [
                  if (known)
                    StatusPillSwitch(
                      value: on,
                      width: 60,
                      height: 30,
                      onText: _t('onToggleLbl', 'ON'),
                      offText: _t('offToggleLbl', 'OFF'),
                      isBusy: state.isUpdating,
                      onTap: () {
                        if (!state.isUpdating) _statusCubit.setOnline(!on);
                      },
                    )
                  else
                    const SizedBox(
                      width: 60,
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        ),
                      ),
                    ),
                  Container(
                    width: 1,
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('receiveBookingsLbl', 'Receive Bookings'),
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _t('receiveBookingsHint', 'Accept new booking requests'),
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.home_repair_service_rounded, color: Colors.white, size: 21),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
              decoration: BoxDecoration(
                color: cs.secondaryColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.lightGreyColor.withAlpha(40)),
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, color: accent, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomText(
                          _t('preparationTimeLbl', 'Preparation Time'),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: cs.blackColor,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        CustomText(
                          _t('preparationTimeHint', 'Minimum advance time for booking'),
                          fontSize: 12,
                          color: cs.lightGreyColor,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    key: _scheduledTimeKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: _editBookingNotice,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CustomText(
                            _preparationLabel(),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: cs.blackColor,
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down_rounded, color: cs.blackColor, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// "1 Hour", "30 Minutes", "2 Days" from the provider's minimum advance booking.
  String _preparationLabel() {
    final SlotSettings? s = _cachedSlotSettings;
    if (s == null || _refreshingAfterSave) return '…';
    final int v = s.minAdvanceBookingValue;
    final String unit = switch (s.minAdvanceBookingUnit) {
      'minutes' => v == 1 ? _t('minuteLbl', 'Minute') : _t('minutesLbl', 'Minutes'),
      'days' => v == 1 ? _t('dayLbl', 'Day') : _t('daysLbl', 'Days'),
      _ => v == 1 ? _t('hourLbl', 'Hour') : _t('hoursLbl', 'Hours'),
    };
    return '$v $unit';
  }

  Widget _buildOwnerMember(OwnerTechnicianStatus owner) {
    final bool online = owner.enabled;
    return SizedBox(
      width: 80,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          StatusPillSwitch(
            value: online,
            width: 40,
            height: 20,
            onText: _t('onToggleLbl', 'ON'),
            offText: _t('offToggleLbl', 'OFF'),
            isBusy: _ownerBusy,
            onTap: _toggleOwnerMe,
          ),
          const SizedBox(height: 5),
          CustomText(
            _t('meOwnerLbl', 'Me (Owner)'),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            textAlign: TextAlign.center,
            color: context.colorScheme.blackColor,
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: online ? _green : _grey,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: CustomText(
                  online
                      ? _t('onlineLbl', 'Online')
                      : _t('offlineLbl', 'Offline'),
                  fontSize: 10,
                  maxLines: 1,
                  color: context.colorScheme.lightGreyColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTeam() {
    // "Me (Owner)" is always in the team (null only on an older server).
    final bool showOwner = _owner != null;
    final Widget addTeamHint = GestureDetector(
      onTap: () => Navigator.of(
        context,
      ).pushNamed(Routes.manageHandymen).then((_) => _loadTeam()),
      child: CustomText(
        _t('noTeamMembersLbl', 'No handymen yet. Tap to add your team.'),
        fontSize: 12,
        color: context.colorScheme.lightGreyColor,
      ),
    );
    final String lang =
        HiveRepository.getCurrentLanguage()?.languageCode ?? 'en';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          _t('teamStatusLbl', 'Team status'),
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: context.colorScheme.blackColor,
        ),
        const SizedBox(height: 8),
        if (!_teamLoaded)
          const SizedBox(
            height: 58,
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (_team.isEmpty && !showOwner)
          addTeamHint
        else ...[
          SizedBox(
            height: 58,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _team.length + (showOwner ? 1 : 0),
              separatorBuilder: (_, __) => VerticalDivider(
                width: 14,
                thickness: 0.8,
                indent: 4,
                endIndent: 4,
                color: context.colorScheme.lightGreyColor.withAlpha(60),
              ),
              itemBuilder: (context, index) {
                if (showOwner) {
                  if (index == 0) return _buildOwnerMember(_owner!);
                  return _buildMember(_team[index - 1], lang);
                }
                return _buildMember(_team[index], lang);
              },
            ),
          ),
          if (_team.isEmpty) ...[const SizedBox(height: 6), addTeamHint],
        ],
      ],
    );
  }

  Widget _buildMember(HandymanModel handyman, String lang) {
    final bool active = handyman.isActive;
    // Online = account switched on by the provider AND the handyman is
    // online on their own dashboard.
    final bool online = active && handyman.available;
    final String statusText = online
        ? _t('onlineLbl', 'Online')
        : _t('offlineLbl', 'Offline');
    final Color statusColor = online ? _green : _grey;

    return SizedBox(
      width: 80,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          StatusPillSwitch(
            value: online,
            width: 40,
            height: 20,
            onText: _t('onToggleLbl', 'ON'),
            offText: _t('offToggleLbl', 'OFF'),
            isBusy: _togglingIds.contains(handyman.id),
            onTap: () => _toggleHandyman(handyman),
          ),
          const SizedBox(height: 5),
          CustomText(
            handyman.usernameForLanguage(lang),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            textAlign: TextAlign.center,
            color: context.colorScheme.blackColor,
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: CustomText(
                  statusText,
                  fontSize: 10,
                  maxLines: 1,
                  color: context.colorScheme.lightGreyColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pill-shaped ON/OFF switch: green with the knob on the end side when on,
/// light grey with the knob on the start side when off.
class StatusPillSwitch extends StatelessWidget {
  const StatusPillSwitch({
    super.key,
    required this.value,
    required this.onTap,
    required this.onText,
    required this.offText,
    this.width = 44,
    this.height = 22,
    this.isBusy = false,
  });

  final bool value;
  final VoidCallback onTap;
  final String onText;
  final String offText;
  final double width;
  final double height;
  final bool isBusy;

  static const Color _onColor = Color(0xFF22A447);
  static const Color _offColor = Color(0xFFE5E7EB);

  @override
  Widget build(BuildContext context) {
    final double knob = height - 6;
    return GestureDetector(
      onTap: isBusy ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: isBusy ? 0.6 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: width,
          height: height,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? _onColor : _offColor,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Stack(
            children: [
              Align(
                alignment: value
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: height * 0.18),
                  child: Text(
                    value ? onText : offText,
                    style: TextStyle(
                      fontSize: height * 0.4,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: value ? Colors.white : const Color(0xFF6B7280),
                    ),
                  ),
                ),
              ),
              AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                alignment: value
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(40),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: isBusy
                      ? Padding(
                          padding: EdgeInsets.all(knob * 0.2),
                          child: const CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: _onColor,
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// TEMPORARY (UI check, 2026-12-27): true = every company sees the normal
/// Instant/Scheduled switches, even Ladies Cleaning ones. Set back to false.
const bool kQsPreviewNormalHome = false;

/// Ladies Cleaning companies: one switch for taking bookings (Quick Service
/// requests + online) and a Manage button for the Ladies Cleaning page.
class _ReceiveBookingsCard extends StatefulWidget {
  const _ReceiveBookingsCard({required this.summary, required this.onChanged});

  final QuickServiceSummary summary;
  final VoidCallback onChanged;

  @override
  State<_ReceiveBookingsCard> createState() => _ReceiveBookingsCardState();
}

class _ReceiveBookingsCardState extends State<_ReceiveBookingsCard> {
  bool _saving = false;

  Future<void> _toggle() async {
    final QuickServiceSummary s = widget.summary;
    if (_saving || s.suspended) return;
    setState(() => _saving = true);
    try {
      await QuickServiceRepository().update(isEnabled: !s.isEnabled);
      widget.onChanged();
    } catch (_) {
      if (mounted) {
        UiUtils.showMessage(context, 'somethingWentWrong'.translate(context: context), ToastificationType.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _manage() async {
    await Navigator.push(context, QuickServiceSettingsScreen.route());
    try {
      await QuickServiceRepository().summary();
    } catch (_) {}
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final QuickServiceSummary s = widget.summary;
    final Color accent = cs.accentColor;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [accent, Color.lerp(accent, Colors.black, 0.25)!],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
            child: Row(
              children: [
                Opacity(
                  opacity: s.suspended ? 0.5 : 1,
                  child: StatusPillSwitch(
                    value: s.isEnabled,
                    width: 60,
                    height: 30,
                    onText: 'onToggleLbl'.translate(context: context),
                    offText: 'offToggleLbl'.translate(context: context),
                    isBusy: _saving,
                    onTap: _toggle,
                  ),
                ),
                Container(
                  width: 1,
                  height: 30,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: Colors.white.withValues(alpha: 0.35),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        qsText(context, 'qsReceiveBookings'),
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.suspended ? qsText(context, 'qsSuspended') : qsText(context, 'qsReceiveBookingsHint'),
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.cleaning_services_rounded, color: Colors.white, size: 21),
                ),
              ],
            ),
          ),
          Material(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
            child: InkWell(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
              onTap: _manage,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    const Icon(Icons.tune_rounded, color: Colors.white, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${qsText(context, 'qsManage')} · ${qsText(context, 'qsTitle')}',
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (s.pending > 0)
                      Container(
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          qsFormat(context, 'qsPendingBadge', {'n': s.pending}),
                          style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
