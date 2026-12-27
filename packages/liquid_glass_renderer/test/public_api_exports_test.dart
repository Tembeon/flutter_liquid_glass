import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exports = ListedExports(
    readApiListing(File('test/api/public_api.txt').readAsStringSync()),
  );

  test('each library exports the types its own signatures name, and the '
      'subtypes of one that only this package extends, itself or beside the '
      'main import', () {
    final missing = <String>[];
    for (final MapEntry(key: library, value: names)
        in exports.byLibrary.entries) {
      if (library == _main) continue;
      final namedBy = exports.missingFrom({
        ...names,
        if (library != _painting) ...exports.byLibrary[_main]!,
      }, owners: names);
      for (final type in namedBy.keys.toList()..sort()) {
        missing.add('$library: $type, named by ${namedBy[type]!.join(', ')}');
      }
    }
    if (missing.isNotEmpty) {
      fail(
        'Who builds on the renderer imports one more library beside the main '
        'one: it shows the types its signatures name that the main import '
        'leaves out. Missing:\n${missing.join('\n')}',
      );
    }
  });

  test('the main import exports the types its names take and give, but for '
      "the ones that are another library's", () {
    final names = exports.byLibrary[_main]!;
    final namedBy = exports.missingFrom(names, owners: names);
    final others = {for (final types in _othersOwn.values) ...types};
    final missing = [
      for (final type in namedBy.keys.toList()..sort())
        if (!others.contains(type))
          '$type, named by ${namedBy[type]!.join(', ')}',
    ];
    if (missing.isNotEmpty) {
      fail(
        'An app that uses a name of the main import finds what the name takes '
        'there too. Show the type, or say in _othersOwn why not:\n'
        '${missing.join('\n')}',
      );
    }
    expect(
      others.difference(namedBy.keys.toSet()),
      isEmpty,
      reason: 'No name of the main import takes or gives it any more.',
    );
  });

  test('the main import holds the widgets and the values they take, and '
      'nothing that only a layer or a report takes', () {
    final names = exports.byLibrary[_main]!;
    final taken = {...exports.byLibrary[_library('widgets')]!};
    while (true) {
      final next = exports
          .missingFrom(taken, owners: taken)
          .keys
          .toSet()
          .intersection(names);
      if (next.isEmpty) break;
      taken.addAll(next);
    }
    expect(
      names.difference(taken),
      {for (final types in _forPainters.values) ...types},
    );
  });

  test('the main import leaves nothing of painting.dart out that no other '
      'library shows', () {
    final painting = exports.byLibrary[_painting]!;
    final shown = {
      for (final MapEntry(key: library, value: names)
          in exports.byLibrary.entries)
        if (library != _painting) ...names,
    };
    expect(painting.difference(shown), isEmpty);
  });
}

/// What the main import leaves to another library though its names take or
/// give it, by why an app has no need to name it.
const _othersOwn = {
  'Of rendering.dart, the effects that only a LiquidGlassBackdropFilterLayer '
      'draws: the widget takes a LiquidGlassFilterEffect, their other kind': {
    'LiquidGlassBackdropEffect',
    'LiquidGlassFrostBand',
    'LiquidGlassHardFrostBand',
    'LiquidGlassSoftFrostBand',
  },
};

/// What the main import holds though no widget takes it, by who does.
const _forPainters = {
  'A painter that draws a body beside glass, with the shadows glass casts': {
    'LiquidGlassPathSilhouette',
    'LiquidGlassShapeSilhouette',
    'LiquidGlassSilhouette',
  },
};

String _library(String name) => 'package:liquid_glass_renderer/$name.dart';

final String _main = _library('liquid_glass_renderer');

final String _painting = _library('painting');
