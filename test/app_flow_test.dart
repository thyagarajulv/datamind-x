import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:quickpay_qr/core/services/device_services.dart';
import 'package:quickpay_qr/core/services/storage_service.dart';
import 'package:quickpay_qr/main.dart';
import 'package:quickpay_qr/providers/app_state_provider.dart';

class _NoOpBrightnessService implements BrightnessService {
  @override
  Future<void> resetBrightness() async {}

  @override
  Future<void> setMaxBrightness() async {}
}

class _NoOpSoundboxService implements SoundboxService {
  @override
  Future<void> speakAmountReceived(double amount) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets(
    'End-to-end flow: Onboarding -> 150 + 50 calculator -> QR -> Mark Paid -> History',
    (WidgetTester tester) async {
      final appState = AppStateProvider(
        storage: InMemoryStorageService(),
        brightnessService: _NoOpBrightnessService(),
        soundboxService: _NoOpSoundboxService(),
      );
      await appState.initialize();

      await tester.pumpWidget(QuickPayApp(appState: appState));
      await tester.pumpAndSettle();

      // 1. Fresh launch shows OnboardingScreen
      expect(find.text('Set up your first UPI Profile'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('onboarding_vpa_field')),
        'kirana@okicici',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Kirana Store',
      );
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_submit_button')),
      );
      await tester.tap(find.byKey(const Key('onboarding_submit_button')));
      await tester.pumpAndSettle();

      // 2. Home calculator screen is active with the saved profile
      expect(find.text('Kirana Store'), findsOneWidget);
      expect(find.text('₹0.00'), findsOneWidget);

      // Enter 150 + 50 on keypad
      await tester.tap(find.text('1'));
      await tester.tap(find.text('5'));
      await tester.tap(find.text('0'));
      await tester.tap(find.text('+'));
      await tester.tap(find.text('5'));
      await tester.tap(find.text('0'));
      await tester.pump();

      expect(find.text('150+50'), findsOneWidget);
      expect(find.text('₹200.00'), findsOneWidget);

      // 3. Tap Generate Timed QR
      await tester.tap(find.byKey(const Key('generate_qr_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const Key('active_qr_amount')), findsOneWidget);
      expect(find.text('₹200.00'), findsOneWidget);

      // 4. Tap Mark as Paid
      await tester.tap(find.byKey(const Key('mark_paid_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Back on Home calculator screen
      expect(find.byKey(const Key('generate_qr_button')), findsOneWidget);

      // 5. Navigate to History and verify ₹200.00 is Paid & counted in Today's Total
      await tester.tap(find.byKey(const Key('history_button')));
      await tester.pumpAndSettle();

      expect(find.text("Today's Total Collected"), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('today_total_collected'))).data,
        '₹200.00',
      );
      expect(find.text('Paid'), findsWidgets);
      expect(find.text('₹200.00'), findsWidgets);
    },
  );
}
