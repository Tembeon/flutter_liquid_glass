import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:flutter_test/flutter_test.dart';

/// The names this package exports from `apple_liquid_glass` itself.
const _reexported = {
  'ManualMotionClock',
  'MotionHapticCall',
  'MotionHapticEvent',
  'MotionHapticRecorder',
};

void main() {
  late ApiListing listing;

  setUpAll(() async {
    listing = await listApi(Directory.current);
  });

  test('the public API is the one reviewed in test/api', () {
    final apart = checkPublicApi(listing);
    if (apart.isNotEmpty) fail(apart.join('\n\n'));
  });

  test('no name of its own is also a name of apple_liquid_glass, which a '
      'test imports beside it', () {
    final apple = File(
      '../apple_liquid_glass/test/api/public_names.txt',
    ).readAsLinesSync().toSet();
    final own = listing.names
        .split('\n')
        .where((name) => name.isNotEmpty && !_reexported.contains(name));
    expect(own.where(apple.contains), isEmpty);
  });
}
