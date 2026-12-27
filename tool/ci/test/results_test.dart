import 'dart:convert';

import 'package:glass_ci/src/results.dart';
import 'package:test/test.dart';

const _root = '/home/runner/work/glass/glass';

List<String> _report(List<Map<String, Object?>> events) => [
  for (final event in events) jsonEncode(event),
];

Map<String, Object?> _suite(int id, String path) => {
  'type': 'suite',
  'suite': {'id': id, 'platform': 'vm', 'path': path},
};

Map<String, Object?> _start(
  int id,
  int suite,
  int time, {
  String name = 'draws',
  bool loads = false,
}) => {
  'type': 'testStart',
  'time': time,
  'test': {
    'id': id,
    'name': name,
    'suiteID': suite,
    'groupIDs': loads ? <int>[] : [1],
  },
};

Map<String, Object?> _done(
  int id,
  int time, {
  String result = 'success',
  bool skipped = false,
}) => {
  'type': 'testDone',
  'testID': id,
  'time': time,
  'result': result,
  'hidden': false,
  'skipped': skipped,
};

void main() {
  test('a file takes what it took to load and each of its tests', () {
    final results = Results.read(
      _report([
        {'type': 'start', 'time': 0},
        _suite(0, '$_root/packages/glass/test/a_test.dart'),
        _start(1, 0, 0, name: 'loading a_test.dart', loads: true),
        _done(1, 2000),
        _suite(2, 'test/b_test.dart'),
        _start(3, 0, 2000),
        _start(4, 2, 2100),
        _done(3, 5000),
        _done(4, 2200, skipped: true),
      ]),
      path: 'packages/glass',
    );
    expect(results.seconds, {
      'packages/glass/test/a_test.dart': 5.0,
      'packages/glass/test/b_test.dart': 0.1,
    });
    expect((results.ran, results.skipped), (1, 1));
    expect(results.failures, isEmpty);
  });

  test('a file in a bundle has its own time, and its failure its name', () {
    const file = 'test/a_test.dart';
    final results = Results.read(
      _report([
        _suite(0, '$_root/packages/glass/test/.bundles/0.dart'),
        _start(1, 0, 0, name: 'loading 0.dart', loads: true),
        _done(1, 9000),
        for (final (id, name) in [(1, ''), (2, file), (3, '$file a glass')])
          {
            'type': 'group',
            'group': {'id': id, 'suiteID': 0, 'name': name},
          },
        {
          'type': 'testStart',
          'time': 9000,
          'test': {
            'id': 4,
            'name': '$file a glass draws',
            'suiteID': 0,
            'groupIDs': [1, 2, 3],
          },
        },
        {'type': 'error', 'testID': 4, 'error': 'Expected: 1'},
        _done(4, 9500, result: 'failure'),
      ]),
      path: 'packages/glass',
    );
    expect(results.seconds, {'packages/glass/$file': 0.5});
    final failure = results.failures.single;
    expect(
      (failure.file, failure.test),
      ('packages/glass/$file', 'a glass draws'),
    );
  });

  test('a failure tells what the test said, and so does a file that does not '
      'compile', () {
    final results = Results.read(
      _report([
        _suite(0, '$_root/packages/glass/test/a_test.dart'),
        _start(1, 0, 0),
        {'type': 'error', 'testID': 1, 'error': 'Expected: 1\n  Actual: 2\n'},
        _done(1, 10, result: 'failure'),
        _start(2, 0, 10, name: 'loading b_test.dart', loads: true),
        {'type': 'error', 'testID': 2, 'error': 'Failed to load'},
        _done(2, 20, result: 'error'),
      ]),
      path: 'packages/glass',
    );
    final [test, file] = results.failures;
    expect(test.file, 'packages/glass/test/a_test.dart');
    expect(test.error, contains('Actual: 2'));
    expect(file.error, contains('Failed to load'));
  });

  test('a test that never ended failed', () {
    final results = Results.read(
      _report([
        _suite(0, '$_root/packages/glass/test/a_test.dart'),
        _start(1, 0, 0, name: 'waits'),
      ]),
      path: 'packages/glass',
    );
    expect(results.failures.single.test, 'waits');
  });
}
