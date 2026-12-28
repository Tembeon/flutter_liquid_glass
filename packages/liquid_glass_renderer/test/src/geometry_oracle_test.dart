import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'gpu_test_helpers.dart';
import 'scene_oracle.dart';
import 'shared.dart';

// Random scenes against the scene of sdf.glsl worked out on the CPU at every
// pixel, over every shape ([sceneAt]): what the tiling and the geometry pass
// leave out changes nothing they draw.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void holdsTiles({
    required bool paths,
    required int scenes,
    bool cuts = false,
    bool corners = false,
  }) {
    var constants = 0;
    var cut = 0;
    var crowds = 0;
    for (var scene = 0; scene < scenes; scene++) {
      final random = Random(9000 + scene);
      final width = 40 + random.nextInt(400);
      final height = 40 + random.nextInt(300);
      final whole = randomOracleScene(
        random,
        count: switch (scene % 4) {
          0 => 1,
          1 => 2,
          2 => 1 + random.nextInt(geometryMaxShapesPerDraw),
          _ => 1 + geometryMaxShapesPerDraw + random.nextInt(24),
        },
        width: width.toDouble(),
        height: height.toDouble(),
        largest: [60.0, 240.0, 600.0][random.nextInt(3)],
        paths: paths,
        corners: corners,
      );
      final shapes = cuts
          ? cutAtRandom(
              random,
              whole,
              width: width.toDouble(),
              height: height.toDouble(),
            )
          : whole;
      final reach = GlassReach(
        inward: [2.0, 12.0, 40.0, 80.0][random.nextInt(4)],
        outward: [1.0, 2.0, 5.0, 12.0][random.nextInt(4)],
        coarseTexel: [1, 2, 4][random.nextInt(3)],
        interiorTexel: random.nextInt(4) == 0 ? Tiling.size : 0,
      );
      final slack = random.nextInt(3) == 0 ? 3.0 : 0.0;
      final tiled = Tiling.shapes(
        encodeOracle(shapes),
        width: width,
        height: height,
        reach: reach,
        slack: slack,
      );
      // With slack, the tiling as it serves the shapes once they moved.
      Offset drift() => Offset.fromDirection(
        random.nextDouble() * 2 * pi,
        random.nextDouble() * slack * 0.999,
      );
      final drawn = [
        for (final shape in shapes)
          if (slack == 0)
            shape
          else
            shape.movedBy(drift(), cutBy: cuts ? drift() : Offset.zero),
      ];
      final tiling = slack == 0
          ? tiled
          : tiled.held(encodeOracle(drawn), reach: reach)!;
      if (tiling.droppedShapes > 0) continue;
      if (drawn.length > geometryMaxShapesPerDraw) crowds++;
      var group = -1;
      final groupOf = [
        for (final shape in drawn)
          if (shape.startsGroup) ++group else group,
      ];
      final GlassReach(:inward, :outward, :coarseTexel) = tiling.reach;
      final scenario = 'scene $scene: $shapes';
      for (var row = 0; row < tiling.rows; row++) {
        for (var column = 0; column < tiling.columns; column++) {
          final kind = tiling.kindAt(column, row);
          if (kind == TileKind.ring) continue;
          constants++;
          for (var y = row * Tiling.size + 0.5; y < (row + 1) * 16; y += 3) {
            for (
              var x = column * Tiling.size + 0.5;
              x < (column + 1) * 16;
              x += 3
            ) {
              final distance = sceneAt(drawn, x, y).distance;
              expect(
                kind == TileKind.outside
                    ? distance >= outward - 1e-6
                    : distance <= -inward + 1e-6,
                isTrue,
                reason: '$kind at $x, $y lies at $distance; $scenario',
              );
            }
          }
        }
      }
      // A run of a tile's list works out what every shape would, wherever a
      // read may take it.
      for (final run in tiling.runs) {
        final set = tiling.shapeSets[run.shapes];
        final members = run.members.isWhole
            ? [
                for (final (at, i) in set.indexed)
                  (i, at == 0 || groupOf[set[at - 1]] != groupOf[i]),
              ]
            : [
                for (final (at, starts) in run.members.listed)
                  (set[at], starts),
              ];
        if (members.length == drawn.length) continue;
        cut++;
        final near = run.members.isWhole
            ? outward
            : outward + 1.5 * coarseTexel;
        final apron = coarseTexel / 2;
        final left = run.column * Tiling.size - apron;
        final top = run.row * Tiling.size - apron;
        final right = (run.column + run.length) * Tiling.size + apron;
        final bottom = (run.row + run.tall) * Tiling.size + apron;
        for (var y = top; y <= bottom; y += 4.7) {
          for (var x = left; x <= right; x += 4.7) {
            final full = sceneAt(drawn, x, y);
            final listed = sceneAt(drawn, x, y, members: members);
            if (full.distance >= near) {
              expect(listed.distance, greaterThanOrEqualTo(near - 1e-6));
              continue;
            }
            expect(
              [
                full.distance - listed.distance,
                full.ox - listed.ox,
                full.oy - listed.oy,
              ].every((off) => off.abs() < 1e-5),
              isTrue,
              reason: '$members at $x, $y: $listed for $full; $scenario',
            );
          }
        }
      }
    }
    expect(constants, greaterThan(10000 * scenes / 160));
    expect(cut, greaterThan(1000 * scenes / 160));
    expect(crowds, greaterThan((corners ? 25 : 30) * scenes / 160));
  }

  test(
    'constant tiles and shape lists hold for every kind of shape, size, '
    'corner and placement',
    () => holdsTiles(paths: false, scenes: 160),
  );

  test(
    'constant tiles and shape lists hold with paths among the shapes',
    () => holdsTiles(paths: true, scenes: 80),
  );

  test(
    'constant tiles and shape lists hold with squircles of four corners of '
    'their own among the shapes',
    () => holdsTiles(paths: false, corners: true, scenes: 160),
  );

  test(
    'constant tiles and shape lists hold for shapes that clips cut',
    () => holdsTiles(paths: true, scenes: 160, cuts: true),
  );

  test('a tiling holds a cut as far as its slack, and no other cut', () {
    const reach = GlassReach(inward: 12, outward: 2);
    ShapeSet cutTo(Rect? box) => encodeOracle([
      OracleShape(
        type: RawShapeType.squircle,
        width: 120,
        height: 80,
        radius: 20,
        centerX: 80,
        centerY: 60,
        cut: box == null ? null : RRect.fromRectXY(box, 6, 6),
      ),
    ]);
    const box = Rect.fromLTWH(0, 0, 90, 200);
    final tiled = Tiling.shapes(
      cutTo(box),
      width: 160,
      height: 120,
      reach: reach,
      slack: 2,
    );
    Tiling? held(Rect? box) => tiled.held(cutTo(box), reach: reach);
    expect(held(box.translate(1.9, 0)), isNotNull);
    expect(held(box.translate(2.1, 0)), isNull);
    expect(held(const Rect.fromLTWH(0, 0, 91, 200)), isNull);
    expect(held(null), isNull);
  });

  test(
    'shapes that clips cut are drawn as the scene has them, and nothing past '
    'the cut',
    () async {
      final renderer = await createGeometryRenderer();
      var drawn = 0;
      var cutOff = 0;
      for (var scene = 0; scene < 40; scene++) {
        const width = 260;
        const height = 200;
        final random = Random(700 + scene);
        final whole = randomOracleScene(
          random,
          count: 1 + scene % 9,
          width: width.toDouble(),
          height: height.toDouble(),
          largest: 160,
          paths: scene.isOdd,
          corners: scene % 4 > 1,
        );
        final shapes = cutAtRandom(
          random,
          whole,
          width: width.toDouble(),
          height: height.toDouble(),
        );
        const reach = GlassReach(inward: 12, outward: 5);
        final atlas = await AtlasTexels.read(
          renderer
              .renderAtlas(
                Tiling.shapes(
                  encodeOracle(shapes),
                  width: width,
                  height: height,
                  reach: reach,
                ),
              )
              .image,
        );
        for (var y = 0; y < height; y++) {
          for (var x = y % 2; x < width; x += 2) {
            final exact = sceneAt(shapes, x + 0.5, y + 0.5).distance;
            final inward = atlas.inwardAt(x, y);
            final bool holds;
            if (exact > reach.outward) {
              holds = inward < 0.05 - reach.outward;
              if (sceneAt(whole, x + 0.5, y + 0.5).distance < 0) cutOff++;
            } else if (exact < -reach.inward) {
              holds = inward > reach.inward - 0.05;
            } else {
              holds = (inward + exact).abs() <= 0.05;
              drawn++;
            }
            if (!holds) fail('$inward at $x, $y of scene $scene: $shapes');
          }
        }
      }
      expect(drawn, greaterThan(50000));
      expect(cutOff, greaterThan(50000));
    },
    skip: expectFlutterGpuFallback,
  );

  group('a coarse tile reads', () {
    const coarse = 4;

    // Reads the coarse tiles [shapes] have in a buffer of [width] x [height]
    // pixels every [step] pixels; gives the tiles of each kind.
    ({int fine, int coarse}) readCoarse(
      List<OracleShape> shapes, {
      required int width,
      required int height,
      required GlassReach reach,
      int step = 2,
      double within = 0.25,
    }) {
      final tiling = Tiling.shapes(
        encodeOracle(shapes),
        width: width,
        height: height,
        reach: reach,
      );
      final texels = <(int, int), double>{};
      double texel(int x, int y) => texels[(x, y)] ??= sceneAt(
        shapes,
        (x + 0.5) * coarse,
        (y + 0.5) * coarse,
      ).distance;
      var fineTiles = 0;
      var coarseTiles = 0;
      for (final run in tiling.runs) {
        if (run.texel == 1) {
          fineTiles += run.length * run.tall;
          continue;
        }
        coarseTiles += run.length * run.tall;
        final right = (run.column + run.length) * Tiling.size;
        final bottom = (run.row + run.tall) * Tiling.size;
        for (var y = run.row * Tiling.size + 0.5; y < bottom; y += step) {
          for (var x = run.column * Tiling.size + 0.5; x < right; x += step) {
            final exact = sceneAt(shapes, x, y).distance;
            if (exact > reach.outward || exact < -reach.inward) continue;
            final left = (x / coarse - 0.5).floor();
            final top = (y / coarse - 0.5).floor();
            final across = x / coarse - 0.5 - left;
            final down = y / coarse - 0.5 - top;
            final read =
                (texel(left, top) * (1 - across) +
                        texel(left + 1, top) * across) *
                    (1 - down) +
                (texel(left, top + 1) * (1 - across) +
                        texel(left + 1, top + 1) * across) *
                    down;
            expect(read, closeTo(exact, within), reason: '$x, $y of $shapes');
          }
        }
      }
      return (fine: fineTiles, coarse: coarseTiles);
    }

    test('within a quarter pixel of a shape stretched, turned or skewed', () {
      const width = 256;
      const height = 192;
      var coarseTiles = 0;
      for (var scene = 0; scene < 900; scene++) {
        final shapes = randomOracleScene(
          Random(scene),
          count: 1,
          width: width.toDouble(),
          height: height.toDouble(),
          corners: scene >= 600,
        );
        coarseTiles += readCoarse(
          shapes,
          width: width,
          height: height,
          reach: const GlassReach(
            inward: 24,
            outward: 3,
            coarseTexel: coarse,
          ),
        ).coarse;
      }
      expect(coarseTiles, greaterThan(3000));
    });

    test(
      'within a quarter pixel of a sheet, whose straight sides are coarse as '
      'those of a panel',
      () {
        for (final type in [
          RawShapeType.squircle,
          RawShapeType.squirclePair,
          RawShapeType.squircleCorners,
        ]) {
          var fineTiles = 0;
          var coarseTiles = 0;
          for (var scene = 0; scene < 12; scene++) {
            final random = Random(scene);
            double between(double a, double b) =>
                a + (b - a) * random.nextDouble();
            final width = between(300, 1080);
            final height = between(300, 1400);
            final corners = [
              for (var i = 0; i < 4; i++) Radius.circular(between(0, 170)),
            ];
            final tiles = readCoarse(
              [
                OracleShape(
                  type: type,
                  width: width,
                  height: height,
                  radius: between(20, 150),
                  bottomRadius: between(0, 170),
                  corners: type == RawShapeType.squircleCorners
                      ? BorderRadius.only(
                          topLeft: corners[0],
                          topRight: corners[1],
                          bottomLeft: corners[2],
                          bottomRight: corners[3],
                        )
                      : null,
                  centerX: width / 2 + between(1, 4),
                  centerY: height / 2 + between(1, 4),
                ),
              ],
              width: width.ceil() + 6,
              height: height.ceil() + 6,
              // The glass of a sheet at three device pixels a point.
              reach: const GlassReach(
                inward: 86.5,
                exactInward: 58.75,
                outward: 3.4,
                coarseTexel: coarse,
              ),
              step: 5,
            );
            fineTiles += tiles.fine;
            coarseTiles += tiles.coarse;
          }
          expect(coarseTiles, greaterThan(10 * fineTiles), reason: '$type');
        }
      },
    );

    test('within a pixel of three glasses fused', () {
      const width = 300;
      const height = 260;
      for (final type in [RawShapeType.squircle, RawShapeType.squirclePair]) {
        var coarseTiles = 0;
        for (var scene = 0; scene < 120; scene++) {
          final random = Random(scene);
          double between(double a, double b) =>
              a + (b - a) * random.nextDouble();
          final blend = between(24, 84);
          coarseTiles += readCoarse(
            [
              for (var i = 0; i < 3; i++)
                OracleShape(
                  type: type,
                  width: between(40, 220),
                  height: between(40, 220),
                  radius: between(4, 20),
                  bottomRadius: between(4, 20),
                  centerX: between(0, width.toDouble()),
                  centerY: between(0, height.toDouble()),
                  blend: blend,
                  startsGroup: i == 0,
                ),
            ],
            width: width,
            height: height,
            reach: const GlassReach(
              inward: 24,
              outward: 3,
              coarseTexel: coarse,
            ),
            within: 1,
          ).coarse;
        }
        expect(coarseTiles, greaterThan(300), reason: '$type');
      }
    });
  });

  test('stretched shapes of a blend group fuse as they do with every shape '
      'worked out', () async {
    final renderer = await createGeometryRenderer();
    var fused = 0;
    for (var scene = 0; scene < 24; scene++) {
      final random = Random(100 + scene);
      const width = 260;
      const height = 140;
      double between(double a, double b) => a + (b - a) * random.nextDouble();
      final blend = between(20, 60);
      // The second glass, pulled towards the first, a little nearer or
      // farther than they blend over.
      final pulled = between(1.2, 2);
      final wide = between(40, 60);
      final shapes = [
        OracleShape(
          type: RawShapeType.values[scene % 4],
          width: 90,
          height: between(50, 110),
          radius: 20,
          bottomRadius: 12,
          centerX: 50,
          centerY: 70,
          blend: blend,
        ),
        OracleShape(
          type: RawShapeType.values[scene ~/ 4 % 4],
          width: wide,
          height: between(50, 110),
          radius: 20,
          bottomRadius: 12,
          centerX: 95 + blend * between(0.8, 1.4) + wide * pulled / 2,
          centerY: between(50, 90),
          basis: (pulled, 0, 0, 1),
          blend: blend,
          startsGroup: false,
        ),
      ];
      final tiling = Tiling.shapes(
        encodeOracle(shapes),
        width: width,
        height: height,
        reach: const GlassReach(inward: 12, outward: 5),
      );
      final atlas = await AtlasTexels.read(
        renderer.renderAtlas(tiling).image,
      );
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final exact = -sceneAt(shapes, x + 0.5, y + 0.5).distance;
          if (exact < -5 || exact > 12) continue;
          fused++;
          expect(
            atlas.inwardAt(x, y),
            closeTo(exact, 0.05),
            reason: 'scene $scene at $x, $y: $shapes',
          );
        }
      }
    }
    expect(fused, greaterThan(50000));
  }, skip: expectFlutterGpuFallback);

  test('paths fuse with one another and with every other shape as the scene '
      'has them', () async {
    final renderer = await createGeometryRenderer();
    var fused = 0;
    for (var scene = 0; scene < 24; scene++) {
      const width = 260;
      const height = 200;
      final shapes = randomOracleScene(
        Random(300 + scene),
        count: 2 + scene % 7,
        width: width.toDouble(),
        height: height.toDouble(),
        largest: 120,
        paths: true,
      );
      const reach = GlassReach(inward: 12, outward: 5);
      final atlas = await AtlasTexels.read(
        renderer
            .renderAtlas(
              Tiling.shapes(
                encodeOracle(shapes),
                width: width,
                height: height,
                reach: reach,
              ),
            )
            .image,
      );
      for (var y = 0; y < height; y++) {
        // Every other pixel, the ones between in the next row.
        for (var x = y % 2; x < width; x += 2) {
          final exact = sceneAt(shapes, x + 0.5, y + 0.5);
          if (exact.distance > reach.outward ||
              exact.distance < -reach.inward) {
            continue;
          }
          final reason = 'scene $scene at $x, $y: $shapes';
          final (distance, nx, ny, _) = atlas.pixel(x, y);
          expect(distance, closeTo(-exact.distance, 0.05), reason: reason);
          // Where two outlines are as near, 32 bits may take either.
          final jumps =
              const [(-0.05, 0.0), (0.05, 0.0), (0.0, -0.05), (0.0, 0.05)]
                  .map(
                    (by) => sceneAt(shapes, x + 0.5 + by.$1, y + 0.5 + by.$2),
                  )
                  .any(
                    (near) =>
                        (near.ox - exact.ox).abs() +
                            (near.oy - exact.oy).abs() >
                        0.02,
                  );
          if (jumps) continue;
          fused++;
          final length = sqrt(exact.ox * exact.ox + exact.oy * exact.oy);
          final shown = length > 1e-4 ? sqrt(min(length, 1)) / length : 0;
          expect(nx, closeTo(exact.ox * shown, 0.03), reason: reason);
          expect(ny, closeTo(exact.oy * shown, 0.03), reason: reason);
        }
      }
    }
    expect(fused, greaterThan(25000));
  }, skip: expectFlutterGpuFallback);

  test('three shapes join without a step in the glass between them', () async {
    final renderer = await createGeometryRenderer();
    const width = 320;
    const height = 280;
    for (final blend in [20.0, 40.0, 60.0]) {
      for (var scene = 0; scene < 24; scene++) {
        final random = Random(500 + scene);
        double between(double a, double b) => a + (b - a) * random.nextDouble();
        final shapes = [
          for (var i = 0; i < 3; i++)
            OracleShape(
              type: RawShapeType.ellipse,
              width: between(52, 120),
              height: between(52, 120),
              centerX: 160 + between(-70, 70),
              centerY: 140 + between(-60, 60),
              blend: blend,
              startsGroup: i == 0,
            ),
        ];
        final atlas = await AtlasTexels.read(
          renderer
              .renderAtlas(
                Tiling.shapes(
                  encodeOracle(shapes),
                  width: width,
                  height: height,
                  reach: const GlassReach(inward: 24, outward: 3),
                ),
              )
              .image,
        );
        bool drawn(double inward) => inward > -3 && inward < 24;
        for (var y = 0; y + 1 < height; y++) {
          for (var x = 0; x + 1 < width; x++) {
            final here = atlas.inwardAt(x, y);
            if (!drawn(here)) continue;
            for (final beside in [
              atlas.inwardAt(x + 1, y),
              atlas.inwardAt(x, y + 1),
            ]) {
              // A pixel on it lies a pixel deeper at most; where three round
              // joins add up, half as much again. The reason is put into words
              // for a step alone: there are millions of pixels.
              if (!drawn(beside) || (beside - here).abs() < 1.8) continue;
              fail(
                'a step of ${beside - here}, blend $blend at $x, $y: '
                '$shapes',
              );
            }
          }
        }
      }
    }
  }, skip: expectFlutterGpuFallback);

  for (final (name, shapes, width, height) in [
    (
      'a trail of 40 shapes in one blend group',
      [
        for (var i = 0; i < 40; i++)
          OracleShape(
            type: RawShapeType.ellipse,
            width: 40,
            height: 40,
            radius: 20,
            centerX: 30.0 + i * 11,
            centerY: 90 + 50 * sin(i / 5),
            blend: 24,
            startsGroup: i == 0,
          ),
      ],
      490,
      180,
    ),
    (
      'two rows of 10 shapes, a blend group each',
      [
        for (var i = 0; i < 20; i++)
          OracleShape(
            type: RawShapeType.squircle,
            width: 40,
            height: 40,
            radius: 14,
            centerX: 30.0 + i % 10 * 46,
            centerY: i < 10 ? 30 : 74,
            blend: 24,
            startsGroup: i % 10 == 0,
          ),
      ],
      480,
      110,
    ),
  ]) {
    test('$name draws every one of them', () async {
      final renderer = await createGeometryRenderer();
      final tiling = Tiling.shapes(
        encodeOracle(shapes),
        width: width,
        height: height,
        reach: const GlassReach(inward: 12, outward: 5),
      );
      final atlas = await AtlasTexels.read(renderer.renderAtlas(tiling).image);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final exact = -sceneAt(shapes, x + 0.5, y + 0.5).distance;
          if (exact < -5 || exact > 12) continue;
          expect(
            atlas.inwardAt(x, y),
            closeTo(exact, 0.05),
            reason: 'at $x, $y',
          );
        }
      }
    }, skip: expectFlutterGpuFallback);
  }
}
