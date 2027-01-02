import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/same_bytes.dart';

void main() {
  final picture = Uint8List.fromList([for (var i = 0; i < 4000; i++) i % 251]);

  String? saidOf(Object? item, Matcher matcher) {
    try {
      expect(item, matcher);
      return null;
    } on TestFailure catch (failure) {
      return failure.message;
    }
  }

  test('a copy of the bytes matches', () {
    expect(Uint8List.fromList(picture), sameBytesAs(picture));
    expect(Uint8List(0), sameBytesAs(Uint8List(0)));
  });

  for (final at in [0, 1999, 3999]) {
    test('one byte apart by one is told, at $at', () {
      final other = Uint8List.fromList(picture)..[at] = picture[at] + 1;
      expect(other, isNot(sameBytesAs(picture)));
      expect(
        saidOf(other, sameBytesAs(picture)),
        contains(
          'differs in 1 of them, first at $at: ${picture[at] + 1} in place of '
          '${picture[at]}',
        ),
      );
    });
  }

  test('fewer bytes, more, or none at all do not match', () {
    final longer = Uint8List(picture.length + 1)..setAll(0, picture);
    expect(longer, isNot(sameBytesAs(picture)));
    expect(Uint8List.sublistView(picture, 1), isNot(sameBytesAs(picture)));
    expect(null, isNot(sameBytesAs(picture)));
    expect(saidOf(longer, sameBytesAs(picture)), contains('has 4001 bytes'));
  });
}
