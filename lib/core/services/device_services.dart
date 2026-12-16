import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/currency_formatter.dart';

/// Controls application-level screen brightness during QR display.
abstract class BrightnessService {
  Future<void> setMaxBrightness();
  Future<void> resetBrightness();
}

/// Defensive [BrightnessService] backed by `screen_brightness`.
class PlatformBrightnessService implements BrightnessService {
  const PlatformBrightnessService();

  @override
  Future<void> setMaxBrightness() async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(1.0);
    } catch (_) {
      // Safe fallback for emulators, desktop, and headless test environments.
    }
  }

  @override
  Future<void> resetBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {
      // Safe fallback for emulators, desktop, and headless test environments.
    }
  }
}

/// Speaks payment confirmation audio ("Soundbox" mode).
abstract class SoundboxService {
  Future<void> speakAmountReceived(double amount);
  Future<void> stop();
}

/// Defensive [SoundboxService] backed by `flutter_tts`.
class PlatformSoundboxService implements SoundboxService {
  PlatformSoundboxService();

  FlutterTts? _tts;
  bool _initialized = false;

  Future<FlutterTts?> _ensureTts() async {
    if (_initialized) return _tts;
    _initialized = true;
    try {
      final instance = FlutterTts();
      await instance.setLanguage('en-IN');
      await instance.setSpeechRate(0.5);
      await instance.setVolume(1.0);
      await instance.setPitch(1.0);
      _tts = instance;
    } catch (_) {
      _tts = null;
    }
    return _tts;
  }

  @override
  Future<void> speakAmountReceived(double amount) async {
    try {
      final tts = await _ensureTts();
      if (tts == null) return;
      final spokenAmount = CurrencyFormatter.formatForSpeech(amount);
      await tts.speak('Received $spokenAmount rupees');
    } catch (_) {
      // Safe fallback when TTS engine is unavailable.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {
      // Ignore stop failures on unsupported platforms.
    }
  }
}

/// Exports and shares a rendered QR card widget as a PNG image.
abstract class QrShareService {
  Future<bool> shareQrWidget({
    required GlobalKey repaintBoundaryKey,
    required double amount,
    required String payeeName,
    String? note,
  });
}

/// Defensive [QrShareService] using `RepaintBoundary`, `path_provider`, and `share_plus`.
class PlatformQrShareService implements QrShareService {
  const PlatformQrShareService();

  @override
  Future<bool> shareQrWidget({
    required GlobalKey repaintBoundaryKey,
    required double amount,
    required String payeeName,
    String? note,
  }) async {
    try {
      final renderObject = repaintBoundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        return false;
      }

      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) return false;

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${tempDir.path}/quickpay_qr_$timestamp.png');
      await file.writeAsBytes(pngBytes, flush: true);

      final formattedAmount = CurrencyFormatter.formatInr(amount);
      final trimmedNote = note?.trim() ?? '';
      final shareText = trimmedNote.isEmpty
          ? 'Pay $formattedAmount to $payeeName via UPI'
          : 'Pay $formattedAmount to $payeeName ($trimmedNote) via UPI';

      await Share.shareXFiles(
        <XFile>[XFile(file.path)],
        text: shareText,
        subject: 'UPI Payment Request - $formattedAmount',
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 100, 100),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
