import 'package:api_listing/listed_fields.dart';
import 'package:test/test.dart';

void main() {
  test('finds the fields a member leaves out, of either constructor form', () {
    expect(
      fieldsLeftOutOf('''
class const Primary({final int a = 0, final int? b, int notAField = 0}) {
  Primary copyWith({int? a, int? b}) => Primary(a: a ?? this.a);

  @override
  bool operator ==(Object other) => other is Primary && other.a == a;

  static Primary lerp(Primary a, Primary b, double t) => a;
}

class Plain {
  const Plain(this.a, this.b);

  static const none = Plain(0, 0);

  final int a;
  final int b;
  final workedOut = 1;

  @override
  bool operator ==(Object other) =>
      other is Plain && other.a == a && other.b == b;
}
'''),
      [
        'Primary.copyWith: b',
        'Primary.==: b',
        'Primary.lerp: b',
      ],
    );
  });

  test('reads what a member calls in its class', () {
    expect(
      fieldsLeftOutOf('''
class A {
  const A(this._raw, this.b);

  final int _raw;
  final int b;

  int get cooked => _raw + 1;

  bool same(A other) => other.b == b;

  @override
  bool operator ==(Object other) =>
      other is A && other.cooked == cooked && same(other);
}
'''),
      isEmpty,
    );
  });
}
