import 'package:flutter/material.dart';

import '../../app/generalImports.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  SplashScreenState createState() => SplashScreenState();
}

class SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    APICall();
  }

  void APICall() {
    Future.delayed(Duration.zero).then((value) {
      try {
        context.read<ProviderDetailsCubit>().setUserInfo(
          HiveRepository.getProviderDetails(),
        );

        context.read<FetchSystemSettingsCubit>().getSettings(
          isAnonymous: false,
        );
        context.read<LanguageListCubit>().getLanguageList();
      } catch (_) {}
    });
  }

  Future<void> checkIsUserAuthenticated({
    required bool isNeedToShowAppUpdate,
  }) async {
    final languageCubit = context.read<LanguageDataCubit>();
    final currentState = languageCubit.state;

    // Handle current state immediately if already success
    if (currentState is GetLanguageDataSuccess) {
      await _handleNavigation(isNeedToShowAppUpdate);
      return;
    }

    await for (final state in languageCubit.stream) {
      if (state is GetLanguageDataSuccess) {
        await _handleNavigation(isNeedToShowAppUpdate);
        break; // Exit the stream listener once we get success
      } else if (state is GetLanguageDataError) {
        // If language data fails to load, still proceed with navigation
        // This ensures the app doesn't get stuck on splash screen
        await _handleNavigation(isNeedToShowAppUpdate);
        break;
      }
    }
  }

  Future<void> _handleNavigation(bool isNeedToShowAppUpdate) async {
    if (!mounted) return; // <-- prevents using context if widget is gone

    final authState = context.read<AuthenticationCubit>().state;

    if (authState == AuthenticationState.authenticated) {
      // Role-based navigation is centralized in UiUtils.
      UiUtils.navigateAfterAuth(context);
    } else if (authState == AuthenticationState.unAuthenticated ||
        authState == AuthenticationState.firstTime) {
      Navigator.of(context).pushReplacementNamed(Routes.loginScreenRoute);
    }

    if (!mounted) return; // <-- double-check if screen is still mounted
    if (isNeedToShowAppUpdate) {
      Navigator.pushNamed(
        context,
        Routes.appUpdateScreen,
        arguments: {'isForceUpdate': false},
      );
    }
  }

  Future<void> getDefaultLanguage(AppLanguage appLanguage) async {
    // Let getLanguageData handle all the logic:
    // - Check updated_at and use cached data if available
    // - Fetch from API if needed
    // - Handle errors with fallback to cached or local data
    // No need for try-catch here since getLanguageData has built-in error handling
    context.read<LanguageDataCubit>().getLanguageData(
      languageData: appLanguage,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      // Artwork is light at the top (dark status icons); the navigation bar
      // continues the deep blue wave at its bottom edge.
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF3D51CC),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: BlocConsumer<FetchSystemSettingsCubit, FetchSystemSettingsState>(
          listener: (BuildContext context, FetchSystemSettingsState state) async {
            if (state is FetchSystemSettingsSuccess) {
              try {
                //update provider subscription information, backup for get latest payment method
                final SubscriptionInformation subscriptionInformation =
                    state.subscriptionInformation;
                context.read<ProviderDetailsCubit>().updateProviderDetails(
                  subscriptionInformation: subscriptionInformation,
                );

                final AppSetting _appSetting = state.appSetting;

                // assign currency values
                //  context.read<FetchSystemSettingsCubit>().getSystemCurrency();
                context
                    .read<FetchSystemSettingsCubit>()
                    .SystemCurrencyCountryCode;
                // UiUtils.decimalPointsForPrice = _appSetting.decimalPoint;
                context.read<CountryCodeCubit>().loadAllCountryCode(context);

                if (context
                        .read<FetchSystemSettingsCubit>()
                        .appSetting
                        .providerAppMaintenanceMode ==
                    '1') {
                  Navigator.pushReplacementNamed(
                    context,
                    Routes.maintenanceModeScreen,
                    arguments: _appSetting.getMessageForProviderApplication(),
                  );
                  return;
                }

                // here we will check current version and updated version from panel
                // if application current version is less than updated version then
                // we will show app update screen

                // Never blocks start-up: unreadable versions count as no update.
                final AppUpdateKind updateKind =
                    await AppUpdateChecker.evaluate(_appSetting);
                if (!context.mounted) return;
                AppUpdateChecker.watchResume();
                if (updateKind == AppUpdateKind.force) {
                  // Force update: only the Update button is shown.
                  Navigator.pushReplacementNamed(
                    context,
                    Routes.appUpdateScreen,
                    arguments: {'isForceUpdate': true},
                  );
                  return;
                }
                checkIsUserAuthenticated(
                  isNeedToShowAppUpdate: updateKind == AppUpdateKind.optional,
                );
              } catch (_) {}
            }
          },
          builder: (BuildContext context, FetchSystemSettingsState state) {
            if (state is FetchSystemSettingsFailure) {
              return Center(
                child: ErrorContainer(
                  errorMessage: state.errorMessage.translate(context: context),
                  onTapRetry: () {
                    APICall();
                  },
                ),
              );
            }
            return BlocListener<LanguageDataCubit, LanguageDataState>(
              listener: (context, state) {
                if (state is GetLanguageDataSuccess) {
                  HiveRepository.storeLanguage(
                    data: state.jsonData,
                    lang: state.currentLanguage,
                  );
                }
              },
              child: BlocListener<LanguageListCubit, LanguageListState>(
                listener: (context, languageListState) {
                  if (languageListState is GetLanguageListSuccess) {
                    // Check if there's a stored language in Hive
                    final storedLanguage = HiveRepository.getCurrentLanguage();

                    AppLanguage languageToUse;

                    if (storedLanguage != null) {
                      // Find the matching language in the list (to get updated info like updatedAt)
                      final matchingLanguage = languageListState.languages
                          .firstWhere(
                            (lang) =>
                                lang.languageCode ==
                                storedLanguage.languageCode,
                            orElse: () => languageListState.defaultLanguage!,
                          );

                      // Use the language from the list if found, otherwise use default
                      languageToUse = matchingLanguage;
                    } else {
                      // Use the phone language only on the first launch.
                      final phoneCode = WidgetsBinding
                          .instance
                          .platformDispatcher
                          .locale
                          .languageCode
                          .toLowerCase();
                      final preferredCode = phoneCode == 'ar' ? 'ar' : 'en';
                      languageToUse = languageListState.languages.firstWhere(
                        (lang) =>
                            lang.languageCode.toLowerCase() == preferredCode,
                        orElse: () => preferredCode == 'ar'
                            ? const AppLanguage(
                                languageCode: 'ar',
                                languageName: 'Ø§Ù„Ø¹Ø±Ø¨ÙŠØ©',
                                isRtl: '1',
                              )
                            : const AppLanguage(
                                languageCode: 'en',
                                languageName: 'English',
                                isRtl: '0',
                              ),
                      );
                    }

                    getDefaultLanguage(languageToUse);
                  }
                },
                child: Stack(
                  children: [
                    const Positioned.fill(child: BrandSplash()),
                    if (showCompanyLogoOnSplash)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 50),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: CustomSvgPicture(
                            svgImage: AppAssets.wrteamLogo,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
