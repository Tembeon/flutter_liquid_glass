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
  List<GlassBarEntry> trailing = const [],
}) => GlassNavigationBar(
  title: Text(title),
  titleItem: titleItem,
  trailing: trailing,
);

/// A split view whose columns have the bars [primary] and [secondary].
class _Split(
  final WidgetTester tester, {
  final GlassNavigationBar primary = const GlassNavigationBar(
    title: Text('Home'),
  ),
  GlassNavigationBar secondary = const GlassNavigationBar(title: Text('Page')),
  final TextDirection direction = TextDirection.ltr,
  final bool reduceMotion = false,
}) {
  this : _secondary = ValueNotifier(secondary);

  final controller = GlassSplitViewController();
  final ValueNotifier<GlassNavigationBar> _secondary;
  late final GlassContinuityProbe probe;

  Future<void> show() async {
    _window.apply(tester);
    addTearDown(controller.dispose);
    addTearDown(_secondary.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: GlassSplitView(
          controller: controller,
          primary: _page(primary),
          secondary: ValueListenableBuilder(
            valueListenable: _secondary,
            builder: (context, bar, _) => _page(bar),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    probe = GlassContinuityProbe(tester)..sample(cut: true);
  }

  /// Gives the second column's page another bar.
  set secondary(GlassNavigationBar bar) => _secondary.value = bar;

  static Widget _page(GlassNavigationBar bar) => GlassPageScaffold(
    navigationBar: bar,
    child: const ColoredBox(color: Color(0xFFFFFFFF)),
  );

  Future<void> hide() async {
    controller.hide(GlassSplitViewColumn.primary);
    await probe.pump(90);
  }

  Future<void> bringBack() async {
    controller.show(GlassSplitViewColumn.primary);
    await probe.pump(90);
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
      split.secondary = _bar(
        trailing: [for (final id in 'abcdefghi'.split('')) barIcon(id)],
      );
      await split.probe.pump(90);
      expect(split.probe.takeJumps(), isEmpty);
    });
  }
}
