// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Glass draws its geometry with Flutter GPU and shows it in images of pictures
// taken in the same frame: images of copies that hold glass, and finished
// glass. The renderer relies on such an image holding every pass submitted
// before it was taken.
//
// Flutter 3.52's betas break it where the UI and the raster share a thread, as
// in flutter_tester: a submitted pass waits for the thread's next task there,
// and an image is drawn at once. Where this fails, so do the tests that capture
// the frame a geometry was drawn in, for this reason alone.
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'shared.dart';

void main() {
  testWidgets('an image holds the Flutter GPU passes submitted before it', (
    tester,
  ) async {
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
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImage(texture.asImage(), Offset.zero, Paint());
    final image = recorder.endRecording().toImageSync(4, 4);
    final pixels = await rgbaImageOf(tester, image);
    image.dispose();
    expect(pixels.rgbaAt(1, 1), (r: 255, g: 0, b: 0, a: 255));
  }, skip: skipProperGlassTests);
}
