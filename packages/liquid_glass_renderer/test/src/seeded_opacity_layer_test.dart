import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/seeded_opacity_layer.dart';

// The pixels are Skia's, which the web draws with, so the test that compares
// them runs only under `flutter test --no-enable-impeller
// --dart-define=EXPECT_FLUTTER_GPU_FALLBACK=true`. The others hold what the
// layer adds to the scene on any engine.
const _key = ValueKey('scene');
const _width = 200;

const _glass = LiquidGlassLayer(
  child: LiquidGlass(
    shape: LiquidRoundedSuperellipse(radius: 20),
    child: SizedBox(width: 100, height: 60),
  ),
);

/// Stripes under a fade of [glass] and a box over its edge, a box painted
/// after it.
Widget _scene(double opacity, {Widget glass = _glass}) => LiquidGlassTheme(
  data: const LiquidGlassThemeData(fallback: LiquidGlassFallback.always),
  child: Center(
    child: RepaintBoundary(
      key: _key,
      child: SizedBox(
        width: _width.toDouble(),
        height: 100,
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            Row(
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _width ~/ 5; i++)
                  Expanded(
                    child: ColoredBox(
                      color: i.isEven
                          ? const Color(0xFFFFFFFF)
                          : const Color(0xFF102030),
                    ),
                  ),
              ],
            ),
            Opacity(
              opacity: opacity,
              child: Stack(
                textDirection: TextDirection.ltr,
                children: [
                  Positioned(left: 20, top: 20, child: glass),
                  const Positioned(
                    left: 110,
                    top: 30,
                    width: 30,
                    height: 40,
                    child: ColoredBox(color: Color(0xFFFF3B30)),
                  ),
                ],
              ),
            ),
            const Positioned(
              left: 170,
              top: 0,
              width: 20,
              height: 100,
              child: RepaintBoundary(
                child: ColoredBox(color: Color(0xFF34C759)),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

Future<Uint8List> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_key),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}

class _EngineLayer extends Fake
    implements
        ui.OffsetEngineLayer,
        ui.OpacityEngineLayer,
        ui.ClipPathEngineLayer,
        ui.BackdropFilterEngineLayer {
  @override
  void dispose() {}
}

/// Notes the passes a layer opens, by name, and how deep each lies.
class _Scene extends Fake implements ui.SceneBuilder {
  final passes = <String>[];
  int depth = 0;

  T _push<T>(String? pass) {
    if (pass != null) passes.add(pass);
    depth++;
    return _EngineLayer() as T;
  }

  @override
  ui.OffsetEngineLayer pushOffset(
    double dx,
    double dy, {
    ui.OffsetEngineLayer? oldLayer,
  }) => _push(null);

  @override
  ui.ClipPathEngineLayer pushClipPath(
    Path path, {
    Clip clipBehavior = Clip.antiAlias,
    ui.ClipPathEngineLayer? oldLayer,
  }) => _push(null);

  @override
  ui.OpacityEngineLayer pushOpacity(
    int alpha, {
    Offset? offset = Offset.zero,
    ui.OpacityEngineLayer? oldLayer,
  }) => _push('opacity $alpha');

  @override
  ui.BackdropFilterEngineLayer pushBackdropFilter(
    ui.ImageFilter filter, {
    BlendMode blendMode = BlendMode.srcOver,
    ui.BackdropFilterEngineLayer? oldLayer,
    int? backdropId,
  }) => _push('backdrop');

  @override
  void addPicture(
    Offset offset,
    ui.Picture picture, {
    bool isComplexHint = false,
    bool willChangeHint = false,
  }) {}

  @override
  void addRetained(ui.EngineLayer retainedLayer) {}

  @override
  void pop() => depth--;
}

Iterable<SeededOpacityLayer> _seeded(WidgetTester tester) =>
    tester.layers.whereType<SeededOpacityLayer>();

/// The passes the fade of the scene opens.
List<String> _passes(WidgetTester tester) {
  final scene = _Scene();
  final stand = _seeded(tester).single;
  // Not as the engine kept it of the last frame.
  stand.firstChild!.markNeedsAddToScene();
  stand.addToScene(scene);
  expect(scene.depth, 0);
  return scene.passes;
}

void main() {
  late bool seeds;
  setUp(() {
    seeds = debugSeedsOpacities;
    debugSeedsOpacities = true;
  });
  tearDown(() => debugSeedsOpacities = seeds);

  testWidgets('an opacity over glass starts on its backdrop', (tester) async {
    await tester.pumpWidget(_scene(0.6));
    expect(_passes(tester), ['backdrop']);
  });

  testWidgets('an opacity over nothing that reads a backdrop stays one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scene(
        0.6,
        glass: const LiquidGlassVisibility(visibility: 0, child: _glass),
      ),
    );
    expect(_passes(tester), ['opacity 153']);
  });

  testWidgets('an opacity reads past itself where the engine lets glass', (
    tester,
  ) async {
    debugSeedsOpacities = false;
    await tester.pumpWidget(_scene(0.6));
    expect(_seeded(tester), isEmpty);
  });

  testWidgets('the fade stays between what is painted before and after it', (
    tester,
  ) async {
    List<Type> around() {
      final stand = _seeded(tester).single;
      final siblings = <Type>[];
      for (var at = stand.parent!.firstChild; at != null; at = at.nextSibling) {
        siblings.add(at.runtimeType);
      }
      return siblings;
    }

    await tester.pumpWidget(_scene(0.6));
    final order = around();
    expect(order.indexOf(SeededOpacityLayer), 1);
    expect(order.length, greaterThan(2));

    // Neither a change of the opacity alone nor a paint adds another.
    await tester.pumpWidget(_scene(0.4));
    expect(around(), order);
    tester
        .renderObject(find.byKey(_key))
        .visitChildren((child) => child.markNeedsPaint());
    await tester.pump();
    expect(around(), order);

    await tester.pumpWidget(_scene(1));
    expect(tester.takeException(), isNull);
    final whole = _Scene();
    for (final stand in _seeded(tester)) {
      stand.addToScene(whole);
    }
    expect(whole.passes, isEmpty);
  });

  testWidgets(
    'an opacity shows its share of the glass it holds',
    skip: ui.ImageFilter.isShaderFilterSupported,
    (tester) async {
      await tester.pumpWidget(_scene(1));
      final full = await _capture(tester);
      await tester.pumpWidget(_scene(0));
      final bare = await _capture(tester);

      for (final share in [0.2, 0.5, 0.8]) {
        await tester.pumpWidget(_scene(share));
        final faded = await _capture(tester);
        var furthest = 0.0;
        for (var i = 0; i < faded.length; i++) {
          final expected = bare[i] + (full[i] - bare[i]) * share;
          final off = (faded[i] - expected).abs();
          if (off > furthest) furthest = off;
        }
        expect(furthest, lessThan(4), reason: 'at an opacity of $share');
      }
    },
  );
}
