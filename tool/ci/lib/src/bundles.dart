import 'dart:io';
import 'dart:math';

/// The folder the bundles of a package go to, beside each
/// `flutter_test_config.dart`: `flutter test` runs a file under the nearest.
const bundlesFolder = '.bundles';

/// Whether [path] is a file that [writeBundles] wrote.
bool isBundle(String path) => path.contains('/$bundlesFolder/');

/// A test file by its path from the package's folder, and the seconds it takes
/// where they are known.
typedef TimedFile = ({String path, double? seconds});

/// Writes the test files of the package in the folder [root] into bundles, each
/// a file that runs several of them in one process, and returns the files to
/// give `flutter test`, the longest first.
///
/// Every process compiles all it runs anew, Flutter and the package too. Over
/// a file of a few seconds that takes more than its tests, and in a bundle it
/// happens once. What stays in static state is then shared, so a run now and
/// then has to test each file by itself (full.yaml does each night).
///
/// The files of a bundle run under one `flutter_test_config.dart` and one test
/// binding. There are at most [perKind] bundles for each such pair.
///
/// Not bundled is a file with the tag `alone`, with an annotation a group
/// cannot take, with a binding of its own, or with goldens, which lie beside
/// the file that runs.
List<String> writeBundles(
  String root,
  List<TimedFile> files, {
  required int perKind,
}) {
  final alone = <_Bundle>[];
  final kinds = <String, List<_Bundled>>{};
  for (final file in files) {
    final source = File('$root/${file.path}').readAsStringSync();
    final tags = _tagsOf(source);
    final binding = _bindingOf(source);
    if (_unbundled.hasMatch(source) ||
        tags.contains('alone') ||
        binding.startsWith('_')) {
      alone.add(_Bundle(file.path)..seconds = _secondsOf(file));
    } else {
      final config = _configFolderOf(root, file.path);
      (kinds['$config/$bundlesFolder/$binding'] ??= []).add(
        (path: file.path, tags: tags, seconds: _secondsOf(file)),
      );
    }
  }

  final bundles = <_Bundle>[];
  for (final MapEntry(key: name, value: files) in kinds.entries) {
    files.sort((a, b) => b.seconds.compareTo(a.seconds));
    final seconds = files.fold<double>(0, (sum, it) => sum + it.seconds);
    final count = [
      perKind,
      files.length,
      max(files.length / _fewest, seconds / _shortest).ceil(),
    ].reduce(min);
    final split = [
      for (var i = 0; i < count; i++) _Bundle('$name$i.dart'),
    ];
    for (final file in files) {
      split.reduce((a, b) => b.seconds < a.seconds ? b : a).add(file);
    }
    for (final bundle in split) {
      File('$root/${bundle.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync(bundle.source);
    }
    bundles.addAll(split);
  }
  return [
    for (final it in [
      ...bundles,
      ...alone,
    ]..sort((a, b) => b.seconds.compareTo(a.seconds)))
      it.path,
  ];
}

/// The files, or the seconds of them, that are worth a process of their own.
const _fewest = 8;
const _shortest = 60;

/// What a file whose time is not known is taken for.
const _unknownSeconds = 1.0;

final _unbundled = RegExp(
  r'^@(TestOn|Timeout|Retry|Skip|OnPlatform)\b|Golden(File)?\(',
  multiLine: true,
);
final _tags = RegExp(r'^@Tags\(\[([^\]]*)\]\)', multiLine: true);
final _quoted = RegExp("['\"]([^'\"]+)['\"]");
final _binding = RegExp(r'\b(\w*Binding)(?:\(\)|\.ensureInitialized\(\))');

typedef _Bundled = ({String path, List<String> tags, double seconds});

double _secondsOf(TimedFile file) => file.seconds ?? _unknownSeconds;

List<String> _tagsOf(String source) => [
  for (final tag in _quoted.allMatches(_tags.firstMatch(source)?[1] ?? ''))
    tag[1]!,
];

/// The test binding [source] sets up itself, empty where it takes the one
/// `testWidgets` does. A process has one for good, and says so where a second
/// is set up.
String _bindingOf(String source) => _binding
    .allMatches(source)
    .map((it) => it[1]!)
    .firstWhere(
      (it) =>
          it != 'TestWidgetsFlutterBinding' && it != 'WidgetsFlutterBinding',
      orElse: () => '',
    );

String _configFolderOf(String root, String file) {
  var folder = File(file).parent.path;
  while (folder != 'test' &&
      !File('$root/$folder/flutter_test_config.dart').existsSync()) {
    folder = Directory(folder).parent.path;
  }
  return folder;
}

class _Bundle(final String path) {
  final _files = <_Bundled>[];
  double seconds = 0;

  void add(_Bundled file) {
    _files.add(file);
    seconds += file.seconds;
  }

  String get source {
    final up = '../' * ('/'.allMatches(path).length);
    // The groups of flutter_test, which stands on this package, take no tags.
    final buffer = StringBuffer(
      "import 'package:test_api/scaffolding.dart';\n\n",
    );
    for (final (i, file) in _files.indexed) {
      buffer.writeln("import '$up${file.path}' as test$i;");
    }
    buffer.writeln('\nvoid main() {');
    for (final (i, file) in _files.indexed) {
      final tags = file.tags.map((it) => "'$it'").join(', ');
      buffer.writeln("  group('${file.path}', test$i.main, tags: [$tags]);");
    }
    buffer.writeln('}');
    return '$buffer';
  }
}
