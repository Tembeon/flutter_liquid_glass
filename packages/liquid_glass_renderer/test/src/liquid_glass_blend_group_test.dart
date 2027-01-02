import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_render_link.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_blend_group.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

void main() {
  group('LiquidGlassBlendGroup', () {
    const blendGroupKey = Key('blend-group');
    late GeometryRenderLink link;
    setUp(() {
      link = GeometryRenderLink();
    });

    tearDown(() {
      link.dispose();
    });

    Widget build(GlassOptics settings, double blend) {
      return CupertinoApp(
        // Inject the stuff that LiquidGlassBlendGroup needs.
        home: RawGlassLayer(
          settings: settings,
          child: LiquidGlassBlendGroup(
            blend: blend,
            key: blendGroupKey,
            child: const Row(
              children: [
                RawGlass(
                  shape: LiquidOval(),
                  child: SizedBox.square(dimension: 100),
                ),
                RawGlass(
                  shape: LiquidRoundedSuperellipse(
                    radius: 20,
                  ),
                  child: SizedBox.square(dimension: 100),
                ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('a hidden shape leaves the group bounds to what shows', (
      tester,
    ) async {
      Widget group({required double hidden}) => CupertinoApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: RawGlassLayer(
            child: LiquidGlassBlendGroup(
              blend: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiquidGlassVisibility(
                    visibility: hidden,
                    child: const RawGlass(
                      shape: LiquidOval(),
                      child: SizedBox.square(dimension: 100),
                    ),
                  ),
                  const SizedBox(width: 200),
                  const RawGlass(
                    shape: LiquidOval(),
                    child: SizedBox.square(dimension: 40),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Rect bounds() => tester.allRenderObjects
          .whereType<RenderLiquidGlassBlendGroup>()
          .firstWhere((group) => group.geometryBlend == 8)
          .maybeRebuildGeometry((
            appearance: const GlassAppearance(
              colorModel: GlassColorModel.direct(
                brightness: Brightness.light,
              ),
            ),
            shadows: const [],
          ))!
          .bounds;

      await tester.pumpWidget(group(hidden: 0));
      await tester.pump();
      expect(bounds().width, moreOrLessEquals(40, epsilon: 1));

      await tester.pumpWidget(group(hidden: 0.5));
      await tester.pump();
      expect(bounds().width, moreOrLessEquals(340, epsilon: 1));

      await tester.pumpWidget(group(hidden: 0));
      await tester.pump();
      expect(bounds().width, moreOrLessEquals(40, epsilon: 1));
    });

    testWidgets('generates reusable GPU geometry metadata', (tester) async {
      await tester.pumpWidget(
        build(const GlassOptics(refractionHeight: 30), 24),
      );
      await tester.pumpAndSettle();

      final renderObject = tester.allRenderObjects
          .whereType<RenderLiquidGlassBlendGroup>()
          .firstWhere((renderObject) => renderObject.geometryBlend == 24);
      final geometry = renderObject.geometry;

      expect(geometry, isA<GeometryCache>());
      expect(geometry!.shapes, hasLength(2));
      expect(geometry.blend, 24);
      expect(geometry.bounds, isNot(Rect.zero));
    }, skip: skipProperGlassTests);

    testWidgets(
      'refreshes grouped shadows without rebuilding the geometry path',
      (tester) async {
        var shadows = const <ShapeShadow>[];
        late StateSetter update;
        await tester.pumpWidget(
          CupertinoApp(
            home: RawGlassLayer(
              settings: const GlassOptics(refractionHeight: 30),
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return LiquidGlassBlendGroup(
                    child: RawGlass(
                      shadows: shadows,
                      shape: const LiquidOval(),
                      child: const SizedBox.square(dimension: 100),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final renderObject = tester.allRenderObjects
            .whereType<RenderLiquidGlassBlendGroup>()
            .firstWhere(
              (renderObject) => renderObject.geometry?.shapes.length == 1,
            );
        final originalRevision = renderObject.geometry!.revision;
        expect(renderObject.geometry!.shapes.single.shadows, isEmpty);

        update(() {
          shadows = const [
            ShapeShadow(
              color: Color(0x20000000),
              offset: Offset(0, 4),
              blurRadius: 8,
            ),
          ];
        });
        await tester.pump();

        expect(renderObject.geometry!.revision, originalRevision);
        expect(
          renderObject.geometry!.shapes.single.shadows,
          castGlassShadows(shadows, Size.zero),
        );
      },
      skip: skipProperGlassTests,
    );

    testWidgets(
      'keeps transformed grouped shapes in local primitive space',
      (
        tester,
      ) async {
        await tester.pumpWidget(
          CupertinoApp(
            home: RawGlassLayer(
              settings: const GlassOptics(refractionHeight: 30),
              child: LiquidGlassBlendGroup(
                key: blendGroupKey,
                child: Center(
                  child: Transform(
                    alignment: Alignment.center,
                    transform: stretchedBy(
                      const Offset(50, 0),
                      const Size(100, 80),
                    ),
                    child: Transform.rotate(
                      angle: .35,
                      child: const RawGlass(
                        shape: LiquidRoundedRectangle(radius: 18),
                        child: SizedBox(width: 100, height: 80),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final renderObject = tester.allRenderObjects
            .whereType<RenderLiquidGlassBlendGroup>()
            .firstWhere(
              (renderObject) => renderObject.geometry?.shapes.length == 1,
            );
        final shape = renderObject.geometry!.shapes.single;

        // Bounds are allowed to grow with the transform, but the SDF primitive
        // remains the child's local 100x80 shape. The transform is represented
        // exactly once by shapeToGeometry.
        expect(shape.renderObject.size, const Size(100, 80));
        expect(shape.shapeBounds.size.width, greaterThan(100));
        expect(shape.shapeToGeometry, isNotNull);
        expect(shape.shapeToGeometry!.getMaxScaleOnAxis(), greaterThan(1));
      },
      skip: skipProperGlassTests,
    );

    testWidgets(
      'warns once when more shapes crowd into one spot than it renders',
      (tester) async {
        final messages = <String>[];
        final previousDebugPrint = debugPrint;
        debugPrint = (message, {wrapWidth}) {
          if (message != null) messages.add(message);
        };
        try {
          await tester.runAsync(precacheLiquidGlass);
          await tester.pumpWidget(
            CupertinoApp(
              home: RawGlassLayer(
                child: LiquidGlassBlendGroup(
                  child: Stack(
                    children: [
                      for (var i = 0; i <= geometryMaxShapesPerDraw; i++)
                        Positioned(
                          left: i * 2,
                          child: const RawGlass(
                            shape: LiquidOval(),
                            child: SizedBox.square(dimension: 20),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.pump();

          expect(
            messages.where((message) => message.contains('the nearest')),
            hasLength(1),
          );
        } finally {
          debugPrint = previousDebugPrint;
        }
      },
      skip: skipProperGlassTests,
    );

    testWidgets(
      'glass longer than an atlas is drawn up to where it ends, with one '
      'warning',
      (tester) async {
        useView(tester, const Size(200, 200));
        await tester.runAsync(precacheLiquidGlass);
        final messages = <String>[];
        final previousDebugPrint = debugPrint;
        debugPrint = (message, {wrapWidth}) {
          if (message != null) messages.add(message);
        };
        const boundary = Key('boundary');
        Future<Uint8List> draw({required int glasses}) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            CupertinoApp(
              home: RepaintBoundary(
                key: boundary,
                child: ColoredBox(
                  color: const Color(0xFF3366CC),
                  child: SingleChildScrollView(
                    child: RawGlassLayer(
                      child: Column(
                        children: [
                          for (var i = 0; i < glasses; i++)
                            const Padding(
                              padding: EdgeInsets.all(20),
                              child: RawGlass(
                                shape: LiquidRoundedSuperellipse(radius: 20),
                                child: SizedBox(width: 120, height: 60),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          return await boundaryPixels(tester, find.byKey(boundary));
        }

        final Uint8List few;
        final Uint8List many;
        try {
          few = await draw(glasses: 3);
          expect(messages, isEmpty);
          many = await draw(glasses: 400);
        } finally {
          debugPrint = previousDebugPrint;
        }

        expect(largestDifference(few, many), lessThanOrEqualTo(2));
        expect(
          messages.where((message) => message.contains('farther apart')),
          hasLength(1),
        );
      },
      skip: skipProperGlassTests,
    );

    testWidgets('a group whose shapes all leave keeps no frame scheduled', (
      tester,
    ) async {
      Widget group({required bool shapes}) => CupertinoApp(
        home: Center(
          child: RawGlassLayer(
            child: LiquidGlassBlendGroup(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (shapes)
                    const RawGlass(
                      shape: LiquidOval(),
                      child: SizedBox.square(dimension: 40),
                    ),
                  const SizedBox.square(dimension: 40),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(group(shapes: true));
      await tester.pumpAndSettle();

      await tester.pumpWidget(group(shapes: false));
      await tester.pump();
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
