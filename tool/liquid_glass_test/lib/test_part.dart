/// Splits a test file that takes minutes over several files (`TestPart`).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart' as flutter_test;

/// Every [of]th of the tests it is asked for, from the one at [part] on.
///
/// A job of the CI takes at least as long as its longest file, so a file whose
/// tests take minutes is split into files that each run a part of it.
///
/// The file itself holds the number of parts and runs the first:
///
/// ```dart
/// const barParts = 2;
///
/// void main() => barTests(part: TestPart(0, of: barParts));
///
/// void barTests({TestPart? part}) {
///   final testWidgets = (part ?? TestPart.all()).testWidgets;
/// ```
///
/// Its other parts are `bar_1_test.dart` and so on, which call `barTests` with
/// theirs. [expectEveryPartRuns] holds the package to that.
final class TestPart {
  /// Part [part] of [of].
  new(this.part, {required this.of});

  /// All of them.
  new all() : this(0, of: 1);

  /// The first test it runs, counted from 0.
  final int part;

  /// How many parts there are.
  final int of;

  var _asked = 0;

  /// flutter_test's `testWidgets`, where it is the test's turn.
  void testWidgets(
    String description,
    flutter_test.WidgetTesterCallback callback, {
    bool? skip,
    flutter_test.TestVariant<Object?> variant =
        const flutter_test.DefaultTestVariant(),
  }) {
    if (_asked++ % of == part) {
      flutter_test.testWidgets(
        description,
        callback,
        skip: skip,
        variant: variant,
      );
    }
  }
}

/// Expects that every part of every split test file of the package in the
/// working directory has a file that runs it.
void expectEveryPartRuns() {
  final files = {
    for (final file in Directory('test').listSync(recursive: true))
      if (file is File && file.path.endsWith('_test.dart'))
        file.path: file.readAsStringSync(),
  };
  final count = RegExp(r'^const (\w+Parts) = (\d+);', multiLine: true);
  var split = 0;
  for (final MapEntry(key: path, value: text) in files.entries) {
    final match = count.firstMatch(text);
    if (match == null) continue;
    split++;
    final parts = match[1]!;
    final stem = path.replaceFirst('_test.dart', '');
    final run = RegExp('TestPart\\((\\d+), of: $parts\\)');
    flutter_test.expect(
      {
        for (final MapEntry(key: other, value: text) in files.entries)
          for (final match in run.allMatches(text)) other: match[1],
      },
      {
        path: '0',
        for (var i = 1; i < int.parse(match[2]!); i++)
          '${stem}_${i}_test.dart': '$i',
      },
    );
  }
  flutter_test.expect(split, flutter_test.greaterThan(0));
}
