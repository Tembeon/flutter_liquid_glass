// A press that still leans, as the finger that let go of it left it, draws its
// body in the box the surface has now.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Touches [target] with a finger that slides 12 points on it, as a finger
/// does, and lifts it.
Future<void> _press(WidgetTester tester, Finder target) async {
  final finger = await tester.startGesture(tester.getCenter(target));
  for (var i = 0; i < 6; i++) {
    await finger.moveBy(const Offset(2, 0));
    await tester.pump(glassPumpStep);
  }
  await finger.up();
}

/// The glass that follows a press in [within], and the box it stands in.
({double body, double box}) _widths(WidgetTester tester, Finder within) {
  final surface = find
      .descendant(of: within, matching: find.byType(GlassSurface))
      .first;
  final box = tester.getSize(surface).width;
  final frame = tester.widget<GlassSurface>(surface).frame;
  return (body: frame?.value.rect?.width ?? box, box: box);
}

void main() {
  for (final (name, control)
      in <(String, Widget Function(VoidCallback, Widget))>[
        (
          'a button',
          (onTap, label) => GlassButton(onPressed: onTap, child: label),
        ),
        (
          'interactive glass',
          (onTap, label) => GlassSurface.interactive(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: label,
            ),
          ),
        ),
      ]) {
    testWidgets('$name whose size changes with its tap is as large as its box '
        'from that frame on', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var tapped = false;
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) => control(
                () => setState(() => tapped = true),
                SizedBox(width: tapped ? 180 : 60, height: 40),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final glass = find.byType(Center).first;
      final rest = _widths(tester, glass).box;
      final target = find
          .descendant(of: glass, matching: find.byType(GlassSurface))
          .first;
      await _press(tester, target);
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(glassPumpStep);
        final (:body, :box) = _widths(tester, glass);
        expect(tapped, isTrue);
        expect((box - rest).abs(), moreOrLessEquals(120));
        expect(body, moreOrLessEquals(box), reason: 'frame $frame');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.settleMotion();
    });
  }

  testWidgets("the search tab's circle grows into the field under a finger "
      'that slid on it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          search: GlassTabBarSearch(controller: search),
          searchBuilder: (_) => const SizedBox(),
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => const SizedBox(),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final circle = find.byWidgetPredicate(
      (widget) => '${widget.runtimeType}' == '_SearchCircle',
    );
    await _press(tester, circle);
    var widest = 0.0;
    for (var frame = 0; frame < 24; frame++) {
      await tester.pump(glassPumpStep);
      final details = find
          .descendant(of: circle, matching: find.byType(GlassIsland))
          .first;
      final island = tester.widget<GlassIsland>(details);
      final box = tester.getSize(details).width;
      expect(
        island.frame?.value.rect?.width ?? box,
        moreOrLessEquals(box),
        reason: 'frame $frame',
      );
      if (box > widest) widest = box;
    }
    expect(search.isOpen, isTrue);
    expect(widest, greaterThan(200));
    await tester.settleMotion();
  });
}
