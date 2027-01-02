import 'dart:io';

import 'package:test/test.dart';

/// A plain `flutter test` is bounded by files in the folder it runs in, which
/// a new package has to bring.
void main() {
  final root = Directory.current.parent.parent.path;
  final packages = [
    for (final file in Directory(
      root,
    ).listSync(recursive: true, followLinks: false))
      if (file is File &&
          file.path.endsWith('/pubspec.yaml') &&
          !file.path.contains(_made) &&
          Directory('${file.parent.path}/test').existsSync() &&
          file.readAsStringSync().contains('  flutter_test:'))
        file.parent.path,
  ];

  test('the packages with widget tests are found', () {
    expect(packages, contains('$root/packages/liquid_glass_renderer'));
    expect(packages, contains('$root/website/demos'));
  });

  for (final package in packages) {
    final name = package.substring(root.length + 1);
    test('$name runs one test file at a time on a Mac', () {
      final config = File('$package/dart_test.yaml').readAsStringSync();
      final up = '../' * name.split('/').length;
      expect(config, startsWith('include: ${up}dart_test.yaml\n'));
    });

    test('$name draws on four threads', () {
      expect(
        File('$package/SwiftShader.ini').readAsStringSync(),
        endsWith('[Processor]\nThreadCount=4\n'),
      );
    });
  }

  test('the config they include bounds a Mac', () {
    expect(
      File('$root/dart_test.yaml').readAsStringSync(),
      endsWith('  mac-os:\n    concurrency: 1\n'),
    );
  });
}

final _made = RegExp(
  r'/(build|\.dart_tool|node_modules|ephemeral|\.symlinks)/',
);
