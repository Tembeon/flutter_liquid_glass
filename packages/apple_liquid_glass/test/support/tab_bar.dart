import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The tab bar's own glass, in global coordinates: the first surface its
/// selector draws, at its frame's rect.
Rect tabBarBody(WidgetTester tester) {
  final body = find
      .descendant(
        of: find.byType(RawGlassSelector),
        matching: find.byType(GlassSurface),
      )
      .first;
  final rect =
      tester.widget<GlassSurface>(body).frame!.value.rect ??
      Offset.zero & tester.getSize(body);
  return rect.shift(tester.getTopLeft(body));
}

/// Drags the content up by [distance] from [from] in 20 frames, holds the
/// finger still for 200 ms so the lift flings nothing, lifts it and waits
/// for the motion to rest.
Future<void> dragContentUp(
  WidgetTester tester,
  double distance, {
  Offset from = const Offset(201, 400),
}) async {
  final gesture = await tester.startGesture(from);
  for (var i = 0; i < 20; i++) {
    await gesture.moveBy(Offset(0, -distance / 20));
    await tester.pump(glassPumpStep);
  }
  await tester.pump(const Duration(milliseconds: 200));
  await gesture.up();
  await tester.settleMotion();
}

/// The button of a tab scaffold that shows and hides its sidebar, one and the
/// same on the sidebar and alone, found by its glyph: its label is also the
/// dimming's.
Finder get scaffoldSidebarButton => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => '${widget.runtimeType}' == '_ToggleGlyph',
    description: "the glyph of the tab scaffold's sidebar button",
  ),
  matching: find.byType(GlassButton),
);
