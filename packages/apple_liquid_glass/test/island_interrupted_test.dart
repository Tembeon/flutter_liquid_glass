// Holds a layout of islands to its last frame through every pair of changes: a
// change of its unions, or an island for another, cut into by an island that
// goes or comes a few frames later; and an island that goes and comes back
// again and again. Nothing it draws jumps, whatever hands its glass or its
// content on.
//
// The suite takes every eighth of the changes, another eighth from each to the
// next; --dart-define=ISLAND_CHANGES=all takes them all, some 700, in two
// minutes.
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/continuity_scenes.dart';

const _all = String.fromEnvironment('ISLAND_CHANGES') == 'all';
const _islands = ['no a', 'no b', 'no c', 'no d'];

typedef _Case = ({
  int unions,
  bool absent,
  String? before,
  int frames,
  String island,
  int turns,
});

// The changes the suite takes of [cases].
Iterable<_Case> _of(List<_Case> cases) => [
  for (final (i, change) in cases.indexed)
    if (_all || (i + i ~/ 8) % 8 == 0) change,
];

Future<void> _hold(WidgetTester tester, Iterable<_Case> cases) async {
  final scene = continuityScenes.singleWhere(
    (scene) => scene.name == 'a layout of islands',
  );
  GlassTestWindows.iPhone.apply(tester);
  final found = <String>[];
  for (final change in cases) {
    final (:unions, :absent, :before, :frames, :island, :turns) = change;
    final stage = Stage();
    for (var i = 0; i < unions; i++) {
      stage.turn('unions');
    }
    if (absent) stage.turn(island);
    await tester.pumpWidget(
      KeyedSubtree(
        key: UniqueKey(),
        child: continuityApp(stage, scene, keyboard: GlassTestKeyboard()),
      ),
    );
    await tester.settleMotion();
    final islands = TurnedIslands(stage, scene);
    final probe = GlassContinuityProbe(tester)..cuts = islands.explains;
    await probe.pump(3);
    void act(String name) {
      scene.actions[name]!(stage);
      islands.turned(probe.frame + 1);
    }

    if (before != null) {
      act(before);
      await probe.pump(frames);
    }
    for (var i = 0; i < turns; i++) {
      act(island);
      await probe.pump(i < turns - 1 ? frames : 40);
    }
    if (tester.takeException() case final error?) found.add('$change: $error');
    found.addAll([
      for (final jump in probe.takeJumps()) '$change: $jump',
    ]);
    await tester.pumpWidget(const SizedBox());
    stage.dispose();
  }
  if (found.isNotEmpty) fail('${found.length} jumps:\n${found.join('\n')}');
}

void main() {
  for (final before in ['unions', 'unions and another', 'one for another']) {
    testWidgets('an island goes or comes in the middle of "$before"', (
      tester,
    ) async {
      await _hold(
        tester,
        _of([
          for (var unions = 0; unions < 4; unions++)
            for (final island in _islands)
              for (final absent in [false, true])
                for (final frames in [1, 3, 8, 16])
                  (
                    unions: unions,
                    absent: absent,
                    before: before,
                    frames: frames,
                    island: island,
                    turns: 1,
                  ),
        ]),
      );
    });
  }

  for (final before in [null, 'unions']) {
    testWidgets(
      'an island goes and comes back again and again'
      '${before == null ? '' : ' as its unions change'}',
      (tester) async {
        await _hold(
          tester,
          _of([
            for (var unions = 0; unions < 4; unions++)
              for (final island in _islands)
                for (final absent in [false, true])
                  for (final frames in [1, 2, 4, 8, 16])
                    (
                      unions: unions,
                      absent: absent,
                      before: before,
                      frames: frames,
                      island: island,
                      turns: 3,
                    ),
          ]),
        );
      },
    );
  }
}
