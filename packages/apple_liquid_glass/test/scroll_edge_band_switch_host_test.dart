@Tags(['macos_pixels'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/filter_plan_site.dart';

const _key = ValueKey('page');
const _dpr = 3.0;

Widget _page(ScrollController controller, {required bool hard}) => MediaQuery(
  data: const MediaQueryData(size: Size(300, 400), devicePixelRatio: _dpr),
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
              navigationBar: const PreferredSize(
                preferredSize: Size.fromHeight(60),
                child: SizedBox(height: 60),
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

Future<Uint8List> _capture(WidgetTester tester, {required bool copies}) async {
  final band = tester.layers.whereType<LiquidGlassBackdropFilterLayer>().single;
  expect(band.serves, copies);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = (await tester.runAsync(
    () => boundary.toImage(pixelRatio: _dpr),
  ))!;
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return bytes.buffer.asUint8List();
}

// The mean channel difference between [a] and [b] over the band's rows.
double _meanInBand(Uint8List a, Uint8List b) {
  final width = (300 * _dpr).ceil();
  var sum = 0;
  var count = 0;
  for (var y = 0; y < (110 * _dpr).floor(); y++) {
    for (var x = 0; x < width; x++) {
      for (var c = 0; c < 3; c++) {
        final i = (y * width + x) * 4 + c;
        sum += (a[i] - b[i]).abs();
        count++;
      }
    }
  }
  return sum / count;
}

// The page drawn afresh at [offset], its band read one way from its first
// frame.
Future<Uint8List> _fresh(
  WidgetTester tester, {
  required bool hard,
  required bool copies,
  required double offset,
}) async {
  debugLiquidGlassReadsCopies = copies;
  final controller = ScrollController(initialScrollOffset: offset);
  addTearDown(controller.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_page(controller, hard: hard));
  for (var i = 0; i < 3; i++) {
    await tester.pump(glassPumpStep);
  }
  return _capture(tester, copies: copies);
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    final copies = debugLiquidGlassReadsCopies;
    addTearDown(() => debugLiquidGlassReadsCopies = copies);
  });

  // A band moves between reading the backdrop and reading a copy as the
  // frame's plan changes: each frame draws what a band that always read it
  // that way draws, and the two ways lie within what their blurs part by.
  for (final hard in [false, true]) {
    testWidgets('a ${hard ? 'hard' : 'soft'} band read one way, then the '
        'other, frame by frame as content crosses it, draws each frame as '
        'that way alone does', (tester) async {
      tester.view.physicalSize = const Size(300 * _dpr, 400 * _dpr);
      tester.view.devicePixelRatio = _dpr;
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      debugLiquidGlassReadsCopies = false;
      await tester.pumpWidget(_page(controller, hard: hard));
      controller.jumpTo(200);
      for (var i = 0; i < 10; i++) {
        await tester.pump(glassPumpStep);
      }
      final frames = <(double, bool, Uint8List)>[];
      for (var f = 0; f < 6; f++) {
        final copies = f.isOdd;
        final offset = 200.0 + 7 * (f + 1);
        debugLiquidGlassReadsCopies = copies;
        controller.jumpTo(offset);
        await tester.pump(glassPumpStep);
        frames.add((offset, copies, await _capture(tester, copies: copies)));
      }
      for (final (offset, copies, drawn) in frames) {
        final alone = await _fresh(
          tester,
          hard: hard,
          copies: copies,
          offset: offset,
        );
        final other = await _fresh(
          tester,
          hard: hard,
          copies: !copies,
          offset: offset,
        );
        expect(
          _meanInBand(drawn, alone),
          lessThan(0.05),
          reason: 'at $offset, ${copies ? 'a copy' : 'the backdrop'}',
        );
        expect(
          _meanInBand(drawn, other),
          lessThan(1.4),
          reason:
              'at $offset. NEAR: where the mask narrows the blur, the '
              "backdrop mixes up to three of Impeller's blurs and the copy "
              "two of its levels, and the fill is Impeller's blur, cut short "
              "of its tails, on one and the copy's cells on the other, apart "
              "most by the screen's edge: up to 1.27 levels on average, under "
              'the hard band.',
        );
      }
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
