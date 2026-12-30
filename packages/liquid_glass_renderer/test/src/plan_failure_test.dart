// A plan that throws, for a mistake of the composer's or of the GPU's, costs
// the glass its copies and in the end its lens, never the app its frames, and
// neither for longer than what broke it lasts.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/rendering/backoff.dart';
import 'package:liquid_glass_renderer/src/rendering/flat_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';

import 'shared.dart';

const _view = Size(300, 200);

// Throws in the frames [fails] says, and plans as [DirectReads] in others.
final class _Failing implements GlassPlanner {
  _Failing() {
    made++;
  }

  static bool Function() fails = () => false;
  static int made = 0;
  static bool throwsAtItsEnd = false;

  final _direct = DirectReads();

  @override
  bool get readsCopies => false;

  @override
  void plan(
    ContainerLayer root, {
    required bool Function() painted,
    required Iterable<FrameSite> sites,
    bool inImage = false,
  }) {
    if (fails()) throw StateError('The plan failed.');
    _direct.plan(root, painted: painted, sites: sites, inImage: inImage);
  }

  @override
  void dispose() {
    if (throwsAtItsEnd) throw StateError('Nor does it end.');
  }
}

// Glass that throws as any planner asks it where it lies, while [broken].
class _Throws extends LeafRenderObjectWidget {
  const _Throws();

  static bool broken = false;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderThrows();
}

class _RenderThrows extends RenderProxyBox
    with TransformTrackingRenderObjectMixin {
  @override
  Layer? get backdropReader => null;

  @override
  void onTransformChanged() {}

  @override
  void onPreparing() {
    if (_Throws.broken) throw StateError('The GPU is gone.');
  }
}

Widget _scene(Color page, {Widget? beside}) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    child: Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: page)),
        glassButton(110, 80),
        ?beside,
      ],
    ),
  ),
);

void main() {
  setUp(() {
    GlassFrames.debugInstallDirect();
    GlassFrames.install(const GlassPlanning(newPlanner: _Failing.new));
    _Failing.made = 0;
  });
  tearDown(() async {
    _Failing.fails = () => false;
    _Failing.throwsAtItsEnd = false;
    _Throws.broken = false;
    GlassFrames.debugInstallDirect();
    // Glass that gave up did so for the life of the process, the other tests'
    // too: full glass loads again.
    FullGlass.debugOverride(const LiquidGlassSupport.pending());
    await precacheLiquidGlass();
  });
  tearDownAll(installLiquidGlassComposer);

  Future<List<FlutterErrorDetails>> draw(
    WidgetTester tester,
    int frames, {
    Widget? beside,
  }) async {
    final reported = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      for (var i = 0; i < frames; i++) {
        await tester.pumpWidget(
          _scene(Color(0xFF000000 | (i + 1) * 0x102030), beside: beside),
        );
      }
    } finally {
      FlutterError.onError = onError;
    }
    return reported;
  }

  testWidgets('a frame whose plan throws is shown, and the next is planned '
      'anew', (tester) async {
    final view = CapturingView(
      tester,
      physicalSize: _view,
      devicePixelRatio: 1,
    );
    Future<void> show(Color page) => tester.pumpWidget(
      wrapWithView: false,
      View(view: view, child: _scene(page)),
    );
    await show(const Color(0xFF102030));
    final made = _Failing.made;

    _Failing.fails = () => true;
    await show(const Color(0xFF405060));
    expect(tester.takeException(), isStateError);
    final bytes = await view.bytes(tester);
    expect(bytes.sublist(0, 4), [0x40, 0x50, 0x60, 0xFF]);

    _Failing.fails = () => false;
    await show(const Color(0xFF708090));
    expect(tester.takeException(), isNull);
    expect(_Failing.made, made + 1);
    expect(glassLayersIn(tester), hasLength(1));
    await tester.pumpWidget(
      wrapWithView: false,
      const ViewCollection(views: []),
    );
  }, skip: skipProperGlassTests);

  testWidgets('a planner that also throws as it is let go costs no frame', (
    tester,
  ) async {
    final view = CapturingView(
      tester,
      physicalSize: _view,
      devicePixelRatio: 1,
    );
    Future<void> show(Color page) => tester.pumpWidget(
      wrapWithView: false,
      View(view: view, child: _scene(page)),
    );
    await show(const Color(0xFF102030));

    _Failing.fails = () => true;
    _Failing.throwsAtItsEnd = true;
    await show(const Color(0xFF405060));
    expect(tester.takeException(), isStateError);
    final bytes = await view.bytes(tester);
    expect(bytes.sublist(0, 4), [0x40, 0x50, 0x60, 0xFF]);

    _Failing.fails = () => false;
    _Failing.throwsAtItsEnd = false;
    await tester.pumpWidget(
      wrapWithView: false,
      const ViewCollection(views: []),
    );
  }, skip: skipProperGlassTests);

  testWidgets('a frame whose plan throws draws the atlases its glass places', (
    tester,
  ) async {
    useView(tester, _view);
    final apart = ValueNotifier<double>(0);
    addTearDown(apart.dispose);
    const drop = LiquidGlass(
      shape: LiquidOval(),
      child: SizedBox(width: 50, height: 50),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LiquidGlassLayer(
          child: LiquidGlassBlendGroup(
            child: Stack(
              children: [
                const Positioned(left: 20, top: 20, child: drop),
                Positioned(
                  left: 65,
                  top: 20,
                  child: RepaintBoundary(
                    child: ValueListenableBuilder(
                      valueListenable: apart,
                      builder: (_, by, child) => Transform.translate(
                        offset: Offset(by, 0),
                        child: child,
                      ),
                      child: drop,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    _Failing.fails = () => true;
    final drawn = FlutterGpuGeometryRenderer.debugBatchedSubmitCount;
    final late = FlutterGpuGeometryRenderer.debugPostFrameFlushCount;
    apart.value = 7;
    await tester.pump();
    expect(tester.takeException(), isStateError);
    expect(
      FlutterGpuGeometryRenderer.debugBatchedSubmitCount,
      greaterThan(drawn),
    );
    expect(FlutterGpuGeometryRenderer.debugPostFrameFlushCount, late);
  }, skip: skipProperGlassTests);

  testWidgets('a planner that throws frame after frame gives way to reads of '
      'the backdrop', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Failing.fails = () => true;
    final reported = await draw(tester, 10);
    expect(reported, hasLength(GlassFrames.failuresBorne));
    expect(glassFrames().single.debugPlanner, isA<DirectReads>());
    expect(glassLayersIn(tester), hasLength(1));
  }, skip: skipProperGlassTests);

  testWidgets('a planner that threw is back after a while', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Failing.fails = () => true;
    await draw(tester, GlassFrames.failuresBorne);
    _Failing.fails = () => false;
    await draw(tester, 1);
    expect(glassFrames().single.debugPlanner, isA<DirectReads>());

    await tester.pump(Backoff.first);
    expect(await draw(tester, 3), isEmpty);
    expect(glassFrames().single.debugPlanner, isA<_Failing>());
  }, skip: skipProperGlassTests);

  testWidgets('a planner that throws again as it is back gives way at once, '
      'for twice as long, and says nothing new', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Failing.fails = () => true;
    await draw(tester, GlassFrames.failuresBorne);

    await tester.pump(Backoff.first);
    final made = _Failing.made;
    expect(await draw(tester, 2), isEmpty);
    expect(_Failing.made, made + 1);
    expect(glassFrames().single.debugPlanner, isA<DirectReads>());

    _Failing.fails = () => false;
    await tester.pump(Backoff.first);
    await draw(tester, 1);
    expect(glassFrames().single.debugPlanner, isA<DirectReads>());
    await tester.pump(Backoff.first);
    await draw(tester, 1);
    expect(glassFrames().single.debugPlanner, isA<_Failing>());
  }, skip: skipProperGlassTests);

  testWidgets('glass whose own reads throw frame after frame draws flat '
      'glass', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Throws.broken = true;
    final reported = await draw(tester, 10, beside: const _Throws());
    expect(reported, hasLength(GlassFrames.failuresBorne));
    expect(glassLayersIn(tester), isEmpty);
    expect(
      tester.allRenderObjects.whereType<RenderFlatGlassLayer>(),
      isNotEmpty,
    );
    expect(liquidGlassSupport.value, isA<LiquidGlassUnavailableSupport>());
    FullGlass.debugOverride(null);
  }, skip: skipProperGlassTests);

  testWidgets('glass that gave up is full glass again once what broke it has '
      'passed, on a page at rest too', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Throws.broken = true;
    await draw(tester, 10, beside: const _Throws());
    expect(glassLayersIn(tester), isEmpty);
    _Throws.broken = false;
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pump(Backoff.first);
    await tester.pump();
    expect(glassLayersIn(tester), hasLength(1));
    expect(liquidGlassSupport.value, isA<LiquidGlassAvailableSupport>());
    expect(await draw(tester, 3, beside: const _Throws()), isEmpty);
    expect(glassLayersIn(tester), hasLength(1));

    await tester.pump(Backoff.first);
    expect(FullGlass.isOnTrial, isFalse);
  }, skip: skipProperGlassTests);

  testWidgets('glass that fails again as it is back gives up at once and says '
      'nothing new', (tester) async {
    useView(tester, _view);
    await tester.pumpWidget(_scene(const Color(0xFF102030)));
    _Throws.broken = true;
    await draw(tester, 10, beside: const _Throws());

    await tester.pump(Backoff.first);
    await tester.pump();
    expect(await draw(tester, 3, beside: const _Throws()), isEmpty);
    expect(glassLayersIn(tester), isEmpty);

    _Throws.broken = false;
    await tester.pump(Backoff.first);
    await tester.pump();
    expect(glassLayersIn(tester), isEmpty);
    await tester.pump(Backoff.first);
    await tester.pump();
    expect(glassLayersIn(tester), hasLength(1));
    FullGlass.debugOverride(null);
  }, skip: skipProperGlassTests);
}

Iterable<RenderLiquidGlassLayer> glassLayersIn(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toSet();
