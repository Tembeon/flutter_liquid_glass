import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every part of a split test file has a file that runs it', () {
    final files = {
      for (final file in Directory('test/src').listSync().whereType<File>())
        file.uri.pathSegments.last: file.readAsStringSync(),
    };
    final count = RegExp(r'^const (\w+Parts) = (\d+);', multiLine: true);
    var split = 0;
    for (final MapEntry(key: name, value: text) in files.entries) {
      final match = count.firstMatch(text);
      if (match == null) continue;
      split++;
      final parts = match[1]!;
      final stem = name.replaceFirst('_test.dart', '');
      final run = RegExp('TestPart\\((\\d+), of: $parts\\)');
      expect(
        {
          for (final MapEntry(key: other, value: text) in files.entries)
            for (final match in run.allMatches(text)) other: match[1],
        },
        {
          name: '0',
          for (var i = 1; i < int.parse(match[2]!); i++)
            '${stem}_${i}_test.dart': '$i',
        },
      );
    }
    expect(split, greaterThan(0));
  });
}
