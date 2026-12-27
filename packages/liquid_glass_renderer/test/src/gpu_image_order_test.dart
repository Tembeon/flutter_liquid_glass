// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Glass draws its geometry with Flutter GPU and shows it in images of pictures
// taken in the same frame: images of copies that hold glass, and finished
// glass. Such an image holds every pass submitted before it, unless it is drawn
// as it is taken.
//
// It is where the engine rasters on the thread that runs Dart, as
// flutter_tester does. From Flutter 3.52 on a submitted pass waits for the
// thread's next task there, so the image lacks it. The renderer draws an image
// again that may (`FlutterGpuGeometryRenderer.lacksPasses`), and the tests
// that capture the frame a geometry was drawn in take their image a task later
// (`afterTasks`). Where one of these fails, so do they, for this reason
// alone.
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'shared.dart';

// An image of a texture that a pass submitted now fills with red.
ui.Image Function() _submitted() {
  final texture = gpu.gpuContext.createTexture(
    gpu.StorageMode.devicePrivate,
    4,
    4,
  );
  gpu.gpuContext.createCommandBuffer()
    ..createRenderPass(
      gpu.RenderTarget(
        colorAttachments: [
          gpu.ColorAttachment(
            texture: texture,
            clearValue: vm.Vector4(1, 0, 0, 1),
          ),
        ],
      ),
    )
    ..submit();
  return () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImage(texture.asImage(), Offset.zero, Paint());
    return recorder.endRecording().toImageSync(4, 4);
  };
}

const _red = (r: 255, g: 0, b: 0, a: 255);

void main() {
  testWidgets('an image holds the Flutter GPU passes submitted before it, or '
      'the renderer knows that it lacks them', (tester) async {
    final image = _submitted()();
    final lacks = FlutterGpuGeometryRenderer.lacksPasses(image);
    final pixels = await rgbaImageOf(tester, image);
    image.dispose();
    expect(pixels.rgbaAt(1, 1) == _red, !lacks);
  }, skip: skipProperGlassTests);

  testWidgets('an image taken a task later holds the Flutter GPU passes '
      'submitted before it', (tester) async {
    final take = _submitted();
    final image = (await tester.runAsync(() => afterTasks(take)))!;
    final pixels = await rgbaImageOf(tester, image);
    image.dispose();
    expect(pixels.rgbaAt(1, 1), _red);
  }, skip: skipProperGlassTests);

  testWidgets('what a test says of the order stands, though the renderer was '
      'learning it', (tester) async {
    final known = FlutterGpuGeometryRenderer.debugPassesWait;
    addTearDown(() => FlutterGpuGeometryRenderer.debugPassesWait = known);
    await tester.runAsync(() async {
      for (final said in [false, true]) {
        FlutterGpuGeometryRenderer.debugPassesWait = null;
        final learned = FlutterGpuGeometryRenderer.debugLearnPassOrder();
        FlutterGpuGeometryRenderer.debugPassesWait = said;
        await learned;
        expect(FlutterGpuGeometryRenderer.debugPassesWait, said);
        final image = _submitted()();
        expect(FlutterGpuGeometryRenderer.lacksPasses(image), said);
        image.dispose();
      }
    });
  }, skip: skipProperGlassTests);
}
