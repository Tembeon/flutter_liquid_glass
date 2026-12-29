import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exports = ListedExports(
    readApiListing(File('test/api/public_api.txt').readAsStringSync()),
    dependency: readApiListing(
      File(
        '../liquid_glass_renderer/test/api/public_api.txt',
      ).readAsStringSync(),
    ),
  );

  Map<String, Set<String>> missingFrom(
    Set<String> names, {
    required Set<String> owners,
  }) => exports.missingFrom(
    names,
    owners: owners,
    but: (subtype) =>
        exports.libraryOf(subtype)?.endsWith('/testing.dart') ?? false,
  );

  test('each library exports the types its own signatures name, and the '
      'subtypes of one that only this package extends', () {
    final missing = <String>[];
    for (final MapEntry(key: library, value: names)
        in exports.byLibrary.entries) {
      if (library == _umbrella) continue;
      final namedBy = missingFrom(
        names,
        owners: names.difference(_reexportedBy(library)),
      );
      for (final type in namedBy.keys.toList()..sort()) {
        missing.add('$library: $type, named by ${namedBy[type]!.join(', ')}');
      }
    }
    if (missing.isNotEmpty) {
      fail(
        "A package that builds on one layer imports that layer's library "
        'alone: the src file whose signature names a type of this package or '
        'of the renderer re-exports it, and its library shows it. Missing:\n'
        '${missing.join('\n')}',
      );
    }
  });

  test('the main import exports the types its names take and give, but for '
      'the ones that stay with their layer', () {
    final names = exports.byLibrary[_umbrella]!;
    final namedBy = missingFrom(names, owners: names);
    final stay = {for (final types in _staysWithItsLayer.values) ...types};
    final missing = [
      for (final type in namedBy.keys.toList()..sort())
        if (!stay.contains(type))
          '$type, named by ${namedBy[type]!.join(', ')}',
    ];
    if (missing.isNotEmpty) {
      fail(
        'An app that uses a name of the main import finds what the name takes '
        'there too. Show the type, or say in _staysWithItsLayer why not:\n'
        '${missing.join('\n')}',
      );
    }
    expect(
      stay.difference(namedBy.keys.toSet()),
      isEmpty,
      reason: 'No name of the main import takes or gives it any more.',
    );
  });
}

/// What the main import leaves to the library of its layer though its names
/// take or give it, by why an app has no need to name it.
const _staysWithItsLayer = {
  'A renderer of your own is handed them, by surfaces.dart': {
    'GlassBackdropFillDetails',
    'GlassGroupDetails',
    'GlassMagnifierDetails',
    'GlassScrollEdgeDetails',
    'GlassSurfaceDetails',
  },
  'A control of your own hands them on, or draws with them': {
    'GlassContainerDrawing',
    'GlassLensContent',
    'GlassOutline',
    'RenderListenable',
  },
  'A keyboard or a container of your own is written with them': {
    'GlassIslandAppearance',
    'GlassKeyboardReader',
    'GlassPartnerMotionStyle',
    'TabBarHost',
  },
  'A motion of your own is made of them, by motion.dart': {
    'Motion',
    'MotionPart',
    'MotionTraits',
    'PointerFollower',
    'Presentation',
    'PresentationRouteMixin',
    'Presented',
    'PresentedProgress',
    'ProjectionExit',
    'PulledOpen',
    'SourceGeometry',
  },
  'A layout planned, moved or drawn by hand works with them': {
    'LayoutChange',
    'LayoutItem',
    'LayoutMotion',
    'LayoutPlan',
    'MotionDragRows',
  },
  'A MotionSymbol plays them, on a motion the app commands': {
    'AppearSymbolEffect',
    'BreatheSymbolEffect',
    'DisappearSymbolEffect',
    'PulseSymbolEffect',
    'ScaleSymbolEffect',
  },
  'motor, which an app may import beside this one, has a MotionConverter too': {
    'MotionConverter',
  },
  'The menu places its own rows': {'MenuPlacedKind'},
  'A Matched makes its own participant': {'MatchedParticipant'},
};

/// The umbrella declares nothing: each name it exports is held by the
/// library that declares it or re-exports it.
const _umbrella = 'package:apple_liquid_glass/apple_liquid_glass.dart';

/// The names the src files of [library] re-export from a public library:
/// a type its signatures name that another library declares, which its own
/// signatures, not this library's, answer for.
Set<String> _reexportedBy(String library) {
  final path = library.substring('package:apple_liquid_glass/'.length);
  final folder = Directory('lib/src/${path.replaceFirst('.dart', '')}');
  if (!folder.existsSync()) return const {};
  return {
    for (final file in folder.listSync(recursive: true).whereType<File>())
      for (final match in _reexport.allMatches(file.readAsStringSync()))
        for (final name in match.group(1)!.split(',')) name.trim(),
  };
}

final _reexport = RegExp(
  r"^export 'package:(?!apple_liquid_glass/src/)[^']+'\s+show\s+([^;]+);",
  multiLine: true,
);
