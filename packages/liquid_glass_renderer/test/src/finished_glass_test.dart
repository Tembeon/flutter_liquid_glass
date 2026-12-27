// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Glass that draws the same frame after frame over a held image is drawn once
// into an image of its own (composer/finished_glass.dart), as are a scroll
// edge's band, with the glass it holds, a frost and fake glass. Each scene is
// drawn frame by frame with and without that, and every frame must show the
// same pixels, the frame of a change after the glass was finished included.
@Tags(['composer'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_test/test_part.dart';

import 'hosted_band.dart';
import 'shared.dart';
import 'submitted_scene_binding.dart';

const _view = Size(780, 1040);

// A mark far from the glass that changes every frame, so the screen draws
// frames while the glass holds still.
class _Tick(final ValueNotifier<int> frame) extends CustomPainter {
  this : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()..color = Color(0xFF000000 | frame.value * 4099 & 0xFFFFFF),
  );

  @override
  bool shouldRepaint(_Tick oldDelegate) => false;
}

class const _Rows() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0, i = 0; y < size.height; y += 13, i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 7),
        Paint()..color = Color(0xFF000000 | (i + 3) * 1299709 & 0xFFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => false;
}

// What the glass of a frame is.
class const _Look({
  final double width = 220,
  final double gap = 12,
  final Color? tint,
  final double scale = 1,
  final double shift = 0,
  final double softened = 0,
  final bool shown = true,
  final LiquidGlassBackdropEffect? filter,
  final double filterHeight = 90,
  final bool button = false,
  final bool fake = false,
});

const _band = LiquidGlassFrostBand.hard(
  sigma: 3.835,
  edge: AxisDirection.up,
  fadeColor: Color(0x80FFFFFF),
  lineColor: Color(0x1A000000),
  saturation: 1.25,
  lighten: 0.03,
  frostStart: 0.2,
  frostFloor: 0.25,
  fill: LiquidGlassFrostFill(
    sigma: 30.2,
    lighten: 0.6,
    darken: 0.4,
    cover: 0.25,
  ),
);

Widget _shape(Rect rect, Color? tint) => Positioned.fromRect(
  rect: rect,
  child: LiquidGlass(
    shape: const LiquidRoundedSuperellipse(radius: 24),
    tint: tint,
    child: const SizedBox.expand(),
  ),
);

Widget _scene(_Look look, ValueNotifier<int> frame) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    fit: StackFit.expand,
    children: [
      const RepaintBoundary(child: CustomPaint(painter: _Rows())),
      Positioned(
        right: 0,
        bottom: 0,
        width: 8,
        height: 8,
        child: RepaintBoundary(child: CustomPaint(painter: _Tick(frame))),
      ),
      if (look.filter case final filter?)
        ImageFiltered(
          enabled: look.softened > 0,
          imageFilter: ui.ImageFilter.blur(
            sigmaX: look.softened,
            sigmaY: look.softened,
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: look.filterHeight,
                child: HostedBand(filter),
              ),
              if (look.button)
                Positioned(
                  left: 300,
                  top: 20,
                  width: 52,
                  height: 52,
                  child: LiquidGlassLayer(
                    child: LiquidGlass(
                      shape: const LiquidRoundedSuperellipse(radius: 26),
                      tint: look.tint,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      if (look.shown)
        Transform.translate(
          offset: Offset(0, look.shift),
          child: Transform.scale(
            scale: look.scale,
            child: ImageFiltered(
              enabled: look.softened > 0,
              imageFilter: ui.ImageFilter.blur(
                sigmaX: look.softened,
                sigmaY: look.softened,
              ),
              child: LiquidGlassTheme(
                data: LiquidGlassThemeData(
                  fallback: look.fake
                      ? LiquidGlassFallback.always
                      : LiquidGlassFallback.whereUnavailable,
                ),
                child: LiquidGlassLayer(
                  child: LiquidGlassBlendGroup(
                    child: Stack(
                      children: [
                        _shape(
                          Rect.fromLTWH(20, 30, look.width, 150),
                          look.tint,
                        ),
                        // Fake glass of two looks filters each by itself.
                        if (!look.fake)
                          _shape(
                            Rect.fromLTWH(20, 180 + look.gap, 90, 44),
                            null,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);

/// How many files the host splits them into (finished_glass_1_test.dart).
const finishedGlassParts = 2;

void main() => runFinishedGlassTests(
  SubmittedSceneBinding(),
  part: TestPart(0, of: finishedGlassParts),
);

/// Shared host/device workload: Metal keeps images in a format of its own.
void runFinishedGlassTests(SubmittedSceneCapture binding, {TestPart? part}) {
  final testWidgets = (part ?? TestPart.all()).testWidgets;
  final reports = <LiquidGlassFrameReport>[];
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    reports.clear();
    LiquidGlassFrameReports.addListener(reports.add);
  });
  tearDown(() {
    LiquidGlassFrameReports.removeListener(reports.add);
    debugGlassPolicy = const PlanPolicy();
  });

  int pixelsOf(LiquidGlassPassKind kind) =>
      reports.last.work[kind]?.pixels ?? 0;

  // Draws a frame of each of [looks], and returns its pixels where [capture].
  Future<List<Uint8List>> drawn(
    WidgetTester tester,
    List<_Look> looks, {
    double finishedShare = 1,
    Duration? finishAfter,
    void Function(int frame)? after,
    bool capture = true,
  }) async {
    debugGlassPolicy = const PlanPolicy().copyWith(
      finishedShare: finishedShare,
      finishAfter: finishAfter,
    );
    binding.captureView(tester, _view, devicePixelRatio: 2.625);
    final frame = ValueNotifier(0);
    addTearDown(frame.dispose);
    await tester.pumpWidget(const SizedBox());
    final frames = <Uint8List>[];
    for (final (index, look) in looks.indexed) {
      frame.value++;
      Future<void> pump() => tester.pumpWidget(
        _scene(look, frame),
        duration: const Duration(milliseconds: 16),
      );
      if (capture) {
        frames.add(await binding.bytesOf(tester, pump));
      } else {
        await pump();
      }
      after?.call(index);
    }
    return frames;
  }

  List<_Look> still(int frames, [_Look look = const _Look()]) =>
      List.filled(frames, look);

  const rest = 40;

  // Glass is finished by the time it has been still, and a device draws a frame
  // for as long as it takes: three may last longer than glass waits. By this
  // much, it is not finished in the few frames a test begins with on any.
  const longAfter = Duration(milliseconds: 400);
  const edge = _Look(shown: false, filter: _band);
  const fake = _Look(fake: true);

  for (final (name, looks) in [
    ('at rest', still(rest)),
    ('scaled', still(rest, const _Look(scale: 0.964))),
    // The engine halves what it blurs from where that begins.
    ('blurred', still(rest, const _Look(softened: 4))),
    (
      'blurred once it is finished',
      [...still(rest), ...still(rest, const _Look(softened: 4))],
    ),
    (
      'tinted once it is finished',
      [...still(rest), ...still(3, const _Look(tint: Color(0x8000A0FF)))],
    ),
    (
      'with a shape that moves against the other once it is finished',
      [
        ...still(rest),
        for (var gap = 10.0; gap > 0; gap -= 3) _Look(gap: gap),
        ...still(rest, const _Look(gap: 1)),
      ],
    ),
    (
      'that grows and moves once it is finished',
      [
        ...still(rest),
        for (var i = 1; i < 4; i++) _Look(width: 220 + i * 7, shift: i * 1.7),
        ...still(3, const _Look(width: 241, shift: 5.1)),
      ],
    ),
    (
      'that leaves once it is finished and is back with another shape',
      [
        ...still(rest),
        ...still(3, const _Look(shown: false)),
        ...still(rest, const _Look(width: 180)),
      ],
    ),
    ('of a scroll edge at rest', still(rest, edge)),
    (
      'on a scroll edge, both under a blur, once it is finished',
      [
        ...still(rest, const _Look(shown: false, filter: _band, button: true)),
        ...still(
          rest,
          const _Look(
            shown: false,
            filter: _band,
            button: true,
            softened: 4,
          ),
        ),
      ],
    ),
    (
      'of a scroll edge that grows once it is finished',
      [
        ...still(rest, edge),
        for (var i = 1; i < 4; i++)
          _Look(shown: false, filter: _band, filterHeight: 90 + i * 7),
      ],
    ),
    (
      'on a scroll edge at rest',
      still(rest, const _Look(shown: false, filter: _band, button: true)),
    ),
    (
      'on a scroll edge, tinted once it is finished',
      [
        ...still(rest, const _Look(shown: false, filter: _band, button: true)),
        ...still(
          3,
          const _Look(
            shown: false,
            filter: _band,
            button: true,
            tint: Color(0x8000A0FF),
          ),
        ),
      ],
    ),
    (
      'that leaves a scroll edge once it is finished',
      [
        ...still(rest, const _Look(shown: false, filter: _band, button: true)),
        ...still(rest, edge),
      ],
    ),
    (
      'of a frost at rest',
      still(
        rest,
        const _Look(
          shown: false,
          filter: LiquidGlassFilterEffect.frost(sigma: 6),
        ),
      ),
    ),
    ('of fake glass at rest', still(rest, fake)),
    (
      'of fake glass, scaled',
      still(rest, const _Look(fake: true, scale: 0.964)),
    ),
    (
      'of fake glass, blurred once it is finished',
      [
        ...still(rest, fake),
        ...still(rest, const _Look(fake: true, softened: 4)),
      ],
    ),
    (
      'of fake glass that grows and moves once it is finished',
      [
        ...still(rest, fake),
        for (var i = 1; i < 4; i++)
          _Look(fake: true, width: 220 + i * 7, shift: i * 1.7),
        ...still(3, const _Look(fake: true, width: 241, shift: 5.1)),
      ],
    ),
  ]) {
    testWidgets('glass $name shows what its shader draws in every frame', (
      tester,
    ) async {
      final shaded = await drawn(tester, looks, finishedShare: 0);
      expect(pixelsOf(LiquidGlassPassKind.finished), 0);
      var finished = 0;
      final shown = await drawn(
        tester,
        looks,
        after: (_) {
          if (pixelsOf(LiquidGlassPassKind.finished) > 0) finished++;
        },
      );
      expect(finished, greaterThan(0));
      final apart = [
        for (final (index, frame) in shown.indexed)
          largestDifference(frame, shaded[index]),
      ];
      // NEAR: Metal rounds a fragment's place apart in the glass's own image,
      // which moves a few pixels of its rim by up to 6 levels. Under a blur ten
      // pixels of the frame come out up to 10 levels apart there, and 99 % of
      // it at most 3.
      final onMetal = looks.last.softened > 0 ? 10 : 8;
      // NEAR: whole rows of the stripes under fake glass round a level apart,
      // and the engine's blur, which rounds in each of its passes, takes a
      // few of their pixels to two.
      final onHost = looks.last.fake && looks.last.softened > 0 ? 2 : 1;
      expect(
        apart,
        everyElement(
          lessThanOrEqualTo(binding.isFlutterTester ? onHost : onMetal),
        ),
        reason: '$apart',
      );
    }, skip: skipProperGlassTests);
  }

  testWidgets('finished glass runs no shader until it changes, and then in '
      'the same frame', (tester) async {
    final glass = <int>[];
    final finished = <int>[];
    await drawn(
      tester,
      [
        ...still(rest),
        const _Look(width: 230),
      ],
      capture: false,
      after: (_) {
        glass.add(pixelsOf(LiquidGlassPassKind.glass));
        finished.add(pixelsOf(LiquidGlassPassKind.finished));
      },
    );
    expect(glass[rest - 1], 0);
    expect(finished[rest - 1], greaterThan(0));
    expect(glass.last, greaterThan(0));
    expect(finished.last, 0);
  }, skip: skipProperGlassTests);

  testWidgets('a plan that stands wakes for the frame its glass is finished '
      'in', (tester) async {
    await drawn(tester, still(2), finishAfter: longAfter, capture: false);
    final shown = <int>[];
    final planned = <bool>[];
    for (var i = 0; i < rest; i++) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 16));
      shown.add(pixelsOf(LiquidGlassPassKind.finished));
      planned.add(reports.last.planned);
    }
    final at = shown.indexWhere((pixels) => pixels > 0);
    expect(at, greaterThan(0));
    expect(planned[at], isFalse);
    expect(shown.skip(at), everyElement(shown.last));
  }, skip: skipProperGlassTests);

  testWidgets('glass still through a rest of the screen is finished as soon '
      'as the screen draws again', (tester) async {
    await drawn(
      tester,
      [
        for (var i = 0; i < 6; i++) _Look(shift: i * 3.0),
        ...still(3, const _Look(shift: 15)),
      ],
      finishAfter: longAfter,
      capture: false,
    );
    expect(pixelsOf(LiquidGlassPassKind.glass), greaterThan(0));
    await tester.binding.delayed(longAfter * 2);
    final shown = <int>[];
    for (var i = 0; i < 3; i++) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 8));
      shown.add(pixelsOf(LiquidGlassPassKind.finished));
    }
    expect(shown, everyElement(greaterThan(0)));
  }, skip: skipProperGlassTests);

  testWidgets('glass whose image pays in a frame waits no longer for the '
      'next after it changed', (tester) async {
    final finished = <bool>[];
    await drawn(
      tester,
      [
        for (var i = 0; i < 5; i++)
          ...still(9, _Look(tint: Color(0x80000000 | i * 0x2A3F55))),
      ],
      capture: false,
      after: (_) => finished.add(pixelsOf(LiquidGlassPassKind.finished) > 0),
    );
    final waits = [
      for (var i = 0; i < 5; i++)
        finished.sublist(i * 9, i * 9 + 9).indexOf(true),
    ];
    // On a device the frames last as long as they take, so a wait may end a
    // frame earlier or later.
    expect(waits, everyElement(inInclusiveRange(1, waits.first + 1)));
  }, skip: skipProperGlassTests);

  testWidgets('a view finishes no more glass than its share of the screen '
      'holds', (tester) async {
    await drawn(tester, still(rest), finishedShare: 0.05, capture: false);
    expect(pixelsOf(LiquidGlassPassKind.finished), 0);
    expect(pixelsOf(LiquidGlassPassKind.glass), greaterThan(0));
  }, skip: skipProperGlassTests);
}
