import 'package:glass_ci/src/again.dart';
import 'package:glass_ci/src/results.dart';
import 'package:glass_ci/src/workspace.dart';
import 'package:test/test.dart';

const _glass = Package(name: 'glass', path: 'packages/glass', dependsOn: {});

Results _failed(Iterable<String> files) =>
    Results.read(const [], path: _glass.path)
      ..failures.addAll([
        for (final file in files)
          Failure('${_glass.path}/$file', 'draws', 'Expected: 1'),
      ]);

void main() {
  test('each file that failed runs once more', () {
    final run = runAgain(
      _glass,
      _failed(['test/a_test.dart', 'test/a_test.dart', 'test/b_test.dart']),
    );
    expect(run?.package, 'glass');
    expect(run?.files.keys, ['test/a_test.dart', 'test/b_test.dart']);
  });

  test('a run that failed with no failure told does not run again', () {
    expect(runAgain(_glass, _failed(const [])), isNull);
  });

  test('a process that ended early does not run again', () {
    expect(
      runAgain(_glass, _failed(['test/a_test.dart', 'test/.bundles/0.dart'])),
      isNull,
    );
  });

  test('a change that broke many files does not run them again', () {
    expect(
      runAgain(_glass, _failed([for (var i = 0; i < 40; i++) 'test/$i.dart'])),
      isNull,
    );
  });
}
