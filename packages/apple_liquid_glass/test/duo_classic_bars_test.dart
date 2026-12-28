import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// A glyph wider than the box an icon has in a bar.
GlassBarItem _wide(String name) => GlassBarItem(
  icon: SizedBox(key: Key(name), width: 25, height: 22),
  semanticLabel: name,
  onPressed: () {},
);

void main() {
  testWidgets("a sheet's toolbar stands 16 points in, as its navigation bar "
      'does', (tester) async {
    for (final pose in [duoInner, duoInnerClassic]) {
      pose.window.apply(tester);
      late BuildContext page;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        duoApp(
          Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
          pose,
        ),
      );
      final controller = GlassSheetController();
      addTearDown(controller.dispose);
      showGlassSheet<void>(
        context: page,
        controller: controller,
        builder: (_) => GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              _wide('trash'),
              const GlassBarSpacer.flexible(),
              _wide('compose'),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ).ignore();
      await tester.pump();
      await tester.settleMotion();
      final sheet = controller.rect.value!;
      const circle = Size(48, 48);
      expect(
        drawnGlassOf(tester),
        containsAll([
          sheet.bottomLeft + const Offset(16, -72) & circle,
          sheet.bottomRight + const Offset(-64, -72) & circle,
        ]),
        reason: '${pose.window}',
      );
    }
  });

  for (final (pose, first, last) in const [
    (duoCoverClassic, Offset(20, 606), Offset(398, 606)),
    (duoInnerClassic, Offset(20, 597), Offset(883, 597)),
    (duoInnerPortrait, Offset(20, 879), Offset(601, 879)),
  ]) {
    testWidgets("${pose.window}: a toolbar's lone icons stand in circles 20 "
        'points from the sides and 24 above the bottom', (tester) async {
      pose.window.apply(tester);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          duoApp(
            GlassPageScaffold(
              toolbar: GlassToolbar(
                items: [
                  _wide('trash'),
                  const GlassBarSpacer.flexible(),
                  _wide('compose'),
                ],
              ),
              child: const SizedBox.expand(),
            ),
            pose,
            direction: direction,
          ),
        );
        await tester.settleMotion();
        const circle = Size(48, 48);
        expect(drawnGlassOf(tester), [first & circle, last & circle]);
        expect(
          tester.getCenter(find.byKey(const Key('trash'))),
          (direction == TextDirection.ltr ? first : last) +
              const Offset(24, 24),
        );
      }
    });

    testWidgets('${pose.window}: the tab bar is a compact one, its titles '
        'under their glyphs', (tester) async {
      pose.window.apply(tester);
      await tester.pumpWidget(
        duoApp(
          GlassTabScaffold(
            tabs: [
              for (final name in ['A', 'B', 'C'])
                GlassTab(
                  id: name,
                  icon: SizedBox.square(key: Key(name), dimension: 24),
                  label: Text(name),
                  builder: (_) => const SizedBox.expand(),
                ),
            ],
          ),
          pose,
        ),
      );
      await tester.settleMotion();
      final Size(:width, :height) = pose.window.size;
      expect(
        tester.getRect(find.byType(RawGlassSelector)),
        Rect.fromLTWH((width - 274) / 2, height - 21 - 62, 274, 62),
      );
      expect(
        tester.getCenter(find.text('B').first).dx,
        tester.getCenter(find.byKey(const Key('B')).first).dx,
      );
    });
  }
}
