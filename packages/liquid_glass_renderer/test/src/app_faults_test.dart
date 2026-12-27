// What an app gives the renderer and breaks: its shader's images and
// uniforms, its painters under glass and the listeners of the reports.
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';

import 'app_shader.dart';
import 'shared.dart';

const _view = Size(300, 200);

ui.Image _image() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xFF00FF00), BlendMode.src);
  return recorder.endRecording().toImageSync(4, 4);
}

Widget _filter(LiquidGlassFilterEffect effect) => LiquidGlassBackdropFilter(
  effect: effect,
  child: const SizedBox(width: 80, height: 40),
);

/// Glass over a page whose color changes with [frame], and [beside] it.
Widget _scene(int frame, {Widget? beside, Widget? under}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(
        child: ColoredBox(color: Color(0xFF000000 | (frame + 1) * 0x050301)),
      ),
      if (under != null) Positioned.fill(child: under),
      glassButton(110, 80),
      if (beside != null)
        Positioned(left: 10.0 + frame, top: 10, child: beside),
    ],
  ),
);

/// Shows [frames] scenes and returns what they reported.
Future<List<Object>> _draw(
  WidgetTester tester,
  int frames,
  Widget Function(int frame) scene,
) async {
  final reported = <Object>[];
  final onError = FlutterError.onError;
  FlutterError.onError = (details) => reported.add(details.exception);
  try {
    for (var i = 0; i < frames; i++) {
      await tester.pumpWidget(scene(i));
    }
  } finally {
    FlutterError.onError = onError;
  }
  return reported;
}

void _expectSound(WidgetTester tester, {required bool readsCopies}) {
  expect(liquidGlassSupport.value, isNot(isA<LiquidGlassUnavailableSupport>()));
  expect(glassFrames().single.debugPlanner.readsCopies, readsCopies);
  expect(
    tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toSet(),
    hasLength(1),
  );
}

void main() {
  setUpAll(loadAppShader);

  final broken = <String, LiquidGlassFilterEffect Function()>{
    'an image disposed of': () => LiquidGlassFilterEffect.shader(
      appShader,
      reach: 0,
      images: [_image()..dispose()],
    ),
    'a uniform it does not declare': () => LiquidGlassFilterEffect.shader(
      appShader,
      reach: 0,
      uniforms: const {
        'uShfit': [1],
      },
    ),
    'more floats than a uniform takes': () => LiquidGlassFilterEffect.shader(
      appShader,
      reach: 0,
      uniforms: const {
        'uShift': [1, 2],
      },
    ),
  };

  for (final copies in [true, false]) {
    for (final MapEntry(key: name, value: effect) in broken.entries) {
      testWidgets(
        "an app's shader with $name costs its filter alone, glass that reads "
        '${copies ? 'copies' : 'the backdrop'} goes on beside it',
        (tester) async {
          debugLiquidGlassReadsCopies = copies;
          useView(tester, _view);
          await tester.pumpWidget(_scene(0));
          final readsCopies = glassFrames().single.debugPlanner.readsCopies;
          final given = effect();
          final reported = await _draw(
            tester,
            12,
            (frame) => _scene(frame, beside: _filter(given)),
          );
          expect(reported, hasLength(1));
          _expectSound(tester, readsCopies: readsCopies);

          final mended = await _draw(
            tester,
            3,
            (frame) => _scene(
              frame,
              beside: _filter(const LiquidGlassFilterEffect.frost(sigma: 4)),
            ),
          );
          expect(mended, isEmpty);
          _expectSound(tester, readsCopies: readsCopies);
        },
        skip: skipProperGlassTests,
        tags: 'composer',
      );
    }
  }

  testWidgets(
    'a painter that throws under glass costs its own picture',
    (tester) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, _view);
      await tester.pumpWidget(_scene(0));
      final reported = await _draw(
        tester,
        8,
        (frame) => _scene(frame, under: CustomPaint(painter: _Throws(frame))),
      );
      expect(reported, everyElement(isStateError));
      expect(await _draw(tester, 3, _scene), isEmpty);
      _expectSound(tester, readsCopies: true);
    },
    skip: skipProperGlassTests,
    tags: 'composer',
  );

  testWidgets(
    'a listener of the reports that throws or takes its neighbour away '
    'leaves the others',
    (tester) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, _view);
      final told = <String>[];
      void neighbour(LiquidGlassFrameReport report) => told.add('neighbour');
      void failing(LiquidGlassFrameReport report) {
        told.add('failing');
        LiquidGlassFrameReports.removeListener(neighbour);
        throw StateError('a listener');
      }

      void last(LiquidGlassFrameReport report) => told.add('last');
      LiquidGlassFrameReports.addListener(failing);
      LiquidGlassFrameReports.addListener(neighbour);
      LiquidGlassFrameReports.addListener(last);
      addTearDown(() {
        LiquidGlassFrameReports.removeListener(failing);
        LiquidGlassFrameReports.removeListener(last);
      });
      final reported = await _draw(tester, 1, _scene);
      expect(reported, [isStateError]);
      expect(told, ['failing', 'last']);
    },
    skip: skipProperGlassTests,
    tags: 'composer',
  );
}

class _Throws extends CustomPainter {
  const _Throws(this.frame);

  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..drawRect(const Rect.fromLTWH(0, 0, 50, 50), Paint());
    throw StateError('a painter');
  }

  @override
  bool shouldRepaint(_Throws oldDelegate) => frame != oldDelegate.frame;
}
