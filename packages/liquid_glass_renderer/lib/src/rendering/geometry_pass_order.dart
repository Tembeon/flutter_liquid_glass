part of 'flutter_gpu_geometry_renderer_native.dart';

/// Whether an image taken after a pass was submitted holds it
/// ([FlutterGpuGeometryRenderer.lacksPasses]), as the engine shows by what it
/// does.
abstract final class _PassOrder {
  // Whether a submitted pass waits for the thread's next task, or null while
  // it is not known.
  static bool? _waits;

  // Whether an image was drawn as it was taken. For each answer the engine
  // sets up all it draws with anew, a pass on the GPU included, 0.6 ms of the
  // thread that runs Dart on a desktop, and with Vulkan it then waits there
  // for every pass the GPU has queued: 4.7 s in `flutter_tester` with twenty
  // blurred images queued. So a yes is remembered: once the platform view that
  // had the engine raster on Dart's thread is gone, an image taken with its
  // geometry is drawn a second time, which costs less than a wait in each such
  // frame while the view is there.
  static bool _drawsAtOnce = false;

  // Whether an image was not drawn as it was taken, which is remembered for as
  // long as nothing can have moved the engine's raster to Dart's thread since
  // ([FlutterGpuGeometryRenderer.rasterMayMove]). A platform view of another
  // engine in the same `FlutterEngineGroup`, which shares its threads, moves it
  // with nobody to tell: images may then lack their glass for as long as that
  // view is there.
  static bool _rastersApart = false;

  // Whether [FlutterGpuGeometryRenderer.rasterMayMove] was ever called, which
  // stands in for the answer of an engine that cannot be asked.
  static bool _mayHaveMoved = false;

  static bool? _debugSaid;
  static bool? _debugTells;

  static bool get _tells => _debugTells ?? _GpuBackend.current.tellsDrawnImages;

  static int _asks = 0;

  static bool lacksPasses(ui.Image image) {
    if (_waits == false || _rastersApart) return false;
    if (!_drawsAtOnce) {
      _drawsAtOnce = _tells ? _ask(image) : _mayHaveMoved && _movesRaster;
      _rastersApart = !_drawsAtOnce;
      if (_rastersApart) return false;
    }
    // Not known where the shaders loaded while the engine had a raster thread
    // of its own: this image counts as lacking them.
    if (_waits == null) unawaited(learn());
    return true;
  }

  static void rasterMayMove() {
    _rastersApart = false;
    _mayHaveMoved = true;
  }

  // Whether a platform view can have the engine raster on Dart's thread: the
  // engines of Linux and Windows, which draw with OpenGL ES too, never do.
  static bool get _movesRaster =>
      defaultTargetPlatform == TargetPlatform.android;

  static bool _ask(ui.Image image) {
    _asks++;
    return _debugSaid ?? _drawnAtOnce(image);
  }

  /// Finds out whether a submitted pass waits for the thread's next task, by
  /// an image of a texture that a pass has just filled. It tells nothing
  /// while the engine rasters on a thread of its own.
  ///
  /// Nothing that glass needs may wait for it: the image comes back only
  /// between two tasks of the thread, which a widget test's pumps never reach.
  ///
  /// OpenGL ES needs no image: there a submitted pass is a task of the
  /// engine's raster, whichever thread that has.
  static Future<void> learn() {
    // Which backend draws is not known before a bundle loaded.
    if (GeometryBundle._loaded == null) return Future.value();
    if (!_tells) _waits ??= true;
    if (_waits != null) return Future.value();
    return _learning ??= Zone.root.run(_learn).whenComplete(() {
      _learning = null;
    });
  }

  // The try that runs, in the root zone: a widget test's own stands still once
  // the test is over.
  static Future<void>? _learning;

  static Future<void> _learn() async {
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
      if (pixel != null) _waits ??= pixel.getUint32(0) != 0xFF00FFFF;
    } on Object {
      // Not known: an image drawn at once counts as lacking the passes.
    }
  }

  // Whether [image], taken a moment ago with `toImageSync`, is drawn already:
  // it has no texture until then. Nothing waits for the raster thread here.
  static bool _drawnAtOnce(ui.Image image) {
    try {
      gpu.Texture.fromImage(gpu.gpuContext, image);
      return true;
    } on Exception {
      return false;
    }
  }
}
