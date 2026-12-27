import 'dart:math';

/// The test files that one job runs of one package, the longest first: one
/// started last would run on alone.
class const Run(final String package, final List<String> files);

/// One job of the tests.
class const Job(final String name, final List<Run> runs) {
  Map<String, Object?> toJson() => {
    'name': name,
    'runs': [
      for (final run in runs) {'package': run.package, 'files': run.files},
    ],
  };
}

/// The files a job tests at once (tool/ci/test.sh).
const _atOnce = 3;

/// What a job's tests take, near enough. Past it a job holds up the run;
/// below it, setting up another machine, most of a minute, costs more than it
/// saves while other runs wait for theirs.
const _jobSeconds = 360.0;

/// What a package costs a job before its first test: the build of its assets
/// and the compiler's start.
const _packageSeconds = 20.0;

/// What a file whose time is not known is taken for.
const _unknownSeconds = 5.0;

/// The seconds each test file took by itself, by its path from the root.
typedef TestTimes = Map<String, double>;

/// Deals the test files of each package, given by its folder and name, to jobs
/// that take about as long: a package too long for one job is split over some
/// of its own, and short packages share one.
///
/// Every file goes to one job, whatever [times] knows: it tells how well the
/// jobs are balanced and nothing more.
List<Job> dealJobs(
  Map<({String path, String name}), List<String>> tests,
  TestTimes times,
) {
  final parts = <_Part>[];
  for (final MapEntry(key: package, value: files) in tests.entries) {
    if (files.isEmpty) continue;
    final timed = [
      for (final file in files)
        (file, times['${package.path}/$file'] ?? _unknownSeconds),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final all = timed.fold<double>(0, (sum, it) => sum + it.$2) / _atOnce;
    final count = min(files.length, max(1, (all / _jobSeconds).ceil()));
    final split = [
      for (var i = 0; i < count; i++)
        _Part(package.name, count == 1 ? '' : ' ${i + 1}/$count'),
    ];
    for (final (file, seconds) in timed) {
      split.reduce((a, b) => b.all < a.all ? b : a).add(file, seconds);
    }
    parts.addAll(split);
  }
  parts.sort((a, b) => b.seconds.compareTo(a.seconds));

  final jobs = <List<_Part>>[];
  double secondsOf(List<_Part> job) =>
      job.fold(0, (sum, it) => sum + it.seconds);
  for (final part in parts) {
    final roomy = jobs.where(
      (it) => secondsOf(it) + part.seconds <= _jobSeconds,
    );
    if (roomy.isEmpty) {
      jobs.add([part]);
    } else {
      roomy.first.add(part);
    }
  }
  return [
    for (final job in jobs)
      Job(_nameOf(job), [
        for (final part in job) Run(part.package, part.files),
      ]),
  ];
}

/// The parts of [job], the longest first, as far as the list of a run's
/// checks shows a name.
String _nameOf(List<_Part> job) {
  final names = job.map((it) => '${it.package}${it.shard}');
  final more = job.length - 2;
  return [...names.take(2), if (more > 0) '$more more'].join(', ');
}

class _Part(final String package, final String shard) {
  final files = <String>[];

  /// What its files take one after the other. A file that takes a whole job
  /// leaves room beside it, so the parts are even by this.
  double all = 0;
  double _longest = 0;

  /// How long the job tests it.
  double get seconds => _packageSeconds + max(all / _atOnce, _longest);

  void add(String file, double seconds) {
    files.add(file);
    all += seconds;
    _longest = max(_longest, seconds);
  }
}
