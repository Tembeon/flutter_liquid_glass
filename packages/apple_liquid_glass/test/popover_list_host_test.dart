// Run with `flutter test --enable-impeller --enable-flutter-gpu`: liquid glass
// reads the page only on Impeller.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import 'support/capturing_view.dart';

const _size = Size(700, 560);
const _purple = Color(0xFF8060A0);
const _green = Color(0xFF609070);

Future<RgbaPixels> _shown(
  WidgetTester tester, {
  required GlassRenderer renderer,
  required Brightness brightness,
}) async {
  final view = CapturingView(tester, logicalSize: _size, pixelRatio: 1);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    View(
      view: view,
      child: WidgetsApp(
        navigatorKey: navigator,
        color: _purple,
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassScope(
          renderer: renderer,
          traits: GlassTraitsOverrideData(brightness: brightness),
          child: child!,
        ),
        home: const Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: ColoredBox(color: _purple)),
            Expanded(child: ColoredBox(color: _green)),
          ],
        ),
      ),
    ),
    wrapWithView: false,
  );
  await loadGlass(tester);
  showGlassPopover<void>(
    context: navigator.currentContext!,
    adaptation: GlassPopoverAdaptation.none,
    anchor: const GlassAnchor.rect(Rect.fromLTWH(330, 480, 40, 40)),
    builder: (context) => SizedBox(
      width: 320,
      height: 400,
      child: ListView(
        children: const [
          GlassListSection(
            header: Text('Trip'),
            children: [
              SizedBox(height: 200),
              GlassListRow(title: Text('Ferry')),
            ],
          ),
        ],
      ),
    ),
  ).ignore();
  await pacedFrame(tester);
  for (var i = 0; i < 6; i++) {
    await pacedFrame(tester, const Duration(milliseconds: 500));
  }
  final pixels = await view.pixels();
  await view.empty();
  return pixels;
}

void main() {
  setUpAll(precacheGlass);
  setUp(() => debugLiquidGlassReadsCopies = true);

  // Measured on the iOS 27.3 simulator: an inset grouped table in a popover has
  // no ground, and its cards are the popover's glass about 14 levels of 255
  // darker in light and 15 to 17 lighter in dark.
  for (final (name, renderer, reads) in [
    ('liquid', const LiquidGlassRenderer(), true),
    ('fake', const FakeGlassRenderer(), true),
    ('flat', const FlatGlassRenderer(), false),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('the cards of a list in a popover of $name glass are its '
          'glass shifted, ${brightness.name}', (tester) async {
        final pixels = await _shown(
          tester,
          renderer: renderer,
          brightness: brightness,
        );
        // The card starts 16 points in from the popover, at 190.
        for (final (glass, card) in [(200, 214), (500, 486)]) {
          final ground = pixels.at(Offset(glass + 0.5, 250.5));
          final fill = pixels.at(Offset(card + 0.5, 250.5));
          for (final (under, over) in [
            (ground.r, fill.r),
            (ground.g, fill.g),
            (ground.b, fill.b),
          ]) {
            final shift = over - under;
            expect(
              brightness == Brightness.light ? -shift : shift,
              reads ? closeTo(15, 3) : inInclusiveRange(8, 18),
              reason: 'the card $fill over $ground',
            );
          }
        }
        final (left, right) = (
          pixels.at(const Offset(220.5, 250.5)),
          pixels.at(const Offset(480.5, 250.5)),
        );
        expect(left.r, greaterThan(right.r));
        expect(left.g, lessThan(right.g));
      }, skip: reads && skipWithoutCopies);
    }
  }
}
