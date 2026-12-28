// A union that a presentation draws in the container's place, as the open menu
// of a bar's button draws the button's capsule.

import 'package:apple_liquid_glass/src/surfaces/island.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenarios/scenario_support.dart';

/// Capsules of 44 x 44 items, 12 apart, each a union by its name. Those in
/// [_RowState.hidden] draw nothing.
class const _Row({super.key}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  final controller = GlassContainerController();
  Map<String, List<String>> capsules = const {
    'edit': ['pen'],
    'menu': ['dots'],
  };
  Set<Object> hidden = const {};

  void show({Map<String, List<String>>? capsules, Set<Object>? hidden}) =>
      setState(() {
        this.capsules = capsules ?? this.capsules;
        this.hidden = hidden ?? this.hidden;
      });

  @override
  Widget build(BuildContext context) {
    controller.hiddenUnions = hidden;
    return GlassContainer(
      controller: controller,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, MapEntry(key: name, value: items))
              in capsules.entries.indexed) ...[
            if (index > 0) const SizedBox(width: 12),
            for (final item in items)
              GlassIsland(
                key: ValueKey(item),
                id: item,
                union: name,
                child: const SizedBox.square(dimension: 44),
              ),
          ],
        ],
      ),
    );
  }
}

void main() {
  for (final reduceMotion in [false, true]) {
    final how = reduceMotion ? ' under Reduce Motion' : '';

    Future<_RowState> stage(WidgetTester tester) async {
      final row = GlobalKey<_RowState>();
      await tester.pumpWidget(
        scenarioApp(
          _Row(key: row),
          reduceMotion: reduceMotion,
          prefersCrossFade: false,
        ),
      );
      await tester.settleMotion();
      return row.currentState!;
    }

    List<Rect> bodies(WidgetTester tester) => [
      for (final body in tester.probeGlassContainer().shownByContainer)
        body.scaledRect,
    ];

    testWidgets('a hidden union draws nothing from the frame it is hidden in, '
        'and stands whole in the one it comes back in$how', (tester) async {
      final row = await stage(tester);
      final [edit, menu] = bodies(tester);
      row.show(hidden: {'menu'});
      await tester.pump(glassPumpStep);
      expect(bodies(tester), [edit]);
      await tester.settleMotion();
      expect(bodies(tester), [edit]);
      row.show(hidden: const {});
      await tester.pump(glassPumpStep);
      final shown = tester.probeGlassContainer().shownByContainer;
      expect([for (final body in shown) body.scaledRect], [edit, menu]);
      expect([for (final body in shown) body.opacity], [1, 1]);
      await tester.settleMotion();
      expect(bodies(tester), [edit, menu]);
    });

    testWidgets('a union that comes back as its items change goes on from '
        'where it stood$how', (tester) async {
      final row = await stage(tester);
      final menu = bodies(tester).last;
      row.show(hidden: {'menu'});
      await tester.settleMotion();
      row.show(
        hidden: const {},
        capsules: const {
          'edit': ['pen'],
          'menu': ['dots', 'share'],
        },
      );
      await tester.pump(glassPumpStep);
      final back = tester.probeGlassContainer().unions.last;
      expect(back.opacity, 1);
      expect(back.scaledRect.width, moreOrLessEquals(menu.width, epsilon: 12));
      await tester.settleMotion();
      expect(bodies(tester).last.width, 88);
    });

    testWidgets('a union that others join while it is hidden still draws '
        'nothing, and leaves no glass of its own$how', (tester) async {
      final row = await stage(tester);
      row.show(hidden: {'menu', 'all'});
      await tester.settleMotion();
      row.show(
        capsules: const {
          'all': ['pen', 'dots'],
        },
      );
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(glassPumpStep);
        expect(bodies(tester), isEmpty, reason: 'frame $frame');
      }
      row.show(hidden: const {});
      await tester.pump(glassPumpStep);
      expect(bodies(tester).single.width, 88);
    });
  }
}
