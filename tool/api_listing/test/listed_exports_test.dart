import 'package:api_listing/api_listing.dart';
import 'package:test/test.dart';

const _listing = '''
# package:sample/sample.dart
class Panel extends Widget
  Panel({
    required Look look,
    Edge? edge,
  })
  overrides: Hidden
class Edge (see package:sample/values.dart)
re-exported from package:dep:
  Shape
# package:sample/values.dart
sealed class Look
  factory Look.plain() = PlainLook
final class PlainLook extends Look
final class LitLook extends Look implements Lit<Shape>
sealed class Lit
class Edge
  Shape get shape
# package:sample/testing.dart
final class TestLook extends Look
''';

const _dependency = '''
# package:dep/dep.dart
sealed class Shape
class Oval extends Shape
class Hidden
''';

void main() {
  final exports = ListedExports(
    readApiListing(_listing),
    dependency: readApiListing(_dependency),
  );

  test('a library exports what it declares, shows by reference and '
      're-exports', () {
    expect(exports.byLibrary, {
      'package:sample/sample.dart': {'Panel', 'Edge', 'Shape'},
      'package:sample/values.dart': {
        'Look',
        'PlainLook',
        'LitLook',
        'Lit',
        'Edge',
      },
      'package:sample/testing.dart': {'TestLook'},
    });
    expect(exports.libraryOf('Edge'), 'package:sample/values.dart');
    expect(exports.libraryOf('Oval'), isNull);
  });

  test('finds the types signatures name and a library lacks, with the '
      'subtypes of a closed one, and who names each', () {
    final names = exports.byLibrary['package:sample/sample.dart']!;
    expect(exports.missingFrom(names, owners: names), {
      'Look': {'Panel'},
      'PlainLook': {'Look, which nobody else extends'},
      'LitLook': {'Look, which nobody else extends'},
      'TestLook': {'Look, which nobody else extends'},
      'Oval': {'Shape, which nobody else extends'},
    });
  });

  test('looks at the signatures of its owners alone, and passes over the '
      'subtypes it is told to', () {
    final names = exports.byLibrary['package:sample/sample.dart']!;
    expect(
      exports.missingFrom(
        names,
        owners: {'Edge'},
        but: (subtype) => subtype == 'Oval',
      ),
      isEmpty,
    );
  });
}
