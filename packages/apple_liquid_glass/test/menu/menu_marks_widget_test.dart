// The marks of a menu's rows at the reader's text size.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder painted<T extends CustomPainter>() => find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is T,
  );

  for (final direction in TextDirection.values) {
    for (final (scale, chevron, check) in [
      (1.0, const Size(9.33, 12.67), const Size(13.33, 12.33)),
      (33 / 17, const Size(18.66, 25.34), const Size(26.66, 24.66)),
    ]) {
      testWidgets('are as large as the text asks, their titles beside them, '
          '${direction.name}, ${scale.toStringAsFixed(2)}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final controller = GlassMenuController();
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: MediaQuery.withClampedTextScaling(
              minScaleFactor: scale,
              maxScaleFactor: scale,
              child: Center(
                child: GlassMenuAnchor(
                  controller: controller,
                  menuChildren: [
                    GlassMenuItem(
                      title: 'Wide',
                      state: GlassMenuItemState.on,
                      onPressed: () {},
                    ),
                    GlassMenuItem(
                      title: 'Some',
                      state: GlassMenuItemState.mixed,
                      onPressed: () {},
                    ),
                    GlassSubmenu(
                      title: 'More of these and those',
                      children: [GlassMenuItem(title: 'One', onPressed: () {})],
                    ),
                  ],
                  builder: (context, controller, _) => GlassButton(
                    onPressed: controller.open,
                    child: const Text('Menu'),
                  ),
                ),
              ),
            ),
          ),
        );
        controller.open();
        await tester.settleMotion();

        void clear(Rect mark, Rect title) => expect(
          direction == TextDirection.ltr
              ? title.left - mark.right
              : mark.left - title.right,
          greaterThan(5),
        );
        final [on, some] = [
          for (final element in painted<MenuMarkPainter>().evaluate())
            tester.getRect(find.byElementPredicate((e) => e == element)),
        ];
        expect(on.size, within(distance: 0.01, from: check));
        expect(some.width, closeTo(12.67 * check.width / 13.33, 0.01));
        clear(on, tester.getRect(find.text('Wide')));
        clear(some, tester.getRect(find.text('Some')));

        final more = painted<SubmenuChevronPainter>();
        expect(tester.getSize(more), within(distance: 0.01, from: chevron));
        clear(
          tester.getRect(find.textContaining('More of')),
          tester
              .getRect(more)
              .translate(
                direction == TextDirection.ltr ? 2 : -2,
                0,
              ),
        );

        await tester.tap(find.textContaining('More of'));
        await tester.settleMotion();
        expect(find.text('One'), findsOneWidget);
        // Turned to point down, about the same center.
        final header = tester.getRect(more.last);
        expect(header.width, closeTo(chevron.height, 0.01));
        expect(header.height, closeTo(chevron.width, 0.01));
      });
    }
  }
}
