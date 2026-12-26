import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _tint = Color(0x80FF0000);

Set<Color?> _panelTints(WidgetTester tester) => {
  for (final surface in tester.widgetList<GlassSurface>(
    find.byType(GlassSurface),
  ))
    if (surface.role == GlassRole.panel) surface.glass.tint,
};

Widget _app({GlassMenuStyle? theme, GlassMenuStyle? own}) => GlassTestApp(
  theme: GlassThemeData(styles: [?theme]),
  home: Align(
    alignment: const Alignment(0, -0.6),
    child: GlassMenuAnchor(
      style: own,
      menuChildren: [
        GlassMenuItem(title: 'Copy', onPressed: () {}),
        GlassSubmenu(
          title: 'Sort By',
          children: [GlassMenuItem(title: 'Name', onPressed: () {})],
        ),
      ],
      builder: (context, controller, child) =>
          GlassButton(onPressed: controller.open, child: const Text('More')),
    ),
  ),
);

void main() {
  testWidgets("a menu's glass and its submenu's take the style's background", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(own: const GlassMenuStyle(backgroundColor: _tint)),
    );
    await tester.tap(find.text('More'));
    await tester.settleMotion();
    expect(_panelTints(tester), {_tint});

    await tester.tap(find.text('Sort By'));
    await tester.settleMotion();
    expect(find.text('Name'), findsOneWidget);
    expect(_panelTints(tester), {_tint});
  });

  testWidgets('the theme gives every menu one, resolved where it opens', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        theme: const GlassMenuStyle(
          backgroundColor: GlassDynamicColor.withBrightness(
            color: _tint,
            darkColor: Color(0xFF000000),
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await tester.settleMotion();
    expect(_panelTints(tester), {_tint});
  });

  testWidgets('without one the glass is untinted, as on iOS', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app());
    await tester.tap(find.text('More'));
    await tester.settleMotion();
    expect(_panelTints(tester), {null});
  });
}
