import 'dart:convert';

import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:meta/meta.dart';

/// What an atlas pass writes beside the atlas, by [Tiling.looks]: no look,
/// the tint, or the whole look. Its shaders define LOOKS as its index
/// (look_targets.glsl).
@internal
enum AtlasLooks {
  none(0, ''),
  tint(1, 'Tint'),
  all(3, 'Looks');

  const AtlasLooks(this.count, this.suffix);

  /// What a pass writes beside an atlas of [looks].
  factory AtlasLooks.of(ShapeLooks? looks) => switch (looks) {
    null => none,
    ShapeLooks(tintOnly: true) => tint,
    _ => all,
  };

  /// The look textures written.
  final int count;

  /// What its shaders' names say of it.
  final String suffix;
}

/// A texture an atlas pass writes, by its color attachment in
/// look_targets.glsl: the atlas, then the looks [AtlasLooks.count] counts.
/// A shader that writes one alone defines LOOK_ONLY_ and its name.
@internal
enum AtlasTarget {
  geometry('Geometry'),
  tint('Tint'),
  response('Response'),
  weights('Weights');

  const AtlasTarget(this.suffix);

  /// What the names of the shaders that write it alone say of it.
  final String suffix;
}

/// What an atlas pass draws: shapes (tile_shapes_fragment.glsl), shapes with
/// paths among them (tile_paths_fragment.glsl) or a fused body
/// (tile_field_fragment.glsl).
@internal
enum AtlasBody {
  shapes('Shapes'),
  paths('Paths'),
  field('Field');

  const AtlasBody(this.suffix);

  /// What its shaders' names say of it.
  final String suffix;
}

/// A Flutter GPU shader bundle of the atlas passes.
///
/// The compiler takes the shaders of a bundle one after another and most of a
/// minute for them all, so the build hook compiles the bundles side by side.
/// An app reads those its backend draws with: [plain] first, whose
/// [AtlasShader.backend] says which, then [looks] or every one of [only].
@internal
enum AtlasBundle {
  /// The passes without looks, and what each backend's passes share.
  plain('atlas'),

  /// The passes that write looks beside the atlas.
  looks('atlas_looks'),

  /// The passes of shapes that write one target alone.
  shapesOnly('atlas_shapes_only'),

  /// The passes of shapes with paths among them that write one target alone.
  pathsOnly('atlas_paths_only'),

  /// The passes of a fused body that write one target alone.
  fieldOnly('atlas_field_only');

  const AtlasBundle(this.stem);

  /// The bundles of the passes that write one target alone.
  static const List<AtlasBundle> only = [shapesOnly, pathsOnly, fieldOnly];

  /// Its name in the manifest, and its file's without the extension.
  final String stem;

  /// Its asset key.
  String get key => shaderBundleKey(stem);
}

/// A fragment shader of the atlas passes, in one of their shader bundles.
@internal
@immutable
final class AtlasShader {
  /// The shader of [body] that writes [looks] beside the atlas, or with
  /// [only] that target alone, for a backend whose pass takes one color
  /// attachment; such a shader reads the whole look.
  const AtlasShader(this.body, this.looks, {this.only})
    : assert(only == null || looks == AtlasLooks.all, 'It reads every look.');

  /// What it draws.
  final AtlasBody body;

  /// What it writes beside the atlas.
  final AtlasLooks looks;

  /// The one target it writes, if it writes one alone.
  final AtlasTarget? only;

  /// The name of the vertex shader of every atlas pass.
  static const String vertex = 'TileVertex';

  /// The name of the shader that names the backend it was compiled for
  /// (backend_fragment.glsl), which no pass draws.
  static const String backend = 'BackendFragment';

  /// Every atlas fragment shader: each body with each looks, then with each
  /// target alone.
  static final List<AtlasShader> all = [
    for (final body in AtlasBody.values)
      for (final looks in AtlasLooks.values) AtlasShader(body, looks),
    for (final body in AtlasBody.values)
      for (final target in AtlasTarget.values)
        AtlasShader(body, AtlasLooks.all, only: target),
  ];

  /// The contents of [shaderBundleManifest]: the shaders of each
  /// [AtlasBundle], [vertex] and [backend] among the plain one's.
  static String get manifest {
    final bundles = {
      for (final bundle in AtlasBundle.values)
        bundle.stem: {
          if (bundle == AtlasBundle.plain) ...{
            vertex: {'type': 'vertex', 'file': '${_folder}tile_vertex.glsl'},
            backend: {
              'type': 'fragment',
              'file': '${_folder}backend_fragment.glsl',
            },
          },
          for (final shader in all)
            if (shader.bundle == bundle)
              shader.name: {'type': 'fragment', 'file': shader.file},
        },
    };
    return '${const JsonEncoder.withIndent('    ').convert(bundles)}\n';
  }

  static const String _folder = 'lib/assets/shaders/gpu/';

  List<String> get _parts => [
    body.suffix,
    if (only case final only?) ...[
      'Only',
      only.suffix,
    ] else if (looks != AtlasLooks.none)
      looks.suffix,
  ];

  /// The bundle that holds it.
  AtlasBundle get bundle => switch ((only, looks)) {
    (null, AtlasLooks.none) => AtlasBundle.plain,
    (null, _) => AtlasBundle.looks,
    _ => switch (body) {
      AtlasBody.shapes => AtlasBundle.shapesOnly,
      AtlasBody.paths => AtlasBundle.pathsOnly,
      AtlasBody.field => AtlasBundle.fieldOnly,
    },
  };

  /// Its name in the bundle.
  String get name => 'Tile${_parts.join()}Fragment';

  /// Its file, from the package's root.
  String get file {
    final parts = _parts.map((part) => part.toLowerCase()).join('_');
    return '${_folder}tile_${parts}_fragment.glsl';
  }

  /// The source of its file, which defines LOOKS and the LOOK_ONLY_ of its
  /// one target over its body's shader; null for the body's shader itself.
  String? get source => only == null && looks == AtlasLooks.none
      ? null
      : [
          '// Generated from AtlasShader by test/src/atlas_shaders_test.dart:',
          '// do not edit.',
          '',
          '#define LOOKS ${looks.index}',
          if (only case final only?)
            '#define LOOK_ONLY_${only.name.toUpperCase()}',
          '#include "tile_${body.name}_fragment.glsl"',
          '',
        ].join('\n');
}
