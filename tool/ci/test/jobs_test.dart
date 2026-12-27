import 'package:glass_ci/src/jobs.dart';
import 'package:test/test.dart';

const _glass = (path: 'packages/glass', name: 'glass');
const _small = (path: 'tool/small', name: 'small');
const _other = (path: 'tool/other', name: 'other');

List<String> _files(int count) => [
  for (var i = 0; i < count; i++) 'test/f${i}_test.dart',
];

List<String> _dealt(List<Job> jobs, String package) => [
  for (final job in jobs)
    for (final run in job.runs)
      if (run.package == package) ...run.files.keys,
];

void main() {
  test('every file goes to one job, whatever is known of its time', () {
    final files = _files(500);
    for (final times in [
      const <String, double>{},
      {'packages/glass/test/f3_test.dart': 9000.0, 'gone': 5.0},
      {for (final file in files) 'packages/glass/$file': file.length * 1.5},
    ]) {
      final jobs = dealJobs({_glass: files, _small: _files(2)}, times);
      expect(_dealt(jobs, 'glass'), unorderedEquals(files));
      expect(_dealt(jobs, 'small'), unorderedEquals(_files(2)));
    }
  });

  test('a long package is split evenly, and starts with its longest files', () {
    final files = _files(400);
    double seconds(String file) => (file.hashCode % 40).toDouble();
    final jobs = dealJobs(
      {_glass: files},
      {
        for (final file in files) 'packages/glass/$file': seconds(file),
      },
    );
    expect(jobs, hasLength(greaterThan(5)));
    expect(jobs.first.name, 'glass 1/${jobs.length}');
    final lengths = [
      for (final job in jobs)
        job.runs.single.files.keys.map(seconds).reduce((a, b) => a + b),
    ]..sort();
    expect(lengths.last - lengths.first, lessThan(45));
    for (final job in jobs) {
      final taken = [...job.runs.single.files.values.nonNulls];
      expect(taken, [...taken]..sort((a, b) => b.compareTo(a)));
    }
  });

  test('a file as long as a job starts it and has others run beside it', () {
    final files = _files(100);
    final jobs = dealJobs(
      {_glass: files},
      {
        for (final file in files) 'packages/glass/$file': 30.0,
        'packages/glass/test/f7_test.dart': 500.0,
      },
    );
    final long = jobs.singleWhere(
      (it) => it.runs.single.files.containsKey('test/f7_test.dart'),
    );
    expect(long.runs.single.files.keys.first, 'test/f7_test.dart');
    expect(long.runs.single.files, hasLength(greaterThan(10)));
  });

  test('files that each start a process fill more jobs', () {
    final files = _files(600);
    final times = {
      for (final file in files) 'packages/glass/$file': 4.0,
    };
    List<Job> dealt(Processes processes) =>
        dealJobs({_glass: files}, times, processes: processes);
    final alone = dealt(Processes.alone);
    final together = dealt(Processes.together);
    expect(alone.length, greaterThan(2 * together.length));
    expect({for (final job in alone) job.toJson()['together']}, {false});
    expect({for (final job in together) job.toJson()['together']}, {true});
  });

  test('short packages share a job, and a package without tests has none', () {
    final jobs = dealJobs({
      _small: _files(2),
      _other: _files(8),
      _glass: const [],
    }, const {});
    expect(jobs.single.name, 'other, small');
    expect(jobs.single.runs, hasLength(2));
  });
}
