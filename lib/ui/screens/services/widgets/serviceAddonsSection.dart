import 'package:edemand_partner/app/generalImports.dart';
import 'package:flutter/material.dart';

import '../../home/widgets/providerTeamStatusSection.dart'
    show StatusPillSwitch;

/// "Linked Add-ons (n)" line at the bottom of a service card. Opens the
/// add-ons that fit the service: the provider switches each on or off, sets a
/// price and can create their own. [readOnly] (handyman) only shows the ones
/// that are switched on.
class ServiceAddonsSection extends StatefulWidget {
  const ServiceAddonsSection({
    super.key,
    required this.service,
    this.readOnly = false,
  });

  final ServiceModel service;
  final bool readOnly;

  @override
  State<ServiceAddonsSection> createState() => _ServiceAddonsSectionState();
}

class _ServiceAddonsSectionState extends State<ServiceAddonsSection> {
  bool _open = false;

  /// Add-on being saved. One change at a time, so answers cannot cross.
  int? _busyId;

  List<ServiceAddon> get _addons => widget.service.addons ?? const [];

  Future<void> _set(
    final ServiceAddon addon, {
    required final bool isEnabled,
    final String? price,
  }) async {
    if (_busyId != null) return;
    final ServiceModel service = widget.service;
    setState(() => _busyId = addon.id);
    try {
      service.addons = await AddonRepository().setForService(
        serviceId: service.id ?? '',
        addonId: addon.id,
        isEnabled: isEnabled,
        price: price,
      );
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showError(final Object e) {
    if (!mounted) return;
    final String message = e.toString();
    UiUtils.showMessage(
      context,
      message.isEmpty ? 'somethingWentWrongTitle' : message,
      ToastificationType.error,
    );
  }

  Future<void> _editPrice(final ServiceAddon addon) async {
    if (_busyId != null) return;
    final dynamic price = await UiUtils.showModelBottomSheets(
      context: context,
      enableDrag: true,
      useSafeArea: true,
      child: _AddonPriceSheet(addon: addon),
    );
    if (price is! String || !mounted) return;
    await _set(addon, isEnabled: addon.isEnabled, price: price);
  }

  /// Creates an add-on, or edits the provider's own [addon].
  Future<void> _openForm([final ServiceAddon? addon]) async {
    if (_busyId != null) return;
    final dynamic saved = await UiUtils.showModelBottomSheets(
      context: context,
      enableDrag: true,
      useSafeArea: true,
      child: _AddonFormSheet(service: widget.service, addon: addon),
    );
    if (saved == true && mounted) _refreshOtherCards();
  }

  Future<void> _delete(final ServiceAddon addon) async {
    if (_busyId != null) return;
    bool confirmed = false;
    await UiUtils.showAnimatedDialog(
      context: context,
      child: Builder(
        builder: (final dialogContext) => ConfirmationDialog(
          title: addonText(context, 'deleteAddon'),
          description: addonText(context, 'deleteAddonNote'),
          confirmButtonName: 'delete',
          confirmButtonPressed: () {
            confirmed = true;
            Navigator.of(dialogContext).pop();
          },
        ),
      ),
    );
    if (!confirmed || !mounted) return;
    final ServiceModel service = widget.service;
    setState(() => _busyId = addon.id);
    try {
      await AddonRepository().delete(addon.id);
      service.addons = [
        for (final a in service.addons ?? const <ServiceAddon>[])
          if (a.id != addon.id) a,
      ];
      if (mounted) _refreshOtherCards();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// The same add-on can be offered for other services in the list too.
  void _refreshOtherCards() {
    setState(() {});
    unawaited(context.read<FetchServicesCubit>().refreshAddons());
  }

  @override
  Widget build(BuildContext context) {
    final int enabled = _addons.where((final a) => a.isEnabled).length;
    final List<ServiceAddon> shown = widget.readOnly
        ? _addons.where((final a) => a.isEnabled).toList()
        : _addons;
    if (widget.readOnly && shown.isEmpty) return const SizedBox.shrink();
    final Color muted = context.colorScheme.lightGreyColor;
    // Own tap target, so using the add-ons doesn't open the service details.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 24, thickness: 0.8, color: muted.withAlpha(60)),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = !_open),
            child: Row(
              children: [
                Icon(
                  Icons.add_circle_outline_rounded,
                  size: 20,
                  color: context.colorScheme.accentColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CustomText(
                    '${addonText(context, 'linkedAddons')} ($enabled)',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colorScheme.blackColor,
                  ),
                ),
                Icon(
                  _open
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: context.colorScheme.accentColor,
                ),
              ],
            ),
          ),
          if (_open) ...[
            const SizedBox(height: 4),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: CustomText(
                  addonText(context, 'noAddonsYet'),
                  fontSize: 13,
                  color: muted,
                ),
              ),
            for (final ServiceAddon addon in shown) _buildAddon(addon),
            if (!widget.readOnly) _buildCreateButton(),
          ],
        ],
      ),
    );
  }

  /// Card of one add-on: its name and actions on a tinted row, with the price
  /// and the switch below. The handyman only gets the top row with the price.
  Widget _buildAddon(final ServiceAddon addon) {
    final Color accent = context.colorScheme.accentColor;
    return Container(
      key: ValueKey('addon-${addon.id}'),
      margin: const EdgeInsets.only(top: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withAlpha(60)),
      ),
      child: Column(
        children: [
          Container(
            color: accent.withAlpha(25),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, size: 24, color: accent),
                const SizedBox(width: 10),
                Expanded(child: _buildName(addon)),
                if (widget.readOnly) ...[
                  const SizedBox(width: 8),
                  _buildPrice(addon),
                ] else if (addon.isOwn) ...[
                  const SizedBox(width: 8),
                  _buildAction(
                    Icons.edit_outlined,
                    addonText(context, 'editAddon'),
                    accent,
                    () => _openForm(addon),
                  ),
                  const SizedBox(width: 8),
                  _buildAction(
                    Icons.delete_outline,
                    addonText(context, 'deleteAddon'),
                    AppColors.redColor,
                    () => _delete(addon),
                  ),
                ],
              ],
            ),
          ),
          if (!widget.readOnly)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(child: _buildPrice(addon)),
                  const SizedBox(width: 12),
                  StatusPillSwitch(
                    value: addon.isEnabled,
                    width: 52,
                    height: 28,
                    onText: _toggleText('onToggleLbl', 'ON'),
                    offText: _toggleText('offToggleLbl', 'OFF'),
                    isBusy: _busyId == addon.id,
                    onTap: () => _set(addon, isEnabled: !addon.isEnabled),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildName(final ServiceAddon addon) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CustomText(
        addon.name,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        maxLines: 2,
        color: context.colorScheme.blackColor,
      ),
      if (addon.extraMinutes > 0)
        CustomText(
          '+${addon.extraMinutes} ${addonText(context, 'addonExtraMinutes')}',
          fontSize: 12,
          color: context.colorScheme.lightGreyColor,
        ),
      if (!addon.approved)
        CustomText(
          addonText(context, 'waitingApproval'),
          fontSize: 12,
          color: AppColors.pendingPaymentStatusColor,
        ),
    ],
  );

  String _toggleText(final String key, final String fallback) {
    final String value = key.translate(context: context);
    return value.isEmpty || value == key ? fallback : value;
  }

  Widget _buildPrice(final ServiceAddon addon) {
    final Widget price = CustomText(
      addon.price.toString().providerPriceFormat(context),
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: context.colorScheme.blackColor,
    );
    if (widget.readOnly) return price;
    return Semantics(
      button: true,
      label: addonText(context, 'addonPriceForService'),
      child: InkWell(
        onTap: () => _editPrice(addon),
        borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf6),
        child: CustomContainer(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          borderRadius: UiUtils.borderRadiusOf6,
          border: Border.all(
            color: context.colorScheme.lightGreyColor.withAlpha(80),
          ),
          child: Row(
            children: [
              Expanded(child: price),
              const SizedBox(width: 6),
              Icon(
                Icons.edit_outlined,
                size: 15,
                color: context.colorScheme.accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Outlined icon button, such as edit or delete.
  Widget _buildAction(
    final IconData icon,
    final String label,
    final Color color,
    final VoidCallback onTap,
  ) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: context.colorScheme.secondaryColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: color),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 36,
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    ),
  );

  Widget _buildCreateButton() {
    final Color accent = context.colorScheme.accentColor;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: accent.withAlpha(25),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _openForm,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 18, color: accent),
                const SizedBox(width: 6),
                Flexible(
                  child: CustomText(
                    addonText(context, 'createAddon'),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prices are typed without trailing zeros: 15, not 15.0.
String _plain(final double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

String? _priceError(final BuildContext context, final String? value) =>
    double.tryParse((value ?? '').trim()) == null
    ? addonText(context, 'enterValidPrice')
    : null;

final List<TextInputFormatter> _priceInput = [
  FilteringTextInputFormatter.allow(RegExp(r'^\d{0,8}\.?\d{0,2}')),
];

/// Frame of both sheets: title, content and one button, above the keyboard.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.children,
    required this.onSave,
    this.isBusy = false,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: BottomSheetLayout(
      title: title,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 5, 15, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ...children,
              const SizedBox(height: 10),
              CustomRoundedButton(
                buttonTitle: 'saveBtnLbl'.translate(context: context),
                showBorder: false,
                widthPercentage: 1,
                backgroundColor: context.colorScheme.accentColor,
                onTap: isBusy ? () {} : onSave,
                child: isBusy
                    ? CustomCircularProgressIndicator(
                        color: AppColors.whiteColors,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Returns the typed price, or '' for the default price.
class _AddonPriceSheet extends StatefulWidget {
  const _AddonPriceSheet({required this.addon});

  final ServiceAddon addon;

  @override
  State<_AddonPriceSheet> createState() => _AddonPriceSheetState();
}

class _AddonPriceSheetState extends State<_AddonPriceSheet> {
  final GlobalKey<FormState> _form = GlobalKey();
  late final TextEditingController _price = TextEditingController(
    text: _plain(widget.addon.price),
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
    title: widget.addon.name,
    onSave: () {
      if (_form.currentState!.validate()) {
        Navigator.of(context).pop(_price.text.trim());
      }
    },
    children: [
      Form(
        key: _form,
        child: CustomTextFormField(
          controller: _price,
          labelText: addonText(context, 'addonPriceForService'),
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: _priceInput,
          validator: (final v) => _priceError(context, v),
        ),
      ),
      if (widget.addon.price != widget.addon.defaultPrice)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: CustomText(
              '${addonText(context, 'useDefaultPrice')} (${widget.addon.defaultPrice.toString().providerPriceFormat(context)})',
              fontSize: 13,
              color: context.colorScheme.accentColor,
            ),
          ),
        ),
    ],
  );
}

/// Creates or edits the provider's own add-on. Returns true once saved.
class _AddonFormSheet extends StatefulWidget {
  const _AddonFormSheet({required this.service, this.addon});

  final ServiceModel service;
  final ServiceAddon? addon;

  @override
  State<_AddonFormSheet> createState() => _AddonFormSheetState();
}

class _AddonFormSheetState extends State<_AddonFormSheet> {
  final GlobalKey<FormState> _form = GlobalKey();

  /// Language whose name is being typed; starts with the app language.
  late String _code = HiveRepository.getCurrentLanguage()?.languageCode ?? 'en';

  /// One name per language code, so switching keeps what was typed.
  late final Map<String, TextEditingController> _names = {
    for (final MapEntry<String, String> e in _savedNames.entries)
      e.key: TextEditingController(text: e.value),
  };

  Map<String, String> get _savedNames {
    final ServiceAddon? addon = widget.addon;
    if (addon == null) return const {};
    return addon.names.isEmpty ? {_code: addon.name} : addon.names;
  }

  TextEditingController get _name =>
      _names.putIfAbsent(_code, TextEditingController.new);

  late final TextEditingController _price = TextEditingController(
    text: widget.addon == null ? '' : _plain(widget.addon!.defaultPrice),
  );
  late final TextEditingController _minutes = TextEditingController(
    text: '${widget.addon?.extraMinutes ?? 0}',
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final LanguageListCubit cubit = context.read<LanguageListCubit>();
    final LanguageListState state = cubit.state;
    // A single language can be the offline fallback, so ask again.
    if (state is! GetLanguageListInProgress &&
        (state is! GetLanguageListSuccess || state.languages.length < 2)) {
      cubit.getLanguageList();
    }
  }

  @override
  void dispose() {
    for (final TextEditingController name in _names.values) {
      name.dispose();
    }
    _price.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final result = await AddonRepository().save(
        serviceId: widget.service.id ?? '',
        addonId: widget.addon?.id,
        names: {
          for (final e in _names.entries)
            if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
        },
        price: _price.text.trim(),
        extraMinutes: _minutes.text.trim(),
      );
      widget.service.addons = result.addons;
      if (!mounted) return;
      UiUtils.showMessage(context, result.message, ToastificationType.success);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    }
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
    title: addonText(
      context,
      widget.addon == null ? 'createAddon' : 'editAddon',
    ),
    isBusy: _busy,
    onSave: _save,
    children: [
      Form(
        key: _form,
        child: Column(
          children: [
            _buildLanguageSwitch(),
            CustomTextFormField(
              key: ValueKey('addon-name-$_code'),
              controller: _name,
              labelText: addonText(context, 'addonName'),
              maxLength: 191,
              textCapitalization: TextCapitalization.sentences,
              // One language is enough; customers see it in the others too.
              validator: (final _) =>
                  _names.values.every((final n) => n.text.trim().isEmpty)
                  ? addonText(context, 'enterAddonName')
                  : null,
            ),
            CustomTextFormField(
              controller: _price,
              labelText: addonText(
                context,
                widget.addon == null ? 'addonPrice' : 'addonDefaultPrice',
              ),
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: _priceInput,
              validator: (final v) => _priceError(context, v),
            ),
            CustomTextFormField(
              controller: _minutes,
              labelText: addonText(context, 'extraMinutesLbl'),
              textInputType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (final v) {
                final int? minutes = int.tryParse((v ?? '').trim());
                return minutes == null || minutes > 1440
                    ? addonText(context, 'enterValidMinutes')
                    : null;
              },
            ),
          ],
        ),
      ),
    ],
  );

  /// Arabic / English buttons above the name.
  Widget _buildLanguageSwitch() =>
      BlocBuilder<LanguageListCubit, LanguageListState>(
        builder: (final context, final state) {
          final List<AppLanguage> languages = state is GetLanguageListSuccess
              ? state.languages
              : const [];
          if (languages.length < 2) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final AppLanguage language in languages)
                    _buildLanguageButton(language),
                ],
              ),
            ),
          );
        },
      );

  Widget _buildLanguageButton(final AppLanguage language) {
    final bool isSelected = language.languageCode == _code;
    final Color accent = context.colorScheme.accentColor;
    final Color muted = context.colorScheme.lightGreyColor;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => setState(() => _code = language.languageCode),
        child: Container(
          constraints: const BoxConstraints(minWidth: 80),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? accent : muted.withAlpha(40),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isSelected ? accent : muted),
          ),
          child: Text(
            language.languageName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected
                  ? AppColors.whiteColors
                  : context.colorScheme.blackColor,
            ),
          ),
        ),
      ),
    );
  }
}
