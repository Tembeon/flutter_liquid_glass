import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ApiListing listing;

  setUpAll(() async {
    listing = await listApi(Directory.current);
  });

  test('the public API is the one reviewed in test/api', () {
    final apart = checkPublicApi(listing);
    if (apart.isNotEmpty) fail(apart.join('\n\n'));
  });
}
