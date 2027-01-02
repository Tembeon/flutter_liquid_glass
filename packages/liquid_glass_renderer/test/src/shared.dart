import 'dart:async';
import 'dart:io' show File, Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_blur.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/ground_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/seeded_mask_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

const expectFlutterGpuFallback = bool.fromEnvironment(
  'EXPECT_FLUTTER_GPU_FALLBACK',
);

bool get skipProperGlassTests =>
    expectFlutterGpuFallback || !ui.ImageFilter.isShaderFilterSupported;

/// Alchemist still calls `testWidgets` when a golden is tagged `golden`, and
/// Flutter 3.44 asserts that the variant is non-empty. Platform goldens are
/// macOS-only, so skip registration on other hosts instead of loading an
/// empty variant.
bool get skipGoldenTests => skipProperGlassTests || !Platform.isMacOS;

/// Has each test of the process draw the same whichever ran before it: on
/// fresh atlas pages, and with the copies and the policy of the glass as they
/// were before any test, which one may turn on or set freely. A test that fails
/// before it puts Flutter's debug variables back fails alone: left on, they
/// fail every test after it.
void startTestsFresh() {
  setUp(debugResetLiquidGlass);
  setUp(() {
    final print = debugPrint;
    final platform = debugDefaultTargetPlatformOverride;
    final rebuilt = debugOnRebuildDirtyWidget;
    final shadows = debugDisableShadows;
    addTearDown(() {
      debugPrint = print;
      debugDefaultTargetPlatformOverride = platform;
      debugOnRebuildDirtyWidget = rebuilt;
      debugDisableShadows = shadows;
    });
  });
  final copies = debugLiquidGlassReadsCopies;
  final policy = debugGlassPolicy;
  tearDown(() {
    debugLiquidGlassReadsCopies = copies;
    debugGlassPolicy = policy;
  });
}

void expectGeneratedFile(String path, String text) {
  final file = File(path);
  if (const bool.fromEnvironment('UPDATE_SHADER_CONSTANTS')) {
    file.writeAsStringSync(text);
    return;
  }
  expect(
    file.readAsStringSync(),
    text,
    reason:
        '$path is generated: run with '
        '--dart-define=UPDATE_SHADER_CONSTANTS=true.',
  );
}

/// Compares [actual] with the pixel reference at [path], on macOS only.
///
/// References are rendered by `flutter test --update-goldens` on the macOS
/// image the CI golden job uses; flutter_tester rasterizes differently on
/// other hosts, so they skip the comparison and keep the test's other checks.
Future<void> expectMacOSGolden(Object? actual, String path) async {
  if (!Platform.isMacOS) return;
  await expectLater(actual, matchesGoldenFile(path));
}

/// An image's pixels, row by row, four bytes each: red, green, blue, alpha.
final class RgbaImage {
  RgbaImage(this.bytes, {required this.width, required this.height});

  final Uint8List bytes;
  final int width;
  final int height;

  /// The channels, 0 to 255, of the pixel in column [x] of row [y].
  ({int r, int g, int b, int a}) rgbaAt(int x, int y) {
    final at = (y * width + x) * 4;
    return (
      r: bytes[at],
      g: bytes[at + 1],
      b: bytes[at + 2],
      a: bytes[at + 3],
    );
  }
}

/// What [run] gives in a task of its own, in real time, after every task
/// posted before it.
///
/// `flutter_tester` rasters on the thread it runs Dart on and draws an image
/// as it is taken, while from Flutter 3.52 on a submitted Flutter GPU pass
/// waits there for the thread's next task (gpu_image_order_test.dart). An
/// image taken in the task that pumped a frame so lacks the geometry of the
/// frame's glass, which the frame itself, a later task, shows.
///
/// A timer does not wait for them: a task handles the first message that
/// waits, so one that fired while the frame's task still ran is handled by
/// whatever task was posted before the passes. The answer to a platform message
/// nobody hears is a task like theirs, posted behind them.
Future<T> afterTasks<T>(FutureOr<T> Function() run) => Zone.root.run(() async {
  final answered = Completer<void>();
  ui.PlatformDispatcher.instance.sendPlatformMessage(
    'liquid_glass_renderer/nobody',
    null,
    (_) => answered.complete(),
  );
  await answered.future;
  return await run();
});

/// Whether the last frame took an image that lacks the geometry of its glass,
/// which was submitted in the frame itself ([afterTasks]): the composer has
/// asked for another frame, which draws the image again.
bool get frameLacksGlass =>
    (FlutterGpuGeometryRenderer.debugPassesWait ?? false) &&
    SchedulerBinding.instance.hasScheduledFrame &&
    glassFrames().any(
      (frames) => switch (frames.debugPlanner) {
        final GlassComposer composer =>
          composer.readsCopies && composer.debugPlan == null,
        _ => false,
      },
    );

/// What the scene of [root] showed when it was built, under [transform], for
/// an image taken once that scene is disposed; the caller disposes it.
///
/// The scene ends on a read of one pixel, which it draws back as it is. The
/// engine draws a scene that reads its backdrop into a texture, and goes over
/// to the image itself at the last read, if that lies in no other's pass. If it
/// does, the engine copies the texture into the image once the scene is drawn,
/// on Vulkan by a draw tested against a depth buffer nobody cleared: images
/// `flutter_tester` took lacked other parts each time it ran
/// (https://github.com/flutter/flutter/issues/199338).
ui.Scene sceneAgain(ui.EngineLayer root, {Matrix4? transform}) =>
    (ui.SceneBuilder()
          ..pushTransform((transform ?? Matrix4.identity()).storage)
          ..addRetained(root)
          ..pop()
          ..pushClipRect(const Rect.fromLTWH(0, 0, 1, 1))
          ..pushBackdropFilter(passSeedFilter, blendMode: BlendMode.src))
        .build();

/// An image of what [layer] draws inside [bounds], as [OffsetLayer.toImage]
/// takes one, but whole ([sceneAgain]).
Future<ui.Image> layerImage(
  OffsetLayer layer,
  Rect bounds, {
  double pixelRatio = 1,
}) async {
  final transform = Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)
    ..translateByDouble(
      -(bounds.left + layer.offset.dx),
      -(bounds.top + layer.offset.dy),
      0,
      1,
    );
  final built = layer.buildScene(
    ui.SceneBuilder()..pushTransform(transform.storage),
  );
  final scene = sceneAgain(layer.engineLayer!, transform: transform);
  built.dispose();
  try {
    return await scene.toImage(
      (pixelRatio * bounds.width).ceil(),
      (pixelRatio * bounds.height).ceil(),
    );
  } finally {
    scene.dispose();
  }
}

/// The pixels of [image], which stays the caller's to dispose.
Future<RgbaImage> rgbaImageOf(WidgetTester tester, ui.Image image) async {
  final data = (await tester.runAsync(image.toByteData))!;
  return RgbaImage(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    width: image.width,
    height: image.height,
  );
}

/// The pixels of the repaint boundary [boundary] finds, drawn at
/// [pixelRatio].
Future<RgbaImage> boundaryImage(
  WidgetTester tester,
  Finder boundary, {
  double pixelRatio = 1,
}) async {
  final render = tester.renderObject<RenderRepaintBoundary>(boundary);
  final image = (await tester.runAsync(
    () => afterTasks(
      () => layerImage(
        render.debugLayer! as OffsetLayer,
        Offset.zero & render.size,
        pixelRatio: pixelRatio,
      ),
    ),
  ))!;
  final pixels = await rgbaImageOf(tester, image);
  image.dispose();
  return pixels;
}

/// Pumps [scene] and one frame more, then reads the physical pixels of the
/// whole view, which its root layer already draws in.
Future<RgbaImage> pumpViewImage(WidgetTester tester, Widget scene) async {
  await tester.pumpWidget(scene);
  await tester.pump();
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final image = (await tester.runAsync(
    () => afterTasks(
      () => layerImage(layer, Offset.zero & tester.view.physicalSize),
    ),
  ))!;
  final pixels = await rgbaImageOf(tester, image);
  image.dispose();
  return pixels;
}

/// A view of [physicalSize] device pixels at [devicePixelRatio] that keeps
/// the last scene it is given.
final class CapturingView extends TestFlutterView {
  /// Creates the view over the tester's.
  CapturingView(
    WidgetTester tester, {
    required Size physicalSize,
    required double devicePixelRatio,
  }) : super(
         view: tester.view,
         platformDispatcher: tester.platformDispatcher,
         display: tester.view.display,
       ) {
    this.physicalSize = physicalSize;
    // The display's, so the tester's view has it too until it is reset.
    this.devicePixelRatio = devicePixelRatio;
    addTearDown(reset);
    addTearDown(() => _last?.dispose());
  }

  ui.Scene? _last;

  @override
  void render(ui.Scene scene, {Size? size}) {
    _last?.dispose();
    final root = RendererBinding.instance.renderViews
        .firstWhere((renderView) => identical(renderView.flutterView, this))
        .debugLayer!;
    _last = sceneAgain(root.engineLayer!);
  }

  /// The RGBA bytes of the last scene.
  Future<Uint8List> bytes(WidgetTester tester) async {
    final image = (await tester.runAsync(
      () => afterTasks(
        () => _last!.toImage(
          physicalSize.width.toInt(),
          physicalSize.height.toInt(),
        ),
      ),
    ))!;
    final pixels = await rgbaImageOf(tester, image);
    image.dispose();
    return pixels.bytes;
  }
}

/// The bytes of [boundaryImage].
Future<Uint8List> boundaryPixels(
  WidgetTester tester,
  Finder boundary, {
  double pixelRatio = 1,
}) async =>
    (await boundaryImage(tester, boundary, pixelRatio: pixelRatio)).bytes;

/// Sizes the test's view to [physicalSize] at [pixelRatio] until the test
/// ends.
void useView(WidgetTester tester, Size physicalSize, {double pixelRatio = 1}) {
  tester.view
    ..physicalSize = physicalSize
    ..devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
}

/// The one glass layer of the scene; fails where there is none or several.
RenderLiquidGlassLayer glassLayerOf(WidgetTester tester) {
  final layers = tester.allRenderObjects
      .whereType<RenderLiquidGlassLayer>()
      .toSet();
  expect(layers, hasLength(1), reason: 'the scene holds one glass layer');
  return layers.single;
}

/// The [GlassFrames] of every view.
List<GlassFrames> glassFrames() =>
    GlassFrames.debugAllUnder(RendererBinding.instance.rootPipelineOwner);

/// One 120 x 60 regular glass, a superellipse of radius 20.
const regularGlass = RawGlassLayer(
  settings: GlassOptics.ios27Regular(),
  child: SizedBox(
    width: 120,
    height: 60,
    child: RawGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox.expand(),
    ),
  ),
);

/// A regular glass button of 80 x 40 at [left], [top] of a [Stack], a
/// superellipse of radius 20.
Widget glassButton(double left, double top, {bool fake = false}) => Positioned(
  left: left,
  top: top,
  width: 80,
  height: 40,
  child: RawGlassLayer(
    fake: fake,
    settings: const GlassOptics.ios27Regular(),
    child: const RawGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox.expand(),
    ),
  ),
);

/// Its child in a [LiquidGlassSeededMaskLayer] of [fades], which lie in the
/// coordinates of the child, seeded inside its bounds.
final class SeededMasked extends SingleChildRenderObjectWidget {
  /// Creates the masked child.
  const SeededMasked({required this.fades, super.child, super.key});

  /// What the mask erases.
  final List<LiquidGlassMaskFade> fades;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeededMasked(fades);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSeededMasked).fades = fades;
  }
}

final class _RenderSeededMasked extends RenderProxyBox {
  _RenderSeededMasked(this._fades);

  List<LiquidGlassMaskFade> _fades;
  List<LiquidGlassMaskFade> get fades => _fades;
  set fades(List<LiquidGlassMaskFade> value) {
    _fades = value;
    markNeedsPaint();
  }

  final _layer = LayerHandle<LiquidGlassSeededMaskLayer>();

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = (_layer.layer ??= LiquidGlassSeededMaskLayer())
      ..fades = [
        for (final fade in _fades)
          LiquidGlassMaskFade(
            rect: fade.rect.shift(offset),
            shader: fade.shader,
          ),
      ]
      ..seedClip = offset & size;
    context.pushLayer(layer, super.paint, offset);
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }
}

/// Filters that change nothing, by name. The engine drops them, and draws what
/// a layer of one holds straight into the pass around it.
final droppedFilters = <String, ui.ImageFilter>{
  'a tint of no color': const ColorFilter.mode(
    Color(0x00FF0000),
    BlendMode.srcATop,
  ),
  'a tint that keeps what it lies on': const ColorFilter.mode(
    Color(0xFFFF0000),
    BlendMode.dst,
  ),
  'a mask of a whole color': const ColorFilter.mode(
    Color(0xFFFF0000),
    BlendMode.dstIn,
  ),
  'a blur of nothing': ui.ImageFilter.blur(),
  'a blur too narrow to draw': ui.ImageFilter.blur(sigmaX: 1e-5, sigmaY: 1e-5),
  'a matrix that moves nothing': ui.ImageFilter.matrix(
    Matrix4.identity().storage,
  ),
  'a dilation of nothing': ui.ImageFilter.dilate(),
  'two filters of nothing': ui.ImageFilter.compose(
    outer: const ColorFilter.mode(Color(0x00000000), BlendMode.srcOver),
    inner: ui.ImageFilter.blur(),
  ),
};

/// [child] in the layer that filters it by [filter].
Widget filteredBy(ui.ImageFilter filter, Widget child) => filter is ColorFilter
    ? ColorFiltered(colorFilter: filter, child: child)
    : ImageFiltered(imageFilter: filter, child: child);

/// Its child in a layer of an app's own that moves, clips, fades and blurs what
/// it holds, of a type [registerAppLayer] teaches the renderer.
final class AppLayered extends SingleChildRenderObjectWidget {
  /// Creates the child in its layer.
  const AppLayered({
    this.radius,
    this.alpha,
    this.blur = 0,
    super.child,
    super.key,
  });

  /// The radius of the clip to the child's bounds, or null for no clip.
  final double? radius;

  /// The opacity, 0 to 255, or null for none.
  final int? alpha;

  /// The sigma of the blur; zero for none.
  final double blur;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAppLayered(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderAppLayered)
      ..widget = this
      ..markNeedsPaint();
  }
}

/// Registers the layer of [AppLayered] until the test is over.
void registerAppLayer() {
  LiquidGlassUnderlay.registerLayer<_AppLayer>(
    (layer) => LiquidGlassUnderlayEffects(
      transform: Matrix4.translationValues(layer.offset.dx, layer.offset.dy, 0),
      clip: layer.clip,
      alpha: layer.alpha,
      blurSigma: layer.blur,
    ),
  );
  addTearDown(LiquidGlassUnderlay.unregisterLayer<_AppLayer>);
}

final class _AppLayer extends OffsetLayer {
  RRect? clip;
  int? alpha;
  double blur = 0;

  @override
  void addToScene(ui.SceneBuilder builder) {
    builder.pushOffset(offset.dx, offset.dy);
    var pushed = 1;
    if (clip case final clip?) {
      builder.pushClipRRect(clip);
      pushed++;
    }
    if (alpha case final alpha?) {
      builder.pushOpacity(alpha);
      pushed++;
    }
    if (blur > 0) {
      builder.pushImageFilter(ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur));
      pushed++;
    }
    addChildrenToScene(builder);
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
  }
}

final class _RenderAppLayered extends RenderProxyBox {
  _RenderAppLayered(this.widget);

  AppLayered widget;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final added = (layer as _AppLayer?) ?? _AppLayer();
    layer = added
      ..offset = offset
      ..clip = switch (widget.radius) {
        final radius? => RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
        null => null,
      }
      ..alpha = widget.alpha
      ..blur = widget.blur;
    context.pushLayer(added, super.paint, Offset.zero);
  }
}

/// [rgba], channels 0 to 255, through the 5 x 4 [matrix] of
/// `ColorFilter.matrix`, whose fifth column adds 0 to 255; unclamped.
List<double> throughColorMatrix(List<double> matrix, List<num> rgba) => [
  for (var row = 0; row < 4; row++)
    matrix[row * 5] * rgba[0] +
        matrix[row * 5 + 1] * rgba[1] +
        matrix[row * 5 + 2] * rgba[2] +
        matrix[row * 5 + 3] * rgba[3] +
        matrix[row * 5 + 4],
];

/// The largest channel difference between two frames.
int largestDifference(List<int> a, List<int> b) {
  var largest = 0;
  // The bytes of two images: most pixels are the same, four bytes at once.
  if (a is Uint8List && b is Uint8List && a.length == b.length) {
    final words = Uint32List.sublistView(a, 0, a.length & ~3);
    final others = Uint32List.sublistView(b, 0, b.length & ~3);
    for (var word = 0; word < words.length; word++) {
      if (words[word] == others[word]) continue;
      for (var i = word * 4; i < word * 4 + 4; i++) {
        final d = (a[i] - b[i]).abs();
        if (d > largest) largest = d;
      }
    }
    for (var i = a.length & ~3; i < a.length; i++) {
      final d = (a[i] - b[i]).abs();
      if (d > largest) largest = d;
    }
    return largest;
  }
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > largest) largest = d;
  }
  return largest;
}

/// The most a channel may differ between unclipped glass that holds no other
/// glass over a held image of its copy and the same glass over the copy
/// drawn in the frame: the two routes round apart, by one level in one
/// channel of one pixel where the copy holds two device pixels a side
/// (visibility_frame_test on macOS). A clip, a frost or glass held in the
/// copy parts them further, by the bounds their own tests hold.
const heldImageDrift = 1;

/// [heldImageDrift] where the glass draws an iOS 27 dark specular: its ring
/// darkens what each route holds under it, two levels apart over the edge
/// of a glyph (in_frame_copy_test).
const heldImageRingDrift = 2;

final testScenarioConstraints = BoxConstraints.tight(const Size(500, 500));

const settingsWithoutLighting = GlassOptics(blur: 0);

const unlitDirect = GlassColorModel.direct(
  brightness: Brightness.light,
  glintStrength: 0,
  contourStrength: 0,
  bevelShadowStrength: 0,
);

const appearanceWithoutLighting = GlassAppearance(
  colorModel: unlitDirect,
);

Matrix4 stretchedBy(Offset pull, Size size) {
  final relX = pull.dx.abs() / size.width;
  final relY = pull.dy.abs() / size.height;
  final baseX = 1 + relX;
  final baseY = 1 + relY;
  final areaGrowth = 1 + math.sqrt(relX * relX + relY * relY) * 0.5;
  final correction = math.sqrt(areaGrowth / (baseX * baseY));
  final move = pull * 1.5;
  return Matrix4.translationValues(move.dx, move.dy, 0)
    ..scaleByDouble(baseX * correction, baseY * correction, 1, 1);
}

Widget buildWithGridPaper(Widget child) {
  return ColoredBox(
    color: Colors.white,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(
            child: GridPaper(
              color: Colors.black,
            ),
          ),
          Center(
            child: child,
          ),
        ],
      ),
    ),
  );
}

/// The page the underlay tests put glass over: a mirrored gradient that
/// [shift] moves, under a line of white text.
Widget underlayPage({
  double shift = 0,
  Widget text = const Center(
    child: Text(
      'Page under the glass',
      style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 22),
    ),
  ),
}) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      colors: const [Color(0xFF1E3A8A), Color(0xFFF59E0B), Color(0xFF10B981)],
      begin: Alignment(-1 + shift, -1),
      end: Alignment.bottomRight,
      tileMode: TileMode.mirror,
    ),
  ),
  child: text,
);

/// Draws every copy of the current test into an image, as copies asked for
/// with a filter always are, for tests of how images are shared and held.
void copyIntoImages() {
  debugGlassPolicy = const PlanPolicy(maxPasses: 0);
}

/// A box filled with [color] that says so to the glass on it.
class const OpaqueGround({required final Color color, super.child, super.key})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGround(color);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderGround).color = color;
}

class _RenderGround(Color color) extends RenderProxyBox {
  Color get color => _color;
  Color _color = color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.addLayer(LiquidGlassGroundLayer(offset & size, color: _color));
    super.paint(context, offset);
  }
}

/// A clip that keeps [rect].
class const KeepsRect(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(KeepsRect oldClipper) => oldClipper.rect != rect;
}
