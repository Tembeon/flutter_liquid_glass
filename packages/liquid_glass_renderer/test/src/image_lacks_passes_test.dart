// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Where the engine rasters on the thread that runs Dart, as in flutter_tester
// and in an Android app over a platform view in hybrid composition, an image
// is drawn as it is taken, before the Flutter GPU passes of its frame run
// (Flutter 3.52, gpu_image_order_test.dart). The image of a copy then lacks
// the glass it holds whose geometry was drawn in the same frame.
@Tags(['composer'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

Widget _glass(
  Rect rect, {
  double gap = 8,
  double blur = 4,
}) => RepaintBoundary(
  child: RawGlassLayer(
    settings: const GlassOptics.ios27Regular().copyWith(blur: blur),
    child: Stack(
      children: [
        // Two shapes, whose geometry lies in an atlas.
        for (final part in [
          rect.topLeft & Size(rect.width, (rect.height - gap) / 2),
          rect.bottomLeft.translate(0, -(rect.height - gap) / 2) &
              Size(rect.width, (rect.height - gap) / 2),
        ])
          Positioned.fromRect(
            rect: part,
            child: const RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 16),
              child: SizedBox.expand(),
            ),
          ),
      ],
    ),
  ),
);

Widget _single(Rect rect) => RepaintBoundary(
  child: RawGlassLayer(
    settings: const GlassOptics.ios27Regular().copyWith(blur: 4),
    child: Stack(
      children: [
        Positioned.fromRect(
          rect: rect,
          child: const RawGlass(
            shape: LiquidRoundedSuperellipse(radius: 16),
            child: SizedBox.expand(),
          ),
        ),
      ],
    ),
  ),
);

// Glass that fades reads its copy from an image alone.
final Widget _fading = Opacity(
  opacity: 0.9,
  child: _glass(const Rect.fromLTWH(50, 50, 140, 140)),
);

// Glass over rows that each filter what lies under them by the pixel, which
// share one image.
final Widget _rows = Stack(
  fit: StackFit.expand,
  children: [
    _filters,
    _glass(const Rect.fromLTWH(60, 60, 120, 90)),
  ],
);

final Widget _filters = Column(
  children: [
    for (var i = 0; i < 6; i++)
      const Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 1),
        child: SizedBox(
          height: 30,
          width: double.infinity,
          child: LiquidGlassBackdropFilter(
            effect: LiquidGlassFilterEffect.image(
              ColorFilter.matrix(<double>[
                0.8, 0, 0, 0, 30, //
                0, 0.8, 0, 0, 30, //
                0, 0, 0.8, 0, 30, //
                0, 0, 0, 1, 0, //
              ]),
              reach: 1,
            ),
            child: SizedBox.expand(),
          ),
        ),
      ),
  ],
);

Widget _scene(
  Widget over, {
  Widget? under,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < 20; i++)
        Positioned(
          left: 0,
          right: 0,
          top: i * 16,
          height: 8,
          child: const RepaintBoundary(
            child: ColoredBox(color: Color(0xFF1E3A8A)),
          ),
        ),
      under ?? _glass(const Rect.fromLTWH(20, 20, 210, 200)),
      over,
    ],
  ),
);

void main() {
  final binding = SubmittedSceneBinding();
  final reports = <LiquidGlassFrameReport>[];
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    reports.clear();
    LiquidGlassFrameReports.addListener(reports.add);
  });
  tearDown(() => LiquidGlassFrameReports.removeListener(reports.add));

  void passesWait(bool? waits) {
    final learned = FlutterGpuGeometryRenderer.debugPassesWait;
    addTearDown(() => FlutterGpuGeometryRenderer.debugPassesWait = learned);
    FlutterGpuGeometryRenderer.debugPassesWait = waits;
  }

  for (final (name, over, policy) in [
    ('glass that fades', _fading, const PlanPolicy()),
    // An image pays in its first frame, so the rows buy theirs at once.
    (
      'glass over rows that share an image',
      _rows,
      const PlanPolicy(imagePasses: 1),
    ),
  ]) {
    testWidgets('$name: an image taken with the geometry of its glass just '
        'submitted is drawn again in the next frame where it lacks it, and '
        'then held', (
      tester,
    ) async {
      binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);
      debugGlassPolicy = policy;
      await tester.pumpWidget(_scene(over));
      expect(reports.last.imagesDrawn, greaterThan(0));
      // Where the passes ran by then, the image is whole and stays.
      final lacks = FlutterGpuGeometryRenderer.debugPassesWait!;
      expect(binding.hasScheduledFrame, lacks);
      final shown = await binding.nextFrameBytes(tester);
      if (lacks) expect(reports.last.imagesDrawn, greaterThan(0));
      expect(binding.hasScheduledFrame, isFalse);

      final held = await binding.nextFrameBytes(tester);
      expect(reports.last.imagesDrawn, 0);
      expect(largestDifference(shown, held), 0);

      // An image taken again, long after its glass's geometry was drawn.
      debugLiquidGlassReadsCopies = false;
      await binding.nextFrameBytes(tester);
      debugLiquidGlassReadsCopies = true;
      final again = await binding.nextFrameBytes(tester);
      expect(reports.last.imagesDrawn, greaterThan(0));
      expect(largestDifference(shown, again), lessThanOrEqualTo(4));
    }, skip: skipProperGlassTests);
  }

  for (final (name, under) in <(String, Widget Function(double move))>[
    (
      'one glass',
      (move) => _glass(const Rect.fromLTWH(20, 20, 60, 200), gap: 8 + move),
    ),
    (
      'two that share an atlas',
      (move) => Stack(
        fit: StackFit.expand,
        children: [
          _single(const Rect.fromLTWH(20, 20, 60, 90)),
          _single(Rect.fromLTWH(20, 120 + move, 60, 90)),
        ],
      ),
    ),
  ]) {
    testWidgets('an image that holds glass over $name is drawn again where the '
        'geometry of the lower one was just submitted', (tester) async {
      passesWait(true);
      binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);
      debugGlassPolicy = const PlanPolicy();
      final move = ValueNotifier<double>(0);
      addTearDown(move.dispose);
      await tester.pumpWidget(
        _scene(
          Stack(
            fit: StackFit.expand,
            children: [
              _glass(const Rect.fromLTWH(70, 40, 140, 140)),
              Opacity(
                opacity: 0.9,
                child: _glass(const Rect.fromLTWH(180, 60, 50, 80)),
              ),
            ],
          ),
          under: ValueListenableBuilder(
            valueListenable: move,
            builder: (_, value, _) => under(value),
          ),
        ),
      );
      while (binding.hasScheduledFrame) {
        await tester.pump();
      }
      final [low, middle, top] = reports.last.reads;
      expect(top.nesting, 2);
      expect(top.footprint.overlaps(low.footprint), isFalse);
      expect(middle.footprint.overlaps(low.footprint), isTrue);

      final renders = FlutterGpuGeometryRenderer.debugTotalRenderCount;
      move.value = 4;
      await tester.pump();
      expect(reports.last.imagesDrawn, 1);
      expect(FlutterGpuGeometryRenderer.debugTotalRenderCount - renders, 1);
      expect(binding.hasScheduledFrame, isTrue);
      await tester.pump();
      expect(reports.last.imagesDrawn, 1);
      expect(binding.hasScheduledFrame, isFalse);
    }, skip: skipProperGlassTests);
  }

  for (final waits in [false, true]) {
    testWidgets('still glass over glass keeps its image beside glass whose '
        'geometry each frame draws, where a pass ${waits ? 'waits' : 'runs'}', (
      tester,
    ) async {
      passesWait(waits);
      binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);
      debugGlassPolicy = const PlanPolicy();
      final gap = ValueNotifier<double>(8);
      addTearDown(gap.dispose);
      await tester.pumpWidget(
        _scene(
          Stack(
            fit: StackFit.expand,
            children: [
              _glass(const Rect.fromLTWH(60, 60, 120, 90)),
              ValueListenableBuilder(
                valueListenable: gap,
                builder: (_, value, _) =>
                    _glass(const Rect.fromLTWH(20, 230, 210, 80), gap: value),
              ),
            ],
          ),
        ),
      );
      final renders = FlutterGpuGeometryRenderer.debugTotalRenderCount;
      final passes = <int>[];
      for (var i = 0; i < 12; i++) {
        gap.value = 12 - i % 2 * 4;
        await tester.pump();
        passes.add(
          reports.last.reads
              .where((read) => read.nesting > 0)
              .fold(0, (sum, read) => sum + read.passes),
        );
      }
      expect(
        FlutterGpuGeometryRenderer.debugTotalRenderCount - renders,
        12,
      );
      expect(passes.skip(6), everyElement(0), reason: '$passes');
    }, skip: skipProperGlassTests);
  }

  testWidgets('a watched frame costs what it costs a device, whichever way '
      'this engine draws', (tester) async {
    debugLiquidGlassReadsCopies = false;
    debugGlassPolicy = const PlanPolicy();
    binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);

    // Still glass over one of two that share an atlas, the other of which
    // moves: an image of it holds an atlas of its own frame each time.
    Future<List<int>> passes({required bool? waits}) async {
      passesWait(waits);
      final top = ValueNotifier<double>(120);
      addTearDown(top.dispose);
      await tester.pumpWidget(
        _scene(
          _glass(const Rect.fromLTWH(60, 20, 60, 40), blur: 6),
          under: ValueListenableBuilder(
            valueListenable: top,
            builder: (_, value, _) => Stack(
              fit: StackFit.expand,
              children: [
                _single(const Rect.fromLTWH(20, 20, 60, 90)),
                _single(Rect.fromLTWH(20, value, 60, 90)),
              ],
            ),
          ),
        ),
      );
      final reports = await LiquidGlassFrameReports.asOnDevice(() async {
        for (var i = 0; i < 16; i++) {
          top.value = 124.0 - i % 2 * 4;
          await tester.pump();
        }
      });
      expect(debugLiquidGlassReadsCopies, isFalse);
      expect(FlutterGpuGeometryRenderer.debugPassesWait, waits);
      await tester.pumpWidget(const SizedBox());
      return [for (final report in reports) report.passes];
    }

    final device = await passes(waits: false);
    expect(device, hasLength(16));
    expect(device.first, greaterThan(device.last));
    expect(await passes(waits: true), device);
    expect(await passes(waits: null), device);
  }, skip: skipProperGlassTests);

  // The engine waits for all the GPU has queued before it says yes.
  testWidgets('the engine is asked once where it draws an image at once', (
    tester,
  ) async {
    binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);
    debugGlassPolicy = const PlanPolicy();
    final before = FlutterGpuGeometryRenderer.debugDrawnAtOnceAsks;
    var drawn = 0;
    for (var i = 0; i < 3; i++) {
      // Its geometry is drawn anew each time.
      await tester.pumpWidget(_scene(_fading));
      drawn += reports.last.imagesDrawn;
      expect(
        binding.hasScheduledFrame,
        FlutterGpuGeometryRenderer.debugPassesWait,
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
    }
    expect(drawn, greaterThan(1));
    expect(
      FlutterGpuGeometryRenderer.debugDrawnAtOnceAsks - before,
      lessThanOrEqualTo(1),
    );
  }, skip: skipProperGlassTests);

  // Glass over glass that moves, so each frame takes an image that holds
  // geometry of its own.
  Future<List<int>> asked(
    WidgetTester tester, {
    required List<bool> platformView,
    List<bool>? drawsAtOnce,
  }) async {
    binding.captureView(tester, const Size(500, 640), devicePixelRatio: 2);
    debugGlassPolicy = const PlanPolicy();
    final asks = <int>[];
    for (final (i, shown) in platformView.indexed) {
      final before = FlutterGpuGeometryRenderer.debugDrawnAtOnceAsks;
      if (drawsAtOnce != null) {
        FlutterGpuGeometryRenderer.debugDrawnAtOnce = drawsAtOnce[i];
      }
      await tester.pumpWidget(
        _scene(
          Opacity(
            opacity: 0.9,
            child: _glass(const Rect.fromLTWH(50, 50, 140, 140)),
          ),
          under: Stack(
            fit: StackFit.expand,
            children: [
              _glass(Rect.fromLTWH(20, 20, 210, 200 + i * 2)),
              if (shown)
                const Positioned(
                  left: 0,
                  top: 280,
                  width: 40,
                  height: 20,
                  child: _PlatformView(),
                ),
            ],
          ),
        ),
      );
      expect(reports.last.imagesDrawn, greaterThan(0), reason: 'frame $i');
      asks.add(FlutterGpuGeometryRenderer.debugDrawnAtOnceAsks - before);
    }
    return asks;
  }

  group('an engine with a raster thread of its own is asked', () {
    setUp(() {
      final known = FlutterGpuGeometryRenderer.debugPassesWait;
      // Not null: the engine is asked for it then, and the answer that a pass
      // does not wait ends the questions counted here, whenever it comes.
      FlutterGpuGeometryRenderer.debugPassesWait = true;
      FlutterGpuGeometryRenderer.debugDrawnAtOnce = false;
      FlutterGpuGeometryRenderer.debugForgetDrawnAtOnce();
      addTearDown(() {
        FlutterGpuGeometryRenderer.debugPassesWait = known;
        FlutterGpuGeometryRenderer.debugDrawnAtOnce = null;
        FlutterGpuGeometryRenderer.debugForgetDrawnAtOnce();
      });
    });

    testWidgets('once', (tester) async {
      expect(await asked(tester, platformView: List.filled(6, false)), [
        1,
        for (var i = 1; i < 6; i++) 0,
      ]);
    }, skip: skipProperGlassTests);

    testWidgets('each time from a platform view on, and twice after it', (
      tester,
    ) async {
      expect(
        await asked(
          tester,
          platformView: [false, false, true, true, false, false, false],
        ),
        [1, 0, 0, 1, 1, 1, 0],
      );
    }, skip: skipProperGlassTests);

    testWidgets('until it has drawn a platform view of one frame, which has it '
        'draw images at once only then', (tester) async {
      expect(
        await asked(
          tester,
          platformView: [false, true, false, false, false],
          drawsAtOnce: [false, false, false, true, true],
        ),
        [1, 0, 1, 1, 0],
      );
      expect(binding.hasScheduledFrame, isTrue);
    }, skip: skipProperGlassTests);

    testWidgets('once more by the image after a platform view that had it draw '
        'images at once, and that image is drawn again', (tester) async {
      expect(await asked(tester, platformView: [false, false, true]), [
        1,
        0,
        0,
      ]);
      expect(binding.hasScheduledFrame, isFalse);
      FlutterGpuGeometryRenderer.debugDrawnAtOnce = true;
      expect(await asked(tester, platformView: [false]), [1]);
      expect(binding.hasScheduledFrame, isTrue);
      await tester.pump();
      expect(reports.last.imagesDrawn, greaterThan(0));
      expect(binding.hasScheduledFrame, isFalse);
    }, skip: skipProperGlassTests);

    testWidgets('again once the view had no glass', (tester) async {
      expect(await asked(tester, platformView: [false, false]), [1, 0]);
      await tester.pumpWidget(const SizedBox());
      expect(await asked(tester, platformView: [false, false]), [1, 0]);
    }, skip: skipProperGlassTests);
  });

  // On OpenGL ES the question itself has the engine take new memory each frame
  // for as long as it runs, and a submitted pass always waits.
  group('an engine that cannot be asked', () {
    setUp(() {
      final known = FlutterGpuGeometryRenderer.debugPassesWait;
      FlutterGpuGeometryRenderer.debugTellsDrawnImages = false;
      FlutterGpuGeometryRenderer.debugPassesWait = null;
      FlutterGpuGeometryRenderer.debugForgetDrawnAtOnce();
      addTearDown(() {
        FlutterGpuGeometryRenderer.debugPassesWait = known;
        FlutterGpuGeometryRenderer.debugTellsDrawnImages = null;
        FlutterGpuGeometryRenderer.debugForgetDrawnAtOnce();
      });
    });

    testWidgets('is known to have a pass wait', (tester) async {
      await FlutterGpuGeometryRenderer.debugLearnPassOrder();
      expect(FlutterGpuGeometryRenderer.debugPassesWait, isTrue);
    }, skip: skipProperGlassTests);

    testWidgets('is not asked, and an image is held as it was drawn', (
      tester,
    ) async {
      expect(await asked(tester, platformView: [false, false]), [0, 0]);
      expect(binding.hasScheduledFrame, isFalse);
    }, skip: skipProperGlassTests);

    testWidgets('has an image drawn again from a platform view on, which may '
        'have it draw images at once', (tester) async {
      // It moves its raster only as it draws the frame of the view.
      expect(await asked(tester, platformView: [false, true]), [0, 0]);
      expect(binding.hasScheduledFrame, isFalse);
      for (final shown in [true, false, false]) {
        expect(await asked(tester, platformView: [shown, shown]), [0, 0]);
        expect(binding.hasScheduledFrame, isTrue);
        await tester.pump();
        expect(reports.last.imagesDrawn, greaterThan(0));
        expect(binding.hasScheduledFrame, isFalse);
      }
    }, skip: skipProperGlassTests);

    testWidgets(
      'holds every image on a desktop, where no view moves its raster',
      (tester) async {
        expect(await asked(tester, platformView: [true, true, false]), [
          0,
          0,
          0,
        ]);
        expect(binding.hasScheduledFrame, isFalse);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
      skip: skipProperGlassTests,
    );
  });
}

class _PlatformView extends LeafRenderObjectWidget {
  const _PlatformView();

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPlatformView();
}

class _RenderPlatformView extends RenderBox {
  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.addLayer(PlatformViewLayer(rect: offset & size, viewId: 1));
}
