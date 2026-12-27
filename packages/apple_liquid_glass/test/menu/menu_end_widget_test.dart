// What a menu holds as it closes goes back to its page as the menu ends,
// whatever of the menu still moved by then.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

const _source = Key('source');

enum _Kind() {
  context,
  anchor,
}

enum _Late() {
  /// Rows that came as the menu closed: it still grows to their height.
  rows,

  /// A finger that stretched the menu and lit it just before.
  finger,

  /// A menu that closes on a short spring of its own, the page still dimmed.
  dim,
}

class _Page(final _Kind kind, final _Late late) {
  final menu = GlassMenuController();
  final scroll = ScrollController();
  final rows = ValueNotifier(1);

  void dispose() {
    scroll.dispose();
    rows.dispose();
  }

  Widget build() => GlassTestApp(
    home: ListView(
      controller: scroll,
      padding: const EdgeInsets.all(20),
      children: [
        for (var i = 0; i < 20; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: i == 2 ? _menu() : const SizedBox(height: 110),
            ),
          ),
      ],
    ),
  );

  Widget _menu() => ValueListenableBuilder(
    valueListenable: rows,
    builder: (_, count, _) {
      final style = late == _Late.dim
          ? const GlassMenuStyle(
              motion: GlassMenuMotionStyle(close: Spring.response(0.1)),
            )
          : null;
      final items = [
        for (var i = 0; i < count; i++)
          GlassMenuItem(title: 'Item $i', onPressed: () {}),
      ];
      const face = SizedBox(
        key: _source,
        width: 180,
        height: 110,
        child: ColoredBox(
          color: Color(0xFF305070),
          child: Center(child: Text('Card')),
        ),
      );
      return switch (kind) {
        _Kind.context => GlassContextMenu(
          controller: menu,
          style: style,
          menuChildren: items,
          child: face,
        ),
        _Kind.anchor => GlassMenuAnchor(
          controller: menu,
          style: style,
          menuChildren: items,
          child: face,
        ),
      };
    },
  );
}

void main() {
  for (final reduced in [false, true]) {
    for (final kind in _Kind.values) {
      for (final late in _Late.values) {
        testWidgets('the presentation of a menu ends with it and leaves what '
            'it held to its scrolling page: ${kind.name}, ${late.name}, '
            'Reduce Motion $reduced', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: reduced);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          final page = _Page(kind, late);
          addTearDown(page.dispose);
          await tester.pumpWidget(page.build());
          final probe = GlassContinuityProbe(tester);
          await probe.pump(2, cut: true);
          page.menu.open();
          await probe.pump(60);
          final motion = menuLayerMotion(tester)!;
          if (late == _Late.finger) {
            final finger = await tester.startGesture(
              tester.getCenter(find.text('Item 0')),
            );
            for (var i = 0; i < 20; i++) {
              await finger.moveBy(const Offset(0, 6));
              await probe.pump(1);
            }
            await finger.up();
          }
          page.menu.close();
          await probe.pump(8);
          if (late == _Late.rows) page.rows.value = 3;
          probe.takeJumps();
          for (var frame = 0; menuLayerMotion(tester) != null; frame++) {
            expect(motion.isPresented, isTrue, reason: 'frame $frame');
            expect(frame, lessThan(60));
            page.scroll.jumpTo(page.scroll.offset + 3);
            await probe.pump(1);
          }
          expect(motion.dim, 0);
          expect(probe.takeJumps(), isEmpty);
          expect(find.byKey(_source), findsOneWidget);
          expect(
            tester.getRect(find.byKey(_source)).top,
            closeTo(20 + 2 * 126 - page.scroll.offset, 0.01),
          );
          await probe.pump(1);
          expect(motion.isSettled, isTrue, reason: 'asks for no more frames');
        });
      }
    }
  }
}
