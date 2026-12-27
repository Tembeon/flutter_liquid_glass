import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/pick.dart';
import 'package:glass_ci/src/workspace.dart';
import 'package:test/test.dart';

/// The workspace this package lies in.
final _workspace = Workspace('../..');

Package _package(String path) =>
    _workspace.packages.singleWhere((it) => it.path == path);

Set<String> _picked(List<String> changed, {String workflow = 'main.yaml'}) => {
  for (final package in pick(
    _workspace,
    changed,
    since: 'base',
    workflow: workflow,
  ).packages)
    package.path,
};

void main() {
  final everything = {for (final it in _workspace.packages) it.path};

  test('the packages, and what depends on them, are the ones melos lists', () {
    // test_job.sh names the package it tests in MELOS_PACKAGES, and `melos
    // list` would list that one alone.
    final environment = {...Platform.environment}..remove('MELOS_PACKAGES');
    List<Object?> melos(List<String> arguments) {
      final listed = Process.runSync(
        'melos',
        ['list', '--json', ...arguments],
        workingDirectory: '../..',
        environment: environment,
        includeParentEnvironment: false,
      );
      return jsonDecode(listed.stdout as String) as List<Object?>;
    }

    String nameOf(Object? listed) =>
        (listed! as Map<String, Object?>)['name']! as String;

    expect(
      {for (final it in _workspace.packages) it.name},
      {for (final it in melos(const [])) nameOf(it)},
    );
    for (final package in _workspace.packages) {
      expect(
        {
          for (final it in _workspace.withDependents([package])) it.name,
        },
        {
          for (final it in melos([
            '--scope=${package.name}',
            '--include-dependents',
          ]))
            nameOf(it),
        },
        reason: package.name,
      );
    }
  }, skip: _hasMelos() ? false : 'no melos on the PATH');

  test('every test file of a package is its own', () {
    final package = _package('packages/apple_liquid_glass');
    final tests = _workspace.testsOf(package);
    expect(tests, contains('test/motion/drag_test.dart'));
    expect(tests, everyElement(startsWith('test/')));
    expect(tests.toSet(), hasLength(tests.length));
  });

  test('a change to a package picks it and what depends on it', () {
    expect(
      _picked(['packages/liquid_glass_renderer/lib/a.dart']),
      allOf(
        containsAll([
          'packages/liquid_glass_renderer',
          'packages/liquid_glass_renderer/example',
          'packages/apple_liquid_glass',
          'packages/apple_liquid_glass/example',
          'packages/apple_liquid_glass_test',
        ]),
        isNot(contains('packages/apple_liquid_glass_lints')),
      ),
    );
    expect(_picked(['packages/apple_liquid_glass_lints/lib/a.dart']), {
      'packages/apple_liquid_glass_lints',
    });
    expect(
      _picked(['tool/layer_rules/lib/a.dart']),
      allOf(
        contains('packages/apple_liquid_glass'),
        isNot(contains('tool/docs_api')),
      ),
    );
  });

  test("an example's app picks the example alone, its setup the package", () {
    const example = 'packages/apple_liquid_glass/example';
    expect(_picked(['$example/lib/main.dart']), {example});
    expect(
      _picked(['$example/ios/Runner/Info.plist']),
      containsAll([example, 'packages/apple_liquid_glass']),
    );
  });

  test('prose, the site and other workflows pick nothing', () {
    expect(
      _picked([
        'README.md',
        'website/src/nav.mjs',
        '.github/workflows/docs.yaml',
      ]),
      isEmpty,
    );
  });

  test('what every package is checked with picks every package', () {
    for (final file in [
      'melos.yaml',
      '.fvmrc',
      '.github/actions/setup/action.yaml',
      '.github/workflows/main.yaml',
      '.github/workflows/changes.yaml',
      'tool/ci/test.sh',
    ]) {
      expect(_picked([file]), everything, reason: file);
    }
    const goldens = '.github/workflows/goldens.yaml';
    expect(_picked([goldens]), isEmpty);
    expect(_picked([goldens], workflow: 'goldens.yaml'), everything);
  });
}

bool _hasMelos() {
  try {
    return Process.runSync('melos', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
