import 'package:edemand_partner/ui/widgets/unreadChatCounterBadgeContainer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

/// "More" tab (replaces the old arrow button + pop-up sheet), laid out like
/// the client mockup: profile card, Financial, grouped compact lists, and
/// Settings / Help & Support entries that open their own option lists.
class MoreScreen extends StatefulWidget {
  const MoreScreen({
    super.key,
    required this.role,
    this.scrollController,
    this.supportUnreadCount,
    this.onSupportChatRead,
  });

  final AppUserRole role;
  final ScrollController? scrollController;
  final ValueListenable<int>? supportUnreadCount;
  final VoidCallback? onSupportChatRead;

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

/// [label] is a FinanceText key when [own] is true, else a server label key.
typedef _Item = ({String action, IconData icon, String label, bool own});

class _MoreScreenState extends State<MoreScreen> {
  bool get _isProvider => widget.role == AppUserRole.provider;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      try {
        context.read<GetVerificationStatusCubit>().fetch();
      } catch (_) {}
    });
  }

  List<(String, List<_Item>)> _groups(bool subscriptions) {
    if (!_isProvider) {
      return [
        ('businessManagement', const [
          (action: 'serviceTab', icon: Icons.handyman_outlined, label: 'serviceTab', own: false),
          (action: 'reviewsTitleLbl', icon: Icons.star_border_rounded, label: 'reviews', own: true),
        ]),
      ];
    }
    return [
      ('businessManagement', const [
        (action: 'manageHandymenLbl', icon: Icons.group_outlined, label: 'manageTeam', own: true),
        (action: 'slotManagement', icon: Icons.calendar_month_outlined, label: 'slotManagement', own: false),
        (action: 'jobRequests', icon: Icons.work_outline_rounded, label: 'jobRequests', own: true),
      ]),
      ('marketing', [
        (action: 'promoCodeLbl', icon: Icons.local_offer_outlined, label: 'promoCodes', own: true),
        (action: 'reviewsTitleLbl', icon: Icons.star_border_rounded, label: 'reviews', own: true),
        (action: 'seo', icon: Icons.trending_up_rounded, label: 'seoLbl', own: true),
        if (subscriptions)
          (action: 'subscriptions', icon: Icons.layers_outlined, label: 'subscriptionsLbl', own: true),
      ]),
    ];
  }

  List<_Item> get _settingsItems => [
        (action: 'notifications', icon: Icons.notifications_none_rounded, label: 'notifications', own: false),
        (action: 'languageLbl', icon: Icons.translate_rounded, label: 'languageLbl', own: false),
        (action: 'darkThemeLbl', icon: Icons.dark_mode_outlined, label: 'darkThemeLbl', own: false),
        (action: 'changePassword', icon: Icons.lock_outline_rounded, label: 'changePassword', own: false),
        if (_isProvider)
          (action: 'deleteAccount', icon: Icons.delete_outline_rounded, label: 'deleteAccount', own: false),
      ];

  List<_Item> get _helpItems => [
        if (_isProvider) (action: 'support', icon: Icons.support_agent_rounded, label: 'support', own: false),
        (action: 'aboutUs', icon: Icons.info_outline_rounded, label: 'aboutUs', own: false),
        (action: 'contactUs', icon: Icons.mail_outline_rounded, label: 'contactUs', own: false),
        (action: 'customPagesLbl', icon: Icons.description_outlined, label: 'customPagesLbl', own: false),
        (action: 'shareApp', icon: Icons.share_outlined, label: 'shareApp', own: false),
      ];

  @override
  Widget build(BuildContext context) {
    final subscriptions = _isProvider && context.watch<FetchSystemSettingsCubit>().subscriptionsEnabled;
    return Scaffold(
      backgroundColor: context.colorScheme.primaryColor,
      appBar: UiUtils.getSimpleAppBar(
        context: context,
        title: FinanceText.t('more'),
        isLeadingIconEnable: false,
      ),
      body: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          _isProvider ? _providerHeader() : _handymanHeader(),
          if (_isProvider) ...[
            _gap,
            _financialTile(),
          ],
          for (final g in _groups(subscriptions)) ...[
            _gap,
            _section(g.$1, g.$2),
          ],
          _gap,
          _section('settings', _settingsItems),
          _gap,
          _section('helpSupport', _helpItems),
          _gap,
          _sectionCard(child: _row((action: 'logoutLbl', icon: Icons.logout_rounded, label: 'logout', own: true))),
        ],
      ),
    );
  }

  static const Widget _gap = SizedBox(height: 16);

  /// White rounded card shell, same as the customer app's profile screen.
  Widget _sectionCard({required Widget child, EdgeInsetsGeometry? padding}) => Container(
        padding: padding ?? const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.colorScheme.secondaryColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );

  /// Card with a title + hairline divider, then its rows spaced 12 apart.
  Widget _section(String titleKey, List<_Item> items) => _sectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(FinanceText.t(titleKey),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.colorScheme.blackColor)),
            const SizedBox(height: 8),
            Container(height: 1, color: context.colorScheme.lightGreyColor.withValues(alpha: 0.2)),
            const SizedBox(height: 8),
            for (int i = 0; i < items.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 12),
                child: _row(items[i]),
              ),
          ],
        ),
      );

  String _text(_Item item) {
    if (item.own) return FinanceText.t(item.label);
    return item.label.translate(context: context);
  }

  Widget _row(_Item item, {bool highlight = false}) {
    final danger = item.action == 'logoutLbl' || item.action == 'deleteAccount';
    final isTheme = item.action == 'darkThemeLbl';
    final isLanguage = item.action == 'languageLbl';
    final Color iconColor = danger
        ? AppColors.redColor
        : highlight
            ? Colors.white
            : context.colorScheme.blackColor;
    final Color bubble = danger
        ? AppColors.redColor.withValues(alpha: 0.1)
        : highlight
            ? context.colorScheme.accentColor
            : context.colorScheme.primaryColor;
    Widget? badge;
    if (item.action == 'jobRequests') {
      final n = int.tryParse(UiUtils.customRequestCounter) ?? 0;
      if (n > 0) badge = UnreadChatCounterBadgeContainer(count: n, padding: 4, fontSize: 10, margin: null);
    } else if (item.action == 'support' && widget.supportUnreadCount != null) {
      badge = ValueListenableBuilder<int>(
        valueListenable: widget.supportUnreadCount!,
        builder: (_, count, _) => count > 0
            ? UnreadChatCounterBadgeContainer(count: count, padding: 4, fontSize: 10, margin: null)
            : const SizedBox.shrink(),
      );
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: isTheme ? null : () => _onItemTap(item.action),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: bubble, shape: BoxShape.circle),
            child: Icon(item.icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_text(item),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
                  color: danger ? AppColors.redColor : context.colorScheme.blackColor,
                )),
          ),
          if (badge != null) badge,
          if (isLanguage && HiveRepository.getCurrentLanguage() != null)
            Text(HiveRepository.getCurrentLanguage()!.languageName,
                style: TextStyle(fontSize: 12, color: context.colorScheme.lightGreyColor)),
          if (isTheme)
            Switch.adaptive(
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              activeTrackColor: context.colorScheme.accentColor,
              value: context.watch<AppThemeCubit>().state.appTheme == AppTheme.dark,
              onChanged: (_) => context.read<AppThemeCubit>().toggleTheme(),
            )
          else if (!isLanguage)
            Icon(isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                size: 24, color: danger ? AppColors.redColor : context.colorScheme.blackColor),
        ],
      ),
    );
  }

  Widget _financialTile() {
    return Padding(
      padding: EdgeInsets.zero,
      child: Material(
        color: context.colorScheme.accentColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).pushNamed(Routes.financialHub),
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(FinanceText.t('financial'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _providerHeader() {
    final details = context.watch<ProviderDetailsCubit>().providerDetails;
    final name = details.providerInformation?.getTranslatedUsername(
          HiveRepository.getCurrentLanguage()?.languageCode ?? 'en',
        ) ??
        '';
    return _profileCard(
      name: name,
      subtitle: FinanceText.t('serviceProvider'),
      imageUrl: details.user?.image ?? '',
      onTap: () => Navigator.pushNamed(context, Routes.registration, arguments: {'isEditing': true}),
      trailing: _verifyButton(),
    );
  }

  Widget _handymanHeader() {
    return BlocBuilder<HandymanProfileCubit, HandymanProfileState>(
      builder: (context, state) {
        final profile = state.currentProfile;
        return _profileCard(
          name: profile?.username ?? '',
          subtitle: profile?.email ?? '',
          imageUrl: profile?.image ?? '',
          onTap: () {
            if (profile != null) Navigator.pushNamed(context, Routes.handymanEditProfile, arguments: profile);
          },
        );
      },
    );
  }

  Widget _profileCard({
    required String name,
    required String subtitle,
    required String imageUrl,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Material(
        color: context.colorScheme.secondaryColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: imageUrl.isNotEmpty
                        ? CustomCachedNetworkImage(imageUrl: imageUrl)
                        : Container(
                            color: context.colorScheme.accentColor.withValues(alpha: 0.12),
                            alignment: Alignment.center,
                            child: Text(
                              name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: context.colorScheme.accentColor,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w500, color: context.colorScheme.blackColor)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: context.colorScheme.lightGreyColor)),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _verifyButton() {
    return BlocBuilder<GetVerificationStatusCubit, GetVerificationStatusState>(
      builder: (context, state) {
        final status = state is GetVerificationStatusSuccess ? state.status.status : VerificationRequestStatus.none;
        final (IconData icon, Color color, String label) = switch (status) {
          VerificationRequestStatus.approved => (Icons.verified_rounded, Colors.green.shade700, 'verifiedLbl'),
          VerificationRequestStatus.pending => (Icons.hourglass_top_rounded, Colors.orange.shade800, 'pending'),
          VerificationRequestStatus.disapproved => (Icons.error_outline_rounded, AppColors.redColor, 'rejected'),
          VerificationRequestStatus.none => (Icons.verified_outlined, context.colorScheme.accentColor, 'verifyLbl'),
        };
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => Navigator.pushNamed(context, Routes.providerVerification),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 4),
                Text(label.translate(context: context),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
              ],
            ),
          ),
        );
      },
    );
  }

  void _onItemTap(String name) {
    final nav = Navigator.of(context);
    switch (name) {
      case '_financial':
        nav.pushNamed(Routes.financialHub);
      case 'jobRequests':
        nav.pushNamed(Routes.jobRequestScreen).then((_) {
          if (mounted) setState(() {});
        });
      case 'manageHandymenLbl':
        nav.pushNamed(Routes.manageHandymen);
      case 'slotManagement':
        nav.pushNamed(Routes.slotManagement);
      case 'notifications':
        nav.pushNamed(Routes.notificationsScreen);
      case 'promoCodeLbl':
        nav.pushNamed(Routes.promoCode);
      case 'serviceTab':
        nav.pushNamed(Routes.handymanServicesScreen);
      case 'reviewsTitleLbl':
        nav.pushNamed(_isProvider ? Routes.reviewsScreen : Routes.handymanReviewsScreen);
      case 'subscriptions':
        nav.pushNamed(Routes.subscriptionScreen, arguments: {"from": "drawer"}).then((value) {
          if (mounted && value == 'subscription') {
            context.read<FetchHomeDataCubit>().getHomeData();
          }
        });
      case 'languageLbl':
        nav.pushNamed(Routes.languageSelectionScreen, arguments: {"title": "selectLanguage"});
      case 'darkThemeLbl':
        context.read<AppThemeCubit>().toggleTheme();
      case 'contactUs':
        nav.pushNamed(Routes.contactUsRoute);
      case 'aboutUs':
        nav.pushNamed(Routes.customPageDetailsRoute, arguments: {'title': 'aboutUs', 'pageKey': 'about_us'});
      case 'customPagesLbl':
        nav.pushNamed(Routes.customPages);
      case 'changePassword':
        nav.pushNamed(Routes.changePassword);
      case 'shareApp':
        UiUtils.share(context: context, context.read<FetchSystemSettingsCubit>().getProviderAppURL);
      case 'logoutLbl':
        UiUtils.showAnimatedDialog(context: context, child: const LogoutAccountDialog());
      case 'deleteAccount':
        UiUtils.showAnimatedDialog(
          context: context,
          child: MultiBlocProvider(
            providers: [
              BlocProvider<DeleteProviderAccountCubit>(create: (_) => DeleteProviderAccountCubit()),
              BlocProvider<SignInCubit>(create: (_) => SignInCubit()),
            ],
            child: DeleteProviderAccountDialog(),
          ),
        );
      case 'seo':
        nav.pushNamed(Routes.seoSettings);
      case 'support':
        nav.pushNamed(
          Routes.chatMessages,
          arguments: {
            "chatUser": ChatUser(
              customerId: '0',
              customerName: "customerSupport".translate(context: context),
              unReadChats: 0,
              bookingId: null,
              chatUserType: ChatUserType.adminSupport,
              image: '',
            ),
          },
        ).then((_) => widget.onSupportChatRead?.call());
    }
  }
}
