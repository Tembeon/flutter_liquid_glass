// The card of a submenu on its way out of its row and back into it, in menus
// wider and narrower than the usual 250 points.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

Future<void> _open(
  WidgetTester tester, {
  double textScale = 1,
  double room = 402,
  double? width,
  TextDirection direction = TextDirection.ltr,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  tester.view.physicalSize = Size(room, 874) * tester.view.devicePixelRatio;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final controller = GlassMenuController();
  await tester.pumpWidget(
    GlassTestApp(
      builder: (context, child) =>
          Directionality(textDirection: direction, child: child!),
      home: Align(
        alignment: const Alignment(0, -0.5),
        child: GlassMenuAnchor(
          controller: controller,
          style: width == null
              ? null
              : GlassMenuStyle(metrics: GlassMenuMetrics(width: width)),
          menuChildren: [
            GlassMenuItem(title: 'Copy', onPressed: () {}),
            GlassSubmenu(
              title: 'Tag',
              children: [
                GlassMenuItem(title: 'Red', onPressed: () {}),
                GlassMenuItem(title: 'Blue', onPressed: () {}),
              ],
            ),
          ],
          child: const SizedBox(width: 90, height: 44),
        ),
      ),
    ),
  );
  controller.open();
  await tester.settleMotion();
}

Rect _titleOf(WidgetTester tester, String title) {
  final text = tester.renderObject<RenderBox>(
    find
        .descendant(of: find.text(title).last, matching: find.byType(RichText))
        .last,
  );
  return MatrixUtils.transformRect(
    text.getTransformTo(null),
    Offset.zero & text.size,
  );
}

/// Pumps the open menu until its card has come or gone, and expects every
/// frame of the card to stay in the menu and to cover where its texts start.
Future<void> _expectWhole(WidgetTester tester, TextDirection direction) async {
  var frames = 0;
  var narrowest = double.infinity;
  for (var frame = 0; frame < 90; frame++) {
    await tester.pump(glassPumpStep);
    final motion = menuLayerMotion(tester)!;
    if (motion.cards.length < 2) continue;
    frames++;
    final menu = motion.menuRect;
    final card = motion.cards.last.rect.shift(menu.topLeft);
    if (card.width < narrowest) narrowest = card.width;
    final at = 'frame $frame, card $card in $menu';
    expect(card.left, greaterThan(menu.left - 0.5), reason: at);
    expect(card.right, lessThan(menu.right + 0.5), reason: at);
    for (final title in ['Tag', 'Red', 'Blue']) {
      final text = _titleOf(tester, title);
      switch (direction) {
        case TextDirection.ltr:
          expect(text.left, greaterThan(card.left), reason: '$title, $at');
        case TextDirection.rtl:
          expect(text.right, lessThan(card.right), reason: '$title, $at');
      }
    }
  }
  expect(frames, greaterThan(10));
  expect(
    narrowest,
    lessThan(menuLayerMotion(tester)!.menuWidth - 10),
    reason: 'the card grows out of its row',
  );
}

void main() {
  for (final (name, textScale, room, width) in [
    ('at the default text size', 1.0, 402.0, null),
    ('as wide as the largest text makes it', 53 / 17, 402.0, null),
    ('as wide as large text makes it in landscape', 40 / 17, 874.0, null),
    ('narrowed to a split view', 1.0, 200.0, null),
    ('of a width of its own', 1.0, 402.0, 330.0),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('the card of a submenu in a menu $name shows where its '
          'titles start as it comes and as it goes, $direction', (
        tester,
      ) async {
        await _open(
          tester,
          textScale: textScale,
          room: room,
          width: width,
          direction: direction,
        );
        await tester.tap(find.text('Tag'));
        await _expectWhole(tester, direction);
        await tester.settleMotion();
        await tester.tapAt(_titleOf(tester, 'Tag').center);
        await _expectWhole(tester, direction);
        await tester.settleMotion();
        expect(menuLayerMotion(tester)!.cards, hasLength(1));
      });
    }
  }
}
