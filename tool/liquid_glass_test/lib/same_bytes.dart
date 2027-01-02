/// Compares the bytes of pictures in a test ([sameBytesAs]).
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Matches bytes that are [expected] to the last one, such as the pixels of a
/// picture.
///
/// `expect(bytes, expected)` and `orderedEquals` ask the same, but note where
/// they stand at every byte, which took half the time of a test that compares
/// each frame of a page. A mismatch here says how many bytes differ and where
/// the first is, and prints neither picture.
Matcher sameBytesAs(Uint8List expected) => _SameBytesAs(expected);

final class _SameBytesAs extends Matcher {
  const _SameBytesAs(this.expected);

  final Uint8List expected;

  @override
  bool matches(Object? item, Map<Object?, Object?> matchState) {
    if (item is! Uint8List || item.length != expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (item[i] != expected[i]) return false;
    }
    return true;
  }

  @override
  Description describe(Description description) =>
      description.add('the same ${expected.length} bytes');

  @override
  Description describeMismatch(
    Object? item,
    Description mismatchDescription,
    Map<Object?, Object?> matchState,
    bool verbose,
  ) {
    if (item is! Uint8List) return mismatchDescription.add('is no Uint8List');
    if (item.length != expected.length) {
      return mismatchDescription.add('has ${item.length} bytes');
    }
    final apart = [
      for (var i = 0; i < expected.length; i++)
        if (item[i] != expected[i]) i,
    ];
    final first = apart.first;
    return mismatchDescription.add(
      'differs in ${apart.length} of them, first at $first: ${item[first]} in '
      'place of ${expected[first]}',
    );
  }
}
