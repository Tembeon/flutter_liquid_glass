// Joins what test files took, from the jobs of one run, into what is known of
// all of them, by which bin/plan.dart deals the next run's jobs.
//
//   dart tool/ci/bin/times.dart <times> <folder>
//
// <folder> holds the files bin/report.dart wrote, at any depth.

import 'dart:convert';
import 'dart:io';

void main(List<String> arguments) {
  final [times, folder] = arguments;
  final known = File(times);
  final seconds = {
    if (known.existsSync()) ..._read(known),
    for (final file in Directory(folder).listSync(recursive: true))
      if (file is File) ..._read(file),
  };
  known
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        for (final MapEntry(key: file, value: took) in seconds.entries)
          if (File(file).existsSync()) file: took,
      }),
    );
  stdout.writeln('The seconds of ${seconds.length} test files are known.');
}

Map<String, Object?> _read(File file) =>
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
