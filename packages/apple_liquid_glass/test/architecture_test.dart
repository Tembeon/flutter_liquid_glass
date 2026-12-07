import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// What reads a backdrop or takes a copy of the screen. The renderer reads
// the backdrop for every surface, through the view's composer
// (LiquidGlassBackdropFilterLayer for a filter of the widget layer's own).
final _read = RegExp(
  r'toImageSync\(|pushBackdropFilter\(|(?<![\w.])(?:BackdropFilterLayer|'
  r'BackdropFilter|BackdropKey|BackdropGroup)\(',
);

// Code the stack replaced, with the files that still hold it. A listed file
// that stops offending fails too, so the list only shrinks.
final _bans = <String, (RegExp, Set<String>)>{
  'a release velocity comes from InputRegion': (
    RegExp(r'\bVelocityTracker\b'),
    {},
  ),
  // A motion keeps its time on its Motion's cursor and asks its parts
  // whether they rest; the cursor and the clock are kinesis's own.
  'a motion keeps no clock of its own': (
    RegExp(r'\bdouble _now\b'),
    {
      'lib/src/kinesis/motion/clock.dart',
      'lib/src/kinesis/motion/motion.dart',
    },
  ),
  'rest tolerances are MotionRest': (RegExp(r'\bGlassRest\b'), {}),
  // A renderer reads a body's field when it draws one (GlassOutline).
  'no widget asks which renderer draws it': (
    RegExp(r'(?<!other )\bis!? (?:Flat|Liquid|Adaptive)GlassRenderer\b'),
    {},
  ),
  'a press is a GlassPress': (RegExp(r'(?<!class )\bFlexInteraction\('), {}),
  'what content sits on is a GlassMaterialContext': (
    RegExp(r'\bGlassSheet\.fillOf\b|\b_GlassCard\b|\b_CardPress\b'),
    {},
  ),
  // Every const Object() is one object, so two such slots of a motion
  // would replace each other's reactions.
  'a reaction slot is a symbol': (
    RegExp(r'static const _\w+ = Object\(\);'),
    {},
  ),
};

void main() {
  for (final MapEntry(key: rule, value: (pattern, allowed)) in _bans.entries) {
    test('lib: $rule', () {
      final found = <String>{};
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'));
      for (final file in files) {
        final code = file.readAsLinesSync().where(
          (line) => !line.trimLeft().startsWith('//'),
        );
        if (code.any(pattern.hasMatch)) found.add(file.path);
      }
      expect(found.difference(allowed), isEmpty, reason: 'new offenders');
      expect(allowed.difference(found), isEmpty, reason: 'drop from the list');
    });
  }

  // The flat renderer draws without the glass renderer, so its magnifier
  // (a text loupe's line) reads the backdrop itself, once while it shows. A
  // leaving glass island keeps an image of its own content's layer, not the
  // backdrop, once as it leaves.
  const flatReads = {
    'lib/src/surfaces/magnifier.dart': 1,
    'lib/src/surfaces/island.dart': 1,
  };

  test('no backdrop read outside the renderer', () {
    final found = <String, int>{};
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in files) {
      var count = 0;
      for (final line in file.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        count += _read.allMatches(line).length;
      }
      if (count > 0) found[file.path] = count;
    }
    expect(found, flatReads);
  });

  group('public libraries', () {
    final export = RegExp(
      r'''export\s+'([^']+)'\s*(show\s+([^;]*))?;''',
      multiLine: true,
    );
    final libraries = [
      for (final folder in ['lib', 'lib/kinesis'])
        ...Directory(folder).listSync().whereType<File>().where(
          (file) => file.path.endsWith('.dart'),
        ),
    ];

    test('export their own files by show lists only', () {
      final offenders = <String>[];
      for (final library in libraries) {
        for (final match in export.allMatches(library.readAsStringSync())) {
          final uri = match.group(1)!;
          final source = uri.startsWith('src/') || uri.startsWith('../src/');
          final whole = !source && !uri.startsWith('package:');
          if (whole) continue;
          // The controls take the renderer's shapes and fields.
          final foreign =
              uri.startsWith('package:') &&
              uri != 'package:liquid_glass_renderer/painting.dart';
          if (foreign || match.group(2) == null) {
            offenders.add('${library.path}: $uri');
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('show no internal name', () {
      final offenders = <String>[];
      for (final library in libraries) {
        for (final match in export.allMatches(library.readAsStringSync())) {
          final names = match.group(3);
          if (names == null || match.group(1)!.startsWith('package:')) continue;
          final source = File(
            '${library.parent.path}/${match.group(1)}',
          ).readAsStringSync();
          for (final name in names.split(',').map((name) => name.trim())) {
            final declared = RegExp(
              r'((?:^@\w+(?:\([^)]*\))?\n)*)^[^\n/]*?'
              r'(?:class|enum|typedef|mixin|extension)\s+(?:const\s+)?'
              '$name\\b',
              multiLine: true,
            ).firstMatch(source);
            if (declared?.group(1)?.contains('@internal') ?? false) {
              offenders.add('${library.path}: $name');
            }
          }
        }
      }
      expect(offenders, isEmpty);
    });
  });
}
