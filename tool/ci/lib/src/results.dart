import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/bundles.dart';

/// The reports tool/ci/test.sh left in [folder], by the folder of the package
/// each is on, which names its file.
Map<String, Results> readResults(String folder) {
  final reports = Directory(folder);
  return {
    if (reports.existsSync())
      for (final file in reports.listSync().whereType<File>())
        if (_report.firstMatch(file.path)?[1] case final name?)
          Uri.decodeComponent(name): Results.read(
            file.readAsLinesSync(),
            path: Uri.decodeComponent(name),
          ),
  };
}

final _report = RegExp(r'([^/]+)\.json$');

/// A test that failed, and what it said.
class const Failure(final String file, final String test, final String error);

/// What a run of `flutter test --file-reporter=json:` tells.
class Results {
  /// Reads the [lines] of a report on the package in the folder [path].
  factory Results.read(Iterable<String> lines, {required String path}) {
    final results = Results._();
    final suites = <int, String>{};
    // The names of the groups in a bundle. The first group within its root is
    // one of its files, by the path from the package's folder.
    final bundled = <int, String>{};
    final tests = <int, ({String name, String file, int start, int groups})>{};
    final errors = <int, StringBuffer>{};
    for (final line in lines) {
      if (!line.startsWith('{')) continue;
      final event = jsonDecode(line) as Map<String, Object?>;
      switch (event) {
        case {
          'type': 'suite',
          'suite': {'id': final int id, 'path': final String file},
        }:
          final at = file.indexOf('/$path/');
          suites[id] = at < 0 ? '$path/$file' : file.substring(at + 1);
        case {
          'type': 'group',
          'group': {
            'id': final int id,
            'name': final String name,
            'suiteID': final int suite,
          },
        }:
          if (isBundle(suites[suite]!)) bundled[id] = name;
        case {
          'type': 'testStart',
          'time': final int time,
          'test': {
            'id': final int id,
            'name': final String name,
            'suiteID': final int suite,
            'groupIDs': final List<Object?> groups,
          },
        }:
          final file = groups.length > 1 ? bundled[groups[1]] : null;
          tests[id] = (
            name: file == null ? name : name.substring(file.length + 1),
            file: file == null ? suites[suite] ?? '' : '$path/$file',
            start: time,
            groups: groups.length,
          );
        case {
              'type': 'print',
              'testID': final int id,
              'message': final String message,
            }
            when message.contains(_caught):
          (errors[id] ??= StringBuffer()).writeln(_thrown(message, path));
        case {
              'type': 'error',
              'testID': final int id,
              'error': final String error,
            }
            when errors[id] == null || !error.startsWith(_above):
          (errors[id] ??= StringBuffer()).writeln(error.trimRight());
        case {
          'type': 'testDone',
          'testID': final int id,
          'time': final int time,
          'result': final String result,
          'skipped': final bool skipped,
        }:
          final test = tests.remove(id)!;
          if (!isBundle(test.file)) {
            final seconds = (time - test.start) / 1000;
            results.seconds.update(
              test.file,
              (all) => all + seconds,
              ifAbsent: () => seconds,
            );
          }
          // The runner opens a file as a test of no group.
          if (test.groups > 0) skipped ? results.skipped++ : results.ran++;
          if (result != 'success') {
            results.failures.add(
              Failure(test.file, test.name, '${errors[id] ?? result}'),
            );
          }
      }
    }
    for (final test in tests.values) {
      results.failures.add(
        Failure(test.file, test.name, 'The run ended before the test did.'),
      );
    }
    return results;
  }

  Results._();

  /// How long each file took by itself, by its path from the root.
  final Map<String, double> seconds = {};

  final List<Failure> failures = [];
  int ran = 0;
  int skipped = 0;
}

/// How a widget test's error begins, which is printed in full before it.
const _above = 'Test failed. See exception logs above.';

const _caught = 'EXCEPTION CAUGHT BY';

/// What was thrown and where the test expected otherwise, of the [message] in
/// which Flutter tells of an exception, without the stack.
String _thrown(String message, String path) {
  final lines = message.split('\n').skip(1);
  final said = lines
      .takeWhile((it) => !it.startsWith('When the exception was thrown'))
      .take(_longest)
      .join('\n');
  final line = RegExp(
    'file://.*/(${RegExp.escape(path)}/.* line \\d+)',
  ).firstMatch(message)?[1];
  return [said.trim(), if (line != null) 'at $line'].join('\n');
}

/// The lines of an exception that a summary shows.
const _longest = 30;
