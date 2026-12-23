import 'package:edemand_partner/ui/widgets/unreadChatCounterBadgeContainer.dart';
import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

class MainActivity extends StatefulWidget {
  const MainActivity({super.key});

  @override
  State<MainActivity> createState() => MainActivityState();

  static Route<MainActivity> route(RouteSettings routeSettings) {
    return CupertinoPageRoute(
      builder: (_) => MainActivity(key: UiUtils.bottomNavigationBarGlobalKey),
    );
  }
}

class MainActivityState extends State<MainActivity>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  ValueNotifier<int> unreadCustomerSupportChatCounter = ValueNotifier(0);

  StreamSubscription<ChatNotificationData>?
  _chatUserNotificationStreamSubscription;

  ValueNotifier<int> selectedIndexOfBottomNavigationBar = ValueNotifier(0);

  late PageController pageController;

  List<ScrollController> scrollControllerList = [];

  int? previousSelectedIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    for (int i = 0; i < 5; i++) {
      scrollControllerList.add(ScrollController());
    }

    AppQuickActions.initAppQuickActions();
    AppQuickActions.createAppQuickActions();

    Future.delayed(Duration.zero, () {
      try {
        context.read<GetProviderDetailsCubit>().getProviderDetails();
      } catch (_) {}
      try {
        context.read<GetVerificationStatusCubit>().fetch();
      } catch (_) {}
      try {
        context.read<FetchCountrySettingsCubit>().fetch();
      } catch (_) {}
    });

    LocalAwesomeNotification.init(context).then((_) {
      context.read<EnquiryChatUserCubit>().fetchChatUsers();
      context.read<BookingChatUserCubit>().fetchChatUsers();
      listenToCustomerSupportChatNotifications();
    });

    pageController = PageController();
  }

  void listenToCustomerSupportChatNotifications() {
    if (_chatUserNotificationStreamSubscription != null) {
      _chatUserNotificationStreamSubscription!.cancel();
      _chatUserNotificationStreamSubscription = null;
    }
    _chatUserNotificationStreamSubscription = ChatNotificationsUtils
        .notificationStreamController
        ?.stream
        .listen((event) {
          if (event.fromUser.chatUserType == ChatUserType.adminSupport) {
            unreadCustomerSupportChatCounter.value++;
          }
        });
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      context.read<FetchSystemSettingsCubit>().getSettings(isAnonymous: false);
      final backgroundChatMessages = await ChatNotificationsRepository()
          .getBackgroundChatNotificationData();

      if (backgroundChatMessages.isNotEmpty) {
        ChatNotificationsRepository().setBackgroundChatNotificationData(
          data: [],
        );
        for (int i = 0; i < backgroundChatMessages.length; i++) {
          ChatNotificationsUtils.addChatStreamValue(
            chatData: backgroundChatMessages[i],
          );
        }
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();
    unreadCustomerSupportChatCounter.dispose();
    _chatUserNotificationStreamSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: UiUtils.getSystemUiOverlayStyle(context: context),
      child: PopScope(
        canPop: selectedIndexOfBottomNavigationBar.value == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            return;
          } else {
            if (selectedIndexOfBottomNavigationBar.value != 0) {
              selectedIndexOfBottomNavigationBar.value = 0;
              pageController.jumpToPage(
                selectedIndexOfBottomNavigationBar.value,
              );
            }
          }
        },
        child: BlocListener<GetProviderDetailsCubit, GetProviderDetailsState>(
          listener: (context, state) {
            if (state is GetProviderDetailsSuccessState) {
              unreadCustomerSupportChatCounter.value =
                  state.providerDetails.unreadCustomerSupportChatCounter ?? 0;
              HiveRepository.setUserData(state.providerDetails.toJsonData());
              context.read<ProviderDetailsCubit>().setUserInfo(
                state.providerDetails,
              );
            } else {
              context.read<ProviderDetailsCubit>().setUserInfo(
                HiveRepository.getProviderDetails(),
              );
            }
          },
          child: BlocBuilder<AppThemeCubit, ThemeState>(
            builder: (context, themeState) {
              return AnnotatedRegion(
                value: UiUtils.getSystemUiOverlayStyle(
                  context: context,
                  statusBarColor: Colors.transparent,
                  appTheme: themeState.appTheme,
                ),
                child: Scaffold(
                  resizeToAvoidBottomInset: false,
                  extendBodyBehindAppBar: true,
                  body: Stack(
                    children: [
                      ValueListenableBuilder(
                        valueListenable: selectedIndexOfBottomNavigationBar,
                        builder:
                            (
                              BuildContext context,
                              Object? value,
                              Widget? child,
                            ) {
                              return PageView(
                                physics: const NeverScrollableScrollPhysics(),
                                controller: pageController,
                                onPageChanged: onItemTapped,
                                children: [
                                  BlocProvider<FetchBookingsCubit>(
                                    create: (BuildContext context) =>
                                        FetchBookingsCubit(),
                                    child: HomeScreen(
                                      scrollController: scrollControllerList[0],
                                      navigateToTab: navigateToTab,
                                    ),
                                  ),
                                  BookingScreen(
                                    scrollController: scrollControllerList[1],
                                  ),
                                  ServicesScreen(
                                    scrollController: scrollControllerList[2],
                                  ),
                                  ChatUsersScreen(
                                    scrollController: scrollControllerList[3],
                                  ),
                                  MoreScreen(
                                    role: AppUserRole.provider,
                                    scrollController: scrollControllerList[4],
                                    supportUnreadCount: unreadCustomerSupportChatCounter,
                                    onSupportChatRead: () =>
                                        unreadCustomerSupportChatCounter.value = 0,
                                  ),
                                ],
                              );
                            },
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: bottomBar(),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void navigateToTab(int index) {
    selectedIndexOfBottomNavigationBar.value = index;
    pageController.jumpToPage(index);
  }

  void onItemTapped(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      selectedIndexOfBottomNavigationBar.value = index;
    });

    pageController.jumpToPage(selectedIndexOfBottomNavigationBar.value);
  }

  void bottomState(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    previousSelectedIndex = selectedIndexOfBottomNavigationBar.value;

    setState(() {
      selectedIndexOfBottomNavigationBar.value = index;

      pageController.jumpToPage(index);
    });

    try {
      if (previousSelectedIndex == selectedIndexOfBottomNavigationBar.value &&
          scrollControllerList[selectedIndexOfBottomNavigationBar.value]
              .positions
              .isNotEmpty) {
        scrollControllerList[selectedIndexOfBottomNavigationBar.value]
            .animateTo(
              0,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
            );
      }
    } catch (_) {}
  }

  static Widget bottomBarTextButton(
    BuildContext context,
    int selectedIndex,
    int index,
    void Function() onPressed,
    NavGlyph glyph, {
    int? unreadNotificationCount,
    String? label,
  }) {
    final selected = selectedIndex == index;
    return InkWell(
      onTap: () => onPressed(),
      customBorder: const CircleBorder(),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            _navItem(
              context,
              selected: selected,
              label: label,
              icon: NavIcon(
                glyph,
                color: selected
                    ? context.colorScheme.accentColor
                    : context.colorScheme.lightGreyColor,
              ),
            ),
            if ((unreadNotificationCount ?? 0) > 0)
              PositionedDirectional(
                top: 0,
                end: 6,
                child: UnreadChatCounterBadgeContainer(
                  count: unreadNotificationCount ?? 0,
                  padding: 4,
                  fontSize: 10,
                  margin: null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget bottomBar() {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      width: double.infinity,
      height: 70 + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: context.colorScheme.secondaryColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          bottomBarTextButton(
            context,
            selectedIndexOfBottomNavigationBar.value,
            0,
            () {
              bottomState(0);
            },
            NavGlyph.home,
            label: FinanceText.t('navHome'),
          ),
          bottomBarTextButton(
            context,
            selectedIndexOfBottomNavigationBar.value,
            1,
            () {
              bottomState(1);
            },
            NavGlyph.bookings,
            label: FinanceText.t('navBookings'),
          ),


          bottomBarTextButton(
            context,
            selectedIndexOfBottomNavigationBar.value,
            2,
            () {
              bottomState(2);
            },
            NavGlyph.services,
            label: FinanceText.t('navServices'),
          ),
          BlocBuilder<EnquiryChatUserCubit, ChatUsersState>(
            builder: (_, enquiryChatsState) {
              final enquiryCount = enquiryChatsState is ChatUsersFetchSuccess
                  ? enquiryChatsState.totalUnreadUsers
                  : 0;
              return BlocBuilder<BookingChatUserCubit, ChatUsersState>(
                builder: (_, bookingChatsState) {
                  final bookingCount =
                      bookingChatsState is ChatUsersFetchSuccess
                      ? bookingChatsState.totalUnreadUsers
                      : 0;
                  return bottomBarTextButton(
                    context,
                    selectedIndexOfBottomNavigationBar.value,
                    3,
                    () {
                      bottomState(3);
                    },
                    NavGlyph.chats,
                    unreadNotificationCount: enquiryCount + bookingCount,
                    label: FinanceText.t('navChats'),
                  );
                },
              );
            },
          ),
          _moreButton(),
        ],
      ),
    );
  }

  Widget _moreButton() {
    final selected = selectedIndexOfBottomNavigationBar.value == 4;
    return InkWell(
      onTap: () => bottomState(4),
      child: _navItem(
        context,
        selected: selected,
        label: FinanceText.t('more'),
        icon: NavIcon(
          NavGlyph.more,
          color: selected
              ? context.colorScheme.accentColor
              : context.colorScheme.lightGreyColor,
        ),
      ),
    );
  }

  /// Icon with its label underneath, coloured when selected.
  static Widget _navItem(
    BuildContext context, {
    required bool selected,
    required Widget icon,
    String? label,
  }) {
    return SizedBox(
      width: 66,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 26, child: Center(child: icon)),
          if (label != null) ...[
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? context.colorScheme.accentColor
                    : context.colorScheme.lightGreyColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
