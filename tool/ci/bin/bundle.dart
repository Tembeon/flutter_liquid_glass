// Puts the test files of the package in the working directory together, many
// to a process, and prints the files to give `flutter test` in their place
// (lib/src/bundles.dart).
//
//   dart tool/ci/bin/bundle.dart <processes at once> <<<"$TEST_FILES"
//
// Each line of the input is a file, and after a tab the seconds it takes,
// where they are known.

import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/bundles.dart';

Future<void> main(List<String> arguments) async {
  final files = <TimedFile>[];
  final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    if (line.isEmpty) continue;
    final [path, ...seconds] = line.split('\t');
    files.add((path: path, seconds: seconds.map(double.parse).firstOrNull));
  }
  // The packages for Dart alone have a few files that compile in no time.
  if (!File('pubspec.yaml').readAsStringSync().contains('flutter_test:')) {
    for (final file in files) {
      stdout.writeln(file.path);
    }
    return;
  }
  // Twice as many as run at once, for those that end late to find others
  // beside them.
  final bundles = writeBundles(
    Directory.current.path,
    files,
    perKind: 2 * int.parse(arguments.single),
  );
  bundles.forEach(stdout.writeln);
}
