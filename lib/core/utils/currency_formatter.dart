import 'package:intl/intl.dart';

/// Shared INR currency, timestamp, and timer formatters.
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _timeOnlyFormat = DateFormat('hh:mm:ss a');

  /// Formats [amount] in Indian numbering style, e.g. `₹1,00,000.00`.
  static String formatInr(double amount) {
    final safe = (amount.isNaN || amount.isInfinite) ? 0.0 : amount;
    return _inrFormat.format(safe);
  }

  /// Formats [amount] for speech synthesis (e.g. `200` or `49.50`).
  static String formatForSpeech(double amount) {
    final rounded = double.parse(amount.toStringAsFixed(2));
    if (rounded == rounded.truncateToDouble()) {
      return rounded.toInt().toString();
    }
    return rounded.toStringAsFixed(2);
  }

  /// Formats [remaining] as `MM:SS`, clamping negative durations to `00:00`.
  static String formatCountdown(Duration remaining) {
    if (remaining.isNegative || remaining == Duration.zero) {
      return '00:00';
    }
    final totalSeconds = (remaining.inMilliseconds / 1000).ceil();
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Formats a human-readable duration label such as `2 min` or `1m 30s`.
  static String formatDurationLabel(Duration duration) {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds < 60) {
      return '${totalSeconds}s';
    }
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    if (secs == 0) {
      return '$mins min';
    }
    return '${mins}m ${secs}s';
  }

  static String formatDateTime(DateTime dateTime) {
    return _dateTimeFormat.format(dateTime);
  }

  static String formatTimeOnly(DateTime dateTime) {
    return _timeOnlyFormat.format(dateTime);
  }
}
