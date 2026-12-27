// Run with `flutter test --enable-impeller`: the shaders' own code runs on the
// GPU of the host.
//
// Laws the renderer spells twice, in Dart and in GLSL: Dart draws by them
// where no shader does, or plans by them what the shaders read. Each test
// gives both the same inputs, from a seed.

import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/painting.dart' show AxisDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/copy_frost.dart';
import 'package:liquid_glass_renderer/src/composer/copy_levels.dart';
import 'package:liquid_glass_renderer/src/ios27/ios27_looks.dart';
import 'package:liquid_glass_renderer/src/painting/frost_dissolve.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/plan/read_layout.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_color.dart';

import 'shader_probe.dart';

// What the glass shader's laws of a copy and of a band are included in.
const _copy = '''
uniform highp vec2 uSize;
#include "copy_lanes.glsl"
#include "shader_constants.glsl"
#include "frost.glsl"
#include "copy_levels.glsl"
#include "band.glsl"
''';

// The glass shader's laws of one recipe, in the first slot.
String get _recipe {
  final core = File(
    'lib/assets/shaders/liquid_glass_final_render_core.glsl',
  ).readAsStringSync();
  final from = core.indexOf('vec3 applyBleed(');
  final bleed = core.substring(
    from,
    core.indexOf('#if COLOR_MODELS != COLOR_MODELS_DIRECT', from),
  );
  return '''
#define COLOR_MODELS_RECIPE 1
#define COLOR_MODELS COLOR_MODELS_RECIPE
#define GLOW_SLOTS 0
#define FROST_BAND 0
#define COMPUTED_SHAPE 1
#include "shader_constants.glsl"
#include "final_lanes.glsl"
$bleed
#include "recipe_edges.glsl"
#include "recipe_face.glsl"
''';
}

const _looks = <GlassLook>[
  Ios27RegularLook(brightness: Brightness.light),
  Ios27RegularLook(brightness: Brightness.dark),
  Ios27RegularLook(brightness: Brightness.light, highContrast: true),
  Ios27RegularLook(brightness: Brightness.dark, highContrast: true),
  Ios27ClearLook(brightness: Brightness.light),
  Ios27LensLook(brightness: Brightness.light),
  Ios27LensLook.small(brightness: Brightness.dark),
  Ios27LoupeLook(brightness: Brightness.dark),
];

// Every look at a few sizes and settings.
final Iterable<(WornLook, GlassSystem)> _worn = [
  for (final look in _looks)
    for (final greyTint in [false, true])
      for (final side in [44.0, 100.0, 300.0])
        for (final (slider, reduced) in [
          (0.0, false),
          (0.35, false),
          (1.0, false),
          (0.5, true),
        ])
          (
            (look: look, side: look.wornSide(side), greyTint: greyTint),
            (slider: slider, reduceTransparency: reduced),
          ),
];

void main() {
  late Random random;
  setUp(() => random = Random(27));
  double between(double low, double high) =>
      low + random.nextDouble() * (high - low);

  group('a scroll edge', () {
    test('dissolves and narrows its blur by the same rows and stops', () async {
      final cases = [
        for (var i = 0; i < 2000; i++)
          (
            dissolve: FrostDissolve(
              between(0, 200),
              between(201, 400),
              floor: between(0, 0.9),
              taper: LiquidGlassFrostTaper(
                atZero: random.nextDouble(),
                atQuarter: random.nextDouble(),
                atHalf: random.nextDouble(),
                atThreeQuarters: random.nextDouble(),
              ),
              fadesOut: i.isEven,
            ),
            row: between(-20, 420),
          ),
      ];
      final shader = await probeShader(
        'banded()',
        source:
            '''
$_copy
vec3 banded() {
    float mask = frostDissolve(arg(0).x, arg(0).y, arg(0).z, arg(1).x);
    return vec3(
        mask,
        frostTaper(mask, vec4(arg(1).yz, arg(2).xy)),
        bandCover(mask, 1.0e3, arg(2).z)
    );
}
''',
        inputs: [
          for (final (:dissolve, :row) in cases)
            [
              row,
              dissolve.whole,
              dissolve.gone,
              dissolve.floor,
              ...dissolve.taper.stops,
              if (dissolve.fadesOut) 1 else 0,
            ],
        ],
      );
      for (final (i, (:dissolve, :row)) in cases.indexed) {
        final mask = dissolve.at(row);
        expect(shader[i], [
          closeTo(mask, 1e-4),
          closeTo(dissolve.taper.at(mask), 1e-3),
          closeTo(dissolve.coverAt(mask), 1e-2),
        ], reason: '$row of ${dissolve.whole} to ${dissolve.gone}');
      }
    });

    test('mixes its fill in by the same shares', () async {
      final cases = [
        for (var i = 0; i < 2000; i++)
          (
            fill: LiquidGlassFrostFill(
              sigma: 30,
              // Past what a fill may ask, too: both keep it within 0 and 1.
              lighten: between(-0.2, 1.4),
              darken: between(-0.2, 1.4),
              cover: between(0.01, 1.2),
            ),
            mask: random.nextDouble(),
            shown: random.nextDouble(),
            under: random.nextDouble(),
            soft: i.isEven,
          ),
      ];
      LiquidGlassFrostBand bandOf(LiquidGlassFrostFill fill, {bool? soft}) =>
          soft!
          ? LiquidGlassFrostBand.soft(
              sigma: 4,
              edge: AxisDirection.up,
              fadeColor: const Color(0x00000000),
              fadeStart: 0,
              fill: fill,
            )
          : LiquidGlassFrostBand.hard(
              sigma: 4,
              edge: AxisDirection.up,
              fadeColor: const Color(0x00000000),
              lineColor: const Color(0x00000000),
              saturation: 1,
              lighten: 0,
              fill: fill,
            );
      final shader = await probeShader(
        'bandFillMix(vec3(arg(0).x), vec4(vec3(arg(0).y), 1.0), arg(0).z, '
        'vec4(arg(1), arg(2).x))',
        source: _copy,
        inputs: [
          for (final (:fill, :mask, :shown, :under, :soft) in cases)
            [
              shown,
              under,
              mask,
              ...bandFillOf(bandOf(fill, soft: soft)),
              0,
              0,
            ],
        ],
      );
      for (final (i, (:fill, :mask, :shown, :under, :soft)) in cases.indexed) {
        final (lighter, darker) = bandOf(fill, soft: soft).fillWeightsAt(mask);
        expect(
          shader[i][0],
          closeTo(
            shown + (under - shown) * (under > shown ? lighter : darker),
            1e-4,
          ),
          reason: '$fill at $mask: $shown toward $under',
        );
      }
    });
  });

  group("a copy's levels", () {
    test('lie where their strip lays them out', () async {
      for (var n = 0; n < 40; n++) {
        final share = 1 << random.nextInt(3);
        final least = between(0.3, 4);
        final copy = Size(
          between(20, 400).roundToDouble(),
          between(20, 300).roundToDouble(),
        );
        final at = Offset(
          between(0, 9).roundToDouble(),
          between(0, 9).roundToDouble(),
        );
        final strip = LevelStrip(
          CopyLevels(
            least: least,
            most: least + between(0, 20),
            fill: between(4, 30),
          ),
          devicePixelRatio: 3,
          share: share,
          copy: copy,
          grid: Offset(
            between(0, 900).roundToDouble(),
            between(0, 900).roundToDouble(),
          ),
        );
        const texture = Size(1024, 1024);
        final lanes = copyLanes(
          strip: strip,
          blur: const GlassBlur(
            sigmas: [1, 1, 1, 1],
            depths: [0, 0, 0],
            fillMix: [1, 1, 1],
          ),
          at: at,
          share: share,
        );
        final levels = [
          for (var k = strip.first; k <= strip.last; k++) k,
        ];
        final points = [
          for (final k in levels)
            for (var i = 0; i < 20; i++)
              (k, Offset(between(0, copy.width), between(0, copy.height))),
        ];
        final shader = await probeShader(
          'vec3(levelUV(arg(0).xy / uSize, arg(0).z, levelStride(arg(0).z)) '
          '* uSize, levelVariance(arg(0).z, levelStride(arg(0).z)))',
          source: _copy,
          inputs: [
            for (final (k, point) in points)
              [at.dx + point.dx, at.dy + point.dy, k.toDouble()],
          ],
          uniforms: {
            'uSize': [texture.width, texture.height],
            'uCopy': lanes,
          },
        );
        for (final (i, (k, point)) in points.indexed) {
          final stride = 1 << k;
          double cell(double at, double grid) =>
              (at + grid) / stride - (grid / stride).floor();
          expect(shader[i], [
            closeTo(
              at.dx +
                  strip.left +
                  strip.columnOf(k) +
                  cell(point.dx, strip.grid.dx),
              0.01,
            ),
            closeTo(
              at.dy + strip.cellsTop + cell(point.dy, strip.grid.dy),
              0.01,
            ),
            closeTo(
              levelVariance(k, share: share),
              levelVariance(k, share: share) * 1e-5,
            ),
          ], reason: 'level $k at $point of $copy, share $share');
        }
      }
    });

    test('are read by the blur each holds', () async {
      // The levels a blur mixes and by how much, in place of their mix.
      const mixes = {
        'levelBlur(uProbeInputs, vec4(0.0), vec2(0.0), arg(0).x)':
            'levelAbove(sigma, below, stride, fromLevel)',
        'levelBlurAt(uProbeInputs, vec2(0.0), vec2(0.0), arg(0).x)': 'above',
      };
      var levels = File(
        'lib/assets/shaders/copy_levels.glsl',
      ).readAsStringSync();
      for (final above in mixes.values) {
        final mix = 'return mix(low, high, $above);';
        expect(levels, contains(mix));
        levels = levels.replaceFirst(
          mix,
          'return vec4(below, below + 1.0, $above, 1.0);',
        );
      }
      final source =
          '''
uniform highp vec2 uSize;
#include "copy_lanes.glsl"
#include "shader_constants.glsl"
$levels
''';
      for (final (blur, share) in [
        for (final blur in mixes.keys)
          for (final share in [1, 2]) (blur, share),
      ]) {
        final sigmas = [for (var i = 0; i < 4000; i++) between(0, 60)];
        final shader = await probeShader(
          '$blur.rgb',
          source: source,
          inputs: [
            for (final sigma in sigmas) [sigma, 0, 0],
          ],
          uniforms: {
            'uSize': [1, 1],
            'uCopy': laneBlock(CopyLane.values, {
              for (final lane in CopyLane.values)
                lane: switch (lane) {
                  CopyLane.levelShare => [share.toDouble()],
                  CopyLane.levelFinest => [1],
                  CopyLane.levelCoarsest => [levelMostDeep.toDouble()],
                  _ => List<double>.filled(lane.width, 0),
                },
            }),
          },
        );
        for (final (i, sigma) in sigmas.indexed) {
          final [below, above, toAbove] = shader[i];
          final variance = sigma * sigma;
          final reason = '$sigma copy pixels at a share of $share, $blur';
          final deepest = levelVariance(levelMostDeep, share: share);
          if (variance > deepest) {
            expect((above, toAbove), (levelMostDeep, 1), reason: reason);
            continue;
          }
          // Where the two part by a rounding, the blur lies at a level.
          final asked = levelBelow(variance, share: share);
          if (below != asked) {
            final edge = levelVariance(max(asked, below.round()), share: share);
            expect(variance, closeTo(edge, edge * 1e-4), reason: reason);
          }
          final from = levelVariance(below.round(), share: share);
          final to = levelVariance(above.round(), share: share);
          expect(
            from + (to - from) * toAbove,
            closeTo(max(variance, from), 1e-2 + to * 1e-4),
            reason: reason,
          );
        }
      }
    });
  });

  group('glass of a recipe', () {
    test('has the face fake glass fits its color matrix to', () async {
      for (final (worn, system) in _worn) {
        final recipe = recipeOf(worn, system);
        final lumas = [for (var i = 0; i <= 32; i++) i / 32];
        final shader = await probeShader(
          'recipeFaceOf(arg(0))',
          source: _recipe,
          inputs: [
            for (final luma in lumas) [luma, luma, luma],
          ],
          uniforms: {
            'uRecipes': recipeLanes(
              worn,
              system: system,
              devicePixelRatio: 3,
            ),
          },
        );
        for (final (i, luma) in lumas.indexed) {
          final face = Color.from(
            alpha: 1,
            red: shader[i][0],
            green: shader[i][1],
            blue: shader[i][2],
          );
          expect(
            lumaWeights.$1 * face.r +
                lumaWeights.$2 * face.g +
                lumaWeights.$3 * face.b,
            closeTo(recipeFaceLuma(recipe.face, luma), 1e-4),
            reason: '$worn under $system at $luma',
          );
        }
      }
    });

    test('has the tint fake glass takes over the page of its look', () async {
      for (final (worn, system) in _worn) {
        final tints = [
          for (var i = 0; i < 40; i++)
            Color.from(
              alpha: 1,
              red: random.nextDouble(),
              green: random.nextDouble(),
              blue: random.nextDouble(),
            ),
        ];
        final page = recipeFaceLuma(
          recipeOf(worn, system).face,
          worn.look.pageLuma,
        ).clamp(0.0, 1.0);
        final fakeLook = FakeGlassLook.of(
          GlassOptics(
            sliderPosition: system.slider,
            reduceTransparency: system.reduceTransparency,
          ),
        );
        final shader = await probeShader(
          'recipeTintOf(vec3(arg(1).x), vec4(arg(0), 1.0))',
          source: _recipe,
          inputs: [
            for (final tint in tints) [tint.r, tint.g, tint.b, page, 0, 0],
          ],
          uniforms: {
            'uRecipes': recipeLanes(
              worn,
              system: system,
              devicePixelRatio: 3,
            ),
          },
        );
        for (final (i, tint) in tints.indexed) {
          final fake = fakeGlassTint(
            fakeLook,
            WornColorModel.recipe(worn),
            tint,
          );
          expect(shader[i].map((c) => c.clamp(0, 1)), [
            closeTo(fake.r, 1e-4),
            closeTo(fake.g, 1e-4),
            closeTo(fake.b, 1e-4),
          ], reason: '$worn tinted $tint');
        }
      }
    });

    test('draws its edges no deeper and no farther out than glass reads '
        'its geometry for them', () async {
      const pixel = 1 / 3;
      for (final (worn, system) in _worn) {
        final recipe = recipeOf(worn, system);
        final (:inward, :outward) = recipeEdges([worn], system);
        final past = [
          for (var i = 0; i < 400; i++)
            (
              depth: i.isEven
                  ? inward + between(0, 20)
                  : -(outward + pixel / 2 + between(0, 4)),
              angle: between(0, 2 * pi),
            ),
        ];
        final shader = await probeShader(
          'edges(arg(0).x, vec2(cos(arg(0).y), sin(arg(0).y)))',
          source:
              '''
$_recipe
vec3 edges(float depth, vec2 normal) {
    return vec3(
        rimHighlight(
            depth, normal, 1.0,
            recipeHighlightWidth(0), recipeHighlightDiffuseWidth(0),
            recipeHighlightSpread(0), recipeHighlightDiffuseBias(0),
            recipeHighlightCurvature(0)
        ) * recipeHighlightOpacity(0),
        depth > 0.0 ? recipeRingOf(depth, normal, 1.0e4) : 0.0,
        recipeSpecularOf(depth, normal)
    );
}
''',
          inputs: [
            for (final (:depth, :angle) in past) [depth / pixel, angle, 0],
          ],
          uniforms: {
            'uRecipes': recipeLanes(
              worn,
              system: system,
              devicePixelRatio: 1 / pixel,
            ),
          },
        );
        for (final (i, (:depth, :angle)) in past.indexed) {
          expect(
            shader[i].map((edge) => edge.abs()),
            everyElement(lessThan(0.5 / 255)),
            reason:
                '$worn under $system at $depth, $angle: ${recipe.ringShadow}',
          );
        }
      }
    });
  });

  test('content over glass bends as the shader bends it', () async {
    LiquidGlassContentBend bend() => LiquidGlassContentBend(
      amount: between(0, 30),
      depth: between(0.5, 30),
    );
    const size = Size(4000, 4000);
    final cases = [
      for (var i = 0; i < 2000; i++)
        (bends: [bend(), bend()], depth: between(0, 40)),
    ];
    final shader = await probeShader(
      'vec3(bent(bent(arg(0).x, arg(1).xy), vec2(arg(1).z, arg(0).y)))',
      source: functionsOf('bent_content.frag'),
      samplers: 1,
      inputs: [
        for (final (bends: [first, second], :depth) in cases)
          [depth, second.depth, 0, first.amount, first.depth, second.amount],
      ],
      uniforms: {
        'uBent': laneBlock(BentContentLane.values, {
          for (final lane in BentContentLane.values)
            lane: lane == BentContentLane.size
                ? [size.width, size.height]
                : List<double>.filled(lane.width, 0),
        }),
      },
    );
    for (final (i, (:bends, :depth)) in cases.indexed) {
      expect(
        shader[i][0],
        closeTo(LiquidGlassContentBend.shownDepthThrough(bends, depth), 1e-2),
        reason: '$bends at $depth',
      );
    }
  });
}
