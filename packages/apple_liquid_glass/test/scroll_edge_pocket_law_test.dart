// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the band
// blurs from its copy's levels through a runtime effect, which only Impeller
// draws.
//
// UIKit's pocket law with its fill left out (the fill is not drawn yet): at
// each row the band blurs by the spread of its radius times its mask, then
// washes toward the background. A step under the band spreads by that
// sigma; stripes of 4, 6, 8 and 12 points under it fade as the mask falls.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/scroll_edge.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

const _key = ValueKey('page');
const _dpr = 3.0;
const _width = 440.0;
const _periods = [4.0, 6.0, 8.0, 12.0];
const _groupWidth = 72.0;
const _groupLeft = 12.0;
const _stripesWidth = 48.0;
const _stepLeft = 310.0;
const _step = 370.0;
const _stepRight = 430.0;
const _light = Color(0xFFB3B3B3);
const _dark = Color(0xFF4D4D4D);

class const _Content({required final bool flipped}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = flipped ? _dark : _light;
    final dark = Paint()..color = flipped ? _light : _dark;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF808080),
    );
    for (final (i, period) in _periods.indexed) {
      final left = _groupLeft + _groupWidth * i;
      for (var x = 0.0; x < _stripesWidth; x += period) {
        canvas
          ..drawRect(Rect.fromLTWH(left + x, 0, period / 2, size.height), light)
          ..drawRect(
            Rect.fromLTWH(left + x + period / 2, 0, period / 2, size.height),
            dark,
          );
      }
    }
    canvas
      ..drawRect(Rect.fromLTRB(_stepLeft, 0, _step, size.height), dark)
      ..drawRect(Rect.fromLTRB(_step, 0, _stepRight, size.height), light);
  }

  @override
  bool shouldRepaint(_Content old) => old.flipped != flipped;
}

Widget _page(
  ScrollController controller, {
  required bool hard,
  required bool flipped,
}) => MediaQuery(
  data: const MediaQueryData(
    size: Size(_width, 600),
    devicePixelRatio: _dpr,
    padding: EdgeInsets.only(top: 62),
    viewPadding: EdgeInsets.only(top: 62),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const LiquidGlassRenderer(),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: _width,
          height: 600,
          child: RepaintBoundary(
            key: _key,
            child: GlassPageScaffold(
              backgroundColor: const Color(0xFFFFFFFF),
              navigationBar: const PreferredSize(
                preferredSize: Size.fromHeight(54),
                child: SizedBox(height: 54),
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
                    SizedBox(
                      height: 2000,
                      child: CustomPaint(
                        painter: _Content(flipped: flipped),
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

Future<Float64List> _gray(
  WidgetTester tester, {
  required bool hard,
  required bool flipped,
}) async {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_page(controller, hard: hard, flipped: flipped));
  await tester.pump();
  controller.jumpTo(400);
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  final image = (await tester.runAsync(
    () => boundary.toImage(pixelRatio: _dpr),
  ))!;
  final bytes = (await tester.runAsync(image.toByteData))!.buffer.asUint8List();
  final out = Float64List(image.width * image.height);
  for (var i = 0; i < out.length; i++) {
    out[i] = (bytes[i * 4] + bytes[i * 4 + 1] + bytes[i * 4 + 2]) / 3;
  }
  image.dispose();
  return out;
}

// The content drawn both ways round, halved: what the band keeps of it, its
// wash and brightening left out.
final class _Pair(final Float64List a, final Float64List b) {
  static const width = 1320;

  double at(int x, int y) => (a[y * width + x] - b[y * width + x]) / 2;

  // The stripes' contrast over the point rows from [from] to [to], per
  // period, against their own far under the band.
  List<double> stripes(double from, double to) {
    double amplitude(int i, int fromRow, int toRow) {
      var sum = 0.0;
      var count = 0;
      final left = ((_groupLeft + _groupWidth * i) * _dpr).round();
      final right = ((_groupLeft + _groupWidth * i + _stripesWidth) * _dpr)
          .round();
      for (var y = fromRow; y < toRow; y++) {
        for (var x = left; x < right; x++) {
          final d = at(x, y);
          sum += d * d;
          count++;
        }
      }
      return math.sqrt(sum / count);
    }

    return [
      for (var i = 0; i < _periods.length; i++)
        amplitude(i, (from * _dpr).round(), (to * _dpr).round()) /
            amplitude(i, (400 * _dpr).round(), (500 * _dpr).round()),
    ];
  }

  // How far, in points, the step spreads over the point rows from [from] to
  // [to]: the root of the second moment of its slope, [reach] points either
  // side of it.
  double spread(double from, double to, double reach) {
    final left = ((_step - reach) * _dpr).round();
    final right = ((_step + reach) * _dpr).round();
    final rows = [for (var y = (from * _dpr).round(); y < to * _dpr; y++) y];
    double column(int x) =>
        rows.fold<double>(0, (sum, y) => sum + at(x, y)) / rows.length;
    var mass = 0.0;
    var first = 0.0;
    var second = 0.0;
    for (var x = left; x < right; x++) {
      final slope = column(x + 1) - column(x);
      final middle = x + 1.0;
      mass += slope;
      first += slope * middle;
      second += slope * middle * middle;
    }
    final mean = first / mass;
    return math.sqrt(second / mass - mean * mean) / _dpr;
  }
}

Future<_Pair> _drawn(WidgetTester tester, {required bool hard}) async {
  tester.view.physicalSize = const Size(_width * _dpr, 600 * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
  final a = await _gray(tester, hard: hard, flipped: false);
  final b = await _gray(tester, hard: hard, flipped: true);
  return _Pair(a, b);
}

// NEAR: the levels' variances are a model of what their reads blur by; the
// step spreads by 3.72 where 3.84 is asked, 2.92 for 2.87 and 0.99 at the
// keyline for 1.04.
void _expectSpread(_Pair pair, double from, double to, double sigma) {
  expect(
    pair.spread(from, to, 6 * sigma),
    moreOrLessEquals(sigma, epsilon: 0.06 * sigma),
    reason: 'rows $from to $to',
  );
}

void _expectRising(List<List<double>> profile) {
  for (var i = 1; i < profile.length; i++) {
    for (var p = 0; p < _periods.length; p++) {
      expect(
        profile[i][p],
        greaterThanOrEqualTo(profile[i - 1][p] - 0.005),
        reason: 'row $i, ${_periods[p].toStringAsFixed(0)} pt stripes',
      );
    }
  }
}

// What 12 pt stripes keep of their contrast under UIKit's blur with no fill,
// washed by half (iOS 27.2 simulator): 0.086 under the hard band's radius 2,
// 0.159 under the soft band's 1.5.
//
// NEAR: the renderer reads the coarser of the two levels it mixes
// bilinearly, where UIKit reads it as a B-spline, and fine texture keeps
// more of its contrast: 0.120 and 0.185.
void _expectTexture(List<double> flat, double uikit) {
  expect(flat.last, inInclusiveRange(uikit - 0.01, uikit + 0.04));
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    final copies = debugLiquidGlassReadsCopies;
    debugLiquidGlassReadsCopies = true;
    addTearDown(() => debugLiquidGlassReadsCopies = copies);
  });

  testWidgets('the hard band blurs by its radius down to where its mask '
      'falls, by a quarter of it at its keyline', (tester) async {
    final pair = await _drawn(tester, hard: true);
    final radius = ScrollEdgeTuning.hardBlurOf(54);
    _expectSpread(pair, 3, 58, ScrollEdgeTuning.blurSigmaOf(radius));
    _expectSpread(
      pair,
      112,
      115,
      ScrollEdgeTuning.blurSigmaOf(radius * ScrollEdgeTuning.hardFloor),
    );
    _expectTexture(pair.stripes(3, 58), 0.086);
    _expectRising([
      for (final row in <double>[58, 75, 85, 95, 105, 112])
        pair.stripes(row, row + 1),
    ]);
  }, skip: !ui.ImageFilter.isShaderFilterSupported);

  testWidgets('the soft band blurs by its radius where its mask is whole and '
      'gives way to the content as its mask falls', (tester) async {
    final pair = await _drawn(tester, hard: false);
    _expectSpread(
      pair,
      3,
      53,
      ScrollEdgeTuning.blurSigmaOf(ScrollEdgeTuning.softBlur),
    );
    _expectTexture(pair.stripes(3, 53), 0.159);
    final ramp = [
      for (final row in <double>[53, 65, 85, 105, 125, 145, 154])
        pair.stripes(row, row + 1),
    ];
    _expectRising(ramp);
    for (final kept in ramp.last) {
      expect(kept, closeTo(1, 0.005), reason: 'past the band');
    }
  }, skip: !ui.ImageFilter.isShaderFilterSupported);
}
