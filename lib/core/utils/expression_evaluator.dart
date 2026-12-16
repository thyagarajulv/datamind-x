/// Result of evaluating a calculator arithmetic expression.
class EvaluationResult {
  const EvaluationResult({
    required this.value,
    required this.isEmpty,
    required this.hasError,
    this.errorMessage,
  });

  factory EvaluationResult.empty() {
    return const EvaluationResult(
      value: 0.0,
      isEmpty: true,
      hasError: false,
    );
  }

  factory EvaluationResult.error(String message) {
    return EvaluationResult(
      value: null,
      isEmpty: false,
      hasError: true,
      errorMessage: message,
    );
  }

  factory EvaluationResult.success(double value) {
    return EvaluationResult(
      value: value,
      isEmpty: false,
      hasError: false,
    );
  }

  final double? value;
  final bool isEmpty;
  final bool hasError;
  final String? errorMessage;

  double get valueOrZero => (value == null || value!.isNaN || value!.isInfinite)
      ? 0.0
      : value!;
}

/// Safe pure-Dart recursive-descent arithmetic parser and keypad input helper.
class ExpressionEvaluator {
  ExpressionEvaluator._();

  static const Set<String> _operators = <String>{'+', '-', '*', '/'};

  /// Evaluates [rawExpression] using standard operator precedence (* and / before + and -).
  ///
  /// Gracefully strips trailing incomplete operators (e.g. `100 +` -> `100`)
  /// and handles division-by-zero or malformed tokens without throwing.
  static EvaluationResult evaluate(String rawExpression) {
    var expr = _normalize(rawExpression);
    if (expr.isEmpty) {
      return EvaluationResult.empty();
    }

    // Strip incomplete trailing operators so live typing stays responsive.
    while (expr.isNotEmpty && _operators.contains(expr[expr.length - 1])) {
      expr = expr.substring(0, expr.length - 1);
    }

    if (expr.isEmpty) {
      return EvaluationResult.empty();
    }

    final parser = _Parser(expr);
    final result = parser.parse();
    if (result.hasError || result.value == null) {
      return result;
    }

    final val = result.value!;
    if (val.isNaN || val.isInfinite) {
      return EvaluationResult.error('Invalid result');
    }

    // Normalize minor IEEE-754 floating-point drift (e.g. 0.1 + 0.2).
    final cleaned = double.parse(val.toStringAsFixed(6));
    return EvaluationResult.success(cleaned == -0.0 ? 0.0 : cleaned);
  }

  /// Convenience wrapper returning `0.0` when empty or invalid.
  static double evaluateOrZero(String rawExpression) {
    return evaluate(rawExpression).valueOrZero;
  }

  /// Appends a digit `0`-`9` safely to [current].
  static String appendDigit(String current, String digit) {
    if (digit.length != 1 || digit.codeUnitAt(0) < 48 || digit.codeUnitAt(0) > 57) {
      return current;
    }
    // Replace isolated leading zero in the active number segment.
    final segment = _lastNumberSegment(current);
    if (segment == '0') {
      return '${current.substring(0, current.length - 1)}$digit';
    }
    return '$current$digit';
  }

  /// Appends a decimal point only if the current number does not already contain one.
  static String appendDecimal(String current) {
    final segment = _lastNumberSegment(current);
    if (segment.contains('.')) {
      return current;
    }
    if (segment.isEmpty) {
      return '${current}0.';
    }
    return '$current.';
  }

  /// Appends an operator (`+`, `-`, `*`, `/`, `×`, `÷`) safely.
  static String appendOperator(String current, String operatorChar) {
    final normalizedOp = _normalizeChar(operatorChar);
    if (!_operators.contains(normalizedOp)) {
      return current;
    }
    final trimmed = current.trimRight();
    if (trimmed.isEmpty) {
      return current;
    }

    final lastChar = _normalizeChar(trimmed[trimmed.length - 1]);
    if (_operators.contains(lastChar)) {
      return '${trimmed.substring(0, trimmed.length - 1)}$operatorChar';
    }
    if (lastChar == '.') {
      return '${trimmed}0$operatorChar';
    }
    return '$trimmed$operatorChar';
  }

  /// Removes the last character from [current].
  static String backspace(String current) {
    if (current.isEmpty) return '';
    return current.substring(0, current.length - 1);
  }

  static String _lastNumberSegment(String expr) {
    final normalized = _normalize(expr);
    var idx = normalized.length - 1;
    while (idx >= 0) {
      final ch = normalized[idx];
      if (_operators.contains(ch) || ch == '(' || ch == ')') {
        break;
      }
      idx--;
    }
    return normalized.substring(idx + 1);
  }

  static String _normalizeChar(String ch) {
    switch (ch) {
      case '×':
        return '*';
      case '÷':
        return '/';
      case '−':
        return '-';
      default:
        return ch;
    }
  }

  static String _normalize(String raw) {
    return raw
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-');
  }
}

class _Parser {
  _Parser(this._input);

  final String _input;
  int _pos = 0;

  EvaluationResult parse() {
    try {
      final value = _parseExpression();
      if (_pos < _input.length) {
        return EvaluationResult.error('Unexpected token at position $_pos');
      }
      return EvaluationResult.success(value);
    } on _DivisionByZeroException {
      return EvaluationResult.error('Cannot divide by zero');
    } on _ParseException catch (e) {
      return EvaluationResult.error(e.message);
    }
  }

  double _parseExpression() {
    var left = _parseTerm();
    while (_pos < _input.length) {
      final op = _input[_pos];
      if (op != '+' && op != '-') break;
      _pos++;
      final right = _parseTerm();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double _parseTerm() {
    var left = _parseFactor();
    while (_pos < _input.length) {
      final op = _input[_pos];
      if (op != '*' && op != '/') break;
      _pos++;
      final right = _parseFactor();
      if (op == '/') {
        if (right.abs() < 1e-12) {
          throw const _DivisionByZeroException();
        }
        left = left / right;
      } else {
        left = left * right;
      }
    }
    return left;
  }

  double _parseFactor() {
    if (_pos >= _input.length) {
      throw const _ParseException('Unexpected end of expression');
    }

    final ch = _input[_pos];
    if (ch == '+') {
      _pos++;
      return _parseFactor();
    }
    if (ch == '-') {
      _pos++;
      return -_parseFactor();
    }
    if (ch == '(') {
      _pos++;
      final inner = _parseExpression();
      if (_pos >= _input.length || _input[_pos] != ')') {
        throw const _ParseException('Missing closing parenthesis');
      }
      _pos++;
      return inner;
    }

    return _parseNumber();
  }

  double _parseNumber() {
    final start = _pos;
    var dotCount = 0;
    while (_pos < _input.length) {
      final code = _input.codeUnitAt(_pos);
      final isDigit = code >= 48 && code <= 57;
      if (isDigit) {
        _pos++;
      } else if (_input[_pos] == '.') {
        dotCount++;
        if (dotCount > 1) {
          throw const _ParseException('Invalid decimal number');
        }
        _pos++;
      } else {
        break;
      }
    }

    if (start == _pos) {
      throw _ParseException('Expected number at position $_pos');
    }

    final token = _input.substring(start, _pos);
    if (token == '.') {
      throw const _ParseException('Invalid decimal point');
    }

    final parsed = double.tryParse(token);
    if (parsed == null) {
      throw const _ParseException('Invalid number');
    }
    return parsed;
  }
}

class _DivisionByZeroException implements Exception {
  const _DivisionByZeroException();
}

class _ParseException implements Exception {
  const _ParseException(this.message);
  final String message;
}
