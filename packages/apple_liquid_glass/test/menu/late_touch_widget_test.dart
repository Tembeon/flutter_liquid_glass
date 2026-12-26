// A finger that lands on the control as its menu closes, and opens the menu
// again: what the app or the window changed on the way shows in it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

const _source = Key('source');

enum _Change({
  final GlassMenuStyle? style,
  final TextDirection direction = TextDirection.ltr,
  final double window = 402,
  final double text = 1,
  final List<String> rows = const ['Copy', 'Share'],

  /// Whether the menu cannot lay out in it on its way out, and takes no touch
  /// and no opening until it has gone.
  final bool leaves = false,
}) {
  width(
    style: GlassMenuStyle(metrics: GlassMenuMetrics(width: 220, rowHeight: 60)),
    leaves: true,
  ),
  rowHeight(style: GlassMenuStyle(metrics: GlassMenuMetrics(rowHeight: 60))),
  moreRows(rows: ['Copy', 'Share', 'Delete']),
  rightToLeft(direction: TextDirection.rtl),
  textSize(text: 1.2),
  narrowWindow(window: 320, leaves: true),
}

Widget _home(MenuStage stage, _Change? change) => Directionality(
  textDirection: change?.direction ?? TextDirection.ltr,
  child: Align(
    alignment: const Alignment(0, -0.5),
    child: GlassMenuAnchor(
      controller: stage.controller,
      style: change?.style,
      menuChildren: [
        for (final row in change?.rows ?? const ['Copy', 'Share'])
          stage.item(row),
      ],
      builder: (context, controller, child) => GlassButton(
        onPressed: controller.open,
        child: const SizedBox(key: _source, width: 96, height: 44),
      ),
    ),
  ),
);

/// The size of the open menu, how far to the left it stands and where in it the
/// titles of its rows do; null for no menu.
Object? _shown(WidgetTester tester, MenuStage stage) {
  if (!stage.isOpen) return null;
  final menu = stage.menuRect;
  return (
    '${menu.size} at ${menu.left}',
    [
      for (final row in ['Copy', 'Share', 'Delete'])
        if (stage.shows(row))
          '$row ${tester.getRect(find.text(row)).shift(-menu.topLeft)}',
    ].join(', '),
  );
}

void main() {
  for (final change in _Change.values) {
    Future<MenuStage> shown(
      WidgetTester tester,
      ValueNotifier<_Change?> now,
    ) async {
      addTearDown(now.dispose);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final stage = MenuStage(tester);
      await stage.show(
        ValueListenableBuilder(
          valueListenable: now,
          builder: (context, now, _) => _home(stage, now),
        ),
      );
      await stage.runTo(0.1);
      return stage;
    }

    void make(WidgetTester tester, ValueNotifier<_Change?> now) {
      now.value = change;
      tester.view.physicalSize = Size(change.window, 874) * 3;
      tester.platformDispatcher.textScaleFactorTestValue = change.text;
    }

    // The menu that opens on the control with nothing left of another.
    Future<Object?> fresh(WidgetTester tester) async {
      final now = ValueNotifier<_Change?>(null);
      final stage = await shown(tester, now);
      make(tester, now);
      await stage.runTo(0.2);
      await stage.tap(0.3, tester.getCenter(find.byKey(_source)));
      await stage.runTo(1.5);
      return _shown(tester, stage);
    }

    for (final changesFirst in [true, if (!change.leaves) false]) {
      for (final holds in [false, true]) {
        testWidgets('$change ${changesFirst ? 'before' : 'under'} a '
            '${holds ? 'hold' : 'tap'} that lands as the menu closes', (
          tester,
        ) async {
          final expected = await fresh(tester);
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();

          final now = ValueNotifier<_Change?>(null);
          final stage = await shown(tester, now);
          stage.controller.open();
          await stage.runTo(stage.clock.now + 1.4);
          stage.controller.close();
          final closed = stage.clock.now;
          await stage.runTo(closed + 0.4);
          if (changesFirst) make(tester, now);
          await stage.runTo(closed + 0.5);
          expect(menuLayerMotion(tester), isNotNull, reason: 'on its way');
          final finger = await tester.startGesture(
            tester.getCenter(find.byKey(_source).first),
          );
          if (!changesFirst) make(tester, now);
          if (!holds) {
            final landed = stage.clock.now;
            while (change.leaves && menuLayerMotion(tester) != null) {
              await stage.runTo(stage.clock.now + stage.step);
            }
            await stage.runTo(landed + 0.1);
            await finger.up();
          }
          await stage.runTo(closed + 2);
          expect(expected, isNotNull);
          expect(_shown(tester, stage), expected);
          if (holds) await finger.up();
        });
      }
    }
  }
}
