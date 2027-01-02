// What a selection draws with no color of the app's own: the quiet row of a
// tab sidebar and the lens of a raw selector, in the colors UIKit gives them
// in each appearance. Reads pixels, so run it with
// `flutter test --enable-impeller --enable-flutter-gpu`.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _root = Key('root');
const _renderers = <(String, GlassRenderer)>[
  ('flat', FlatGlassRenderer()),
  ('fake', FakeGlassRenderer()),
  ('liquid', LiquidGlassRenderer()),
];

Future<void> _pump(
  WidgetTester tester, {
  required GlassRenderer renderer,
  required GlassTraitsOverrideData traits,
  required Color ground,
  required Widget child,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: GlassTestApp(
        key: UniqueKey(),
        renderer: renderer,
        traits: traits,
        home: ColoredBox(
          color: ground,
          child: Center(child: child),
        ),
      ),
    ),
  );
  await loadGlass(tester);
  await tester.settleMotion();
  await pacedFrame(tester, glassPumpStep);
}

Future<Color> _at(WidgetTester tester, Offset at) async {
  final (:r, :g, :b, a: _) = await boundaryPixelAt(
    tester,
    find.byKey(_root),
    at,
  );
  return Color.fromARGB(255, r, g, b);
}

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

const _home = Key('home');
const _library = Key('library');

Widget _sidebar({GlassTabSidebarStyle? style}) => SizedBox(
  width: 320,
  height: 400,
  child: GlassTabSidebar(
    quietSelection: true,
    style: style,
    destinations: const [
      GlassTabDestination(
        icon: SizedBox.square(dimension: 24),
        label: Text('Home', key: _home),
      ),
      GlassTabDestination(
        icon: SizedBox.square(dimension: 24),
        label: Text('Library', key: _library),
      ),
    ],
    selectedIndex: 1,
    onDestinationSelected: (_) {},
  ),
);

// The pill of the selected row and the panel beside it, past the titles' end.
Future<({Color pill, Color panel})> _rows(WidgetTester tester) async {
  final on = tester.getRect(find.byKey(_library));
  final off = tester.getRect(find.byKey(_home));
  return (
    pill: await _at(tester, Offset(on.left + 120, on.center.dy)),
    panel: await _at(tester, Offset(off.left + 120, off.center.dy)),
  );
}

Widget _selector(Widget Function(GlassSelectorDetails details) lens) =>
    SizedBox(
      width: 300,
      height: 44,
      child: RawGlassSelector(
        itemCount: 3,
        selectedIndex: 1,
        onChanged: (_) {},
        itemBuilder: (context, item) => const SizedBox.expand(),
        builder: (context, details) => details.items(lens: lens(details)),
      ),
    );

void main() {
  for (final (name, traits, panel, pill) in const [
    (
      'light',
      GlassTraitsOverrideData(brightness: Brightness.light),
      Color(0xFFF2F2F7),
      Color(0xFFE8E8ED),
    ),
    (
      'dark',
      GlassTraitsOverrideData(brightness: Brightness.dark),
      Color(0xFF1C1C1E),
      Color(0xFF2C2C30),
    ),
    (
      'light at Increase Contrast',
      GlassTraitsOverrideData(brightness: Brightness.light, highContrast: true),
      Color(0xFFEBEBF0),
      Color(0xFFD8D8DE),
    ),
  ]) {
    testWidgets("in $name the quiet row of a sidebar is the gray of UIKit's "
        'selected sidebar row', (tester) async {
      await _pump(
        tester,
        renderer: const FlatGlassRenderer(),
        traits: traits,
        ground: panel,
        child: _sidebar(style: GlassTabSidebarStyle(backgroundColor: panel)),
      );
      final drawn = await _rows(tester);
      expect(drawn.panel, isSameColorAs(panel, threshold: 1.5 / 255));
      expect(drawn.pill, isSameColorAs(pill, threshold: 1.5 / 255));
    }, skip: skipWithoutCopies);
  }

  for (final (name, renderer) in _renderers) {
    testWidgets('$name glass: in the dark the quiet row stands out from the '
        'glass of the sidebar', (tester) async {
      for (final ground in const [Color(0xFF000000), Color(0xFF1C1C1E)]) {
        await _pump(
          tester,
          renderer: renderer,
          traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
          ground: ground,
          child: _sidebar(),
        );
        final (:pill, :panel) = await _rows(tester);
        expect(_contrast(pill, panel), greaterThan(1.15), reason: '$ground');
      }
    }, skip: skipWithoutCopies);

    testWidgets('$name glass: a selector lens with no color is the one of a '
        'segmented control', (tester) async {
      for (final (brightness, highContrast, ground) in const [
        (Brightness.light, false, Color(0xFFF2F2F7)),
        (Brightness.dark, false, Color(0xFF000000)),
        (Brightness.dark, true, Color(0xFF1C1C1E)),
      ]) {
        Future<Color> drawn(
          Widget Function(GlassSelectorDetails details) lens,
        ) async {
          await _pump(
            tester,
            renderer: renderer,
            traits: GlassTraitsOverrideData(
              brightness: brightness,
              highContrast: highContrast,
            ),
            ground: ground,
            child: _selector(lens),
          );
          return await _at(
            tester,
            tester.getCenter(find.byType(RawGlassSelector)),
          );
        }

        final stock = await drawn(
          (details) => GlassSelectorLens(
            details: details,
            color: GlassSegmentedControl.defaultThumbColor,
          ),
        );
        final bare = await drawn(
          (details) => GlassSelectorLens(details: details),
        );
        expect(bare, stock, reason: '$brightness, contrast: $highContrast');
        expect(bare, isNot(isSameColorAs(ground)));
      }
    }, skip: skipWithoutCopies);
  }
}
