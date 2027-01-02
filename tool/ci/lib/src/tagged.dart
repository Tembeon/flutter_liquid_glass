import 'dart:io';

/// The test files of the package in the folder [root] that may hold a test
/// with a tag of [selector], by their paths from there, in order.
///
/// `flutter test --tags` learns what tags a file's tests have by compiling and
/// starting it, unless its `@Tags` leave it out. Of a thousand files a few
/// dozen hold a golden, and this finds them by their text: a file whose tags,
/// or those of a file it imports by its path, name one of the selector's.
/// Tags that are worked out (`tags: brightness.name`) may be any, and alchemist
/// gives its `goldenTest` the tag `golden`.
///
/// A selector that asks for more than one of some tags (`&&`, `!`) finds every
/// file.
List<String> taggedFiles(String root, String selector) {
  final wanted = {
    for (final name in _name.allMatches(selector)) name[0]!,
  };
  final findsAll = _narrows.hasMatch(selector);
  final sources = <String, _Source>{};
  _Source read(String path) =>
      sources[path] ??= _Source.of(path, File(path).readAsStringSync());

  bool holdsOne(String test) {
    final seen = <String>{test};
    final open = [test];
    while (open.isNotEmpty) {
      final source = read(open.removeLast());
      if (source.mayBeAny || source.tags.any(wanted.contains)) return true;
      for (final path in source.imports) {
        if (File(path).existsSync() && seen.add(path)) open.add(path);
      }
    }
    return false;
  }

  final tests = [
    for (final file in Directory('$root/test').listSync(recursive: true))
      if (file is File && file.path.endsWith('_test.dart')) file.path,
  ]..sort();
  return [
    for (final test in tests)
      if (findsAll || holdsOne(test)) test.substring(root.length + 1),
  ];
}

final _name = RegExp('[A-Za-z_][A-Za-z0-9_-]*');
final _narrows = RegExp('&&|!');
final _import = RegExp(
  '^(?:import|export|part) [\'"]([^\'":]+\\.dart)[\'"]',
  multiLine: true,
);
final _tags = RegExp(r'@Tags\(|\btags:');
final _quoted = RegExp("['\"]([^'\"]*)['\"]");

/// What the text of a Dart file says of the tags of its tests: which there
/// are, and whether some are worked out as it runs.
class _Source._(
  final Set<String> tags,
  final List<String> imports, {
  required final bool mayBeAny,
}) {
  factory _Source.of(String path, String text) {
    final tags = <String>{if (text.contains('goldenTest(')) 'golden'};
    var mayBeAny = false;
    for (final at in _tags.allMatches(text)) {
      final names = [
        for (final name in _quoted.allMatches(_argumentAt(text, at.end)))
          name[1]!,
      ];
      tags.addAll(names);
      mayBeAny |= names.isEmpty;
    }
    final folder = Uri.file(path);
    return _Source._(tags, [
      for (final it in _import.allMatches(text))
        folder.resolve(it[1]!).toFilePath(),
    ], mayBeAny: mayBeAny);
  }
}

/// The argument that begins at [start] of [text], up to the comma or the
/// bracket that ends it.
String _argumentAt(String text, int start) {
  var depth = 0;
  for (var i = start; i < text.length; i++) {
    switch (text[i]) {
      case '(' || '[' || '{':
        depth++;
      case ')' || ']' || '}' when depth == 0:
        return text.substring(start, i);
      case ')' || ']' || '}':
        depth--;
      case ',' when depth == 0:
        return text.substring(start, i);
    }
  }
  return text.substring(start);
}
