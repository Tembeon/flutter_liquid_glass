part of 'flutter_gpu_geometry_renderer_native.dart';

/// Whether an image taken after a pass was submitted holds it
/// ([FlutterGpuGeometryRenderer.lacksPasses]), as the engine shows by what it
/// does.
abstract final class _PassOrder {
  // Whether a submitted pass waits for the thread's next task, or null while
  // it is not known.
  static bool? _waits;

  static bool lacksPasses(ui.Image image) {
    if (_waits == false || !_drawnAtOnce(image)) return false;
    // Not known where the shaders loaded while the engine had a raster thread
    // of its own: this image counts as lacking them.
    if (_waits == null) unawaited(learn());
    return true;
  }

  /// Finds out whether a submitted pass waits for the thread's next task, by
  /// an image of a texture that a pass has just filled. It tells nothing
  /// while the engine rasters on a thread of its own.
  static Future<void> learn() async {
    if (_waits != null) return;
    try {
      final texture = gpu.gpuContext.createTexture(
        gpu.StorageMode.devicePrivate,
        1,
        1,
      );
      gpu.gpuContext.createCommandBuffer()
        ..createRenderPass(
          gpu.RenderTarget(
            colorAttachments: [
              gpu.ColorAttachment(
                texture: texture,
                clearValue: vm.Vector4(1, 0, 1, 1),
              ),
            ],
          ),
        )
        ..submit();
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawImage(texture.asImage(), ui.Offset.zero, ui.Paint());
      final picture = recorder.endRecording();
      final image = picture.toImageSync(1, 1);
      picture.dispose();
      final pixel = _drawnAtOnce(image) ? await image.toByteData() : null;
      image.dispose();
      if (pixel != null) _waits = pixel.getUint32(0) != 0xFF00FFFF;
    } on Object {
      // Not known: an image drawn at once counts as lacking the passes.
    }
  }

  // Whether [image], taken a moment ago with `toImageSync`, is drawn already.
  // Nothing waits for the raster thread here: the image has no texture until
  // it is drawn.
  static bool _drawnAtOnce(ui.Image image) {
    try {
      gpu.Texture.fromImage(gpu.gpuContext, image);
      return true;
    } on Exception {
      return false;
    }
  }
}
