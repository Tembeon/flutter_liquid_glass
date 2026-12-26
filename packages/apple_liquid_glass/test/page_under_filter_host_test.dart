// A page whose content lies in a filter that changes nothing, as an app has it
// before the filter fades in, moves with the glass on it: each frame shows what
// it does with no filter. Run with `flutter test --enable-impeller
// --enable-flutter-gpu`: without Impeller there is no glass to misplace.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import 'support/capturing_view.dart';

const _window = Size(300, 600);
const _button = Key('button');

final _filters = <String, Widget Function(Widget child)>{
  'a tint of no color': (child) => ColorFiltered(
    colorFilter: const ColorFilter.mode(
      Color(0x00FFFFFF),
      BlendMode.srcATop,
    ),
    child: child,
  ),
  'a blur of nothing': (child) =>
      ImageFiltered(imageFilter: ui.ImageFilter.blur(), child: child),
};

Widget _page(Widget Function(Widget child) filtered) => ColoredBox(
  color: const Color(0xFFFFFFFF),
  child: filtered(
    Align(
      alignment: const Alignment(-0.6, -0.5),
      child: GlassButton.prominent(
        key: _button,
        onPressed: () {},
        child: const SizedBox(width: 100, height: 20),
      ),
    ),
  ),
);

/// The page on its way in, out of a card or from the side, then held by a
/// finger part of the way back, with where its button lies in each frame.
Future<List<(RgbaPixels, Rect)>> _frames(
  WidgetTester tester,
  Widget Function(Widget child) filtered, {
  required bool zooms,
}) async {
  final view = CapturingView(tester, logicalSize: _window, pixelRatio: 1);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  await tester.pumpWidget(
    View(
      view: view,
      child: WidgetsApp(
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassScope(
          renderer: const LiquidGlassRenderer(),
          child: child!,
        ),
        home: ColoredBox(
          color: const Color(0xFFE8C080),
          child: Align(
            alignment: const Alignment(0, 0.6),
            child: GlassZoomSource(
              source: source,
              child: const SizedBox(
                width: 260,
                height: 160,
                child: ColoredBox(color: Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ),
      ),
    ),
    wrapWithView: false,
  );
  await loadGlass(tester);
  final frames = <(RgbaPixels, Rect)>[];
  Future<void> shoot() async => frames.add((
    await view.pixels(),
    tester.getRect(find.byKey(_button)),
  ));

  navigator.currentState!
      .push(
        GlassPageRoute<void>(
          source: zooms ? source : null,
          builder: (_) => _page(filtered),
        ),
      )
      .ignore();
  await pacedFrame(tester);
  for (var i = 1; i <= 9; i++) {
    await pacedFrame(tester, const Duration(milliseconds: 35));
    if (i >= 7) await shoot();
  }
  await tester.pumpAndSettle();
  final finger = await tester.startGesture(
    zooms ? const Offset(150, 400) : const Offset(4, 400),
  );
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(zooms ? const Offset(0, 14) : const Offset(14, 0));
    await pacedFrame(tester, const Duration(milliseconds: 16));
  }
  await shoot();
  await finger.cancel();
  await tester.pumpAndSettle();
  await view.empty();
  return frames;
}

int _largestDifference(RgbaPixels a, RgbaPixels b) {
  var largest = 0;
  for (var i = 0; i < a.bytes.length; i++) {
    largest = math.max(largest, (a.bytes[i] - b.bytes[i]).abs());
  }
  return largest;
}

void main() {
  for (final copies in [false, true]) {
    for (final zooms in [true, false]) {
      testWidgets('a page in a filter that changes nothing '
          '${zooms ? 'zooms out of a card' : 'slides in'} and follows a finger '
          'with its glass (copies=$copies)', (tester) async {
        debugLiquidGlassReadsCopies = copies;
        final plain = await _frames(tester, (child) => child, zooms: zooms);
        for (final (pixels, button) in plain) {
          final (:r, g: _, :b, a: _) = pixels.at(
            button.centerLeft + const Offset(6, 0),
          );
          expect(b - r, greaterThan(200), reason: 'The capsule is blue.');
        }
        for (final MapEntry(key: name, value: filtered) in _filters.entries) {
          final frames = await _frames(tester, filtered, zooms: zooms);
          expect(
            [
              for (final (i, (pixels, _)) in frames.indexed)
                _largestDifference(pixels, plain[i].$1),
            ],
            everyElement(0),
            reason: 'The page in $name is the page with none.',
          );
        }
      }, skip: skipWithoutCopies);
    }
  }
}
