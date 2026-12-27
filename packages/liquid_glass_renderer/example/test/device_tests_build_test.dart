import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../test/src/app_shader.dart';

/// The Dart files that [file] imports by a path, itself among them, and the
/// packages that they import.
({Set<String> files, Set<String> packages}) _reachedBy(File file) {
  final directive = RegExp(
    "^(?:import|export|part) '(?:package:([^/']+)/)?([^':]+)'",
    multiLine: true,
  );
  final files = <String>{};
  final packages = <String>{};
  final left = [file.absolute.uri];
  while (left.isNotEmpty) {
    final next = left.removeLast();
    if (!files.add(next.toFilePath())) continue;
    final source = File.fromUri(next).readAsStringSync();
    for (final match in directive.allMatches(source)) {
      if (match[1] case final package?) {
        packages.add(package);
      } else {
        left.add(next.resolve(match[2]!));
      }
    }
  }
  return (files: files, packages: packages);
}

void main() {
  // The analyzer reads the renderer's tests with the packages of the renderer,
  // and the app of a device test is built with those of the example.
  test('the example has every package its device tests import', () {
    final config = jsonDecode(
      File('.dart_tool/package_config.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final resolved = {
      for (final package in config['packages']! as List<Object?>)
        (package! as Map<String, Object?>)['name'],
    };
    var shared = 0;
    for (final file in Directory('integration_test').listSync()) {
      if (file is! File || !file.path.endsWith('_test.dart')) continue;
      final (:files, :packages) = _reachedBy(file);
      if (files.length > 1) shared++;
      expect(packages.difference(resolved), isEmpty, reason: file.path);
    }
    expect(shared, greaterThan(0));
  });

  test(
    "the shader of the renderer's tests is an asset of the example",
    () async {
      await loadAppShader();
      expect(appShader.fragmentShader().getUniformFloat('uShift'), isNotNull);
    },
  );
}
