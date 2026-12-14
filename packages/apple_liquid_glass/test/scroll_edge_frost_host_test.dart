// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the band
// frosts its copy through a runtime effect, which only Impeller draws.
//
// The band's copy is the renderer's: the test turns copies on under
// flutter test and asks whether one serves.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/scroll_edge.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/composer/filter_plan_site.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';

const _key = ValueKey('page');

Widget _page(
  ScrollController controller,
  double dpr, {
  required bool hard,
  Widget bar = const SizedBox(height: 60),
  EdgeInsets padding = EdgeInsets.zero,
}) => MediaQuery(
  data: MediaQueryData(
    size: const Size(300, 400),
    devicePixelRatio: dpr,
    padding: padding,
    viewPadding: padding,
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const LiquidGlassRenderer(),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          height: 400,
          child: RepaintBoundary(
            key: _key,
            child: GlassPageScaffold(
              backgroundColor: const Color(0xFFFFFFFF),
              navigationBar: PreferredSize(
                preferredSize: const Size.fromHeight(60),
                child: bar,
              ),
              child: GlassContentScroll(
                edgeEffects: GlassScrollEdgeEffects(
                  top: hard
                      ? GlassScrollEdgeEffect.hard
                      : GlassScrollEdgeEffect.soft,
                ),
                child: ListView(
                  controller: controller,
                  children: [
                    // Hard edges every few pixels, where the frost's
                    // taps part most from Impeller's blur.
                    for (var i = 0; i < 40; i++)
                      Container(
                        height: 30,
                        color: Color(
                          0xFF000000 | (i * 2654435761) & 0xFFFFFF,
                        ),
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.only(left: 10.0 + i * 5),
                        child: const SizedBox(
                          width: 3,
                          height: 30,
                          child: ColoredBox(color: Color(0xFFFFFFFF)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

LiquidGlassBackdropFilterLayer _band(WidgetTester tester) =>
    tester.layers.whereType<LiquidGlassBackdropFilterLayer>().single;

Future<Uint8List> _scrolled(
  WidgetTester tester,
  double dpr, {
  required bool hard,
  Widget bar = const SizedBox(height: 60),
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    _page(controller, dpr, hard: hard, bar: bar, padding: padding),
  );
  await tester.pump();
  controller.jumpTo(200);
  for (var i = 0; i < 60; i++) {
    await tester.pump(glassPumpStep);
  }
  expect(_band(tester).serves, debugLiquidGlassReadsCopies);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = (await tester.runAsync(
    () => boundary.toImage(pixelRatio: dpr),
  ))!;
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return bytes.buffer.asUint8List();
}

int _difference(
  Uint8List a,
  Uint8List b, {
  int? width,
  int? columns,
  int? rows,
}) {
  var largest = 0;
  for (var i = 0; i < a.length; i++) {
    if (width != null && (i ~/ 4) % width >= columns!) continue;
    if (rows != null && (i ~/ 4) ~/ width! >= rows) continue;
    final d = (a[i] - b[i]).abs();
    if (d > largest) largest = d;
  }
  return largest;
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    debugLiquidGlassReadsCopies = true;
  });

  // The band read from a copy at half size against the band read from the
  // backdrop at the screen's pixels, where the mask is whole, under a
  // status bar: below it the two narrow the blur each its own way.
  for (final (dpr, hard, near) in [
    (2.625, true, 7),
    (2.625, false, 8),
    (3.0, true, 7),
    (3.0, false, 5),
  ]) {
    testWidgets('the ${hard ? 'hard' : 'soft'} band at $dpr frosts a copy '
        'at half size near its read of the backdrop, where its mask is '
        'whole', (tester) async {
      tester.view.physicalSize = Size(300 * dpr, 400 * dpr);
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      const status = EdgeInsets.only(top: 62);
      debugGlassPolicy = const PlanPolicy(maxPasses: 0);
      debugLiquidGlassReadsCopies = false;
      final read = await _scrolled(tester, dpr, hard: hard, padding: status);

      debugLiquidGlassReadsCopies = true;
      final frosted = await _scrolled(
        tester,
        dpr,
        hard: hard,
        padding: status,
      );
      // The copy spans the screen's width, at half size.
      final copy = _band(tester).debugImageCopy!;
      expect(copy.place.share, 2);
      expect(copy.rect.width, inInclusiveRange(300, 301));
      final whole = _band(tester).dissolve.whole;
      expect(whole, greaterThan(40));
      final width = (300 * dpr).ceil();
      expect(
        _difference(
          read,
          frosted,
          width: width,
          columns: (300 * dpr).floor(),
          rows: (whole * dpr).floor(),
        ),
        lessThanOrEqualTo(near),
        reason:
            "NEAR: the copy's levels blur and fill by cells of its half-size "
            "pixels, Impeller by its own kernel at the screen's: 1 to 3 "
            'levels apart on average over the band.',
      );
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }

  testWidgets('a hard band under the status bar keeps its mask whole down '
      'to max(system, pocket - 64) of its pocket and lets it fall to a '
      'quarter, which narrows its blur, its fade whole (bars passport, iOS '
      '27.2 simulator)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _page(
        controller,
        3,
        hard: true,
        padding: const EdgeInsets.only(top: 62),
      ),
    );
    await tester.pump();
    controller.jumpTo(200);
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
    }
    final band = _band(tester);
    final effect = band.effect as LiquidGlassHardFrostBand;
    final pocket = band.clip.height;
    expect(pocket, greaterThan(62));
    expect(effect.frostStart, math.max(62, pocket - 64) / pocket);
    expect(effect.frostFloor, 0.25);
    expect(
      effect.taper,
      ScrollEdgeTuning.taperOf(ScrollEdgeTuning.hardBlurOf(pocket - 62)),
    );
    expect(band.dissolve.isNone, isFalse);
    expect(band.dissolve.floor, 0.25);
    expect(band.dissolve.taper, effect.taper);
    expect(band.dissolve.fadesOut, isFalse);
    expect(
      band.dissolve.whole - band.clip.top,
      moreOrLessEquals(pocket * effect.frostStart),
    );
    expect(band.dissolve.gone, moreOrLessEquals(band.clip.bottom));
  });

  // The view ends inside its last column of pixels at 2.625, which only the
  // frost drawn in the frame covers in part: a screen ends on a pixel. On
  // the row the band's edge splits, the frost drawn in the frame covers
  // each pixel by its share inside the band (NEAR, see
  // recordFrostedInFrame).
  for (final (dpr, near) in [(2.625, 32), (3.0, 3)]) {
    testWidgets('the band at $dpr frosts a copy drawn in the frame as it '
        'frosts its image', (tester) async {
      tester.view.physicalSize = Size(300 * dpr, 400 * dpr);
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);

      debugGlassPolicy = const PlanPolicy(maxPasses: 0);
      final image = await _scrolled(tester, dpr, hard: true);
      expect(_band(tester).debugImageCopy, isNotNull);

      debugGlassPolicy = const PlanPolicy();
      final drawn = GlassWork.images;
      final inFrame = await _scrolled(tester, dpr, hard: true);
      expect(_band(tester).debugImageCopy, isNull);
      expect(GlassWork.images, drawn);
      expect(
        _difference(
          image,
          inFrame,
          width: (300 * dpr).ceil(),
          columns: (300 * dpr).floor(),
        ),
        lessThanOrEqualTo(near),
      );
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
