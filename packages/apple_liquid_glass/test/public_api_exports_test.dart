import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

void main() {
  final declarations = readApiListing(
    File('test/api/public_api.txt').readAsStringSync(),
  );
  final rendererNames = File(
    '../liquid_glass_renderer/test/api/public_names.txt',
  ).readAsLinesSync().toSet();

  bool isRendererBlock(ListedDeclaration declaration) =>
      declaration.header.startsWith('re-exported from');

  final full = {
    for (final declaration in declarations)
      if (!declaration.byReference && !isRendererBlock(declaration))
        if (declaration.declares case final name?) name: declaration,
  };
  final types = {
    ...rendererNames,
    for (final declaration in full.values)
      if (_typeKinds.contains(declaration.kind)) declaration.name!,
  };
  final exported = <String, Set<String>>{};
  for (final declaration in declarations) {
    final names = exported[declaration.library] ??= {};
    if (isRendererBlock(declaration)) {
      names.addAll(declaration.lines.map((line) => line.trim()));
    } else if (declaration.declares case final name?) {
      names.add(name);
    }
  }

  final closed = <String>{};
  final subtypes = <String, Set<String>>{};
  for (final declaration in [
    ...readApiListing(
      File(
        '../liquid_glass_renderer/test/api/public_api.txt',
      ).readAsStringSync(),
    ),
    ...declarations,
  ]) {
    final name = declaration.name;
    if (declaration.byReference || name == null) continue;
    if (_closed.hasMatch(declaration.header)) closed.add(name);
    final supertypes = [
      ?declaration.superclass,
      ...?_implements
          .firstMatch(declaration.header)
          ?.group(1)
          ?.split(',')
          .map((type) => type.trim().split('<').first),
    ];
    for (final supertype in supertypes) {
      (subtypes[supertype] ??= {}).add(name);
    }
  }

  final word = RegExp(r'\b[A-Z]\w*');

  // The types that the signatures of [owners] name and [names] lacks, each
  // with who names it, and the subtypes of the closed ones.
  Map<String, Set<String>> missingFrom(
    Set<String> names, {
    required Set<String> owners,
  }) {
    final namedBy = <String, Set<String>>{};
    for (final name in owners) {
      final declaration = full[name];
      if (declaration == null) continue;
      for (final line in [declaration.header, ...declaration.lines]) {
        if (line.trimLeft().startsWith('overrides:')) continue;
        for (final match in word.allMatches(line)) {
          final type = match.group(0)!;
          if (types.contains(type) && !names.contains(type)) {
            (namedBy[type] ??= {}).add(name);
          }
        }
      }
    }
    final pending = [...names, ...namedBy.keys];
    while (pending.isNotEmpty) {
      final type = pending.removeLast();
      if (!closed.contains(type)) continue;
      for (final subtype in subtypes[type] ?? const <String>{}) {
        if (names.contains(subtype) ||
            namedBy.containsKey(subtype) ||
            (full[subtype]?.library.endsWith('/testing.dart') ?? false)) {
          continue;
        }
        namedBy[subtype] = {'$type, which nobody else extends'};
        pending.add(subtype);
      }
    }
    return namedBy;
  }

  test('each library exports the types its own signatures name, and the '
      'subtypes of one that only this package extends', () {
    final missing = <String>[];
    for (final MapEntry(key: library, value: names) in exported.entries) {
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
    final names = exported[_umbrella]!;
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

const _typeKinds = {'class', 'mixin', 'enum', 'extension type', 'typedef'};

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

final _closed = RegExp('^(?:sealed|abstract final) ');

final _implements = RegExp(r'\bimplements ([^{]+)');

final _reexport = RegExp(
  r"^export 'package:(?!apple_liquid_glass/src/)[^']+'\s+show\s+([^;]+);",
  multiLine: true,
);
