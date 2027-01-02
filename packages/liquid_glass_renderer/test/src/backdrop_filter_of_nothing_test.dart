// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// frosts are drawn as on a device. Without them the tests are skipped.
//
// What reads its backdrop inside a backdrop filter that changes nothing, as an
// app's blur does before it begins, shows what it shows with no filter.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(300, 200);

class const _Rows() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(3);
    for (var y = 0.0; y < size.height; y += 11) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 11),
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => false;
}

Widget _glass({bool fake = false}) => RawGlassLayer(
  fake: fake,
  settings: const GlassOptics.ios27Regular().copyWith(blur: 3),
  child: const RawGlass(
    shape: LiquidRoundedSuperellipse(radius: 20),
    child: SizedBox.expand(),
  ),
);

final _readers = <String, Widget>{
  'glass': _glass(),
  'fake glass': _glass(fake: true),
  'a frost': const LiquidGlassBackdropFilter(
    effect: LiquidGlassFilterEffect.frost(sigma: 4),
    child: SizedBox.expand(),
  ),
};

Widget _backdrop(ui.ImageFilter filter, Widget child) =>
    BackdropFilter(filter: filter, child: child);

Widget _ownBackdrop(ui.ImageFilter filter, Widget child) =>
    LiquidGlassBackdropFilter(
      effect: LiquidGlassFilterEffect.image(filter, reach: 0),
      child: child,
    );

final _nothing = ui.ImageFilter.blur();

final _around = <String, Widget Function(Widget child)>{
  for (final MapEntry(key: name, value: filter) in droppedFilters.entries) ...{
    'a backdrop filter with $name': (child) => _backdrop(filter, child),
    "the package's with $name": (child) => _ownBackdrop(filter, child),
  },
  'two backdrop filters of nothing': (child) =>
      _backdrop(_nothing, _backdrop(_nothing, child)),
  "the package's in an app's": (child) =>
      _backdrop(_nothing, _ownBackdrop(_nothing, child)),
  "an app's in the package's": (child) =>
      _ownBackdrop(_nothing, _backdrop(_nothing, child)),
};

CapturingView _viewOf(WidgetTester tester) =>
    CapturingView(tester, physicalSize: _view, devicePixelRatio: 1);

Future<Uint8List> _drawn(
  WidgetTester tester,
  CapturingView view,
  Widget child, {
  double box = 0,
}) async {
  await tester.pumpWidget(
    View(
      view: view,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _Rows())),
            Positioned(
              left: 0,
              top: 0,
              width: box,
              height: 4,
              child: const ColoredBox(color: Color(0xFF00FF00)),
            ),
            Positioned(
              left: 40,
              top: 60,
              right: 20,
              bottom: 20,
              child: ClipRect(child: child),
            ),
          ],
        ),
      ),
    ),
    wrapWithView: false,
  );
  return await view.bytes(tester);
}

// Over its page, and a box of its own under it.
Widget _content(Widget? reader) => Stack(
  children: [
    const Positioned(
      left: 20,
      top: 10,
      width: 50,
      height: 30,
      child: ColoredBox(color: Color(0xFFFFFFFF)),
    ),
    if (reader != null)
      Positioned(left: 30, top: 20, width: 120, height: 60, child: reader),
  ],
);

void main() {
  for (final copies in [false, true]) {
    for (final MapEntry(key: name, value: reader) in _readers.entries) {
      testWidgets('$name in a backdrop filter of nothing shows what it does '
          'with none (copies=$copies)', (tester) async {
        debugLiquidGlassReadsCopies = copies;
        final view = _viewOf(tester);
        final empty = await _drawn(tester, view, _content(null));
        final plain = await _drawn(tester, view, _content(reader));
        expect(
          largestDifference(plain, empty),
          greaterThan(20),
          reason: 'It draws.',
        );
        for (final MapEntry(key: name, value: around) in _around.entries) {
          final it = await _drawn(tester, view, around(_content(reader)));
          expect(
            largestDifference(plain, it),
            0,
            reason: 'in $name',
          );
        }
      }, skip: skipProperGlassTests);
    }
  }

  for (final copies in [false, true]) {
    testWidgets('glass that stands still in a backdrop filter shows what lies '
        'under it before a blur and after it, and as the filter is painted '
        'again (copies=$copies)', (tester) async {
      debugLiquidGlassReadsCopies = copies;
      final view = _viewOf(tester);
      final glass = RepaintBoundary(child: _content(_readers['glass']));
      const boxes = [0.0, 5.0, 9.0];
      final plain = [
        for (final box in boxes) await _drawn(tester, view, glass, box: box),
      ];
      final blur = ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4);
      for (final when in ['before', 'after']) {
        for (final (i, box) in boxes.indexed) {
          final idle = _backdrop(_nothing, glass);
          expect(
            largestDifference(
              plain[i],
              await _drawn(tester, view, idle, box: box),
            ),
            0,
            reason: '$when the blur, with a box of $box beside it',
          );
        }
        await _drawn(tester, view, _backdrop(blur, glass));
      }
    }, skip: skipProperGlassTests);
  }

  testWidgets('a backdrop filter of nothing that composites otherwise keeps '
      'its pass', (tester) async {
    debugLiquidGlassReadsCopies = false;
    final view = _viewOf(tester);
    Future<Uint8List> multiplied(ui.ImageFilter filter, {bool holds = true}) =>
        _drawn(
          tester,
          view,
          BackdropFilter(
            filter: filter,
            blendMode: BlendMode.multiply,
            child: holds ? _content(_readers['glass']) : null,
          ),
        );
    final page = await _drawn(tester, view, _content(null));
    final it = await multiplied(_nothing);
    int at(Uint8List bytes, int x, int y) =>
        bytes[(y * _view.width.toInt() + x) * 4];
    expect(at(it, 62, 72), at(page, 200, 72), reason: 'white over the page');
  }, skip: skipProperGlassTests);

  test('a blur that changes in every frame is not drawn to know that it is '
      'one', () {
    LiquidGlassBackdropFilterLayer frost(double sigma) =>
        LiquidGlassBackdropFilterLayer(
          effect: LiquidGlassFilterEffect.frost(sigma: sigma),
          clip: Offset.zero & _view,
        );
    expect(frost(1).leavesBackdrop, isFalse);
    var drawn = 0;
    ui.Picture.onCreate = (_) => drawn++;
    addTearDown(() => ui.Picture.onCreate = null);
    for (var sigma = 1.5; sigma < 20; sigma += 1.5) {
      expect(frost(sigma).leavesBackdrop, isFalse, reason: 'a blur by $sigma');
      expect(blurOpensPass(sigma), isTrue, reason: 'a blur by $sigma');
    }
    expect(drawn, 0);
    expect(frost(1e-5).leavesBackdrop, isTrue);
    expect(blurOpensPass(1e-5), isFalse);
  }, skip: skipProperGlassTests);
}
