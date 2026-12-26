// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass is
// drawn as on a device, and fake glass otherwise.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_form.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:liquid_glass_test/liquid_glass_test.dart';

import '../shared.dart';

const _settings = GlassOptics.ios27Regular();

const _background = Color(0xFF204060);

Widget _glass() => const RawGlassLayer(
  settings: _settings,
  child: RawGlass(
    shape: LiquidRoundedSuperellipse(radius: 22),
    child: SizedBox(width: 44, height: 44),
  ),
);

// A box in a boundary of its own: what a layer holds reaches as far as the
// canvas of the boundary its pictures were drawn in.
Widget _box() => const RepaintBoundary(
  child: SizedBox(
    width: 60,
    height: 40,
    child: ColoredBox(color: Color(0xFFF0A030)),
  ),
);

// A page of stripes with [foreign] at [at] in a layer of [type], and glass
// at the bottom.
Widget _page({
  required Widget foreign,
  Offset at = const Offset(40, 40),
  _Type type = _Type.atPaint,
}) => RepaintBoundary(
  key: const Key('page'),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(400, 800)),
      child: ColoredBox(
        color: _background,
        child: Stack(
          children: [
            for (var i = 0; i < 12; i++)
              Positioned(
                left: 20,
                top: 20.0 + i * 60,
                width: 300,
                height: 30,
                child: ColoredBox(color: Color(0xFF000000 | (i * 0x151515))),
              ),
            Positioned(
              left: at.dx,
              top: at.dy,
              child: _Foreign(type: type, child: foreign),
            ),
            Positioned(left: 20, top: 700, child: _glass()),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _screen(WidgetTester tester, Widget page) async {
  useView(tester, const Size(400, 800));
  await tester.pumpWidget(page);
  await tester.pump();
}

Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final image = await boundaryImage(tester, find.byKey(const Key('page')));
  final (:r, :g, :b, a: _) = image.rgbaAt(at.dx.round(), at.dy.round());
  return Color.fromARGB(255, r, g, b);
}

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  group('a container of a type nobody registered', () {
    testWidgets('keeps glass away from what it holds on its copy', (
      tester,
    ) async {
      await _screen(tester, _page(foreign: _box()));
      final report = await expectGlassBudget(tester, backdropReads: 0);
      expect(report.reads, isNotEmpty);
    }, skip: skipProperGlassTests);

    testWidgets('makes glass over what it holds read the backdrop, from the '
        'frame it moves under the glass', (tester) async {
      await _screen(tester, _page(foreign: _box()));
      await expectGlassBudget(tester, backdropReads: 0);
      await tester.pumpWidget(
        _page(foreign: _box(), at: const Offset(30, 690)),
      );
      await expectGlassBudget(tester, backdropReads: 1);
    }, skip: skipProperGlassTests);

    testWidgets('draws the glass inside it, over the backdrop', (tester) async {
      await tester.runAsync(precacheLiquidGlass);
      // The first frame of a type reads the backdrop under all glass, a case
      // of its own below: this one starts with the type seen.
      await _screen(tester, _page(foreign: _box()));
      await _screen(tester, _page(foreign: _glass()));
      final report = await expectGlassBudget(tester, backdropReads: 1);
      expect(report.reads, hasLength(2));
      expect(await _pixel(tester, const Offset(62, 62)), isNot(_background));
    }, skip: skipProperGlassTests);

    testWidgets('makes glass over the glass inside it read the backdrop', (
      tester,
    ) async {
      await _screen(
        tester,
        _page(foreign: _glass(), at: const Offset(30, 690)),
      );
      await expectGlassBudget(tester, reads: 2, backdropReads: 2);
    }, skip: skipProperGlassTests);

    testWidgets('reads the backdrop under all glass on the first frame of its '
        'type', (tester) async {
      useView(tester, const Size(400, 800));
      LiquidGlassFrameReport? first;
      void note(LiquidGlassFrameReport report) => first ??= report;
      LiquidGlassFrameReports.addListener(note);
      addTearDown(() => LiquidGlassFrameReports.removeListener(note));
      await tester.pumpWidget(_page(foreign: _box(), type: _Type.firstSeen));
      expect(first!.backdropReads, 1);
    }, skip: skipProperGlassTests);

    testWidgets('that places what it holds while the scene is built keeps '
        'all glass on the backdrop', (tester) async {
      await _screen(tester, _page(foreign: _box(), type: _Type.atScene));
      for (var i = 0; i < 3; i++) {
        await expectGlassBudget(tester, backdropReads: 1);
      }
    }, skip: skipProperGlassTests);
  });

  group("a subclass of one of Flutter's layers, which may draw more than its "
      'fields say,', () {
    testWidgets('makes glass over what it holds read the backdrop', (
      tester,
    ) async {
      await _screen(tester, _tinted());
      await expectGlassBudget(tester, backdropReads: 1);
    }, skip: skipProperGlassTests);

    testWidgets('is copied as it is registered', (tester) async {
      addTearDown(LiquidGlassUnderlay.unregisterLayer<_TintedTransform>);
      LiquidGlassUnderlay.registerLayer<_TintedTransform>(
        (layer) => LiquidGlassUnderlayEffects(transform: layer.transform!),
      );
      await _screen(tester, _tinted());
      await expectGlassBudget(tester, backdropReads: 0);
    }, skip: skipProperGlassTests);
  });

  test("Flutter's own layers need no registration", () {
    final root = ContainerLayer();
    final own = <ContainerLayer>[
      ContainerLayer(),
      OffsetLayer(),
      TransformLayer(transform: Matrix4.identity()),
      OpacityLayer(alpha: 100),
      ImageFilterLayer(),
      ColorFilterLayer(),
      ShaderMaskLayer(),
      ClipRectLayer(clipRect: Rect.zero),
      ClipRRectLayer(clipRRect: RRect.zero),
      ClipRSuperellipseLayer(clipRSuperellipse: RSuperellipse.zero),
      ClipPathLayer(clipPath: Path()),
      LeaderLayer(link: LayerLink()),
      FollowerLayer(link: LayerLink()),
      AnnotatedRegionLayer<int>(1),
    ]..forEach(root.append);
    final form = GlassForm()..lower(root, 1, const Rect.fromLTWH(0, 0, 9, 9));
    expect(form.length, own.length + 1);
    for (var i = 0; i < form.length; i++) {
      expect(form.nodeAt(i), isNot(isA<ForeignNode>()));
    }
  });
}

Widget _tinted() => _page(
  foreign: _box(),
  at: const Offset(30, 690),
  type: _Type.tinted,
);

enum _Type { atPaint, firstSeen, atScene, tinted }

// Tints what it holds, which no field of its parent's says.
class _TintedTransform extends TransformLayer {
  _TintedTransform() : super(transform: Matrix4.identity());

  @override
  void addToScene(ui.SceneBuilder builder) {
    builder.pushColorFilter(
      const ColorFilter.mode(Color(0xFFFF0000), BlendMode.srcIn),
    );
    super.addToScene(builder);
    builder.pop();
  }
}

// Places its children by an offset it holds, as a package's leader does.
class _AtPaintLayer extends ContainerLayer {
  Offset offset = Offset.zero;

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    builder.pushOffset(offset.dx, offset.dy);
    addChildrenToScene(builder);
    builder.pop();
  }
}

// A type no other test paints.
class _FirstSeenLayer extends _AtPaintLayer {}

// Places its children while the scene is built, as a package's follower
// does: what it tells of its place before then is the last scene's.
class _AtSceneLayer extends _AtPaintLayer {
  Offset _placed = const Offset(-1000, -1000);

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    transform.translateByDouble(_placed.dx, _placed.dy, 0, 1);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    _placed = offset;
    super.addToScene(builder);
  }
}

class _Foreign extends SingleChildRenderObjectWidget {
  const _Foreign({required this.type, super.child});

  final _Type type;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderForeign(type);
}

class _RenderForeign extends RenderProxyBox {
  _RenderForeign(this.type);

  final _Type type;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (type == _Type.tinted) {
      context.pushLayer(
        this.layer = (this.layer as _TintedTransform?) ?? _TintedTransform(),
        super.paint,
        offset,
      );
      return;
    }
    final layer =
        ((this.layer as _AtPaintLayer?) ??
              switch (type) {
                _Type.atPaint || _Type.tinted => _AtPaintLayer(),
                _Type.firstSeen => _FirstSeenLayer(),
                _Type.atScene => _AtSceneLayer(),
              })
          ..offset = offset
          ..removeAllChildren();
    this.layer = layer;
    context.pushLayer(
      layer,
      (context, _) => super.paint(context, Offset.zero),
      Offset.zero,
    );
  }
}
