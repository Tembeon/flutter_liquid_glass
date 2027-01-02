// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the page
// reads copies, which only Impeller draws.
//
// A page of more glass than one draw of an atlas evaluates: the keys of a
// calculator or an emoji board, each a glass of its own.
@Tags(['composer'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';

import 'shared.dart';

const _dpr = 2.625;
const _view = Size(412, 300);
const _key = ValueKey('page');
const _columns = 8;
const _keys = 40;

Color? _tintOf(int key, int tints) => tints == 1
    ? null
    : HSVColor.fromAHSV(0.4, 360 / tints * (key % tints), 0.8, 0.9).toColor();

Widget _page(ValueNotifier<double> scrolled, {required int tints}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _key,
        child: Stack(
          children: [
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: scrolled,
                builder: (context, by, page) => Transform.translate(
                  offset: Offset(0, -by),
                  child: page,
                ),
                child: RepaintBoundary(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: 800,
                    child: Column(
                      children: [
                        for (var i = 0; i < 20; i++)
                          ColoredBox(
                            color: HSVColor.fromAHSV(
                              1,
                              i * 37 % 360,
                              0.6,
                              0.9,
                            ).toColor(),
                            child: const SizedBox(width: 412, height: 40),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            for (var i = 0; i < _keys; i++)
              Positioned(
                left: 20 + i % _columns * 46,
                top: 30 + i ~/ _columns * 46,
                child: LiquidGlassLayer(
                  child: LiquidGlass(
                    tint: _tintOf(i, tints),
                    shape: const LiquidRoundedSuperellipse(radius: 19),
                    child: const SizedBox.square(dimension: 38),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

void main() {
  late LiquidGlassFrameReport report;
  void hear(LiquidGlassFrameReport heard) => report = heard;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    LiquidGlassFrameReports.addListener(hear);
  });
  tearDown(() {
    LiquidGlassFrameReports.removeListener(hear);
    debugGlassPolicy = const PlanPolicy();
  });

  Future<Uint8List> scrolled(
    WidgetTester tester, {
    int tints = 1,
    PlanPolicy policy = const PlanPolicy(),
  }) async {
    debugGlassPolicy = policy;
    useView(tester, _view * _dpr, pixelRatio: _dpr);
    final by = ValueNotifier<double>(0);
    addTearDown(by.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_page(by, tints: tints));
    for (var i = 1; i < 4; i++) {
      by.value = i * 7.3;
      await tester.pump(const Duration(milliseconds: 16));
    }
    return await boundaryPixels(tester, find.byKey(_key), pixelRatio: _dpr);
  }

  for (final (tints, reads) in [(1, 1), (20, 2)]) {
    testWidgets('$_keys keys in $tints tints over a page that scrolls take '
        '$reads reads, and show what each would of its own', (tester) async {
      final shared = await scrolled(tester, tints: tints);
      expect(report.reads, hasLength(reads), reason: report.notes.join('\n'));

      final apart = await scrolled(
        tester,
        tints: tints,
        policy: const PlanPolicy(maxShapes: 0),
      );
      expect(report.reads, hasLength(_keys));
      final inDraws = await scrolled(
        tester,
        tints: tints,
        policy: const PlanPolicy(maxShapes: geometryMaxShapesPerDraw),
      );
      expect(report.reads, hasLength(3));
      expect(
        largestDifference(shared, apart),
        lessThanOrEqualTo(largestDifference(inDraws, apart)),
      );
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
