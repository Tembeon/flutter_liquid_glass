import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass_test/src/whole_image.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether a test of what real glass draws skips: a flutter_tester without
/// shader image filters (no Impeller) draws flat glass, which reads nothing.
final bool skipWithoutCopies = !ui.ImageFilter.isShaderFilterSupported;

/// The image [draw] takes, in real time and in a task of its own, after every
/// task posted before it.
///
/// Flutter_tester draws an image as it is taken, while from Flutter 3.52 on a
/// Flutter GPU pass of the last frame waits there for the next task: an image
/// taken before it lacks the shape of the glass that frame changed. The frame
/// itself, a later task, shows it. A task handles the first message that waits,
/// so a timer that fired in this task may be handled before the pass: this
/// waits for the task to end, and then for the tasks behind it.
Future<ui.Image> imageNextTask(
  WidgetTester tester,
  Future<ui.Image> Function() draw,
) async => (await tester.runAsync(() async {
  await Future<void>(() {});
  return await Future.delayed(const Duration(milliseconds: 1), draw);
}))!;

/// A test view that keeps the last scene it renders, for a test that reads
/// the pixels the real renderer draws: [logicalSize] at [pixelRatio], the
/// image [logicalSize] times [pixelRatio], truncated.
///
/// Pump into it with `View(view: view, child: ...)` and
/// `wrapWithView: false`. The scene goes at the test's end, or at
/// [release].
///
/// Flutter_tester's software Vulkan crashes under frames drawn back to
/// back, as an app's engine never draws them: it keeps its frames at most
/// two ahead of the raster thread. A test that pumps glass frame after frame
/// paces them, by [pacedFrame] or by [rastered].
final class CapturingView(
  final WidgetTester _tester, {
  required final Size logicalSize,
  required final double pixelRatio,
}) extends TestFlutterView {
  /// Creates a view of [logicalSize] at [pixelRatio] in place of the
  /// tester's.
  this
    : super(
        view: _tester.view,
        platformDispatcher: _tester.platformDispatcher,
        display: _tester.view.display,
      ) {
    physicalSize = logicalSize * pixelRatio;
    // The display's, so the tester's view has it too until it is reset.
    devicePixelRatio = pixelRatio;
    addTearDown(reset);
    addTearDown(release);
  }

  ui.Scene? _last;

  /// An image of the last scene rendered, until [release], which the caller
  /// disposes: of the view, or of the [topLeft] of it alone, which takes the
  /// time of the pixels it has.
  Future<ui.Image> image({Size? topLeft}) {
    final last = _last ?? (throw StateError('Nothing was rendered.'));
    final size = topLeft ?? logicalSize;
    return imageNextTask(
      _tester,
      () => last.toImage(
        (size.width * pixelRatio).toInt(),
        (size.height * pixelRatio).toInt(),
      ),
    );
  }

  /// Disposes of the last scene.
  void release() {
    _last?.dispose();
    _last = null;
  }

  @override
  void render(ui.Scene scene, {Size? size}) {
    _last?.dispose();
    // The scene is disposed as this returns, and its root layer kept.
    final root = RendererBinding.instance.renderViews
        .firstWhere((renderView) => identical(renderView.flutterView, this))
        .debugLayer!;
    _last = wholeScene(root.engineLayer!);
  }

  /// Pumps an empty view: a view keeps what it holds by a global key, so
  /// only an empty view between two pages makes the second one new.
  Future<void> empty() => _tester.pumpWidget(
    View(view: this, child: const SizedBox()),
    wrapWithView: false,
  );

  /// The pixels of the last scene, or of the [topLeft] of it ([image]).
  Future<RgbaPixels> pixels({Size? topLeft}) async {
    final image = await this.image(topLeft: topLeft);
    try {
      return await readPixels(_tester, image, pixelRatio: pixelRatio);
    } finally {
      image.dispose();
    }
  }

  /// Waits until the last scene is drawn, by reading it.
  Future<void> rastered() async => await pixels();
}

/// Pumps a frame of [duration], then lets 30 ms of real time pass, so the
/// raster thread keeps up (see [CapturingView]).
Future<void> pacedFrame(WidgetTester tester, [Duration? duration]) async {
  await tester.pump(duration);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
}

/// Lets 200 ms of real time pass after glass is first pumped, for what it
/// loads off the frame.
Future<void> loadGlass(WidgetTester tester) => tester.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 200)),
);

/// The RGBA bytes of [image], drawn at [pixelRatio].
Future<RgbaPixels> readPixels(
  WidgetTester tester,
  ui.Image image, {
  double pixelRatio = 1,
}) async {
  final data = (await tester.runAsync(image.toByteData))!;
  return RgbaPixels(
    data.buffer.asUint8List(),
    width: image.width,
    height: image.height,
    pixelRatio: pixelRatio,
  );
}

/// The image [RenderRepaintBoundary.toImage] takes of [boundary], but whole
/// ([wholeImage]) and in a task of its own ([imageNextTask]).
Future<ui.Image> boundaryImage(
  WidgetTester tester,
  RenderRepaintBoundary boundary, {
  double pixelRatio = 1,
}) => imageNextTask(
  tester,
  () => wholeImage(
    boundary.debugLayer! as OffsetLayer,
    Offset.zero & boundary.size,
    pixelRatio: pixelRatio,
  ),
);

/// The pixels of the [RepaintBoundary] [boundary] finds, drawn at
/// [pixelRatio].
Future<RgbaPixels> boundaryPixels(
  WidgetTester tester,
  Finder boundary, {
  double pixelRatio = 1,
}) async {
  final box = tester.renderObject<RenderRepaintBoundary>(boundary);
  final image = await boundaryImage(tester, box, pixelRatio: pixelRatio);
  try {
    return await readPixels(tester, image, pixelRatio: pixelRatio);
  } finally {
    image.dispose();
  }
}

/// The pixel at [at], in logical pixels, of the [RepaintBoundary] [boundary]
/// finds, drawn at [pixelRatio]: read from an image of the 140 points around
/// it, past which no blur of the glass reaches, as one of a whole phone's
/// screen takes seconds.
Future<({int r, int g, int b, int a})> boundaryPixelAt(
  WidgetTester tester,
  Finder boundary,
  Offset at, {
  double pixelRatio = 1,
}) async {
  final box = tester.renderObject<RenderRepaintBoundary>(boundary);
  final around = Rect.fromCenter(
    center: Offset(at.dx.floorToDouble(), at.dy.floorToDouble()),
    width: 280,
    height: 280,
  ).intersect(Offset.zero & box.size);
  final image = await imageNextTask(
    tester,
    () => wholeImage(
      box.debugLayer! as OffsetLayer,
      around,
      pixelRatio: pixelRatio,
    ),
  );
  try {
    final pixels = await readPixels(tester, image, pixelRatio: pixelRatio);
    return pixels.at(at - around.topLeft);
  } finally {
    image.dispose();
  }
}

/// The RGBA bytes of an image, row by row, four bytes a pixel.
final class RgbaPixels(
  /// The bytes, red, green, blue and alpha of each pixel.
  final Uint8List bytes, {

  /// The pixels in a row.
  required final int width,

  /// The rows.
  required final int height,

  /// The pixels to a logical pixel.
  final double pixelRatio = 1,
}) {
  /// The channels of the pixel at column [x] and row [y].
  ({int r, int g, int b, int a}) rgbaAt(int x, int y) {
    final at = (y * width + x) * 4;
    return (r: bytes[at], g: bytes[at + 1], b: bytes[at + 2], a: bytes[at + 3]);
  }

  /// The channels of the pixel that holds [point], in logical pixels.
  ({int r, int g, int b, int a}) at(Offset point) =>
      rgbaAt((point.dx * pixelRatio).floor(), (point.dy * pixelRatio).floor());
}
