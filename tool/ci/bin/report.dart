// What the tests of a job did: which failed and why, and what took longest.
//
//   dart tool/ci/bin/report.dart <folder> [<times>]
//
// <folder> holds the reports tool/ci/test.sh leaves, one of every package, and
// in alone/ those on the files that failed, tested again each in a process of
// its own (tool/ci/test_job.sh). They go to the step summary, with a note on
// every failure, which GitHub shows on the run and beside the file in a pull
// request. <times> gets the seconds each file took, for bin/times.dart.

import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/results.dart';

const _slowest = 10;

void main(List<String> arguments) {
  final folder = arguments[0];
  final times = arguments.elementAtOrNull(1);
  final results = readResults(folder);
  final alone = readResults('$folder/alone');
  final seconds = {for (final it in results.values) ...it.seconds};
  if (times != null) {
    File(times)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(seconds));
  }

  final failures = [
    for (final MapEntry(key: package, value: it) in results.entries)
      ...(alone[package] ?? it).failures,
  ];
  final failed = {for (final it in failures) it.file};
  final beside = {
    for (final package in alone.keys)
      for (final it in results[package]!.failures)
        if (!failed.contains(it.file)) it,
  };
  for (final failure in failures) {
    _note('error', failure.file, '${failure.test}\n${failure.error}');
  }
  for (final failure in beside) {
    _note('warning', failure.file, '${failure.test}\n$_leans');
  }

  final ran = results.values.fold(0, (sum, it) => sum + it.ran);
  final skipped = results.values.fold(0, (sum, it) => sum + it.skipped);
  final byTime = seconds.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final summary = StringBuffer()
    ..writeln(
      failures.isEmpty
          ? '### $ran tests passed, $skipped skipped'
          : '### ${failures.length} of $ran tests failed, $skipped skipped',
    )
    ..writeln();
  for (final failure in failures) {
    _describe(summary, failure);
  }
  if (beside.isNotEmpty) {
    summary
      ..writeln('#### ${beside.length} failed only beside other files')
      ..writeln()
      ..writeln(_leans)
      ..writeln();
    for (final failure in beside) {
      _describe(summary, failure);
    }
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

const _leans =
    'It failed in a process that its file shares with others and passed where '
    'the file had one of its own. The file leans on what another left there, '
    'or needs the tag `alone` (CLAUDE.md, "Test Structure").';

void _describe(StringBuffer summary, Failure failure) => summary
  ..writeln('<details open><summary><code>${_html(failure.file)}</code>: ')
  ..writeln('${_html(failure.test)}</summary>')
  ..writeln()
  ..writeln('<pre>${_html(failure.error)}</pre></details>')
  ..writeln();

/// Shows [text] on the run and beside [file] in a pull request.
void _note(String level, String file, String text) {
  // An app command ends at its line, and GitHub shows ten of a step.
  final message = text
      .replaceAll('%', '%25')
      .replaceAll('\r', '%0D')
      .replaceAll('\n', '%0A');
  stdout.writeln('::$level file=$file::$message');
}

String _html(String text) => const HtmlEscape().convert(text);
