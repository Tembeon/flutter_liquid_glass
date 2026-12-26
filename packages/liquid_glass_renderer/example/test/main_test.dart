import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer_example/main.dart';

void main() {
  testWidgets('the short program drags a drop and scrolls the list under it', (
    tester,
  ) async {
    await tester.pumpWidget(const GlassExample());
    await tester.pump();
    expect(find.byType(LiquidGlassLayer), findsOneWidget);
    final drops = find.descendant(
      of: find.byType(LiquidGlassBlendGroup),
      matching: find.byType(LiquidGlass),
    );
    expect(drops, findsNWidgets(2));

    final still = tester.getCenter(drops.first);
    final dragged = tester.getCenter(drops.last);
    await tester.drag(drops.last, const Offset(-120, 0));
    await tester.pump();

    expect(tester.getCenter(drops.last).dx, lessThan(dragged.dx - 40));
    expect(tester.getCenter(drops.first), still);

    final row = tester.getCenter(find.text('Row 0'));
    await tester.drag(find.text('Row 0'), const Offset(0, -100));
    await tester.pump();
    expect(tester.getCenter(find.text('Row 0')).dy, lessThan(row.dy - 50));
    expect(find.byType(LiquidGlassLayer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the short program stands on a white page, not on the black of '
      'a bare window', (tester) async {
    await tester.pumpWidget(const GlassExample());
    final ground = find.ancestor(
      of: find.byType(ListView),
      matching: find.byType(ColoredBox),
    );
    expect(
      tester.widgetList<ColoredBox>(ground).map((box) => box.color),
      contains(const Color(0xFFFFFFFF)),
    );
    expect(
      tester.getRect(ground.first),
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio,
    );
  });

  testWidgets('the glass of the short program stays light under its black '
      'labels in the dark', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const GlassExample());
    expect(
      LiquidGlassTheme.of(tester.element(find.text('Glass'))).brightness,
      Brightness.light,
    );
  });
}
