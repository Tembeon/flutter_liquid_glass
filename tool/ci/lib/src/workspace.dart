import 'dart:io';

/// A package of the workspace.
class const Package({
  required final String name,

  /// Its folder, from the workspace's root.
  required final String path,

  /// The names its pubspec depends on, for development too.
  required final Set<String> dependsOn,
}) {
  bool get isExample => path.endsWith('/example');

  bool holds(String file) => file.startsWith('$path/');
}

/// The packages melos.yaml lists, read without melos: the run that picks them
/// starts before any Flutter is there. `test/workspace_test.dart` holds the
/// two together.
class Workspace(final String root) {
  static final _pubspec = RegExp(
    r'^((?:packages|tool)/[^/]+|packages/.+/example)/pubspec\.yaml$',
  );

  late final List<Package> packages = [
    for (final file in _git(['ls-files', '--', '*pubspec.yaml']))
      if (_pubspec.firstMatch(file)?[1] case final path?) _read(path),
  ];

  /// The test files of [package], from its folder.
  List<String> testsOf(Package package) => [
    for (final file in _git(['ls-files', '--', '${package.path}/test']))
      if (file.endsWith('_test.dart')) file.substring(package.path.length + 1),
  ];

  /// Whether [package] has [file], a path from its folder.
  bool has(Package package, String file) =>
      FileSystemEntity.typeSync('$root/${package.path}/$file') !=
      FileSystemEntityType.notFound;

  /// The files that differ between [base] and [head], or null where [base] is
  /// no commit that [head] holds.
  List<String>? changedSince(String base, String head) {
    final known = Process.runSync('git', [
      'merge-base',
      '--is-ancestor',
      base,
      head,
    ], workingDirectory: root);
    if (known.exitCode != 0) return null;
    return _git(['diff', '--name-only', '--no-renames', base, head]);
  }

  /// [packages] of the names in [picked] and every package that depends on
  /// one of them.
  Set<Package> withDependents(Iterable<Package> picked) {
    final all = {...picked};
    for (var before = -1; before != all.length;) {
      before = all.length;
      final names = {for (final package in all) package.name};
      all.addAll(
        packages.where((it) => it.dependsOn.any(names.contains)),
      );
    }
    return all;
  }

  Package _read(String path) {
    final lines = File('$root/$path/pubspec.yaml').readAsLinesSync();
    final dependsOn = <String>{};
    var name = '';
    var section = '';
    for (final line in lines) {
      if (RegExp(r'^(\w+):\s*(\S*)').firstMatch(line) case final top?) {
        section = top[1]!;
        if (section == 'name') name = top[2]!;
      } else if (section == 'dependencies' || section == 'dev_dependencies') {
        if (RegExp(r'^  (\w+):').firstMatch(line) case final one?) {
          dependsOn.add(one[1]!);
        }
      }
    }
    return Package(name: name, path: path, dependsOn: dependsOn);
  }

  List<String> _git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      ['-c', 'core.quotePath=false', ...arguments],
      workingDirectory: root,
    );
    if (result.exitCode != 0) {
      throw ProcessException(
        'git',
        arguments,
        result.stderr as String,
        result.exitCode,
      );
    }
    return [
      for (final line in (result.stdout as String).split('\n'))
        if (line.isNotEmpty) line,
    ];
  }
}
