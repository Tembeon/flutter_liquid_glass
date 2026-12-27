import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

const _window = GlassTestWindow(
  'iPad',
  size: Size(1194, 834),
  padding: EdgeInsets.only(top: 32, bottom: 20),
);

const _titleItem = GlassBarItem.custom(
  key: ValueKey('title'),
  child: Center(child: Text('Ines')),
);

GlassNavigationBar _bar({
  String title = 'Page',
  GlassBarItem? titleItem,
  GlassTitleItemWidth titleItemWidth = const GlassTitleItemWidth.fill(),
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [],
}) => GlassNavigationBar(
  title: Text(title),
  titleItem: titleItem,
  titleItemWidth: titleItemWidth,
  leading: leading,
  trailing: trailing,
);

/// A split view whose columns have the bars [primary] and [secondary].
class _Split(
  final WidgetTester tester, {
  GlassNavigationBar primary = const GlassNavigationBar(title: Text('Home')),
  GlassNavigationBar secondary = const GlassNavigationBar(title: Text('Page')),
  final TextDirection direction = TextDirection.ltr,
  final bool reduceMotion = false,
}) {
  this : primary = ValueNotifier(primary), secondary = ValueNotifier(secondary);

  final controller = GlassSplitViewController();

  /// The bar of the first column's page.
  final ValueNotifier<GlassNavigationBar> primary;

  /// The bar of the second column's page.
  final ValueNotifier<GlassNavigationBar> secondary;

  final _inSight = ValueNotifier(true);
  late final GlassContinuityProbe probe;

  Future<void> show() async {
    _window.apply(tester);
    addTearDown(controller.dispose);
    addTearDown(_inSight.dispose);
    addTearDown(primary.dispose);
    addTearDown(secondary.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: ValueListenableBuilder(
          valueListenable: _inSight,
          builder: (context, inSight, child) => Offstage(
            offstage: !inSight,
            child: TickerMode(enabled: inSight, child: child!),
          ),
          child: GlassSplitView(
            controller: controller,
            primary: _page(primary),
            secondary: _page(secondary),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    probe = GlassContinuityProbe(tester)..sample(cut: true);
  }

  static Widget _page(ValueNotifier<GlassNavigationBar> bar) =>
      ValueListenableBuilder(
        valueListenable: bar,
        builder: (context, bar, _) => GlassPageScaffold(
          navigationBar: bar,
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      );

  Future<void> hide() async {
    controller.hide(GlassSplitViewColumn.primary);
    await probe.pump(90);
  }

  Future<void> bringBack() async {
    controller.show(GlassSplitViewColumn.primary);
    await probe.pump(90);
  }

  /// Takes the view out of sight for [frames], as a tab that is left does.
  Future<void> takeAway({required int frames}) async {
    _inSight.value = false;
    for (var i = 0; i < frames; i++) {
      await tester.pump(glassPumpStep);
    }
    _inSight.value = true;
    await tester.pump(glassPumpStep);
  }

  /// Drags the edge between the columns by [by] points a frame.
  Future<void> drag(double by, {required int frames}) async {
    final edge = direction == TextDirection.ltr ? 320.0 : 1194 - 320.0;
    final finger = await tester.startGesture(Offset(edge, 500));
    for (var i = 0; i < frames; i++) {
      await finger.moveBy(
        Offset(direction == TextDirection.ltr ? by : -by, 0),
      );
      await tester.pump(glassPumpStep);
      probe.sample(driven: by.abs());
    }
    await finger.up();
    await probe.pump(90);
  }
}

void main() {
  for (final direction in TextDirection.values) {
    for (final reduceMotion in [false, true]) {
      final as =
          '${direction.name}${reduceMotion ? ', under Reduce Motion' : ''}';

      testWidgets('a title item stretches with its column as the sidebar '
          'button comes and goes beside it ($as)', (tester) async {
        final split = _Split(
          tester,
          secondary: _bar(titleItem: _titleItem),
          direction: direction,
          reduceMotion: reduceMotion,
        );
        await split.show();
        await split.hide();
        await split.bringBack();
        expect(split.probe.takeJumps(), isEmpty);
      });

      testWidgets('a long title goes to the middle of its column and back as '
          'its room changes ($as)', (tester) async {
        final split = _Split(
          tester,
          secondary: _bar(
            title: 'A title much longer than its column has',
            trailing: [barIcon('a'), barIcon('b')],
          ),
          direction: direction,
          reduceMotion: reduceMotion,
        );
        await split.show();
        await split.hide();
        await split.bringBack();
        expect(split.probe.takeJumps(), isEmpty);
      });

      testWidgets('words and what stands before them fold into the overflow of '
          'a column that narrows, and come back ($as)', (tester) async {
        final split = _Split(
          tester,
          primary: _bar(
            title: 'Home',
            trailing: [
              for (final id in 'abcd'.split('')) barIcon(id),
              GlassBarItem.prominent(
                key: const ValueKey('done'),
                label: const Text('Done'),
                onPressed: () {},
              ),
            ],
          ),
          direction: direction,
          reduceMotion: reduceMotion,
        );
        split.controller.primaryWidth = 400;
        await split.show();
        split.controller.primaryWidth = 280;
        await split.probe.pump(90);
        split.controller.primaryWidth = 400;
        await split.probe.pump(90);
        expect(split.probe.takeJumps(), isEmpty);
      });
    }

    testWidgets('items fold into the overflow and come back as a finger moves '
        'the edge of their column (${direction.name})', (tester) async {
      final split = _Split(
        tester,
        primary: _bar(
          title: 'Home',
          trailing: [for (final id in 'abcdefghi'.split('')) barIcon(id)],
        ),
        direction: direction,
      );
      await split.show();
      await split.drag(4, frames: 20);
      await split.drag(-4, frames: 20);
      expect(split.probe.takeJumps(), isEmpty);
    });

    testWidgets('the title goes on its way with the items an app gives a '
        'column that moves (${direction.name})', (tester) async {
      final split = _Split(tester, direction: direction);
      await split.show();
      split.controller.hide(GlassSplitViewColumn.primary);
      await split.probe.pump(8);
      split.secondary.value = _bar(
        trailing: [for (final id in 'abcdefghi'.split('')) barIcon(id)],
      );
      await split.probe.pump(90);
      expect(split.probe.takeJumps(), isEmpty);
    });

    testWidgets('a title beside its items goes on from where it stood as one '
        'of them goes in a column that narrows (${direction.name})', (
      tester,
    ) async {
      final split = _Split(
        tester,
        primary: _bar(
          title: 'Title Home',
          trailing: [barIcon('a'), barIcon('b')],
        ),
        direction: direction,
      );
      split.controller.primaryWidth = 400;
      await split.show();
      split.controller.primaryWidth = 280;
      await split.probe.pump(8);
      split.primary.value = _bar(
        title: 'Title Home',
        trailing: [barIcon('b')],
      );
      await split.probe.pump(90);
      expect(split.probe.takeJumps(), isEmpty);
    });

    testWidgets('a fitted title item that takes its room gives an item its '
        'place in a column that moves (${direction.name})', (tester) async {
      GlassNavigationBar bar({List<GlassBarEntry> leading = const []}) => _bar(
        titleItem: const GlassBarItem.custom(
          key: ValueKey('title'),
          child: SizedBox(width: 2000),
        ),
        titleItemWidth: const GlassTitleItemWidth.fitted(),
        leading: leading,
      );
      final split = _Split(tester, secondary: bar(), direction: direction);
      await split.show();
      split.controller.hide(GlassSplitViewColumn.primary);
      await split.probe.pump(4);
      split.secondary.value = bar(leading: [barIcon('a')]);
      await split.probe.pump(90);
      expect(split.probe.takeJumps(), isEmpty);
    });

    testWidgets('what the width of a column moved out of sight stands in its '
        'place as it comes back (${direction.name})', (tester) async {
      final split = _Split(
        tester,
        secondary: _bar(
          title: 'A title much longer than its column has',
          trailing: [
            for (final id in 'abcdefghijklmnopqrst'.split('')) barIcon(id),
          ],
        ),
        direction: direction,
      );
      await split.show();
      split.controller.hide(GlassSplitViewColumn.primary);
      await split.probe.pump(2);
      await split.takeAway(frames: 90);
      final back = (split.probe..sample(cut: true)).drawn;
      await tester.settleMotion();
      expect(back, (split.probe..sample(cut: true)).drawn);
    });
  }
}
