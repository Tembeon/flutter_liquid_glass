@Tags(['composer'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart'
    show MeasuredPathShape;
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';

import 'path_outlines.dart';
import 'shared.dart';

const _size = Size(220, 76);

Widget _page(List<LiquidShape> shapes, {Offset by = Offset.zero}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(
            child: GridPaper(child: ColoredBox(color: Color(0xFFF0E0D0))),
          ),
          Positioned.fill(
            child: Transform.translate(
              offset: by,
              child: LiquidGlassLayer(
                child: Stack(
                  children: [
                    for (final (i, shape) in shapes.indexed)
                      Positioned.fromRect(
                        rect: Offset(i.isEven ? 20 : 150, 10 + i * 96) & _size,
                        child: LiquidGlass(
                          shape: shape,
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);

  testWidgets('eight bodies cost a layer what eight rounded shapes do', (
    tester,
  ) async {
    useView(tester, const Size(1179, 2400), pixelRatio: 3);
    final reports = <LiquidGlassFrameReport>[];
    LiquidGlassFrameReports.addListener(reports.add);
    addTearDown(() => LiquidGlassFrameReports.removeListener(reports.add));
    Future<LiquidGlassFrameReport> cost(LiquidShape shape) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_page(List.filled(8, shape)));
      await tester.pump();
      return reports.last;
    }

    final rounded = await cost(const LiquidRoundedSuperellipse(radius: 24));
    for (final shape in const <LiquidShape>[
      LiquidPathShape(bubblePath),
      LiquidRoundedSuperellipse.only(topLeft: 24, bottomRight: 8),
    ]) {
      final bodies = await cost(shape);
      expect(bodies.reads, hasLength(1));
      expect(bodies.passes, rounded.passes);
      expect(bodies.work, rounded.work);
    }
  }, skip: skipProperGlassTests);

  testWidgets('glass that moves measures no outline and draws no atlas again', (
    tester,
  ) async {
    useView(tester, const Size(800, 800), pixelRatio: 2);
    const shape = LiquidPathShape(bubblePath);
    var asked = 0;
    final counted = LiquidPathShape((size) {
      asked++;
      return bubblePath(size);
    });
    await tester.pumpWidget(_page([shape, counted]));
    await tester.pump();
    final field = shape.bodyIn(_size).field;
    final atlases = FlutterGpuGeometryRenderer.debugTotalRenderCount;
    asked = 0;
    for (var frame = 1; frame <= 5; frame++) {
      await tester.pumpWidget(
        _page([shape, counted], by: Offset(0, frame * 7)),
      );
    }
    expect(asked, 0);
    expect(shape.bodyIn(_size).field, same(field));
    expect(FlutterGpuGeometryRenderer.debugTotalRenderCount, atlases);
  }, skip: skipProperGlassTests);

  testWidgets('two paths dragged together measure and copy nothing, and a '
      'growing one its own outline alone', (tester) async {
    useView(tester, const Size(800, 800), pixelRatio: 2);
    var asked = 0;
    final cut = LiquidPathShape((size) {
      asked++;
      return cutPath(size);
    });
    Widget pair(double gap, {double grown = 0}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFF0E0D0))),
          LiquidGlassLayer(
            child: LiquidGlassBlendGroup(
              child: Stack(
                children: [
                  Positioned(
                    left: 20,
                    top: 40,
                    child: LiquidGlass(
                      shape: cut,
                      child: SizedBox(width: 100 + grown, height: 100),
                    ),
                  ),
                  Positioned(
                    left: 120 + grown + gap,
                    top: 40,
                    child: const LiquidGlass(
                      shape: LiquidPathShape(starPath),
                      child: SizedBox.square(dimension: 100),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(pair(40));
    await tester.pump();
    final atlases = FlutterGpuGeometryRenderer.debugTotalRenderCount;
    var copies = FlutterGpuGeometryRenderer.debugFieldCopies;
    asked = 0;
    for (var frame = 1; frame <= 8; frame++) {
      await tester.pumpWidget(pair(40 - frame * 6));
    }
    expect(FlutterGpuGeometryRenderer.debugTotalRenderCount, atlases + 8);
    expect(asked, 0);
    expect(FlutterGpuGeometryRenderer.debugFieldCopies, copies);

    // The first frame of growth takes a texture with a box to spare for it.
    await tester.pumpWidget(pair(-8, grown: 0.5));
    copies = FlutterGpuGeometryRenderer.debugFieldCopies;
    final textures = FlutterGpuGeometryRenderer.debugFieldTextures;
    asked = 0;
    for (var frame = 1; frame <= 8; frame++) {
      await tester.pumpWidget(pair(-8, grown: 0.5 + frame / 2));
    }
    expect(asked, 8);
    expect(FlutterGpuGeometryRenderer.debugFieldCopies, copies + 8);
    expect(FlutterGpuGeometryRenderer.debugFieldTextures, textures);
  }, skip: skipProperGlassTests);

  testWidgets('a corner that changes copies the quadrants, into the texture '
      'that holds them', (tester) async {
    useView(tester, const Size(800, 800), pixelRatio: 2);
    LiquidShape at(int frame) => LiquidRoundedSuperellipse.only(
      topLeft: 30,
      topRight: 20 + frame / 2,
      bottomLeft: 8,
    );
    // The first change takes a texture with a box to spare for it.
    for (var frame = 0; frame < 2; frame++) {
      await tester.pumpWidget(_page([at(frame)]));
      await tester.pump();
    }
    final copies = FlutterGpuGeometryRenderer.debugFieldCopies;
    final textures = FlutterGpuGeometryRenderer.debugFieldTextures;
    for (var frame = 2; frame < 10; frame++) {
      await tester.pumpWidget(_page([at(frame)]));
    }
    expect(FlutterGpuGeometryRenderer.debugFieldCopies, copies + 8);
    expect(FlutterGpuGeometryRenderer.debugFieldTextures, textures);
  }, skip: skipProperGlassTests);

  testWidgets('a morph measures an outline a frame, and nothing at its ends', (
    tester,
  ) async {
    useView(tester, const Size(800, 800), pixelRatio: 2);
    const from = LiquidPathShape(bubblePath);
    const to = LiquidPathShape(starPath);
    LiquidShape at(int frame) =>
        ShapeBorder.lerp(from, to, frame / 10)! as LiquidShape;
    await tester.pumpWidget(_page(const [from, to]));
    await tester.pump();
    final fields = {
      for (final shape in [from, to]) shape.bodyIn(_size).field,
    };
    for (var frame = 0; frame <= 10; frame++) {
      await tester.pumpWidget(_page([at(frame), to]));
      final shape = at(frame);
      expect(
        fields.contains((shape as LiquidPathShape).bodyIn(_size).field),
        frame == 0 || frame == 10,
        reason: 'frame $frame',
      );
    }
  }, skip: skipProperGlassTests);

  testWidgets('glass that does not show measures nothing', (tester) async {
    useView(tester, const Size(800, 800), pixelRatio: 2);
    final shape = LiquidPathShape((size) => bubblePath(size * 1));
    Widget scene(double visibility) => LiquidGlassVisibility(
      visibility: visibility,
      child: _page([shape]),
    );
    await tester.pumpWidget(scene(0));
    await tester.pump();
    expect(shape.bodyIn(_size).debugMeasured, isFalse);
    await tester.pumpWidget(scene(1));
    await tester.pump();
    expect(shape.bodyIn(_size).debugMeasured, isTrue);
  }, skip: skipProperGlassTests);
}
