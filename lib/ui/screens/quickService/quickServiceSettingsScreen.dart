import 'package:edemand_partner/app/generalImports.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../home/widgets/providerTeamStatusSection.dart';
import 'quickServiceData.dart';
import 'quickServiceRequestScreen.dart';

/// Company controls for Ladies Cleaning – Quick Service. The company turns it
/// on/off, sets how many cleaners are free, and its days and hours. Prices,
/// areas, materials and the cleaner limit are set by the admin.
class QuickServiceSettingsScreen extends StatefulWidget {
  const QuickServiceSettingsScreen({super.key});

  static Route route() =>
      CupertinoPageRoute(builder: (final _) => const QuickServiceSettingsScreen());

  @override
  State<QuickServiceSettingsScreen> createState() =>
      _QuickServiceSettingsScreenState();
}

class _QuickServiceSettingsScreenState extends State<QuickServiceSettingsScreen> {
  final QuickServiceRepository _repo = QuickServiceRepository();
  QuickServiceSummary? _s;
  List<QuickServiceJob> _open = [];
  String? _error;
  bool _saving = false;

  // Edited, saved with "Save changes".
  Set<int> _days = {};
  String _start = '08:00';
  String _end = '20:00';
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
    QuickServiceEvents.incoming.addListener(_load);
  }

  @override
  void dispose() {
    QuickServiceEvents.incoming.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final QuickServiceSummary s = await _repo.summary();
      final List<QuickServiceJob> open = s.enrolled ? await _repo.requests() : [];
      if (!mounted) return;
      setState(() {
        _apply(s);
        _open = open.where((final j) => j.open).toList();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _apply(final QuickServiceSummary s) {
    _s = s;
    if (!_dirty) {
      _days = s.workingDays.toSet();
      _start = s.startTime.isEmpty ? '08:00' : s.startTime;
      _end = s.endTime.isEmpty ? '20:00' : s.endTime;
    }
  }

  Future<void> _update({
    final bool? isEnabled,
    final int? cleaners,
    final bool? hasMaterials,
    final bool schedule = false,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final QuickServiceSummary s = await _repo.update(
        isEnabled: isEnabled,
        cleaners: cleaners,
        hasMaterials: hasMaterials,
        workingDays: schedule ? (_days.toList()..sort()) : null,
        startTime: schedule ? _start : null,
        endTime: schedule ? _end : null,
      );
      if (!mounted) return;
      if (schedule) _dirty = false;
      setState(() => _apply(s));
      if (schedule) {
        UiUtils.showMessage(context, qsText(context, 'qsSaved'), ToastificationType.success);
      }
    } catch (e) {
      if (mounted) UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _pickTime(final bool start) async {
    final List<String> p = (start ? _start : _end).split(':');
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 8, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0),
    );
    if (t == null || !mounted) return;
    final String v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (start) {
        _start = v;
      } else {
        _end = v;
      }
      _dirty = true;
    });
  }

  ColorScheme get cs => Theme.of(context).colorScheme;

  @override
  Widget build(final BuildContext context) => Scaffold(
    backgroundColor: cs.primaryColor,
    appBar: AppBar(
      backgroundColor: cs.secondaryColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: cs.blackColor),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(qsText(context, 'qsTitle'), fontSize: 17, fontWeight: FontWeight.w800, color: cs.blackColor),
          CustomText(qsText(context, 'qsSubtitle'), fontSize: 12, color: cs.lightGreyColor),
        ],
      ),
    ),
    body: _s == null
        ? Center(
            child: _error == null
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: CustomText(_error!, textAlign: TextAlign.center, color: cs.blackColor),
                  ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: _content(_s!),
            ),
          ),
  );

  List<Widget> _content(final QuickServiceSummary s) => [
    _statusCard(s),
    if (s.suspended || (s.isEnabled && !s.isOnline) || (s.isEnabled && s.cleaners == 0)) ...[
      const SizedBox(height: 10),
      _warning(
        s.suspended
            ? qsText(context, 'qsSuspendedBody')
            : !s.isOnline
            ? qsText(context, 'qsOffline')
            : qsText(context, 'qsNoCleaners'),
      ),
    ],
    if (_open.isNotEmpty) ...[
      const SizedBox(height: 18),
      _title(qsText(context, 'qsOpenRequests')),
      for (final j in _open) _openTile(j),
    ],
    const SizedBox(height: 18),
    _title(qsText(context, 'qsAvailableCleaners')),
    _cleanersCard(s),
    const SizedBox(height: 18),
    _title(qsText(context, 'qsMaterials')),
    _materialsCard(s),
    const SizedBox(height: 18),
    _title(qsText(context, 'qsWorkingDays')),
    _daysCard(),
    const SizedBox(height: 18),
    _title(qsText(context, 'qsWorkingHours')),
    _hoursCard(),
    if (_dirty) ...[
      const SizedBox(height: 14),
      SizedBox(
        height: 52,
        child: ElevatedButton(
          onPressed: _saving || _days.isEmpty ? null : () => _update(schedule: true),
          style: ElevatedButton.styleFrom(
            backgroundColor: cs.accentColor,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            qsText(context, 'qsSave'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
      ),
    ],
    const SizedBox(height: 18),
    _title(qsText(context, 'qsLast30')),
    _statsRow(s),
    const SizedBox(height: 18),
    _title(qsText(context, 'qsSetByAdmin'), icon: Icons.lock_outline_rounded),
    _adminCard(s),
  ];

  Widget _card({required final Widget child, final EdgeInsets padding = const EdgeInsets.all(16), final Color? color}) =>
      Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? cs.secondaryColor,
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      );

  Widget _title(final String text, {final IconData? icon}) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
    child: Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 16, color: cs.lightGreyColor), const SizedBox(width: 6)],
        CustomText(text, fontSize: 14, fontWeight: FontWeight.w700, color: cs.blackColor),
      ],
    ),
  );

  Widget _statusCard(final QuickServiceSummary s) {
    final bool on = s.isEnabled && !s.suspended;
    final Color accent = cs.accentColor;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: on ? accent : cs.secondaryColor,
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: on ? Colors.white.withValues(alpha: 0.2) : accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.bolt_rounded, color: on ? Colors.white : accent, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(qsText(context, 'qsTitle'), fontSize: 17, fontWeight: FontWeight.w800, color: on ? Colors.white : cs.blackColor, maxLines: 1),
                const SizedBox(height: 2),
                CustomText(
                  s.suspended
                      ? qsText(context, 'qsSuspended')
                      : s.isEnabled
                      ? qsText(context, 'qsReceiving')
                      : qsText(context, 'qsPaused'),
                  fontSize: 12.5,
                  maxLines: 1,
                  color: on ? Colors.white.withValues(alpha: 0.9) : cs.lightGreyColor,
                ),
              ],
            ),
          ),
          Opacity(
            opacity: s.suspended ? 0.5 : 1,
            child: StatusPillSwitch(
              value: s.isEnabled,
              width: 60,
              height: 30,
              onText: 'onToggleLbl'.translate(context: context),
              offText: 'offToggleLbl'.translate(context: context),
              isBusy: _saving,
              onTap: () {
                if (s.suspended || _saving) return;
                _update(isEnabled: !s.isEnabled);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _warning(final String text) => _card(
    color: AppColors.orangeColor.withValues(alpha: 0.12),
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, color: AppColors.orangeColor),
        const SizedBox(width: 10),
        Expanded(child: CustomText(text, fontSize: 13, color: cs.blackColor)),
      ],
    ),
  );

  Widget _openTile(final QuickServiceJob j) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      onTap: () async {
        await QuickServiceRequestScreen.show(j.id);
        if (mounted) await _load();
      },
      borderRadius: BorderRadius.circular(18),
      child: _card(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: qsPink.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.notifications_active_rounded, color: qsPink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    '${j.cleaners} × ${qsFormat(context, 'qsHrs', {'n': j.hours})}${j.withMaterials ? ' · ${qsText(context, 'qsWith')}' : ''}',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.blackColor,
                  ),
                  CustomText(
                    [j.area, j.bookingType == 'now' ? qsText(context, 'qsNow') : '${j.date} ${j.time}'].where((final e) => e.isNotEmpty).join(' · '),
                    fontSize: 12,
                    color: cs.lightGreyColor,
                  ),
                ],
              ),
            ),
            CustomText(j.money(j.earnings), fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.greenColor),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: cs.lightGreyColor),
          ],
        ),
      ),
    ),
  );

  Widget _materialsCard(final QuickServiceSummary s) => _card(
    child: Row(
      children: [
        Icon(Icons.inventory_2_outlined, color: cs.accentColor, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: CustomText(
            s.hasMaterials ? qsText(context, 'qsMaterialsYes') : qsText(context, 'qsMaterialsNo'),
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: cs.blackColor,
          ),
        ),
        const SizedBox(width: 8),
        StatusPillSwitch(
          value: s.hasMaterials,
          width: 60,
          height: 30,
          onText: 'onToggleLbl'.translate(context: context),
          offText: 'offToggleLbl'.translate(context: context),
          isBusy: _saving,
          onTap: () {
            if (_saving) return;
            _update(hasMaterials: !s.hasMaterials);
          },
        ),
      ],
    ),
  );

  Widget _cleanersCard(final QuickServiceSummary s) => _card(
    child: Row(
      children: [
        Icon(Icons.groups_rounded, color: cs.accentColor, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText('${s.cleaners}', fontSize: 24, fontWeight: FontWeight.w800, color: cs.blackColor),
            ],
          ),
        ),
        _step(Icons.remove_rounded, s.cleaners > 0 && !_saving, () => _update(cleaners: s.cleaners - 1)),
        const SizedBox(width: 10),
        _step(Icons.add_rounded, s.cleaners < s.maxCleaners && !_saving, () => _update(cleaners: s.cleaners + 1)),
      ],
    ),
  );

  Widget _step(final IconData icon, final bool enabled, final VoidCallback onTap) => InkWell(
    onTap: enabled ? onTap : null,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: enabled ? cs.accentColor.withValues(alpha: 0.12) : cs.primaryColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: enabled ? cs.accentColor : cs.lightGreyColor),
    ),
  );

  Widget _daysCard() {
    final bool ar = Localizations.localeOf(context).languageCode == 'ar';
    return _card(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (int d = 0; d < 7; d++)
            InkWell(
              onTap: () => setState(() {
                _days.contains(d) ? _days.remove(d) : _days.add(d);
                _dirty = true;
              }),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 58,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _days.contains(d) ? cs.accentColor : cs.primaryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: CustomText(
                    ar ? qsDayNames[d].$2 : qsDayNames[d].$1,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _days.contains(d) ? Colors.white : cs.blackColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hoursCard() => _card(
    child: Row(
      children: [
        Expanded(child: _timeBox(qsText(context, 'qsFrom'), _start, () => _pickTime(true))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Icon(Icons.arrow_forward_rounded, color: cs.lightGreyColor),
        ),
        Expanded(child: _timeBox(qsText(context, 'qsTo'), _end, () => _pickTime(false))),
      ],
    ),
  );

  Widget _timeBox(final String label, final String value, final VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: cs.primaryColor, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(label, fontSize: 11.5, color: cs.lightGreyColor),
                CustomText(value, fontSize: 18, fontWeight: FontWeight.w800, color: cs.blackColor),
              ],
            ),
          ),
          Icon(Icons.access_time_rounded, size: 20, color: cs.accentColor),
        ],
      ),
    ),
  );

  Widget _statsRow(final QuickServiceSummary s) => Row(
    children: [
      _statBox('${s.received}', qsText(context, 'qsReceived'), cs.accentColor),
      const SizedBox(width: 10),
      _statBox('${s.accepted}', qsText(context, 'qsAccepted'), AppColors.greenColor),
      const SizedBox(width: 10),
      _statBox('${s.missed}', qsText(context, 'qsMissed'), AppColors.orangeColor),
    ],
  );

  Widget _statBox(final String value, final String label, final Color color) => Expanded(
    child: _card(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        children: [
          CustomText(value, fontSize: 22, fontWeight: FontWeight.w800, color: color),
          CustomText(label, fontSize: 12, color: cs.lightGreyColor),
        ],
      ),
    ),
  );

  Widget _adminCard(final QuickServiceSummary s) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _info(Icons.map_outlined, qsText(context, 'qsCoverage'), s.areas.isEmpty ? qsText(context, 'qsAllAreas') : s.areas.join(', ')),
        const Divider(height: 22),
        _info(
          Icons.sell_outlined,
          qsText(context, 'qsRates'),
          '${qsText(context, 'qsWithout')}: ${s.money(s.rateWithout)}\n${qsText(context, 'qsWith')}: ${s.money(s.rateWith)}',
        ),
        if (s.commission > 0) ...[
          const SizedBox(height: 10),
          CustomText(
            qsFormat(context, 'qsCommission', {'p': s.commission.toStringAsFixed(s.commission % 1 == 0 ? 0 : 1)}),
            fontSize: 12,
            color: cs.lightGreyColor,
          ),
        ],
      ],
    ),
  );

  Widget _info(final IconData icon, final String label, final String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: cs.accentColor),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomText(label, fontSize: 12, color: cs.lightGreyColor),
            const SizedBox(height: 2),
            CustomText(value, fontSize: 13.5, fontWeight: FontWeight.w600, color: cs.blackColor),
          ],
        ),
      ),
    ],
  );
}

/// Home screen card; shows nothing for companies the admin has not added.
class QuickServiceHomeCard extends StatefulWidget {
  const QuickServiceHomeCard({super.key});

  @override
  State<QuickServiceHomeCard> createState() => QuickServiceHomeCardState();
}

class QuickServiceHomeCardState extends State<QuickServiceHomeCard> {
  QuickServiceSummary? _s;

  @override
  void initState() {
    super.initState();
    refresh();
    QuickServiceEvents.incoming.addListener(refresh);
  }

  @override
  void dispose() {
    QuickServiceEvents.incoming.removeListener(refresh);
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final QuickServiceSummary s = await QuickServiceRepository().summary();
      if (mounted) setState(() => _s = s);
    } catch (_) {
      // No card.
    }
  }

  @override
  Widget build(final BuildContext context) {
    final QuickServiceSummary? s = _s;
    // Ladies Cleaning companies get the "Receive Bookings" card at the top instead.
    if (s == null || !s.enrolled || (s.quickServiceOnly && !kQsPreviewNormalHome)) return const SizedBox.shrink();
    final ColorScheme cs = Theme.of(context).colorScheme;
    final bool on = s.live;
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 4),
      child: Material(
        color: cs.secondaryColor,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await Navigator.push(context, QuickServiceSettingsScreen.route());
            if (mounted) await refresh();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: qsPink.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.bolt_rounded, color: qsPink, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CustomText(qsText(context, 'qsTitle'), fontSize: 15, fontWeight: FontWeight.w800, color: cs.blackColor),
                          if (s.pending > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: cs.accentColor, borderRadius: BorderRadius.circular(10)),
                              child: Text(
                                qsFormat(context, 'qsPendingBadge', {'n': s.pending}),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: on ? AppColors.greenColor : cs.lightGreyColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CustomText(
                              s.suspended
                                  ? qsText(context, 'qsSuspended')
                                  : on
                                  ? '${qsText(context, 'qsReceiving')} · ${s.cleaners}/${s.maxCleaners}'
                                  : qsText(context, 'qsPaused'),
                              fontSize: 12,
                              color: cs.lightGreyColor,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CustomText(qsText(context, 'qsManage'), fontSize: 13, fontWeight: FontWeight.w700, color: cs.accentColor),
                Icon(Icons.chevron_right_rounded, color: cs.accentColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
