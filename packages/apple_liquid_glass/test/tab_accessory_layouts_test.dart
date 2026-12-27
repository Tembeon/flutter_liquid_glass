// What a tab scaffold's bottom accessory has in every place a layout puts it:
// over the tab bar, beside iPhone Duo's column of bars and beside a sidebar.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

const _red = Color(0xFFD70015);

const _noColumn = GlassBarColumn(
  side: GlassBarColumnSide.right,
  reservedWidth: 0,
);

typedef _Place = ({
  String name,
  GlassTestWindow window,
  GlassBarColumn column,
});

final List<_Place> _places = [
  (
    name: 'over the tab bar',
    window: GlassTestWindows.iPhone,
    column: _noColumn,
  ),
  (
    name: "beside iPhone Duo's column",
    window: duoCover.window,
    column: duoCover.column,
  ),
  (
    name: 'beside a sidebar',
    window: GlassTestWindows.iPadFull,
    column: _noColumn,
  ),
];

void main() {
  for (final place in _places) {
    Widget app(Widget home) => GlassTestApp(
      home: GlassEnvironmentOverride(barColumn: place.column, child: home),
    );
    Widget scaffold(Widget accessory, {GlassTabBarStyle? style}) =>
        GlassTabScaffold(
          tabBarStyle: style,
          bottomAccessory: accessory,
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => const GlassPageScaffold(
                  child: SizedBox.expand(),
                ),
              ),
          ],
        );

    testWidgets("an accessory ${place.name} lies on glass of the bar's "
        'background', (tester) async {
      place.window.apply(tester);
      await tester.pumpWidget(
        app(
          scaffold(
            const Text('Now'),
            style: GlassTabBar.styleFrom(backgroundColor: _red),
          ),
        ),
      );
      await tester.settleMotion();
      final now = tester.getCenter(find.text('Now'));
      final glass = [
        for (final element in find.byType(GlassSurface).evaluate())
          if ((element.widget as GlassSurface, element.renderObject)
              case (final surface, final RenderBox box)
              when (surface.frame?.value.rect ?? Offset.zero & box.size)
                  .contains(box.globalToLocal(now)))
            surface.glass.tint,
      ];
      expect(glass, [_red]);
    });

    testWidgets('an accessory ${place.name} has text no larger than a bar '
        'holds', (tester) async {
      place.window.apply(tester);
      late double scaled;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(textScaler: const TextScaler.linear(3)),
          child: app(
            scaffold(
              Builder(
                builder: (context) {
                  scaled = MediaQuery.textScalerOf(context).scale(10);
                  return const Text('Now');
                },
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      expect(scaled, lessThan(15));
    });

    testWidgets('a toast at the bottom stands over an accessory '
        '${place.name}', (tester) async {
      place.window.apply(tester);
      late BuildContext page;
      await tester.pumpWidget(
        app(
          GlassToaster(
            alignment: Alignment.bottomCenter,
            child: Builder(
              builder: (context) {
                page = context;
                return scaffold(const Text('Now'));
              },
            ),
          ),
        ),
      );
      await tester.settleMotion();
      showGlassToast(
        context: page,
        duration: null,
        toast: const GlassToast(title: Text('Saved')),
      );
      await tester.settleMotion();
      expect(
        tester.getRect(find.byType(GlassToast)).bottom,
        lessThan(tester.getRect(find.text('Now')).top),
      );
    });
  }
}
