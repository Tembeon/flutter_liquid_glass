// What the tests of a job did: which failed and why, and what took longest.
//
//   dart tool/ci/bin/report.dart <folder> [<times>]
//
// <folder> holds the reports tool/ci/test.sh leaves, one a package, named by
// the package's folder. They go to the step summary, with a note on every
// failure, which GitHub shows on the run and beside the file in a pull
// request. <times> gets the seconds each file took, for bin/times.dart.

import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/results.dart';

const _slowest = 10;

void main(List<String> arguments) {
  final [folder, ...rest] = arguments;
  final results = [
    for (final file in Directory(folder).listSync().whereType<File>())
      Results.read(
        file.readAsLinesSync(),
        path: Uri.decodeComponent(
          file.uri.pathSegments.last,
        ).replaceFirst(RegExp(r'\.json$'), ''),
      ),
  ];
  final seconds = {for (final it in results) ...it.seconds};
  final failures = [for (final it in results) ...it.failures];
  if (rest.firstOrNull case final times?) {
    File(times)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(seconds));
  }

  for (final failure in failures) {
    // An app command ends at its line, and GitHub shows ten of a step.
    final message = '${failure.test}\n${failure.error}'
        .replaceAll('%', '%25')
        .replaceAll('\r', '%0D')
        .replaceAll('\n', '%0A');
    stdout.writeln('::error file=${failure.file}::$message');
  }

  final ran = results.fold(0, (sum, it) => sum + it.ran);
  final skipped = results.fold(0, (sum, it) => sum + it.skipped);
  final byTime = seconds.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final summary = StringBuffer()
    ..writeln(
      failures.isEmpty
          ? '### $ran tests passed, $skipped skipped'
          : '### ${failures.length} of $ran tests failed, $skipped skipped',
    )
    ..writeln();
  if (failures.isNotEmpty && Platform.environment['TEST_TOGETHER'] == 'true') {
    summary
      ..writeln('Files share a process here. A test that passes with its file ')
      ..writeln('alone leans on what another left there, or needs the tag ')
      ..writeln('`alone` (CLAUDE.md, "Test Structure").')
      ..writeln();
  }
  for (final failure in failures) {
    summary
      ..writeln('<details open><summary><code>${_html(failure.file)}</code>: ')
      ..writeln('${_html(failure.test)}</summary>')
      ..writeln()
      ..writeln('<pre>${_html(failure.error)}</pre></details>')
      ..writeln();
  }
  summary
    ..writeln('<details><summary>The slowest files</summary>')
    ..writeln()
    ..writeln('| Seconds | File |')
    ..writeln('|---:|---|');
  for (final MapEntry(key: file, value: took) in byTime.take(_slowest)) {
    summary.writeln('| ${took.toStringAsFixed(1)} | `$file` |');
  }
  summary
    ..writeln()
    ..writeln('</details>');

  if (Platform.environment['GITHUB_STEP_SUMMARY'] case final path?) {
    File(path).writeAsStringSync('$summary', mode: FileMode.append);
  } else {
    stdout.write(summary);
  }
}

String _html(String text) => const HtmlEscape().convert(text);
