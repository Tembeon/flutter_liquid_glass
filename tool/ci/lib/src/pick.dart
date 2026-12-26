import 'package:glass_ci/src/workspace.dart';

/// The packages a run checks, and why those.
class const Picked(final Set<Package> packages, final String reason);

/// Prose, and what other workflows check, tells nothing about the packages.
final _quiet = RegExp(
  r'^([^/]+\.md|LICENSE|docs/.*|plans/.*|website/.*|\.vscode/.*|'
  r'\.github/(ISSUE_TEMPLATE/.*|PULL_REQUEST_TEMPLATE\.md|dependabot\.yaml|'
  r'workflows/.*))$',
);

/// The workflows a run of [workflow] is made of.
Set<String> _workflowsOf(String workflow) => {
  '.github/workflows/$workflow',
  '.github/workflows/changes.yaml',
};

/// What an example's app is made of. The rest of an example, such as its
/// pubspec and its runners, belongs to its package too, whose tests read it.
final _ownOfExample = RegExp('/example/(lib|test|integration_test)/');

/// The packages that the files [changed] since [since] touch, with every
/// package that depends on them. A change outside the packages, such as one
/// to melos.yaml or to this tool, touches all of them.
Picked pick(
  Workspace workspace,
  Iterable<String> changed, {
  required String since,
  String workflow = 'main.yaml',
}) {
  final touched = <Package>{};
  final outside = <String>[];
  for (final file in changed) {
    final holders = workspace.packages.where((it) => it.holds(file)).toList();
    if (holders.isEmpty || holders.any((it) => it.path == 'tool/ci')) {
      if (!_quiet.hasMatch(file) || _workflowsOf(workflow).contains(file)) {
        outside.add(file);
      }
    } else if (_ownOfExample.hasMatch(file)) {
      touched.addAll(holders.where((it) => it.isExample));
    } else {
      touched.addAll(holders);
    }
  }
  if (outside.isNotEmpty) {
    final some = outside.take(3).map((it) => '`$it`').join(', ');
    return Picked(
      {...workspace.packages},
      'Changed outside the packages since $since ($some), so every package '
      'runs.',
    );
  }
  return Picked(
    workspace.withDependents(touched),
    touched.isEmpty
        ? 'Nothing in the packages changed since $since.'
        : 'These changed since $since, with the packages that depend on them.',
  );
}
