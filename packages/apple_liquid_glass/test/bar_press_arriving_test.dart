// A bar item pressed while its capsule is still on its way in, as by a finger
// that comes down right after a push: it is lifted as the capsule it becomes,
// not as the little that shows of it by then.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const icon = IconData(0xe5d4);

  Widget page(List<GlassBarItem> trailing, {required bool toolbar}) =>
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Page'),
          trailing: [if (!toolbar) ...trailing],
        ),
        toolbar: toolbar ? GlassToolbar(items: trailing) : null,
        child: const SizedBox.expand(),
      );

  for (final (variant, menu, rtl, toolbar) in [
    ('', false, false, false),
    (' that opens a menu', true, false, false),
    (' that opens a menu, right to left', true, true, false),
    (' that opens a menu, in a toolbar', true, false, true),
  ]) {
    for (final after in [0, 1, 2]) {
      testWidgets('an item$variant, held $after frames after the push that '
          'brings its capsule', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final more = GlassBarItem(
          key: const ValueKey('More'),
          icon: const Icon(icon),
          semanticLabel: 'More',
          onPressed: menu ? null : () {},
          menuChildren: menu
              ? [GlassMenuItem(title: 'Rename', onPressed: () {})]
              : null,
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Navigator(
                key: navigator,
                onGenerateInitialRoutes: (_, _) => [
                  GlassPageRoute<void>(
                    builder: (_) => page([more], toolbar: toolbar),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final glyphs = find.byIcon(icon);

        // How wide the item's glyph draws, in the bar or in its menu.
        double width() => [
          for (final (index, _) in glyphs.evaluate().indexed)
            tester.getRect(glyphs.at(index)).width,
        ].reduce(math.max);

        final rest = width();
        final first = await tester.startGesture(tester.getCenter(glyphs));
        var lifted = 1.0;
        for (var frame = 0; frame < 12; frame++) {
          await tester.pump(glassPumpStep);
          lifted = math.max(lifted, width() / rest);
        }
        await first.cancel();
        await tester.settleMotion();
        expect(lifted, greaterThan(1.3), reason: 'pressed at rest');

        Future<List<double>> widths({required bool pressed}) async {
          navigator.currentState!
              .push(
                GlassPageRoute<void>(
                  builder: (_) => page([
                    more,
                    GlassBarItem(
                      key: const ValueKey('Edit'),
                      label: const Text('Edit'),
                      onPressed: () {},
                    ),
                  ], toolbar: toolbar),
                ),
              )
              .ignore();
          await tester.pump();
          for (var frame = 0; frame < after; frame++) {
            await tester.pump(glassPumpStep);
          }
          final touch = pressed
              ? await tester.startGesture(tester.getCenter(glyphs.last))
              : null;
          final found = <double>[];
          for (var frame = 0; frame < 40; frame++) {
            await tester.pump(glassPumpStep);
            found.add(width());
          }
          if (menu && pressed) expect(find.text('Rename'), findsOneWidget);
          await touch?.up();
          await tester.settleMotion();
          return found;
        }

        final alone = await widths(pressed: false);
        navigator.currentState!.pop();
        await tester.settleMotion();
        final held = await widths(pressed: true);
        for (final (frame, width) in held.indexed) {
          expect(
            width / alone[frame],
            lessThan(lifted * 1.01),
            reason: 'frame $frame: $width, not pressed ${alone[frame]}',
          );
        }
      });
    }
  }
}
