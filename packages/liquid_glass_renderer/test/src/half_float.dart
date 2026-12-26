import 'dart:io';
import 'dart:math';

/// [value] as a 16-bit float holds it: what a phone's GPU keeps of a mediump
/// number, where the GPUs of a computer keep 32 bits.
double toHalf(double value) {
  if (value == 0 || !value.isFinite) return value;
  final size = value.abs();
  final exponent = max((log(size) / ln2).floor(), -14);
  // Eleven bits of a number, the leading one included.
  final unit = pow(2.0, exponent - 10).toDouble();
  final scaled = size / unit;
  final below = scaled.floorToDouble();
  final rest = scaled - below;
  final rounded = rest > 0.5 || (rest == 0.5 && below % 2 == 1)
      ? below + 1
      : below;
  final held = rounded * unit;
  return (held > 65504 ? double.infinity : held) * value.sign;
}

/// A function of floats read from a shader's source, run with every number
/// and every step rounded to a 16-bit float. It takes a body of float
/// declarations and a return, of `+`, `-`, `*`, `/` and brackets.
final class HalfFloatFunction {
  /// The function [name] of the shader file [path], which reads
  /// [constants].
  factory HalfFloatFunction.of(
    String path,
    String name, {
    Map<String, double> constants = const {},
  }) {
    final source = File(path).readAsStringSync();
    final match = RegExp(
      'float $name\\(([^)]*)\\) \\{(.*?)\\n\\}',
      dotAll: true,
    ).firstMatch(source);
    if (match == null) throw StateError('No $name in $path.');
    return HalfFloatFunction._(
      [
        for (final parameter in match[1]!.split(','))
          parameter.trim().split(' ').last,
      ],
      [
        for (final statement in match[2]!.split(';'))
          if (statement.trim() case final text when text.isNotEmpty) text,
      ],
      constants,
    );
  }

  HalfFloatFunction._(this._parameters, this._statements, this._constants);

  final List<String> _parameters;
  final List<String> _statements;
  final Map<String, double> _constants;

  /// What the function returns for [arguments].
  double call(List<double> arguments) {
    final names = {
      for (final MapEntry(:key, :value) in _constants.entries)
        key: toHalf(value),
      for (var i = 0; i < arguments.length; i++)
        _parameters[i]: toHalf(arguments[i]),
    };
    for (final statement in _statements) {
      if (statement.startsWith('return ')) {
        return _Expression(statement.substring(7), names).value;
      }
      final declared = RegExp(
        r'^float (\w+) = (.*)$',
        dotAll: true,
      ).firstMatch(statement);
      if (declared == null) throw FormatException('Not read', statement);
      names[declared[1]!] = _Expression(declared[2]!, names).value;
    }
    throw StateError('The function returns nothing.');
  }
}

class _Expression {
  _Expression(String text, this._names)
    : _tokens = [
        for (final token in RegExp(
          r'[A-Za-z_][\w.]*|\d+\.?\d*|[-+*/()]',
        ).allMatches(text))
          token[0]!,
      ];

  final List<String> _tokens;
  final Map<String, double> _names;
  int _at = 0;

  double get value {
    final sum = _sum();
    if (_at != _tokens.length) throw FormatException('Not read', _tokens[_at]);
    return sum;
  }

  bool _takes(String token) {
    if (_at >= _tokens.length || _tokens[_at] != token) return false;
    _at++;
    return true;
  }

  double _sum() {
    var sum = _product();
    while (true) {
      if (_takes('+')) {
        sum = toHalf(sum + _product());
      } else if (_takes('-')) {
        sum = toHalf(sum - _product());
      } else {
        return sum;
      }
    }
  }

  double _product() {
    var product = _factor();
    while (true) {
      if (_takes('*')) {
        product = toHalf(product * _factor());
      } else if (_takes('/')) {
        product = toHalf(product / _factor());
      } else {
        return product;
      }
    }
  }

  double _factor() {
    if (_takes('-')) return -_factor();
    if (_takes('(')) {
      final inner = _sum();
      if (!_takes(')')) throw const FormatException('An open bracket');
      return inner;
    }
    final token = _tokens[_at++];
    final value = double.tryParse(token) ?? _names[token];
    if (value == null) throw FormatException('No such name', token);
    return toHalf(value);
  }
}
