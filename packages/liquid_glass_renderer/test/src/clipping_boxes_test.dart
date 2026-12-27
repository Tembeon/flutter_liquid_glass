import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _box = Rect.fromLTWH(20, 40, 60, 60);
const _corners = BorderRadius.all(Radius.circular(20));
const _clear = Color(0x00000000);

const _glass = RawGlass(
  shape: LiquidRoundedRectangle(radius: 10),
  child: SizedBox(width: 60, height: 160),
);

/// [_glass] as high as it is, in a box that takes no more than it is given.
const Widget _past = OverflowBox(
  alignment: Alignment.topLeft,
  minHeight: 0,
  maxHeight: 200,
  child: _glass,
);

class _PaintFirst extends FlowDelegate {
  const _PaintFirst();

  @override
  void paintChildren(FlowPaintingContext context) => context.paintChild(0);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  bool shouldRepaint(_PaintFirst oldDelegate) => false;
}

/// A box of an app's own, which clips and says so.
class _OwnBox extends SingleChildRenderObjectWidget {
  const _OwnBox({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOwnBox();
}

class _RenderOwnBox extends RenderProxyBox {
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = context.pushClipRect(
      true,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}

/// An [AnimatedSize] that starts to open around [_glass], and stands there.
class _Opening extends StatefulWidget {
  const _Opening();

  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening> {
  var _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => setState(() => _open = true),
    );
  }

  @override
  Widget build(BuildContext context) => OverflowBox(
    alignment: Alignment.topLeft,
    minHeight: 0,
    maxHeight: 200,
    child: AnimatedSize(
      duration: const Duration(days: 1),
      alignment: Alignment.topLeft,
      child: _open ? _glass : const SizedBox.square(dimension: 60),
    ),
  );
}

/// A viewport of two dimensions that holds one child, at its start.
class _Plane extends TwoDimensionalScrollView {
  _Plane({required Widget child})
    : super(
        delegate: TwoDimensionalChildBuilderDelegate(
          maxXIndex: 0,
          maxYIndex: 0,
          builder: (_, _) => child,
        ),
      );

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) => _PlaneViewport(
    verticalOffset: verticalOffset,
    verticalAxisDirection: verticalDetails.direction,
    horizontalOffset: horizontalOffset,
    horizontalAxisDirection: horizontalDetails.direction,
    delegate: delegate as TwoDimensionalChildBuilderDelegate,
    mainAxis: mainAxis,
  );
}

class _PlaneViewport extends TwoDimensionalViewport {
  const _PlaneViewport({
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required TwoDimensionalChildBuilderDelegate super.delegate,
    required super.mainAxis,
  });

  @override
  RenderTwoDimensionalViewport createRenderObject(BuildContext context) =>
      _RenderPlaneViewport(
        horizontalOffset: horizontalOffset,
        horizontalAxisDirection: horizontalAxisDirection,
        verticalOffset: verticalOffset,
        verticalAxisDirection: verticalAxisDirection,
        delegate: delegate as TwoDimensionalChildBuilderDelegate,
        mainAxis: mainAxis,
        childManager: context as TwoDimensionalChildManager,
      );
}

class _RenderPlaneViewport extends RenderTwoDimensionalViewport {
  _RenderPlaneViewport({
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required TwoDimensionalChildBuilderDelegate super.delegate,
    required super.mainAxis,
    required super.childManager,
  });

  @override
  void layoutChildSequence() {
    final child = buildOrObtainChildFor(
      const ChildVicinity(xIndex: 0, yIndex: 0),
    )!..layout(const BoxConstraints());
    parentDataOf(child).layoutOffset = Offset.zero;
    verticalOffset.applyContentDimensions(0, 100);
    horizontalOffset.applyContentDimensions(0, 0);
  }
}

/// The boxes of Flutter's that cut off what they lay past themselves, beside
/// its clip widgets and its viewports, and one of an app's own.
final _straight = <String, Widget>{
  'SingleChildScrollView': const SingleChildScrollView(child: _glass),
  'Stack': const Stack(children: [Positioned(left: 0, top: 0, child: _glass)]),
  'UnconstrainedBox': const UnconstrainedBox(
    clipBehavior: Clip.hardEdge,
    alignment: Alignment.topLeft,
    child: _glass,
  ),
  'FittedBox': const FittedBox(
    clipBehavior: Clip.hardEdge,
    fit: BoxFit.none,
    alignment: Alignment.topLeft,
    child: _glass,
  ),
  'AnimatedSize': const _Opening(),
  'Wrap': const Wrap(clipBehavior: Clip.hardEdge, children: [_glass]),
  'Flow': Flow(delegate: const _PaintFirst(), children: const [_glass]),
  'TwoDimensionalScrollView': _Plane(child: _glass),
  'Overlay': Overlay.wrap(child: _past),
  "an app's own box": const _OwnBox(child: _past),
};

/// Those that cut to a shape, beside the clip widget that cuts to the same.
final _shaped = <String, (Widget, Widget)>{
  'PhysicalModel': (
    const PhysicalModel(
      color: _clear,
      clipBehavior: Clip.antiAlias,
      borderRadius: _corners,
      child: _past,
    ),
    const ClipRRect(borderRadius: _corners, child: _past),
  ),
  'round PhysicalModel': (
    const PhysicalModel(
      color: _clear,
      clipBehavior: Clip.antiAlias,
      shape: BoxShape.circle,
      child: _past,
    ),
    const ClipOval(child: _past),
  ),
  'Material': (
    const Material(
      color: _clear,
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(),
      child: _past,
    ),
    const ClipPath(
      clipper: ShapeBorderClipper(shape: StadiumBorder()),
      child: _past,
    ),
  ),
};

void main() {
  final binding = SubmittedSceneBinding()..captureEachAt(100, 240);

  Widget scene(Widget box, {required bool fake}) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFF3060C0))),
        RawGlassLayer(
          fake: fake,
          settings: const GlassOptics.ios27Regular(),
          child: Stack(
            clipBehavior: Clip.none,
            children: [Positioned.fromRect(rect: _box, child: box)],
          ),
        ),
      ],
    ),
  );

  Future<Uint8List> drawn(
    WidgetTester tester,
    Widget box, {
    required bool fake,
  }) async {
    await tester.pumpWidget(scene(const SizedBox(), fake: fake));
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(box, fake: fake));
    await tester.pump();
    return (await binding.nextFramePixels(tester)).bytes;
  }

  for (final fake in [false, true]) {
    for (final (name, box, clip) in [
      for (final MapEntry(:key, :value) in _straight.entries)
        (key, value, const ClipRect(child: _past)),
      for (final MapEntry(:key, value: (box, clip)) in _shaped.entries)
        (key, box, clip),
    ]) {
      testWidgets(
        '$name cuts the glass in it as a clip widget does: '
        '${fake ? 'fake' : 'real'}',
        (tester) async {
          useView(tester, const Size(100, 240));
          final cut = await drawn(tester, clip, fake: fake);
          expect(
            largestDifference(cut, await drawn(tester, _past, fake: fake)),
            greaterThan(20),
          );
          expect(
            largestDifference(cut, await drawn(tester, box, fake: fake)),
            0,
          );
        },
      );
    }

    // The box repaints without the glass's layer, as a scroll view does.
    Widget stack({double glassAt = 0, double besideAt = 0, double scale = 1}) =>
        RepaintBoundary(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: glassAt,
                child: Transform.scale(
                  scale: scale,
                  child: const RawGlass(
                    shape: LiquidRoundedRectangle(radius: 10),
                    child: SizedBox(width: 60, height: 40),
                  ),
                ),
              ),
              Positioned(
                left: besideAt,
                top: 0,
                child: const SizedBox.square(dimension: 20),
              ),
            ],
          ),
        );
    for (final (what, steps) in [
      (
        'glass slides over its edge and back',
        [
          for (final at in <double>[0, 10, 20, 30, 45, 30, 20, 10])
            stack(glassAt: at),
        ],
      ),
      (
        'something beside swollen glass slides over its edge and back',
        [
          for (final at in <double>[0, 30, 40, 50, 60, 40, 0])
            stack(besideAt: at, scale: 1.5),
        ],
      ),
    ]) {
      testWidgets(
        'a box starts and stops cutting in the frame $what: '
        '${fake ? 'fake' : 'real'}',
        (tester) async {
          useView(tester, const Size(100, 240));
          final anew = [
            for (final step in steps) await drawn(tester, step, fake: fake),
          ];
          await drawn(tester, steps.first, fake: fake);
          for (final (at, step) in steps.indexed) {
            binding.armCapture();
            await tester.pumpWidget(scene(step, fake: fake));
            final kept = await binding.capturedPixels(tester);
            expect(
              largestDifference(anew[at], kept.bytes),
              0,
              reason: 'step $at',
            );
          }
        },
      );
    }
  }
}
