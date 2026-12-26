import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// How a value reads one of its fields, and its copy with that field of
/// another.
typedef EachField<T> = (
  Object? Function(T value) get,
  T Function(T from) copy,
);

/// Expects `copyWith`, equality and `lerp` of a value to hold each of its
/// [fields], which all differ between [a] and [b], and each by itself.
void expectHoldsEachField<T extends Object>(
  Map<String, EachField<T>> fields, {
  required T a,
  required T b,
  required T? Function(T a, T b, double t) lerp,
}) {
  final quarter = lerp(a, b, 0.25)!;
  final threeQuarters = lerp(a, b, 0.75)!;
  for (final MapEntry(key: name, value: (get, copy)) in fields.entries) {
    expect(get(b), isNot(get(a)), reason: name);
    final one = copy(b);
    for (final MapEntry(key: other, value: (otherGet, _)) in fields.entries) {
      expect(
        otherGet(one),
        other == name ? get(b) : otherGet(a),
        reason: '$name copied, $other read',
      );
    }
    expect(one, isNot(a), reason: name);
    expect(one.hashCode, isNot(a.hashCode), reason: name);
    expect(copy(a), a, reason: name);
    expect(copy(a).hashCode, a.hashCode, reason: name);
    switch ((get(a), get(b))) {
      case (final double start, final double end):
        expect(
          get(quarter),
          moreOrLessEquals(start + (end - start) / 4),
          reason: name,
        );
      case (final Offset start, final Offset end):
        expect(get(quarter), Offset.lerp(start, end, 0.25), reason: name);
      case (
        final EdgeInsetsDirectional start,
        final EdgeInsetsDirectional end,
      ):
        expect(
          get(quarter),
          EdgeInsetsDirectional.lerp(start, end, 0.25),
          reason: name,
        );
      case (final bool start, final bool end):
        expect(get(quarter), start, reason: name);
        expect(get(threeQuarters), end, reason: name);
      case (null, final double end):
        expect(get(quarter), isNull, reason: name);
        expect(get(threeQuarters), end, reason: name);
      default:
        fail('$name: no lerp rule for ${get(a).runtimeType}');
    }
  }
}
