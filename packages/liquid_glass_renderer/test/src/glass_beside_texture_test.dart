// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the glass
// reads copies, which only Impeller draws.
//
// The engine draws the last scene again for each frame of a video or a camera
// and tells the app of none, so what glass does in the app's last frame it
// does in all of them.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(400, 600);

Widget _at(
  double top, {
  required Widget child,
  double left = 40,
  double width = 200,
  double height = 80,
}) => Positioned(
  left: left,
  top: top,
  width: width,
  height: height,
  child: child,
);

Widget _glass(
  double top, {
  double left = 40,
  double width = 200,
  double height = 80,
  double opacity = 1,
}) => _at(
  top,
  left: left,
  width: width,
  height: height,
  child: Opacity(
    opacity: opacity,
    child: const RawGlassLayer(
      settings: GlassOptics.ios27Regular(),
      child: RawGlass(
        shape: LiquidRoundedSuperellipse(radius: 24),
        child: SizedBox.expand(),
      ),
    ),
  ),
);

const _frost = ClipRect(
  child: LiquidGlassBackdropFilter(
    effect: LiquidGlassFilterEffect.frost(sigma: 6),
    child: SizedBox.expand(),
  ),
);

const _fake = LiquidGlassTheme(
  data: LiquidGlassThemeData(fallback: LiquidGlassFallback.always),
  child: LiquidGlassLayer(
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 24),
      child: SizedBox.expand(),
    ),
  ),
);

// A second view as large as the tester's own.
class _Beside extends TestFlutterView {
  _Beside(WidgetTester tester)
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      ) {
    physicalSize = tester.view.physicalSize;
  }

  @override
  int get viewId => 1;

  @override
  void render(ui.Scene scene, {Size? size}) {}
}

class _Clock(final ValueNotifier<int> at) extends CustomPainter {
  this : super(repaint: at);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Color(0xFF000000 + at.value * 40),
  );

  @override
  bool shouldRepaint(_Clock old) => old.at != at;
}

Widget _page(
  List<Widget> glass, {
  bool freeze = false,
  ValueNotifier<int>? clock,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFF80A040))),
      Positioned(
        left: 0,
        top: 0,
        width: 400,
        height: 200,
        child: Texture(textureId: 7, freeze: freeze),
      ),
      if (clock != null)
        Positioned(
          left: 60,
          top: 400,
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(80, 30),
              painter: _Clock(clock),
            ),
          ),
        ),
      ...glass,
    ],
  ),
);

void main() {
  late LiquidGlassFrameReport report;
  void hear(LiquidGlassFrameReport heard) => report = heard;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    LiquidGlassFrameReports.addListener(hear);
  });
  tearDown(() => LiquidGlassFrameReports.removeListener(hear));

  // The page at rest for [time], in which the app draws the frames the glass
  // asks for and the engine the others: how many it asked for.
  Future<int> rest(
    WidgetTester tester, [
    Duration time = const Duration(seconds: 30),
  ]) async {
    const videoFrame = Duration(microseconds: 33333);
    var asked = 0;
    for (var at = Duration.zero; at < time; at += videoFrame) {
      if (tester.binding.hasScheduledFrame) {
        await tester.pump(videoFrame);
        asked++;
      } else {
        await tester.binding.delayed(videoFrame);
      }
    }
    return asked;
  }

  // The glass beside the video shows as the image it was finished into, so a
  // frame of the video shades that over the video alone.
  void expectSettled(WidgetTester tester, {String? reason}) {
    final [still, live] = report.reads;
    final why = '${reason ?? ''} $report';
    expect(still.source, LiquidGlassReadSource.heldImage, reason: why);
    expect(live.source, LiquidGlassReadSource.scene, reason: why);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: why);
    expect(
      report.work,
      contains(LiquidGlassPassKind.finished),
      reason: why,
    );
  }

  Set<LiquidGlassReadSource> sources() => {
    for (final read in report.reads) read.source,
  };

  testWidgets('glass beside a video settles once the app draws no more', (
    tester,
  ) async {
    useView(tester, _view * 3, pixelRatio: 3);
    final clock = ValueNotifier(0);
    addTearDown(clock.dispose);
    await tester.pumpWidget(_page([_glass(380), _glass(100)], clock: clock));
    for (var i = 0; i < 3; i++) {
      clock.value++;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(report.reads.single.glassCount, 2, reason: '$report');
    final asked = await rest(tester);
    expectSettled(tester);
    expect(asked, lessThanOrEqualTo(4));
  }, skip: skipProperGlassTests);

  testWidgets('a page with no video asks for no frame', (tester) async {
    useView(tester, _view * 3, pixelRatio: 3);
    await tester.pumpWidget(_page([_glass(380), _glass(100)], freeze: true));
    expect(await rest(tester), 0);
  }, skip: skipProperGlassTests);

  testWidgets('glass over what goes on changing beside a video asks for few '
      'frames', (tester) async {
    useView(tester, _view * 3, pixelRatio: 3);
    final clock = ValueNotifier(0);
    addTearDown(clock.dispose);
    await tester.pumpWidget(_page([_glass(380), _glass(100)], clock: clock));
    var asked = 0;
    for (var tick = 0; tick < 100; tick++) {
      clock.value++;
      await tester.pump(const Duration(milliseconds: 16));
      asked += await rest(tester, const Duration(milliseconds: 130));
    }
    expect(asked, lessThanOrEqualTo(5));
  }, skip: skipProperGlassTests);

  // The engine draws every frame of a rest, and none of them is the app's. An
  // image that showed in all of them counted as one let go of at once, and the
  // glass waited twice as long for the next: after three to seven changes too
  // long for the rest to see it.
  for (final (name, still) in [
    ('a bar', _glass(380)),
    ('a button', _glass(380, height: 44)),
    ('a panel', _glass(380, height: 180)),
    ('a frost', _at(380, child: _frost)),
    ('fake glass', _at(380, child: _fake)),
  ]) {
    testWidgets('$name beside a video settles in each rest between changes', (
      tester,
    ) async {
      useView(tester, _view * 3, pixelRatio: 3);
      final clock = ValueNotifier(0);
      addTearDown(clock.dispose);
      await tester.pumpWidget(_page([still, _glass(100)], clock: clock));
      await rest(tester);
      const changes = 10;
      var asked = 0;
      for (var change = 1; change <= changes; change++) {
        clock.value++;
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          report.reads.first.source,
          isNot(LiquidGlassReadSource.heldImage),
        );
        asked += await rest(tester, const Duration(seconds: 2));
        expectSettled(tester, reason: 'after change $change:');
      }
      expect(asked, lessThanOrEqualTo(3 * changes));
    }, skip: skipProperGlassTests);
  }

  // Each hold ends as its image is bought, so the glass waits twice as long for
  // the next.
  testWidgets('glass that kept changing settles in the rest that follows', (
    tester,
  ) async {
    useView(tester, _view * 3, pixelRatio: 3);
    final clock = ValueNotifier(0);
    addTearDown(clock.dispose);
    await tester.pumpWidget(_page([_glass(380), _glass(100)], clock: clock));
    for (var hold = 0; hold < 7; hold++) {
      clock.value++;
      do {
        tester.binding.scheduleFrame();
        await tester.pump(const Duration(milliseconds: 16));
      } while (report.reads.first.source == LiquidGlassReadSource.scene);
    }
    clock.value++;
    await tester.pump(const Duration(milliseconds: 16));
    final asked = await rest(tester);
    expectSettled(tester);
    expect(asked, lessThanOrEqualTo(4));
  }, skip: skipProperGlassTests);

  testWidgets('glass on a card over the video settles', (tester) async {
    useView(tester, _view * 3, pixelRatio: 3);
    await tester.pumpWidget(
      _page([
        const Positioned(
          left: 150,
          top: 0,
          width: 250,
          height: 200,
          child: OpaqueGround(color: Color(0xFF204080)),
        ),
        _glass(60, left: 10, width: 100),
        _glass(60, left: 230, width: 100),
      ]),
    );
    await rest(tester);
    expect(sources(), {
      LiquidGlassReadSource.scene,
      LiquidGlassReadSource.heldImage,
    }, reason: '$report');
  }, skip: skipProperGlassTests);

  testWidgets('two views with a video settle in the same frames', (
    tester,
  ) async {
    useView(tester, _view * 3, pixelRatio: 3);
    final clock = ValueNotifier(0);
    addTearDown(clock.dispose);
    await tester.pumpWidget(
      ViewCollection(
        views: [
          for (final view in [tester.view, _Beside(tester)])
            View(
              view: view,
              child: _page([_glass(380), _glass(100)], clock: clock),
            ),
        ],
      ),
      wrapWithView: false,
    );
    for (var change = 1; change <= 10; change++) {
      clock.value++;
      await tester.pump(const Duration(milliseconds: 16));
      final asked = await rest(tester, const Duration(seconds: 2));
      expectSettled(tester, reason: 'after change $change:');
      expect(asked, lessThanOrEqualTo(4), reason: 'after change $change');
    }
  }, skip: skipProperGlassTests);

  testWidgets('no image holds a frame of the video', (tester) async {
    useView(tester, _view * 3, pixelRatio: 3);
    await tester.pumpWidget(
      _page([_glass(380, opacity: 0.5), _glass(100, opacity: 0.5)]),
    );
    expect(sources(), {
      LiquidGlassReadSource.image,
      LiquidGlassReadSource.backdrop,
    });

    await tester.pumpWidget(
      _page([
        _glass(150, height: 160),
        _glass(250, height: 40, opacity: 0.5),
      ]),
    );
    await rest(tester);
    expect(sources(), {
      LiquidGlassReadSource.scene,
      LiquidGlassReadSource.backdrop,
    });
  }, skip: skipProperGlassTests);
}
