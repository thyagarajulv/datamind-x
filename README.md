# QuickPay QR

Offline, time-bound, amount-locked UPI QR code generator for Indian merchants, freelancers, and individuals.

## Features

- **100% Offline QR Generation**: Builds NPCI-compliant `upi://pay` URIs locally with `qr_flutter` (`QrErrorCorrectLevel.M`, strict white-on-black high-contrast card).
- **Time-Bound Anti-Screenshot QR**: Uses wall-clock `expiresAt` (`clock.now().add(duration)`) with 250ms ticks so backgrounding/locking never drifts, auto-unmounts the QR on expiry, and logs expired/paid transactions.
- **Auto-Brightness Lifecycle**: Boosts application screen brightness to `1.0` when QR is active and resets on exit, expiry, or payment confirmation.
- **Arithmetic Mini-Calculator**: Pure-Dart recursive-descent parser supporting `+`, `-`, `×`, `÷`, operator precedence, decimals, and graceful handling of trailing operators.
- **Multi-Profile UPI Switcher & Soundbox TTS**: Manage multiple VPAs, switch directly from Home, and enable optional "Received X rupees" voice confirmation via `flutter_tts`.
- **Local Transaction History**: Daily collection summary, All/Paid/Expired filters, and one-tap QR regeneration.

## Setup & Verification

If platform folders (`android/`, `ios/`) are not yet generated, run:

```bash
flutter create . --project-name quickpay_qr
```

Then install packages, analyze, and run all automated tests:

```bash
flutter pub get
flutter analyze
flutter test
```
