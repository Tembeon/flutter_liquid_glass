/// The first seed of every random walk: a test run walks the same few seeds
/// each time, and the night new ones, from one that the day names
/// (tool/ci/walks.sh). `--dart-define=FROM=2612262000` walks a night's again.
const walkFrom = int.fromEnvironment('FROM');
