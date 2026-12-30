import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/color_backdrop_filter.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';

import 'shared.dart';

const _size = Size(160, 100);
const _clip = Rect.fromLTWH(50, 35, 60, 30);
const _matrix = <double>[
  0.7, 0.2, 0, 0, 40, //
  0.1, 0.8, 0, 0, 30, //
  0, 0.2, 0.7, 0, 20, //
  0, 0, 0, 1, 0, //
];

class _EngineLayer extends Fake implements ui.BackdropFilterEngineLayer {
  @override
  void dispose() {}
}

class _UnaskedPath extends Fake implements Path {}

/// Notes the backdrop reads a layer adds.
class _Scene extends Fake implements ui.SceneBuilder {
  final reads = <(ui.ImageFilter, BlendMode)>[];
  int depth = 0;

  @override
  ui.BackdropFilterEngineLayer pushBackdropFilter(
    ui.ImageFilter filter, {
    BlendMode blendMode = BlendMode.srcOver,
    ui.BackdropFilterEngineLayer? oldLayer,
    int? backdropId,
  }) {
    reads.add((filter, blendMode));
    depth++;
    return _EngineLayer();
  }

  @override
  void pop() => depth--;
}

List<(ui.ImageFilter, BlendMode)> _reads(ui.ImageFilter filter) {
  final layer = NearBackdropFilterLayer()
    ..filter = filter
    ..blendMode = BlendMode.plus;
  addTearDown(layer.dispose);
  final scene = _Scene();
  layer.addToScene(scene);
  expect(scene.depth, 0);
  return scene.reads;
}

/// Stripes of [alpha], and what [filter] makes of them in a clip.
Future<Uint8List> _draw(
  WidgetTester tester,
  ui.ImageFilter filter, {
  required int alpha,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var i = 0; i * 7.0 < _size.width; i++) {
    canvas.drawRect(
      Rect.fromLTWH(i * 7.0, 0, 7, _size.height),
      Paint()
        ..color = i.isEven
            ? Color.fromARGB(alpha, 250, 120, 30)
            : Color.fromARGB(alpha, 10, 60, 200),
    );
  }
  final root = OffsetLayer()
    ..append(
      PictureLayer(Offset.zero & _size)..picture = recorder.endRecording(),
    )
    ..append(
      ClipRRectLayer(
        clipRRect: RRect.fromRectAndRadius(_clip, const Radius.circular(12)),
      )..append(NearBackdropFilterLayer()..filter = filter),
    );
  final bytes = await tester.runAsync(() async {
    final image = await layerImage(root, Offset.zero & _size);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  root.dispose();
  return bytes!;
}

void main() {
  final near = debugReadsNear;
  tearDown(() => debugReadsNear = near);

  test('a recolored blur reads by its blur alone where reads are near', () {
    debugReadsNear = true;
    final filter = frostBackdropFilter(
      4,
      matrix: _matrix,
      tileMode: TileMode.mirror,
    );
    final [(read, blend), (color, inside)] = _reads(filter);
    expect(
      read,
      ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4, tileMode: TileMode.clamp),
    );
    expect(blend, BlendMode.plus);
    expect(color, const ColorFilter.matrix(_matrix));
    // Over it, a backdrop part transparent would show twice.
    expect(inside, BlendMode.src);

    final blur = frostBackdropFilter(4, tileMode: TileMode.mirror);
    expect(_reads(blur), [
      (
        ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4, tileMode: TileMode.clamp),
        BlendMode.plus,
      ),
    ]);
  });

  test('a read is one filter elsewhere, and where the app gave it', () {
    final filter = frostBackdropFilter(4, matrix: _matrix);
    expect(_reads(filter), [(filter, BlendMode.plus)]);

    debugReadsNear = true;
    final own = ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4);
    expect(_reads(own), [(own, BlendMode.plus)]);
  });

  testWidgets("a search for annotations asks no glass's outline", (
    tester,
  ) async {
    await tester.pumpWidget(
      const LiquidGlassTheme(
        data: LiquidGlassThemeData(
          fallback: LiquidGlassFallback.always,
          standIn: LiquidGlassStandIn.fake,
        ),
        child: Center(
          child: LiquidGlassLayer(
            child: LiquidGlass(
              shape: LiquidRoundedSuperellipse(radius: 20),
              child: SizedBox(width: 100, height: 60),
            ),
          ),
        ),
      ),
    );
    final clip =
        tester.layers.whereType<NearBackdropFilterLayer>().single.parent!
            as ClipPathLayer;
    final outline = clip.clipPath;
    clip.clipPath = _UnaskedPath();
    expect(clip.find<Object>(Offset.zero), isNull);
    clip.clipPath = outline;
  });

  testWidgets(
    'the two reads draw what the one does',
    // The web draws with Skia: `flutter test --no-enable-impeller
    // --dart-define=EXPECT_FLUTTER_GPU_FALLBACK=true`.
    skip: ui.ImageFilter.isShaderFilterSupported,
    (tester) async {
      for (final alpha in [255, 128]) {
        debugReadsNear = false;
        final one = await _draw(
          tester,
          frostBackdropFilter(4, matrix: _matrix, tileMode: TileMode.mirror),
          alpha: alpha,
        );
        debugReadsNear = true;
        final two = await _draw(
          tester,
          frostBackdropFilter(4, matrix: _matrix, tileMode: TileMode.mirror),
          alpha: alpha,
        );
        var furthest = 0;
        for (var i = 0; i < one.length; i++) {
          final off = (one[i] - two[i]).abs();
          if (off > furthest) furthest = off;
        }
        expect(furthest, lessThan(4), reason: 'over an alpha of $alpha');
      }
    },
  );
}
