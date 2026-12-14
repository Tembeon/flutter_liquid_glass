import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the band
// reads its backdrop through a seed and a blur, which only Impeller's
// compositor draws for real.
const _key = ValueKey('page');
const _width = 200;

Widget _page(
  GlassRenderer renderer,
  ScrollController controller, {
  GlassScrollEdgeEffect edge = GlassScrollEdgeEffect.hard,
  bool reduceTransparency = false,
  bool glass = false,
}) => MediaQuery(
  data: const MediaQueryData(size: Size(200, 400)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: renderer,
      child: GlassTraitsOverride(
        data: GlassTraitsOverrideData(
          reduceTransparency: reduceTransparency,
        ),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 400,
            child: RepaintBoundary(
              key: _key,
              child: GlassPageScaffold(
                backgroundColor: const Color(0xFFFFFFFF),
                navigationBar: const PreferredSize(
                  preferredSize: Size.fromHeight(60),
                  child: SizedBox(height: 60),
                ),
                child: GlassMaterialScope(
                  glass: AlwaysStoppedAnimation<double>(glass ? 1 : 0),
                  child: GlassContentScroll(
                    edgeEffects: GlassScrollEdgeEffects(top: edge),
                    child: ListView(
                      controller: controller,
                      children: [
                        Container(
                          height: 1000,
                          color: const Color(0xFFFF0000),
                          alignment: Alignment.topLeft,
                          padding: const EdgeInsets.only(left: 100),
                          child: const SizedBox(
                            width: 2,
                            height: 1000,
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
    ),
  ),
);

Future<Uint8List> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = (await tester.runAsync(boundary.toImage))!;
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return bytes.buffer.asUint8List();
}

List<int> _pixel(Uint8List bytes, int x, int y) {
  final i = (y * _width + x) * 4;
  return bytes.sublist(i, i + 3);
}

Future<Uint8List> _scrolled(
  WidgetTester tester,
  GlassRenderer renderer, {
  GlassScrollEdgeEffect edge = GlassScrollEdgeEffect.hard,
  bool reduceTransparency = false,
  bool glass = false,
}) async {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _page(
      renderer,
      controller,
      edge: edge,
      reduceTransparency: reduceTransparency,
      glass: glass,
    ),
  );
  await tester.pump();
  controller.jumpTo(200);
  for (var i = 0; i < 60; i++) {
    await tester.pump(glassPumpStep);
  }
  return _capture(tester);
}

void main() {
  testWidgets('the hard band fades the content toward the background and '
      'blurs it on liquid glass', (tester) async {
    final liquid = await _scrolled(tester, const LiquidGlassRenderer());
    final band = _pixel(liquid, 40, 30);
    expect(band[0], greaterThan(240));
    expect(band[1], inInclusiveRange(100, 160));
    final outside = _pixel(liquid, 40, 200);
    expect(outside, [255, 0, 0]);
    expect(_pixel(liquid, 98, 200), [255, 0, 0]);
    expect(_pixel(liquid, 98, 30)[1], greaterThan(band[1] + 10));
  });

  for (final edge in const [
    GlassScrollEdgeEffect.hard,
    GlassScrollEdgeEffect.soft,
  ]) {
    testWidgets('on glass the $edge band fades the content toward what lies '
        'under it, as far as it fades toward the page on an opaque fill', (
      tester,
    ) async {
      final opaque = await _scrolled(
        tester,
        const LiquidGlassRenderer(),
        edge: edge,
      );
      final glass = await _scrolled(
        tester,
        const LiquidGlassRenderer(),
        edge: edge,
        glass: true,
      );
      // The opaque fill is laid over the band's frost, the mask under it,
      // where UIKit lays its replay: the band's colour matrix and the soft
      // band's dissolving frost then see the faded content, up to 16 levels
      // apart from the fill laid over them (the hard band's within 2).
      for (final y in [4, 20, 40]) {
        final faded = _pixel(opaque, 40, y);
        final masked = _pixel(glass, 40, y);
        for (var c = 0; c < 3; c++) {
          expect(
            masked[c],
            closeTo(faded[c], 16),
            reason: 'row $y channel $c: $masked against $faded',
          );
        }
      }
      expect(_pixel(glass, 40, 300), [255, 0, 0]);
    });
  }

  testWidgets('flat glass dissolves the band without a blur', (tester) async {
    final flat = await _scrolled(tester, const FlatGlassRenderer());
    final band = _pixel(flat, 40, 30);
    expect(band[1], inInclusiveRange(100, 160));
    expect(_pixel(flat, 97, 30), band);
  });

  for (final edge in [GlassScrollEdgeEffect.hard, GlassScrollEdgeEffect.soft]) {
    testWidgets('under Reduce Transparency the $edge band covers the bar '
        'with the background whole over its hairline', (tester) async {
      final reduced = await _scrolled(
        tester,
        const LiquidGlassRenderer(),
        edge: edge,
        reduceTransparency: true,
      );
      expect(_pixel(reduced, 40, 30), [255, 255, 255]);
      expect(_pixel(reduced, 98, 30), [255, 255, 255]);
      // The hairline: one device pixel of the three in this row.
      expect(_pixel(reduced, 40, 59), [249, 249, 249]);
      expect(_pixel(reduced, 40, 60), [255, 0, 0]);
      expect(_pixel(reduced, 40, 61), [255, 0, 0]);
      expect(_pixel(reduced, 40, 90), [255, 0, 0]);
    });
  }
}
