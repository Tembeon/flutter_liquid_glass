// The title of a submenu goes from its row into its card's header and back
// while the menu itself is on its way, its rows blurred: the header is as
// blurred as the row it lies on.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

Future<GlassMenuController> _pump(WidgetTester tester) async {
  GlassTestWindows.iPhone.apply(tester);
  final controller = GlassMenuController();
  await tester.pumpWidget(
    GlassTestApp(
      home: Align(
        alignment: const Alignment(0, -0.5),
        child: GlassMenuAnchor(
          controller: controller,
          menuChildren: submenuEntries(),
          child: const SizedBox(width: 90, height: 44),
        ),
      ),
    ),
  );
  return controller;
}

/// How blurred the last text [title] of the menu is on the screen.
double _blurOf(WidgetTester tester, String title) {
  final text = find.text(title).last;
  var blur = 0.0;
  for (final element
      in find
          .ancestor(of: text, matching: find.byType(MotionTransition))
          .evaluate()) {
    final sigma = (element.widget as MotionTransition).blur?.value ?? 0;
    final scale = element.renderObject!
        .getTransformTo(null)
        .getMaxScaleOnAxis();
    blur += sigma * scale;
  }
  return blur;
}

void main() {
  for (var frames = 1; frames < 12; frames++) {
    testWidgets('a submenu opened $frames frames into its menu comes as '
        'blurred as its row', (tester) async {
      final controller = await _pump(tester);
      controller.open();
      await tester.pump();
      for (var i = 0; i < frames; i++) {
        await tester.pump(glassPumpStep);
      }
      final row = _blurOf(tester, 'More');
      expect(row, moreOrLessEquals(_blurOf(tester, 'Copy')));

      final motion = menuLayerMotion(tester)!;
      motion.openCard(motion.now, 2);
      await tester.pump(glassPumpStep);
      expect(motion.cards, hasLength(2));
      final title = _blurOf(tester, 'More');
      expect(title, lessThanOrEqualTo(row));
      expect(title, greaterThan(_blurOf(tester, 'Copy') * 0.75));

      var last = title;
      while (last > 0) {
        await tester.pump(glassPumpStep);
        final now = _blurOf(tester, 'More');
        expect(now, lessThan(last));
        last = now;
      }
      await tester.settleMotion();
      expect(motion.cards, hasLength(2));
    });
  }

  testWidgets('a submenu that goes back as its menu closes leaves its title as '
      'blurred as its row', (tester) async {
    final controller = await _pump(tester);
    var seen = 0;
    for (var frames = 18; frames < 27; frames++) {
      controller.open();
      await tester.settleMotion();
      final motion = menuLayerMotion(tester)!;
      motion.openCard(motion.now, 2);
      await tester.settleMotion();
      expect(motion.cards, hasLength(2));
      await tester.tapAt(tester.getCenter(find.text('More').last));
      for (var i = 0; i < frames; i++) {
        await tester.pump(glassPumpStep);
      }
      if (motion.cards.length < 2) break;
      controller.close();
      var (card, row) = (0.0, 0.0);
      while (motion.cards.length > 1 && motion.isPresented) {
        (card, row) = (_blurOf(tester, 'More'), _blurOf(tester, 'Copy'));
        await tester.pump(glassPumpStep);
      }
      expect(card, moreOrLessEquals(row, epsilon: row * 0.02));
      if (row > 0) seen++;
      await tester.settleMotion();
    }
    expect(seen, greaterThan(3));
  });

  testWidgets('an open submenu stays sharp as its menu closes', (tester) async {
    final controller = await _pump(tester);
    controller.open();
    await tester.settleMotion();
    final motion = menuLayerMotion(tester)!;
    motion.openCard(motion.now, 2);
    await tester.settleMotion();
    controller.close();
    while (motion.cards.length > 1 && motion.isPresented) {
      expect(_blurOf(tester, 'Sub one'), 0);
      expect(_blurOf(tester, 'More'), 0);
      await tester.pump(glassPumpStep);
    }
  });
}
