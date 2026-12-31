// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Fake glass hides the page it blurs. A page with no ground is seen through,
// and so is its blur: drawn over the page, it let the sharp page show.
@Tags(['composer'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(200, 100);
const _glass = Rect.fromLTWH(20.3, 20.3, 160, 60);

// Saturated by itself, a shape has a backdrop filter of its own.
const _ownLook = GlassAppearance(
  colorModel: GlassColorModel.direct(
    brightness: Brightness.light,
    glintStrength: 0,
    contourStrength: 0,
    bevelShadowStrength: 0,
    saturation: 0.99,
  ),
);

// Glass that blurs what lies under it and colors none of it: over a page seen
// through it shows what it does over a black one.
class const _Page({
  required final ValueListenable<int> frame,
  final Color? ground,
  final double shift = 0,
  final GlassAppearance? look,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        if (ground case final ground?)
          Positioned.fill(child: ColoredBox(color: ground)),
        Positioned(
          left: 10 + shift,
          top: 40,
          child: const Text(
            'HHHHHHHHHH',
            style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 20),
          ),
        ),
        Positioned.fromRect(
          rect: _glass,
          child: RawGlassLayer(
            fake: true,
            settings: const GlassOptics(blur: 6),
            defaultAppearance: appearanceWithoutLighting,
            child: RawGlass(
              shape: const LiquidRoundedSuperellipse(radius: 20),
              appearance: look,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: 4,
          height: 4,
          child: RepaintBoundary(child: CustomPaint(painter: _Tick(frame))),
        ),
      ],
    ),
  );
}

// Something for the app to draw in every frame, away from the glass.
class _Tick(final ValueListenable<int> frame) extends CustomPainter {
  this : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Color.fromARGB(255, 0, 0, frame.value.isEven ? 0 : 1),
  );

  @override
  bool shouldRepaint(_Tick old) => old.frame != frame;
}

typedef _Build = _Page Function({
  required ValueListenable<int> frame,
  Color? ground,
  double shift,
});

const _black = Color(0xFF000000);

// What the screen shows of [pixels]: it has nothing under the app.
Uint8List _onScreen(Uint8List pixels) {
  final shown = Uint8List.fromList(pixels);
  for (var i = 3; i < shown.length; i += 4) {
    shown[i] = 255;
  }
  return shown;
}

void main() {
  late LiquidGlassFrameReport report;
  void hear(LiquidGlassFrameReport heard) => report = heard;
  setUp(() => LiquidGlassFrameReports.addListener(hear));
  tearDown(() => LiquidGlassFrameReports.removeListener(hear));

  Future<Uint8List> shown(
    WidgetTester tester,
    _Build page, {
    Color? ground,
    double pixelRatio = 1,
    int rest = 1,
  }) async {
    final view = CapturingView(
      tester,
      physicalSize: _view * pixelRatio,
      devicePixelRatio: pixelRatio,
    );
    final frame = ValueNotifier(0);
    addTearDown(frame.dispose);
    for (final shift in [1.0, 0.0]) {
      await tester.pumpWidget(
        View(
          view: view,
          child: page(frame: frame, ground: ground, shift: shift),
        ),
        wrapWithView: false,
      );
    }
    for (var i = 0; i < rest; i++) {
      frame.value++;
      await tester.pump(const Duration(milliseconds: 16));
    }
    final pixels = _onScreen(await view.bytes(tester));
    await tester.pumpWidget(const SizedBox());
    return pixels;
  }

  _Page withOwnFilter({
    required ValueListenable<int> frame,
    Color? ground,
    double shift = 0,
  }) => _Page(frame: frame, ground: ground, shift: shift, look: _ownLook);

  Future<void> expectHidden(
    WidgetTester tester,
    _Build page, {
    double pixelRatio = 1,
    int rest = 1,
    void Function()? check,
  }) async {
    await tester.runAsync(precacheLiquidGlass);
    final [bare, black] = [
      for (final ground in [null, _black])
        await shown(
          tester,
          page,
          ground: ground,
          pixelRatio: pixelRatio,
          rest: rest,
        ),
    ];
    check?.call();
    expect(largestDifference(bare, black), lessThanOrEqualTo(2));
  }

  for (final pixelRatio in [1.0, 2.625]) {
    testWidgets('fake glass over the backdrop at $pixelRatio', (tester) async {
      debugLiquidGlassReadsCopies = false;
      await expectHidden(tester, _Page.new, pixelRatio: pixelRatio);
    }, skip: skipProperGlassTests);

    testWidgets('a shape with a filter of its own at $pixelRatio', (
      tester,
    ) async {
      debugLiquidGlassReadsCopies = true;
      await expectHidden(tester, withOwnFilter, pixelRatio: pixelRatio);
    }, skip: skipProperGlassTests);

    testWidgets('fake glass over an image at $pixelRatio', (tester) async {
      debugLiquidGlassReadsCopies = true;
      debugGlassPolicy = PlanPolicy(forceSource: (_, _) => ReadForce.image);
      await expectHidden(
        tester,
        _Page.new,
        pixelRatio: pixelRatio,
        check: () => expect(report.imageReads, 1),
      );
    }, skip: skipProperGlassTests);
  }

  testWidgets('finished fake glass', (tester) async {
    debugLiquidGlassReadsCopies = true;
    debugGlassPolicy = const PlanPolicy(finishAfter: Duration.zero);
    await expectHidden(
      tester,
      _Page.new,
      rest: 200,
      check: () => expect(report.work, contains(LiquidGlassPassKind.finished)),
    );
  }, skip: skipProperGlassTests);
}
