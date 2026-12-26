import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/seeded_fade.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The pixels are Skia's, which the web draws with, so the test that compares
// them runs only under `flutter test --no-enable-impeller`: inside a seed,
// Impeller misreads a filter that shares no backdrop with it. The others hold
// what the layer adds to the scene on any engine.
const _key = ValueKey('scene');
const _width = 160;

/// Stripes under a frosted pane with a plain box over its edge, both faded.
/// They overlap, so the engine cannot fade each alone.
Widget _scene(MotionValue<double> opacity) => Center(
  child: RepaintBoundary(
    key: _key,
    child: SizedBox(
      width: _width.toDouble(),
      height: 80,
      child: Stack(
        textDirection: TextDirection.ltr,
        fit: StackFit.expand,
        children: [
          Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _width ~/ 4; i++)
                Expanded(
                  child: ColoredBox(
                    color: i.isEven
                        ? const Color(0xFFFFFFFF)
                        : const Color(0xFF102030),
                  ),
                ),
            ],
          ),
          MotionTransition(
            opacity: opacity,
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [
                Positioned(
                  left: 10,
                  top: 10,
                  width: 100,
                  height: 60,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: _blur,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                const Positioned(
                  left: 95,
                  top: 10,
                  width: 30,
                  height: 60,
                  child: ColoredBox(color: Color(0xFFFF3B30)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

Future<Uint8List> _capture(WidgetTester tester) async {
  await tester.pump();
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

class _EngineLayer()
    extends Fake
    implements
        ui.OffsetEngineLayer,
        ui.OpacityEngineLayer,
        ui.BackdropFilterEngineLayer {
  @override
  void dispose() {}
}

/// Notes what a layer adds, in order.
class _Scene() extends Fake implements ui.SceneBuilder {
  final calls = <String>[];

  T _push<T>(String call) {
    calls.add(call);
    return _EngineLayer() as T;
  }

  @override
  ui.OffsetEngineLayer pushOffset(
    double dx,
    double dy, {
    ui.OffsetEngineLayer? oldLayer,
  }) => _push('offset');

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
  }) => _push(filter == _blur ? 'blur' : 'seed');

  @override
  void addPicture(
    Offset offset,
    ui.Picture picture, {
    bool isComplexHint = false,
    bool willChangeHint = false,
  }) => calls.add('picture');

  @override
  void pop() => calls.add('pop');
}

final _blur = ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8);

/// What a fade of [opacity] over [child] adds to a scene.
List<String> _added(double opacity, Layer child) {
  final scene = _Scene();
  final layer = MotionTransitionLayer()
    ..update(transform: null, clip: null, opacity: opacity, blur: 0)
    ..append(child)
    ..addToScene(scene);
  addTearDown(layer.dispose);
  return scene.calls;
}

void main() {
  late bool seeds;
  setUp(() => seeds = debugSeedsFades);
  tearDown(() => debugSeedsFades = seeds);

  Layer filter() =>
      ContainerLayer()..append(BackdropFilterLayer(filter: _blur));

  test('a fade starts on its backdrop where something in it reads it', () {
    debugSeedsFades = true;
    expect(_added(0.6, filter()), [
      'offset',
      'seed',
      'blur',
      'pop',
      'picture',
      'pop',
      'pop',
    ]);
  });

  test('a fade is an opacity where nothing in it reads its backdrop', () {
    debugSeedsFades = true;
    expect(_added(0.6, ContainerLayer()), [
      'offset',
      'opacity 153',
      'pop',
      'pop',
    ]);
  });

  test('a fade is an opacity where glass reads past it', () {
    debugSeedsFades = false;
    expect(_added(0.6, filter()), [
      'offset',
      'opacity 153',
      'blur',
      'pop',
      'pop',
      'pop',
    ]);
  });

  testWidgets(
    'a fade shows its share of a backdrop filter it holds',
    skip: ui.ImageFilter.isShaderFilterSupported,
    (tester) async {
      final opacity = MotionValue<double>(1);
      await tester.pumpWidget(_scene(opacity));
      final full = await _capture(tester);
      opacity.target = 0;
      final bare = await _capture(tester);

      for (final share in [0.2, 0.5, 0.8]) {
        opacity.target = share;
        final faded = await _capture(tester);
        var furthest = 0.0;
        for (var i = 0; i < faded.length; i++) {
          final expected = bare[i] + (full[i] - bare[i]) * share;
          final off = (faded[i] - expected).abs();
          if (off > furthest) furthest = off;
        }
        expect(furthest, lessThan(3), reason: 'at an opacity of $share');
      }
    },
  );
}
