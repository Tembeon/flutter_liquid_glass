import 'package:api_listing/api_listing.dart';
import 'package:test/test.dart';

void main() {
  test('the listing reader parts declarations by library, members by their '
      'continued lines, and leaves out what another library lists', () {
    const listing = '''
# package:sample/glass.dart
final class A<T> extends Motion
  A({
    Spring spring = ...,
  })
  final double x
typedef B = void Function()
re-exported from package:y:
  C
# package:sample/motion.dart
function f (see package:x/x.dart)
mixin M on A
''';
    final read = readApiListing(listing);
    expect(
      [for (final d in read) (d.library, d.kind, d.name, d.reExported)],
      [
        ('package:sample/glass.dart', 'class', 'A', false),
        ('package:sample/glass.dart', 'typedef', 'B', false),
        ('package:sample/glass.dart', null, null, true),
        ('package:sample/motion.dart', 'function', 'f', false),
        ('package:sample/motion.dart', 'mixin', 'M', false),
      ],
    );
    final a = read.first;
    expect(a.superclass, 'Motion');
    expect(a.hasMembers, isTrue);
    expect(a.members, [
      ['  A({', '    Spring spring = ...,', '  })'],
      ['  final double x'],
    ]);
    expect(read[2].lines, ['  C']);
    expect(read[3].byReference, isTrue);
  });

  test('declares names a top-level function or variable as well as a type, '
      'and nothing for the lines that close a signature or a re-export', () {
    const listing = '''
# package:sample/glass.dart
const double reach
Future<T?> showThing<T>({
  required int count,
})
class A (see package:x/x.dart)
variable v (see package:x/x.dart)
re-exported from package:y:
  C
''';
    expect(
      [for (final d in readApiListing(listing)) d.declares],
      [
        'reach',
        'showThing',
        null,
        'A',
        'v',
        null,
      ],
    );
  });
}
