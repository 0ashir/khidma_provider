import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

class LoginTypeSelectionScreen extends StatefulWidget {
  const LoginTypeSelectionScreen({super.key});

  static Route route(RouteSettings settings) {
    return CupertinoPageRoute(
      builder: (BuildContext context) => const LoginTypeSelectionScreen(),
    );
  }

  @override
  State<LoginTypeSelectionScreen> createState() =>
      _LoginTypeSelectionScreenState();
}

class _LoginTypeSelectionScreenState extends State<LoginTypeSelectionScreen> {
  bool _isChangingLanguage = false;

  String _languageLabel(AppLanguage? language) =>
      language?.languageCode.toLowerCase().startsWith('ar') == true
      ? 'العربية'
      : language?.languageName ?? 'English';

  String _welcomeText(BuildContext context, String key) {
    final languageState = context.watch<LanguageDataCubit>().state;
    final selectedCode = languageState is GetLanguageDataSuccess
        ? languageState.currentLanguage.languageCode
        : HiveRepository.getCurrentLanguage()?.languageCode ?? '';
    if (selectedCode.toLowerCase().startsWith('ar')) {
      return switch (key) {
        'selectLoginTypeToContinue' =>
          'تابع كمزود خدمة لإدارة خدماتك أو كفني لتنفيذ المهام المسندة إليك.',
        'loginAsProvider' => 'مزود خدمة',
        'loginAsHandyman' => 'فني',
        _ => key.translate(context: context),
      };
    }
    return key.translate(context: context);
  }

  @override
  void initState() {
    super.initState();
    if (context.read<LanguageListCubit>().state is! GetLanguageListSuccess) {
      context.read<LanguageListCubit>().getLanguageList();
    }
  }

  Future<void> _changeLanguage(AppLanguage language) async {
    final current = HiveRepository.getCurrentLanguage();
    if (_isChangingLanguage || current?.languageCode == language.languageCode) {
      return;
    }

    setState(() => _isChangingLanguage = true);
    final cubit = context.read<LanguageDataCubit>();
    await cubit.getLanguageData(languageData: language);
    final state = cubit.state;
    if (state is GetLanguageDataSuccess) {
      await HiveRepository.storeLanguage(
        data: state.jsonData,
        lang: state.currentLanguage,
      );
      // Refresh MaterialApp after the new strings have reached local storage.
      await cubit.setLanguageData(
        languageData: state.currentLanguage,
        jsonData: state.jsonData,
      );
    }
    if (!mounted) return;
    setState(() => _isChangingLanguage = false);
    if (state is GetLanguageDataError) {
      UiUtils.showMessage(context, state.error, ToastificationType.error);
    }
  }

  Widget _languageButton() {
    return BlocBuilder<LanguageDataCubit, LanguageDataState>(
      builder: (context, state) {
        final language = state is GetLanguageDataSuccess
            ? state.currentLanguage
            : HiveRepository.getCurrentLanguage();
        return BlocBuilder<LanguageListCubit, LanguageListState>(
          builder: (context, listState) {
            final languages = listState is GetLanguageListSuccess
                ? listState.languages
                : <AppLanguage>[];
            return PopupMenuButton<AppLanguage>(
              enabled: !_isChangingLanguage && languages.isNotEmpty,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              tooltip: 'selectLanguage'.translate(context: context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: _changeLanguage,
              itemBuilder: (context) => languages.map((option) {
                return PopupMenuItem<AppLanguage>(
                  value: option,
                  child: Row(
                    children: [
                      Expanded(child: Text(_languageLabel(option))),
                      if (option.languageCode == language?.languageCode)
                        const Icon(Icons.check, color: Color(0xFF5263F3)),
                    ],
                  ),
                );
              }).toList(),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  border: Border.all(color: const Color(0xFF5263F3)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.language,
                      size: 17,
                      color: Color(0xFF263CBB),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _languageLabel(language),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF263CBB),
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 17,
                      color: Color(0xFF263CBB),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _goToLogin(BuildContext context, UserType userType) {
    Navigator.pushNamed(
      context,
      Routes.loginFormScreen,
      arguments: {'userType': userType},
    );
  }

  Widget _loginTypeButton(
    BuildContext context, {
    required UserType userType,
    required IconData icon,
    required String title,
  }) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5868FF), Color(0xFF4147D8)],
        ),
        border: Border.all(color: const Color(0xFF7783FF), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x660D155B),
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => _goToLogin(context, userType),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 25),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFEEEFFF),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: context.screenHeight * 0.7,
                width: double.infinity,
                child: Image.asset(
                  AppAssets.loginTypeImage,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.5, 1.0],
                  colors: [Colors.transparent, Color(0xFF323D99)],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(right: 16, top: 10),
                child: Align(
                  alignment: Alignment.topRight,
                  child: _languageButton(),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    const Spacer(),
                    Text(
                      _welcomeText(context, 'selectLoginTypeToContinue'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        fontSize: 20,
                        height: 1.3,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        Expanded(
                          child: _loginTypeButton(
                            context,
                            userType: UserType.provider,
                            icon: Icons.storefront_outlined,
                            title: _welcomeText(context, 'loginAsProvider'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _loginTypeButton(
                            context,
                            userType: UserType.handyman,
                            icon: Icons.engineering_outlined,
                            title: _welcomeText(context, 'loginAsHandyman'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
