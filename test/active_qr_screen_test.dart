import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:quickpay_qr/core/services/device_services.dart';
import 'package:quickpay_qr/core/services/storage_service.dart';
import 'package:quickpay_qr/models/qr_transaction.dart';
import 'package:quickpay_qr/models/upi_profile.dart';
import 'package:quickpay_qr/providers/app_state_provider.dart';
import 'package:quickpay_qr/screens/active_qr_screen.dart';

class _FakeBrightnessService implements BrightnessService {
  int setMaxCalls = 0;
  int resetCalls = 0;

  @override
  Future<void> setMaxBrightness() async {
    setMaxCalls++;
  }

  @override
  Future<void> resetBrightness() async {
    resetCalls++;
  }
}

class _FakeSoundboxService implements SoundboxService {
  final List<double> spokenAmounts = <double>[];

  @override
  Future<void> speakAmountReceived(double amount) async {
    spokenAmounts.add(amount);
  }

  @override
  Future<void> stop() async {}
}

void main() {
  late UpiProfile testProfile;
  late _FakeBrightnessService brightnessService;
  late _FakeSoundboxService soundboxService;
  late AppStateProvider appState;

  setUp(() async {
    testProfile = UpiProfile(
      id: 'p1',
      vpa: 'merchant@okicici',
      displayName: 'Test Store',
      defaultDurationSeconds: 120,
      createdAt: DateTime(2026, 1, 1),
    );
    brightnessService = _FakeBrightnessService();
    soundboxService = _FakeSoundboxService();
    appState = AppStateProvider(
      storage: InMemoryStorageService(
        initialProfiles: <UpiProfile>[testProfile],
        activeProfileId: testProfile.id,
      ),
      brightnessService: brightnessService,
      soundboxService: soundboxService,
    );
    await appState.initialize();
  });

  Widget buildHarness(Widget child) {
    return AppStateScope(
      state: appState,
      child: MaterialApp(home: child),
    );
  }

  testWidgets('displays QrImageView and expires after duration', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildHarness(
        ActiveQrScreen(
          profile: testProfile,
          amount: 250,
          note: 'Table 4',
          duration: const Duration(seconds: 5),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('₹250.00'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(brightnessService.setMaxCalls, 1);

    // Advance fake time past the 5-second expiry window.
    await tester.pump(const Duration(seconds: 6));

    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('QR Expired'), findsOneWidget);
    expect(find.text('Regenerate Same QR'), findsOneWidget);
    expect(brightnessService.resetCalls, greaterThanOrEqualTo(1));
    expect(appState.transactions.length, 1);
    expect(appState.transactions.first.status, TransactionStatus.expired);

    // Regenerating restores a live QrImageView.
    await tester.tap(find.byKey(const Key('regenerate_qr_button')));
    await tester.pump();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('QR Expired'), findsNothing);
  });

  testWidgets('tapping Mark as Paid persists Paid status and triggers Soundbox', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      AppStateScope(
        state: appState,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<bool>(
                          builder: (_) => ActiveQrScreen(
                            profile: testProfile,
                            amount: 175.50,
                            note: 'Order 9',
                            duration: const Duration(seconds: 60),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open QR'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('₹175.50'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mark_paid_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(appState.transactions.length, 1);
    expect(appState.transactions.first.status, TransactionStatus.paid);
    expect(appState.transactions.first.amount, 175.5);
    expect(soundboxService.spokenAmounts, <double>[175.5]);
    expect(brightnessService.resetCalls, greaterThanOrEqualTo(1));
  });
}
