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

  test('every public class that extends Motion is named *Motion', () {
    const motionVocabulary = {'MotionScroll', 'Presence', 'PresentedProgress'};
    final header = RegExp(
      r'^(?:\w+ )*class (\w+)(?:<.*>)? extends (\w+)',
      multiLine: true,
    );
    final superclassOf = {
      for (final match in header.allMatches(listing.api))
        match.group(1)!: match.group(2)!,
    };
    bool extendsMotion(String name) {
      for (var at = superclassOf[name]; at != null; at = superclassOf[at]) {
        if (at == 'Motion') return true;
      }
      return false;
    }

    final laws = superclassOf.keys.where(extendsMotion).toSet();
    expect(laws, containsAll(motionVocabulary));
    expect(
      laws.where(
        (name) => !name.endsWith('Motion') && !motionVocabulary.contains(name),
      ),
      isEmpty,
    );
  });
}
