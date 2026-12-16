import 'package:flutter_test/flutter_test.dart';
import 'package:quickpay_qr/core/utils/upi_uri_builder.dart';

void main() {
  group('UpiUriBuilder VPA validation', () {
    test('accepts valid VPA formats', () {
      expect(UpiUriBuilder.isValidVpa('merchant@okicici'), isTrue);
      expect(UpiUriBuilder.isValidVpa('9876543210@ybl'), isTrue);
      expect(UpiUriBuilder.isValidVpa('store.pay@hdfcbank'), isTrue);
      expect(UpiUriBuilder.isValidVpa('shop-01_a@sbi'), isTrue);
      expect(UpiUriBuilder.validateVpa('merchant@okicici'), isNull);
    });

    test('rejects invalid VPA formats', () {
      const invalidVpas = <String>[
        '',
        '   ',
        'plainstring',
        '@bank',
        'user@',
        'user name@okicici',
        'a@b',
        'user@bank123',
        'user@ok.icici',
      ];
      for (final vpa in invalidVpas) {
        expect(UpiUriBuilder.isValidVpa(vpa), isFalse, reason: 'VPA: $vpa');
        expect(UpiUriBuilder.validateVpa(vpa), isNotNull, reason: 'VPA: $vpa');
      }
    });
  });

  group('UpiUriBuilder URI construction & encoding', () {
    test('formats amount to 2 decimals, includes cu=INR, and omits empty tn', () {
      final uri100 = UpiUriBuilder.build(
        vpa: 'merchant@okicici',
        payeeName: 'Fresh Mart',
        amount: 100,
      );
      expect(
        uri100,
        'upi://pay?pa=merchant%40okicici&pn=Fresh%20Mart&am=100.00&cu=INR',
      );
      expect(uri100.contains('&tn='), isFalse);

      final uriWhitespaceNote = UpiUriBuilder.build(
        vpa: '9876543210@ybl',
        payeeName: 'Cafe',
        amount: 49.5,
        note: '   ',
      );
      expect(
        uriWhitespaceNote,
        'upi://pay?pa=9876543210%40ybl&pn=Cafe&am=49.50&cu=INR',
      );
      expect(uriWhitespaceNote.contains('&tn='), isFalse);
    });

    test('URL-encodes spaces and special characters in pn and tn', () {
      final uri = UpiUriBuilder.build(
        vpa: 'store.pay@hdfcbank',
        payeeName: 'Sharma & Sons Store',
        amount: 450,
        note: 'Table #4 & Tea',
      );

      expect(uri.startsWith('upi://pay?'), isTrue);
      expect(uri.contains(' '), isFalse);
      expect(uri.contains('pn=Sharma%20%26%20Sons%20Store'), isTrue);
      expect(uri.contains('am=450.00'), isTrue);
      expect(uri.contains('cu=INR'), isTrue);
      expect(uri.contains('tn=Table%20%234%20%26%20Tea'), isTrue);

      final parsed = Uri.parse(uri);
      expect(parsed.scheme, 'upi');
      expect(parsed.host, 'pay');
      expect(parsed.queryParameters['pa'], 'store.pay@hdfcbank');
      expect(parsed.queryParameters['pn'], 'Sharma & Sons Store');
      expect(parsed.queryParameters['am'], '450.00');
      expect(parsed.queryParameters['cu'], 'INR');
      expect(parsed.queryParameters['tn'], 'Table #4 & Tea');
    });
  });

  group('UpiUriBuilder boundary validation', () {
    test('rejects amounts <= 0 or > 100000 and allows 100000', () {
      expect(
        () => UpiUriBuilder.build(
          vpa: 'merchant@okicici',
          payeeName: 'Shop',
          amount: 0,
        ),
        throwsA(isA<UpiValidationException>()),
      );

      expect(
        () => UpiUriBuilder.build(
          vpa: 'merchant@okicici',
          payeeName: 'Shop',
          amount: -10,
        ),
        throwsA(isA<UpiValidationException>()),
      );

      expect(
        () => UpiUriBuilder.build(
          vpa: 'merchant@okicici',
          payeeName: 'Shop',
          amount: 100000.01,
        ),
        throwsA(isA<UpiValidationException>()),
      );

      final maxUri = UpiUriBuilder.build(
        vpa: 'merchant@okicici',
        payeeName: 'Shop',
        amount: 100000,
      );
      expect(maxUri.contains('am=100000.00'), isTrue);
    });

    test('rejects notes longer than 50 characters', () {
      final longNote = 'A' * 51;
      expect(
        () => UpiUriBuilder.build(
          vpa: 'merchant@okicici',
          payeeName: 'Shop',
          amount: 50,
          note: longNote,
        ),
        throwsA(isA<UpiValidationException>()),
      );
    });
  });
}
