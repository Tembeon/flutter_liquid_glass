// The packages a change touches, every package that depends on them, and the
// jobs that test them.
//
//   dart tool/ci/bin/plan.dart [--print packages|tests] [<base>[..<head>]]
//
// The change is <base>..<head>, HEAD when no head is given. With no base, or
// a base outside the head's history, every package is picked.
//
// CI reads the outputs from $GITHUB_OUTPUT and the reason from the step
// summary. $WORKFLOW is the workflow that runs, $TEST_TIMES the file with the
// seconds each test file took (bin/times.dart), and with $TOGETHER false each
// test file has a process of its own. `--print` gives one output as a
// comma-separated list instead, for `melos run test:changed` and
// `analyze:changed`.

import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/jobs.dart';
import 'package:glass_ci/src/pick.dart';
import 'package:glass_ci/src/workspace.dart';

void main(List<String> arguments) {
  final environment = Platform.environment;
  final printed = arguments.firstOrNull == '--print' ? arguments[1] : null;
  final range = arguments.skip(printed == null ? 0 : 2).firstOrNull ?? '';
  final [base, ...heads] = range.split('..');
  final head = heads.firstOrNull ?? 'HEAD';

  final workspace = Workspace(
    Directory.fromUri(Platform.script.resolve('../../../')).path,
  );
  final since = base.length == 40 ? base.substring(0, 8) : base;
  final everything = {...workspace.packages};
  final changed = base.isEmpty ? null : workspace.changedSince(base, head);
  final workflow = environment['WORKFLOW'] ?? 'main.yaml';
  final picked = switch (changed) {
    _ when base.isEmpty => Picked(
      everything,
      'No base to compare with, so every package runs.',
    ),
    null => Picked(
      everything,
      'The base $since is not in the history of $head, so every package runs.',
    ),
    final changed => pick(
      workspace,
      changed,
      since: since,
      workflow: workflow,
    ),
  };

  final packages = [
    for (final package in workspace.packages)
      if (picked.packages.contains(package)) package,
  ];
  final tests = {
    for (final package in packages)
      if (workspace.testsOf(package) case final files when files.isNotEmpty)
        package: files,
  };
  if (printed != null) {
    stdout.writeln(
      (switch (printed) {
        'packages' => packages,
        'tests' => tests.keys,
        _ => throw ArgumentError.value(printed, '--print'),
      }).map((it) => it.name).join(','),
    );
    return;
  }

  final jobs = dealJobs(
    {
      for (final MapEntry(key: package, value: files) in tests.entries)
        (path: package.path, name: package.name): files,
    },
    _timesIn(environment['TEST_TIMES']),
    processes: environment['TOGETHER'] == 'false'
        ? Processes.alone
        : Processes.together,
  );
  final pixels = [
    for (final package in tests.keys)
      if (_hasPixels(workspace, package)) package.name,
  ];
  final fixData = packages.any((it) => workspace.has(it, 'test_fixes'));
  final codegen = packages.any((it) => it.dependsOn.contains('build_runner'));
  final web = [
    for (final package in packages)
      if (package.isExample) package.path,
  ];

  final names = [for (final package in packages) package.name];
  _append(environment['GITHUB_OUTPUT'], stdout, [
    'packages=${names.join(',')}',
    'tests=${jsonEncode([for (final it in tests.keys) it.name])}',
    'test_jobs=${jsonEncode(jobs)}',
    'pixels=${jsonEncode(pixels)}',
    'fix_data=$fixData',
    'codegen=$codegen',
    'web=${jsonEncode(web)}',
    'workflows=${changed?.any(_workflow.hasMatch) ?? true}',
  ]);
  _append(environment['GITHUB_STEP_SUMMARY'], stderr, [
    '### What this run checks',
    '',
    picked.reason,
    if (packages.isNotEmpty) ...[
      '',
      '- Packages: ${_list(names)}',
      '- Tests: ${_list([for (final job in jobs) job.name])}',
      '- Goldens and macOS pixel tests: ${_list(pixels)}',
      '- Code generation checked: $codegen; dart fix data checked: $fixData',
      '- Web builds: ${_list(web)}',
    ],
  ]);
}

final _workflow = RegExp(r'^(\.github/(workflows|actions)/|tool/ci/.*\.sh$)');

TestTimes _timesIn(String? path) {
  if (path == null || !File(path).existsSync()) return const {};
  final times = jsonDecode(File(path).readAsStringSync());
  return (times as Map<String, Object?>).map(
    (file, seconds) => MapEntry(file, (seconds! as num).toDouble()),
  );
}

bool _hasPixels(Workspace workspace, Package package) {
  final tags = File('${workspace.root}/${package.path}/dart_test.yaml');
  return tags.existsSync() &&
      RegExp(
        '^  (golden|macos_pixels):',
        multiLine: true,
      ).hasMatch(tags.readAsStringSync());
}

String _list(List<String> names) =>
    names.isEmpty ? 'none' : names.map((it) => '`$it`').join(', ');

void _append(String? path, IOSink otherwise, List<String> lines) {
  final text = '${lines.join('\n')}\n';
  if (path == null) {
    otherwise.write(text);
  } else {
    File(path).writeAsStringSync(text, mode: FileMode.append);
  }
}
