@Tags(['macos_pixels'])
library;

import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _boundary = ValueKey('screen');
const _card = Key('card');
const _page = Key('page');

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

// The screen's pixels, read at a point in logical pixels.
Future<List<int> Function(Offset)> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 3)))!;
  final bytes = (await tester.runAsync(image.toByteData))!;
  final width = image.width;
  image.dispose();
  final pixels = Uint8List.view(bytes.buffer);
  return (Offset at) {
    final i = ((at.dy * 3).floor() * width + (at.dx * 3).floor()) * 4;
    return [pixels[i], pixels[i + 1], pixels[i + 2]];
  };
}

Widget _app(GlobalKey<NavigatorState> navigator, Widget home) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassScope(
    renderer: const LiquidGlassRenderer(),
    traits: const GlassTraitsOverrideData(brightness: Brightness.light),
    child: RepaintBoundary(key: _boundary, child: child),
  ),
  home: home,
);

void main() {
  setUp(MotionClock.debugReset);

  // Navigation passport, "Spec - push zoom" (device film 2026-10-03): the
  // dimming is black at 0.15, a 50 percent grey page below reads 128 -> 109,
  // unchanged while the page is dragged.
  testWidgets('a zoomed page held by a finger dims the grey page below from '
      '128 to 109', (tester) async {
    _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        navigator,
        ColoredBox(
          color: const Color(0xFF808080),
          child: Align(
            alignment: const Alignment(0, -0.3),
            child: GlassZoomSource(
              source: link,
              borderRadius: 16,
              child: const SizedBox(
                key: _card,
                width: 160,
                height: 100,
                child: ColoredBox(color: Color(0xFF3478F6)),
              ),
            ),
          ),
        ),
      ),
    );
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: link,
        builder: (context) => const ColoredBox(
          key: _page,
          color: Color(0xFFFFFFFF),
          child: Center(child: Text('Detail')),
        ),
      ),
    );
    await _frames(tester, 90);
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _frames(tester, 30);
    final page = tester.getRect(find.byKey(_page));
    expect(page.top, greaterThan(150), reason: 'the drag shrinks the page');
    final below = await _capture(tester);
    final away = Offset(page.center.dx, (40 + page.top - 70) / 2);
    expect(away.dy, greaterThan(40));
    expect(below(away), everyElement(inInclusiveRange(107, 111)));
    await gesture.up();
    await _frames(tester, 90);
  });

  // List API passport, "Index glyphs and scrubbing" (iOS 27.2 simulator): the
  // titles' ink is the tint, (0, 136, 255), with no background behind them.
  testWidgets('the section index draws its titles in the tint over no '
      'background', (tester) async {
    _phone(tester);
    final letters = [
      for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++)
        String.fromCharCode(c),
    ];
    await tester.pumpWidget(
      _app(
        GlobalKey<NavigatorState>(),
        ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: GlassSectionIndex(
            titles: letters,
            child: ListView(
              children: [
                for (var i = 0; i < 80; i++)
                  SizedBox(height: 44, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await _frames(tester, 10);
    final screen = await _capture(tester);
    const pitch = 13.79;
    final strip = tester.getRect(find.byType(InputRegion).last);
    expect(strip.left, moreOrLessEquals(387, epsilon: 0.01));
    final first = strip.center.dy - 12.5 * pitch;
    for (var k = 0; k < 25; k++) {
      expect(
        screen(Offset(394.5, first + (k + 0.5) * pitch)),
        [255, 255, 255],
        reason: 'no background between titles $k and ${k + 1}',
      );
    }
    var inkiest = const [255, 255, 255];
    for (var y = first - 6; y < first + 6; y += 1 / 3) {
      for (var x = 388.0; x < 401; x += 1 / 3) {
        final pixel = screen(Offset(x, y));
        if (pixel[0] < inkiest[0]) inkiest = pixel;
      }
    }
    expect(inkiest[0], lessThanOrEqualTo(12));
    expect(inkiest[1], inInclusiveRange(124, 148));
    expect(inkiest[2], greaterThanOrEqualTo(245));
  });
}
