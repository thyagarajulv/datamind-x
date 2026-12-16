import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'providers/app_state_provider.dart';
import 'screens/home_calculator_screen.dart';
import 'screens/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppStateProvider();
  await appState.initialize();
  runApp(QuickPayApp(appState: appState));
}

/// Root widget for QuickPay QR. Accepts an optional [appState] for testing.
class QuickPayApp extends StatelessWidget {
  const QuickPayApp({
    super.key,
    required this.appState,
  });

  final AppStateProvider appState;

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: appState,
      child: Builder(
        builder: (context) {
          final state = AppStateScope.of(context);
          return MaterialApp(
            title: 'QuickPay QR',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: state.themeMode,
            home: _AppEntryGate(appState: state),
          );
        },
      ),
    );
  }
}

class _AppEntryGate extends StatelessWidget {
  const _AppEntryGate({required this.appState});

  final AppStateProvider appState;

  @override
  Widget build(BuildContext context) {
    if (appState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!appState.hasProfiles) {
      return const OnboardingScreen();
    }
    return const HomeCalculatorScreen();
  }
}
