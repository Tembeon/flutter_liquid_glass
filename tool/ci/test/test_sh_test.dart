import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory package;

  setUp(() {
    package = Directory.systemTemp.createTempSync('test_sh');
    for (final name in ['a', 'b', 'c']) {
      File('${package.path}/test/${name}_test.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(name == 'b' ? "@Tags(['golden'])\n" : '');
    }
    final flutter = File('${package.path}/bin/flutter')
      ..createSync(recursive: true)
      ..writeAsStringSync('#!/usr/bin/env bash\nprintf "%s\\n" "\$@" >ran\n');
    Process.runSync('chmod', ['+x', flutter.path]);
  });
  tearDown(() => package.deleteSync(recursive: true));

  int runTest(List<String> arguments, [Map<String, String> more = const {}]) {
    final ran = File('${package.path}/ran');
    if (ran.existsSync()) ran.deleteSync();
    return Process.runSync(
      'bash',
      [File('test.sh').absolute.path, ...arguments],
      workingDirectory: package.path,
      environment: {
        for (final name in [
          ...['GITHUB_ACTIONS', 'GLASS_AT_ONCE', 'TEST_FILES', 'TEST_RESULTS'],
          ...['TEST_SHARD', 'TEST_TOGETHER'],
        ])
          name: '',
        'GLASS_HEAVY': 'running',
        'PATH': '${package.path}/bin:${Platform.environment['PATH']}',
        ...more,
      },
    ).exitCode;
  }

  List<String> files() => [
    for (final argument in File('${package.path}/ran').readAsLinesSync())
      if (argument.endsWith('_test.dart')) argument,
  ];

  test('starts the files alone that may hold a test with the tags', () {
    expect(runTest(['--tags', 'golden || macos_pixels']), 0);
    expect(files(), ['test/b_test.dart']);
    expect(runTest(['--tags=golden', '--update-goldens']), 0);
    expect(files(), ['test/b_test.dart']);
  });

  test('ends as flutter does where no test has one', () {
    expect(runTest(['--tags=macos_pixels']), 79);
    expect(File('${package.path}/ran').existsSync(), isFalse);
  });

  test('leaves the files to flutter without tags, and to who names them', () {
    expect(runTest(['--exclude-tags=golden']), 0);
    expect(files(), isEmpty);
    expect(runTest(['--tags=golden', 'test/a_test.dart']), 0);
    expect(files(), ['test/a_test.dart']);
  });

  test('fails where the files cannot be found out', () {
    final dart = File('${package.path}/bin/dart')
      ..writeAsStringSync('#!/usr/bin/env bash\nexit 255\n');
    Process.runSync('chmod', ['+x', dart.path]);
    expect(runTest(['--tags=golden']), 255);
  });

  List<String> atOnce() => [
    for (final argument in File('${package.path}/ran').readAsLinesSync())
      if (argument.startsWith('--concurrency')) argument,
  ];

  test('tests as many files at once as it is told', () {
    expect(runTest([], {'GLASS_AT_ONCE': '3'}), 0);
    expect(atOnce(), ['--concurrency=3']);
  });

  test("leaves a Mac's limit to dart_test.yaml, but not on GitHub", () {
    for (final (name, says) in [('uname', 'Darwin'), ('nproc', '6')]) {
      final file = File('${package.path}/bin/$name')
        ..writeAsStringSync('#!/usr/bin/env bash\necho $says\n');
      Process.runSync('chmod', ['+x', file.path]);
    }
    expect(runTest([]), 0);
    expect(atOnce(), isEmpty);
    expect(runTest([], {'GITHUB_ACTIONS': 'true'}), 0);
    expect(atOnce(), ['--concurrency=3']);
  });
}
