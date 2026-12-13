import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_settings.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/repository.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';
import 'ui/lock_gate.dart';
import 'ui/auth/auth_gate.dart';
import 'ui/onboarding.dart';
import 'ui/widgets/common.dart';

class LumenApp extends StatefulWidget {
  const LumenApp({super.key});

  @override
  State<LumenApp> createState() => _LumenAppState();
}

class _LumenAppState extends State<LumenApp> with WidgetsBindingObserver {
  final Repository _repo = Repository();
  late final AppState state = AppState(_repo);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState value) {
    // A reply that lands while he is in another app gets one short note; a
    // reply he is watching does not.
    state.foreground = value == AppLifecycleState.resumed;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        final AppSettings s = state.settings;
        final Locale? locale = s.language == 'ar'
            ? const Locale('ar')
            : (s.language == 'en' ? const Locale('en') : null);
        return MaterialApp(
          title: 'Lumen',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(s, Brightness.light),
          darkTheme: buildAppTheme(s, Brightness.dark),
          themeMode: s.themeMode,
          scrollBehavior: const _IosScrollBehavior(),
          locale: locale,
          supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (BuildContext context, Widget? child) {
            final bool arabic =
                Localizations.localeOf(context).languageCode == 'ar';
            return L10nScope(
              l10n: L10n(arabic),
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: s.fontScale,
                maxScaleFactor: s.fontScale,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: state.loading
              ? const _BootScreen()
              : !state.onboarded
              ? OnboardingPage(
                  accent: accentColorOf(
                    s.accent,
                    dark:
                        s.themeMode == ThemeMode.dark ||
                        (s.themeMode == ThemeMode.system &&
                            MediaQuery.platformBrightnessOf(context) ==
                                Brightness.dark),
                  ),
                  onDone: () => state.completeOnboarding(),
                  onLanguage: (String code) => state.updateSettings(
                    state.settings.copyWith(language: code),
                  ),
                )
              : !state.authDone
              ? AuthGate(state: state)
              : LockGate(child: HomePage(state: state)),
        );
      },
    );
  }
}

/// The iOS feel: lists bounce past their ends instead of stopping dead.
class _IosScrollBehavior extends MaterialScrollBehavior {
  const _IosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF0E0E0D),
      child: Center(child: AppMark(accent: Color(0xFF60A5FA))),
    );
  }
}
