// A union of islands that a change takes apart, or puts together, under the
// finger that lifts it: the glass of one of its parts keeps the press, and the
// content of every island goes on from how it was lifted.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenarios/scenario_support.dart';

const _ids = ['a', 'b', 'c'];

/// What union each island is in, null for none, and which are there.
typedef _Row = Map<String, String?>;

const _Row _whole = {'a': 'u', 'b': 'u', 'c': 'u'};

void main() {
  late ValueNotifier<_Row> row;
  late Map<String, GlassIslandController> controllers;

  // With [named] islands one that comes grows out of its neighbour.
  Future<GlassContinuityProbe> pumpRow(
    WidgetTester tester,
    _Row from, {
    bool named = false,
  }) async {
    row = ValueNotifier(from);
    addTearDown(row.dispose);
    controllers = {for (final id in _ids) id: GlassIslandController()};
    await tester.pumpWidget(
      scenarioApp(
        Padding(
          padding: const EdgeInsets.all(60),
          child: ValueListenableBuilder(
            valueListenable: row,
            builder: (_, row, _) => GlassContainer(
              spacing: 12,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final id in _ids)
                    if (row.containsKey(id))
                      Padding(
                        key: ValueKey(id),
                        padding: EdgeInsets.only(
                          left: id == 'a' || row[id] == row['a']
                              ? 0
                              : named
                              ? 8
                              : 30,
                        ),
                        child: GlassIsland(
                          id: named ? id : null,
                          controller: controllers[id],
                          union: row[id],
                          interactive: true,
                          child: SizedBox(
                            width: 44,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    return probe;
  }

  // Where the letter of an island is drawn.
  Rect rectOf(WidgetTester tester, String id) {
    final box = tester.renderObject<RenderBox>(find.text(id));
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  double? liftOf(String id) => controllers[id]!.lift.value?.storage[0];

  for (final (name, to) in <(String, _Row)>[
    (
      'two of its islands go into a union of their own',
      {
        'a': 'u',
        'b': 'v',
        'c': 'v',
      },
    ),
    ('each goes into a union of its own', {'a': 'u', 'b': 'v', 'c': 'w'}),
    (
      'one of its islands goes, and another into a union of its own',
      {
        'a': 'u',
        'c': 'v',
      },
    ),
    ('one of its islands stands alone', {'a': 'u', 'b': 'u', 'c': null}),
  ]) {
    for (final held in ['a', 'c']) {
      testWidgets('nothing jumps where $name, a finger on "$held"', (
        tester,
      ) async {
        final probe = await pumpRow(tester, _whole);
        final finger = await tester.startGesture(
          tester.getCenter(find.text(held)),
        );
        await probe.pump(12);
        for (final id in _ids) {
          expect(liftOf(id), greaterThan(1.1), reason: id);
        }
        final lifted = {for (final id in to.keys) id: rectOf(tester, id)};
        row.value = to;
        await probe.pump(1);
        for (final MapEntry(key: id, value: was) in lifted.entries) {
          expect(
            rectOf(tester, id),
            rectMoreOrLessEquals(was, epsilon: 0.5),
            reason: id,
          );
        }
        await probe.pump(5);
        await finger.up();
        await probe.pump(60);
        expect(probe.takeJumps(), isEmpty);
        await tester.settleMotion();
        for (final id in to.keys) {
          expect(liftOf(id), anyOf(isNull, 1), reason: id);
        }
        expect(
          liftOf('c'),
          to['c'] == null ? isNull : anyOf(isNull, 1),
        );
      });
    }
  }

  testWidgets('nor where a second change comes on the way of the first', (
    tester,
  ) async {
    final probe = await pumpRow(tester, _whole);
    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await probe.pump(12);
    row.value = const {'a': 'u', 'b': 'v', 'c': 'v'};
    await probe.pump(6);
    expect(liftOf('c'), greaterThan(1));
    row.value = _whole;
    await probe.pump(6);
    await finger.up();
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('nor where an island of its own joins a union under a finger', (
    tester,
  ) async {
    final probe = await pumpRow(tester, const {'a': 'u', 'b': 'u', 'c': null});
    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await probe.pump(12);
    expect(liftOf('c'), isNull);
    row.value = _whole;
    await probe.pump(20);
    expect(liftOf('c'), greaterThan(1.05));
    await finger.up();
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
  });

  // The union is home from the press before what it took off the island is.
  testWidgets('nor where one still on its way in comes into a union that was '
      'just let go of', (tester) async {
    final probe = await pumpRow(
      tester,
      const {'a': 'u', 'b': 'u'},
      named: true,
    );
    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await probe.pump(6);
    await finger.up();
    await probe.pump(20);
    withGlassContainerAnimation(
      () => row.value = const {'a': 'u', 'b': 'u', 'c': null},
    );
    await probe.pump(9);
    withGlassContainerAnimation(() => row.value = _whole);
    await probe.pump(120);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('an island that a finger leans is as wide as layout makes it '
      'under the finger', (tester) async {
    final wide = ValueNotifier(false);
    addTearDown(wide.dispose);
    await tester.pumpWidget(
      scenarioApp(
        GlassContainer(
          child: ValueListenableBuilder(
            valueListenable: wide,
            builder: (_, wide, _) => GlassIsland(
              interactive: true,
              child: SizedBox(
                width: wide ? 110 : 60,
                height: 48,
                child: const Center(child: Text('a')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(glassPumpStep);
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(4, 0));
      await tester.pump(glassPumpStep);
    }
    withoutAnimation(() => wide.value = true);
    final widths = <double>[];
    for (var i = 0; i < 40; i++) {
      if (i == 4) await finger.up();
      await tester.pump(glassPumpStep);
      final drawn = GlassContainer.debugDrawn(tester.element(find.text('a')));
      if (drawn.islands.values.single.rect case final rect?) {
        widths.add(rect.width);
      }
    }
    expect(widths, isNotEmpty);
    expect(widths, everyElement(110));
  });
}
