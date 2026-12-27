import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

void main() {
  test('the motion names are those of motion.dart and of motion/, by '
      'reference too', () {
    const listing = '''
# package:apple_liquid_glass/glass.dart
class A
# package:apple_liquid_glass/motion.dart
function f (see package:x/x.dart)
# package:apple_liquid_glass/motion/input.dart
mixin M on A
''';
    expect(motionNames(readApiListing(listing)), {'f', 'M'});
  });
}
