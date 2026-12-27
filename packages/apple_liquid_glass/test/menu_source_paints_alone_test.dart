import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import 'paint_probe.dart';

// A page paints in one layer with what opens a menu on it: a source that
// shrinks under the press or lifts under the hold there paints the page again
// on each of its frames, and glass over the page reads it anew.
void main() {
  final entries = [GlassMenuItem(title: 'Copy', onPressed: () {})];
  final sources = <String, (Widget, {String text})>{
    'a button of a menu': (
      GlassMenuAnchor(
        menuChildren: entries,
        builder: (context, controller, child) =>
            GlassButton(onPressed: controller.open, child: const Text('More')),
      ),
      text: 'More',
    ),
    'a view of the app with a menu': (
      GlassMenuAnchor(menuChildren: entries, child: const Text('More')),
      text: 'More',
    ),
    'a pop-up button': (
      GlassPopUpButton<int>(
        value: 1,
        onChanged: (_) {},
        menuChildren: const [GlassPopUpItem(value: 1, title: 'One')],
      ),
      text: 'One',
    ),
    'a view with a context menu': (
      GlassContextMenu(
        menuChildren: entries,
        child: const SizedBox(width: 160, height: 90, child: Text('Photo')),
      ),
      text: 'Photo',
    ),
    'a list row with a context menu': (
      GlassListContextMenu<String>(
        menuBuilder: (context, ids) => entries,
        child: const GlassListSection(
          children: [GlassListRow(title: Text('Fern'), id: 'fern')],
        ),
      ),
      text: 'Fern',
    ),
  };

  for (final MapEntry(key: name, value: (source, :text)) in sources.entries) {
    testWidgets('$name leaves the page around it as it was painted until its '
        'menu takes it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var paints = 0;
      await tester.pumpWidget(
        GlassTestApp(
          home: CustomPaint(
            painter: PaintProbe(() => paints++),
            child: Center(child: source),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text(text)),
      );
      paints = 0;
      await tester.pumpMotionFrames(40);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 1));
        await tester.pump(glassPumpStep);
      }
      await tester.pumpMotionFrames(20);
      expect(find.byType(GlassMenuItem), findsNothing);
      expect(paints, 1, reason: 'the page gives the source to the menu');
      await finger.up();
      await tester.settleMotion();
    });
  }

  testWidgets('glass beside a view of the page reads nothing anew while the '
      'view lifts under the finger', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        renderer: const LiquidGlassRenderer(),
        home: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF335577))),
            Center(
              child: GlassContextMenu(
                menuChildren: entries,
                child: const SizedBox(
                  width: 160,
                  height: 90,
                  child: ColoredBox(color: Color(0xFFAA5533)),
                ),
              ),
            ),
            const Positioned(
              left: 20,
              top: 100,
              child: GlassSurface(child: SizedBox(width: 120, height: 44)),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    late TestGesture finger;
    final reports = await LiquidGlassFrameReports.asOnDevice(() async {
      finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassContextMenu)),
      );
      await tester.pumpMotionFrames(40);
    });
    expect(reports.first.passes, greaterThan(0));
    expect([
      for (final report in reports.skip(8)) report.passes,
    ], everyElement(0));
    await finger.up();
    await tester.settleMotion();
  });
}
