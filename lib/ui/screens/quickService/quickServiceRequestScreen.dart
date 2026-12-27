import 'package:edemand_partner/app/generalImports.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'quickServiceData.dart';

/// Full-screen alert for a new Ladies Cleaning – Quick Service request:
/// area, time, cleaners, hours, materials, earnings and a countdown, with
/// Accept / Decline. The first company to accept gets the booking.
class QuickServiceRequestScreen extends StatefulWidget {
  const QuickServiceRequestScreen({required this.requestId, super.key});

  final String requestId;

  static Route route(final String requestId) => PageRouteBuilder(
    opaque: true,
    pageBuilder: (final _, final _, final _) =>
        QuickServiceRequestScreen(requestId: requestId),
    transitionsBuilder: (final _, final a, final _, final child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic))
          .animate(a),
      child: child,
    ),
  );

  /// Opens the alert unless it is already on screen.
  static Future<void> show(final String requestId) async {
    if (requestId.isEmpty || QuickServiceEvents.showing == requestId) return;
    await UiUtils.rootNavigatorKey.currentState?.push(route(requestId));
  }

  @override
  State<QuickServiceRequestScreen> createState() =>
      _QuickServiceRequestScreenState();
}

enum _Stage { loading, open, accepting, won, taken, closed, error }

class _QuickServiceRequestScreenState extends State<QuickServiceRequestScreen>
    with SingleTickerProviderStateMixin {
  final QuickServiceRepository _repo = QuickServiceRepository();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  QuickServiceJob? _job;
  _Stage _stage = _Stage.loading;
  String _message = '';
  String? _orderId;
  int _secondsLeft = 0;
  int _total = 1;
  Timer? _tick;
  bool _declining = false;

  @override
  void initState() {
    super.initState();
    QuickServiceEvents.showing = widget.requestId;
    QuickServiceEvents.closed.addListener(_onClosed);
    HapticFeedback.heavyImpact();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (final _) {
      if (!mounted || _stage != _Stage.open) return;
      if (_secondsLeft <= 1) {
        setState(() {
          _secondsLeft = 0;
          _stage = _Stage.closed;
        });
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    if (QuickServiceEvents.showing == widget.requestId) {
      QuickServiceEvents.showing = null;
    }
    QuickServiceEvents.closed.removeListener(_onClosed);
    _tick?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _onClosed() {
    if (QuickServiceEvents.closed.value == widget.requestId &&
        mounted &&
        _stage == _Stage.open) {
      setState(() => _stage = _Stage.taken);
    }
  }

  Future<void> _load() async {
    try {
      final QuickServiceJob job = await _repo.request(widget.requestId);
      if (!mounted) return;
      setState(() {
        _job = job;
        _secondsLeft = job.secondsLeft;
        _total = max(job.secondsLeft, 1);
        if (job.open) {
          _stage = _Stage.open;
        } else if (job.orderId != null) {
          _orderId = job.orderId;
          _stage = _Stage.won;
        } else {
          _stage = job.myStatus == 'lost' ? _Stage.taken : _Stage.closed;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _stage = _Stage.error;
          _message = e.toString();
        });
      }
    }
  }

  Future<void> _accept() async {
    if (_stage != _Stage.open) return;
    HapticFeedback.mediumImpact();
    setState(() => _stage = _Stage.accepting);
    try {
      final QuickServiceAcceptResult r = await _repo.accept(widget.requestId);
      if (!mounted) return;
      setState(() {
        _message = r.message;
        _orderId = r.orderId;
        _stage = r.won ? _Stage.won : _Stage.taken;
      });
      if (r.won) HapticFeedback.heavyImpact();
    } catch (e) {
      if (!mounted) return;
      setState(() => _stage = _Stage.open);
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
      await _load();
    }
  }

  Future<void> _decline() async {
    if (_declining) return;
    setState(() => _declining = true);
    try {
      await _repo.decline(widget.requestId);
    } catch (_) {
      // Closed anyway; the request simply times out for this company.
    }
    if (mounted) Navigator.pop(context);
  }

  void _openBooking() {
    final String? id = _orderId;
    Navigator.pop(context);
    if (id == null) return;
    UiUtils.rootNavigatorKey.currentState?.pushNamed(
      Routes.bookingDetails,
      arguments: {'bookingId': id},
    );
  }

  @override
  Widget build(final BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.accentColor;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: _stage != _Stage.accepting,
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.primaryColor,
          body: Column(
            children: [
              _header(accent),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(final Color accent) {
    final bool live = _stage == _Stage.open || _stage == _Stage.accepting;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 10, 20, 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent, Color.lerp(accent, Colors.black, 0.25)!],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt_rounded, color: Colors.white, size: 15),
                    const SizedBox(width: 3),
                    Text(
                      qsText(context, 'qsTag'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (!live || _stage == _Stage.open)
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (live) _countdown() else const SizedBox(height: 8),
          const SizedBox(height: 14),
          Text(
            qsText(context, 'qsNewRequest'),
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            qsText(context, 'qsFirstWins'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _countdown() {
    final double progress = (_secondsLeft / _total).clamp(0, 1).toDouble();
    final bool urgent = _secondsLeft <= 30;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (final _, final child) => Transform.scale(
        scale: urgent ? 1 + _pulse.value * 0.05 : 1,
        child: child,
      ),
      child: SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: AlwaysStoppedAnimation(urgent ? const Color(0xFFFFD166) : Colors.white),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    qsText(context, 'qsExpiresIn'),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    switch (_stage) {
      case _Stage.loading:
        return const Center(child: CircularProgressIndicator());
      case _Stage.error:
        return _result(Icons.error_outline_rounded, Colors.red, qsText(context, 'qsClosedTitle'), _message);
      case _Stage.won:
        return _result(
          Icons.check_circle_rounded,
          AppColors.greenColor,
          qsText(context, 'qsWonTitle'),
          [
            if (_orderId != null) qsFormat(context, 'qsWonBody', {'id': _orderId!}),
            if (_job != null && _job!.paymentMethod != 'cod') qsText(context, 'qsWaitingPayment'),
          ].join('\n\n'),
          primary: qsText(context, 'qsOpenBooking'),
          onPrimary: _openBooking,
        );
      case _Stage.taken:
        return _result(
          Icons.flash_off_rounded,
          AppColors.orangeColor,
          qsText(context, 'qsTakenTitle'),
          qsText(context, 'qsTakenBody'),
        );
      case _Stage.closed:
        return _result(
          Icons.timer_off_outlined,
          Theme.of(context).colorScheme.lightGreyColor,
          qsText(context, 'qsClosedTitle'),
          qsText(context, 'qsClosedBody'),
        );
      case _Stage.open:
      case _Stage.accepting:
        return _details(_job!);
    }
  }

  Widget _details(final QuickServiceJob job) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cs.secondaryColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CustomText(qsText(context, 'qsYouEarn'), fontSize: 13, color: cs.lightGreyColor),
                          const SizedBox(height: 4),
                          CustomText(
                            job.money(job.earnings),
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.greenColor,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: cs.primaryColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: CustomText(
                        job.paymentMethod == 'cod' ? qsText(context, 'qsCash') : qsText(context, 'qsOnline'),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.blackColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _stat(Icons.groups_rounded, '${job.cleaners}', qsText(context, 'qsCleaners')),
                  const SizedBox(width: 10),
                  _stat(Icons.schedule_rounded, '${job.hours}', qsText(context, 'qsHours')),
                  const SizedBox(width: 10),
                  _stat(
                    Icons.inventory_2_outlined,
                    job.withMaterials ? qsText(context, 'qsYes') : qsText(context, 'qsNo'),
                    qsText(context, 'qsMaterialsShort'),
                    highlight: job.withMaterials,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.secondaryColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _line(
                      Icons.event_rounded,
                      qsText(context, 'qsWhen'),
                      job.bookingType == 'now' ? '${qsText(context, 'qsNow')} · ${job.time}' : '${job.date} · ${job.time}',
                    ),
                    const Divider(height: 22),
                    _line(
                      Icons.location_on_outlined,
                      qsText(context, 'qsArea'),
                      [
                        job.area,
                        if (job.distanceKm != null) qsFormat(context, 'qsAway', {'km': job.distanceKm!.toStringAsFixed(1)}),
                      ].where((final s) => s.isNotEmpty).join(' · '),
                    ),
                    if (job.notes.isNotEmpty) ...[
                      const Divider(height: 22),
                      _line(Icons.sticky_note_2_outlined, qsText(context, 'qsNotes'), job.notes),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 14 + MediaQuery.paddingOf(context).bottom),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _stage == _Stage.open && !_declining ? _decline : null,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: cs.lightGreyColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(
                      qsText(context, 'qsDecline'),
                      style: TextStyle(color: cs.blackColor, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _stage == _Stage.open ? _accept : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.greenColor,
                      disabledBackgroundColor: AppColors.greenColor.withValues(alpha: 0.6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _stage == _Stage.accepting
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_rounded, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                qsText(context, 'qsAccept'),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stat(final IconData icon, final String value, final String label, {final bool highlight = false}) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: highlight ? cs.accentColor.withValues(alpha: 0.1) : cs.secondaryColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: cs.accentColor),
            const SizedBox(height: 6),
            CustomText(value, fontSize: 20, fontWeight: FontWeight.w800, color: cs.blackColor),
            CustomText(label, fontSize: 12, color: cs.lightGreyColor),
          ],
        ),
      ),
    );
  }

  Widget _line(final IconData icon, final String label, final String value) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: cs.accentColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(label, fontSize: 12, color: cs.lightGreyColor),
              const SizedBox(height: 2),
              CustomText(value, fontSize: 14, fontWeight: FontWeight.w600, color: cs.blackColor, maxLines: 4),
            ],
          ),
        ),
      ],
    );
  }

  Widget _result(
    final IconData icon,
    final Color color,
    final String title,
    final String body, {
    final String? primary,
    final VoidCallback? onPrimary,
  }) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 58, color: color),
          ),
          const SizedBox(height: 20),
          CustomText(title, fontSize: 22, fontWeight: FontWeight.w800, color: cs.blackColor, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          CustomText(body, fontSize: 14, color: cs.lightGreyColor, textAlign: TextAlign.center),
          const Spacer(),
          if (primary != null) ...[
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: onPrimary,
                style: ElevatedButton.styleFrom(
                  backgroundColor: cs.accentColor,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(primary, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            height: 54,
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(qsText(context, 'qsClose'), style: TextStyle(color: cs.blackColor, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
