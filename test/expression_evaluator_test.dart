import 'package:flutter_test/flutter_test.dart';
import 'package:quickpay_qr/core/utils/expression_evaluator.dart';

void main() {
  group('ExpressionEvaluator arithmetic & precedence', () {
    test('evaluates basic operations', () {
      expect(ExpressionEvaluator.evaluateOrZero('120 + 85 + 40'), 245.0);
      expect(ExpressionEvaluator.evaluateOrZero('500 - 125'), 375.0);
      expect(ExpressionEvaluator.evaluateOrZero('3 * 150'), 450.0);
      expect(ExpressionEvaluator.evaluateOrZero('300 / 4'), 75.0);
    });

    test('respects operator precedence (* and / before + and -)', () {
      expect(ExpressionEvaluator.evaluateOrZero('100 + 20 * 2'), 140.0);
      expect(ExpressionEvaluator.evaluateOrZero('200 - 60 / 3'), 180.0);
      expect(ExpressionEvaluator.evaluateOrZero('(100 + 20) * 2'), 240.0);
      expect(ExpressionEvaluator.evaluateOrZero('100 + 20 × 2 - 40 ÷ 4'), 130.0);
    });

    test('handles decimal arithmetic accurately', () {
      expect(ExpressionEvaluator.evaluateOrZero('45.50 + 14.50'), 60.0);
      expect(ExpressionEvaluator.evaluateOrZero('0.1 + 0.2'), 0.3);
      expect(ExpressionEvaluator.evaluateOrZero('19.99 * 2'), 39.98);
    });

    test('handles incomplete trailing operators and empty input gracefully', () {
      final trailingPlus = ExpressionEvaluator.evaluate('100 +');
      expect(trailingPlus.hasError, isFalse);
      expect(trailingPlus.value, 100.0);

      final trailingMul = ExpressionEvaluator.evaluate('100 + 20 *');
      expect(trailingMul.hasError, isFalse);
      expect(trailingMul.value, 120.0);

      final empty = ExpressionEvaluator.evaluate('');
      expect(empty.hasError, isFalse);
      expect(empty.isEmpty, isTrue);
      expect(empty.valueOrZero, 0.0);

      final onlyOperator = ExpressionEvaluator.evaluate('+');
      expect(onlyOperator.hasError, isFalse);
      expect(onlyOperator.valueOrZero, 0.0);
    });

    test('handles division by zero without throwing exceptions', () {
      final result = ExpressionEvaluator.evaluate('100 / 0');
      expect(result.hasError, isTrue);
      expect(result.value, isNull);
      expect(result.errorMessage, isNotNull);
      expect(ExpressionEvaluator.evaluateOrZero('100 / 0'), 0.0);
    });
  });

  group('ExpressionEvaluator keypad input helpers', () {
    test('prevents multiple decimal points in a single number', () {
      var expr = '';
      expr = ExpressionEvaluator.appendDigit(expr, '1');
      expr = ExpressionEvaluator.appendDigit(expr, '2');
      expr = ExpressionEvaluator.appendDecimal(expr);
      expr = ExpressionEvaluator.appendDigit(expr, '5');
      expr = ExpressionEvaluator.appendDecimal(expr);
      expect(expr, '12.5');

      expr = ExpressionEvaluator.appendOperator(expr, '+');
      expr = ExpressionEvaluator.appendDigit(expr, '4');
      expr = ExpressionEvaluator.appendDecimal(expr);
      expr = ExpressionEvaluator.appendDigit(expr, '5');
      expect(expr, '12.5+4.5');
      expect(ExpressionEvaluator.evaluateOrZero(expr), 17.0);
    });

    test('replaces trailing operator and supports backspace', () {
      var expr = '50+';
      expr = ExpressionEvaluator.appendOperator(expr, '×');
      expect(expr, '50×');
      expr = ExpressionEvaluator.backspace(expr);
      expect(expr, '50');
    });
  });
}
