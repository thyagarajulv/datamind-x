/// Thrown when UPI URI parameters fail NPCI formatting or boundary validation.
class UpiValidationException implements Exception {
  const UpiValidationException(this.message);

  final String message;

  @override
  String toString() => 'UpiValidationException: $message';
}

/// Constructs NPCI-compliant UPI deep-link URIs for amount-locked QR codes.
class UpiUriBuilder {
  UpiUriBuilder._();

  static const double maxAmount = 100000.0;
  static const int maxNoteLength = 50;

  static final RegExp _vpaRegex = RegExp(
    r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$',
  );

  /// Returns true if [vpa] matches the NPCI VPA pattern.
  static bool isValidVpa(String vpa) {
    return _vpaRegex.hasMatch(vpa.trim());
  }

  /// Validates [vpa] and returns a user-friendly error message or `null`.
  static String? validateVpa(String? vpa) {
    final trimmed = vpa?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'UPI ID (VPA) is required.';
    }
    if (!isValidVpa(trimmed)) {
      return 'Enter a valid UPI ID (e.g. merchant@okicici).';
    }
    return null;
  }

  /// Validates [name] and returns an error message or `null`.
  static String? validatePayeeName(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Display or shop name is required.';
    }
    return null;
  }

  /// Validates [amount] is strictly in (0, 100000].
  static String? validateAmount(double? amount) {
    if (amount == null || amount.isNaN || amount.isInfinite) {
      return 'Enter a valid amount.';
    }
    final normalized = double.parse(amount.toStringAsFixed(2));
    if (normalized <= 0) {
      return 'Amount must be greater than ₹0.00.';
    }
    if (normalized > maxAmount) {
      return 'Amount cannot exceed ₹1,00,000.00.';
    }
    return null;
  }

  /// Validates optional [note] length (max 50 characters after trim).
  static String? validateNote(String? note) {
    final trimmed = note?.trim() ?? '';
    if (trimmed.length > maxNoteLength) {
      return 'Note cannot exceed $maxNoteLength characters.';
    }
    return null;
  }

  /// Builds an NPCI-compliant `upi://pay` URI.
  ///
  /// Throws [UpiValidationException] if any field fails validation.
  static String build({
    required String vpa,
    required String payeeName,
    required double amount,
    String? note,
  }) {
    final trimmedVpa = vpa.trim();
    final vpaError = validateVpa(trimmedVpa);
    if (vpaError != null) {
      throw UpiValidationException(vpaError);
    }

    final trimmedName = payeeName.trim();
    final nameError = validatePayeeName(trimmedName);
    if (nameError != null) {
      throw UpiValidationException(nameError);
    }

    final amountError = validateAmount(amount);
    if (amountError != null) {
      throw UpiValidationException(amountError);
    }

    final trimmedNote = note?.trim() ?? '';
    final noteError = validateNote(trimmedNote);
    if (noteError != null) {
      throw UpiValidationException(noteError);
    }

    final formattedAmount = amount.toStringAsFixed(2);
    final buffer = StringBuffer('upi://pay?')
      ..write('pa=')
      ..write(Uri.encodeComponent(trimmedVpa))
      ..write('&pn=')
      ..write(Uri.encodeComponent(trimmedName))
      ..write('&am=')
      ..write(formattedAmount)
      ..write('&cu=INR');

    if (trimmedNote.isNotEmpty) {
      buffer
        ..write('&tn=')
        ..write(Uri.encodeComponent(trimmedNote));
    }

    return buffer.toString();
  }
}
