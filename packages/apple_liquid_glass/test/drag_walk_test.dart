// Random walks over containers that take each other's things while the app's
// data changes under the finger: at rest every thing shows once, where the data
// has it, and on the way nothing jumps between two frames.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two columns that scroll, a tray that wraps, and a trash that keeps nothing.
class const _Places({
  /// How many things the right column starts with.
  final int right = 14,
}) extends StatefulWidget {
  @override
  State<_Places> createState() => _PlacesState();
}

class _PlacesState() extends State<_Places> {
  late Map<String, List<String>> things = {
    'left': [for (var i = 0; i < 5; i++) 'l$i'],
    'right': [for (var i = 0; i < widget.right; i++) 'r$i'],
    'tray': [for (var i = 0; i < 6; i++) 't$i'],
  };
  final List<String> trash = [];
  bool shows = true;

  /// Whether the app forgets what is dropped.
  bool takes = true;

  Iterable<String> get all => things.values.expand((list) => list);

  void change(VoidCallback change) =>
      withSpring(Spring.smooth, () => setState(change));

  void _drop(String place, MotionDrop<String> drop) {
    if (!takes) return;
    setState(() {
      things = {
        for (final MapEntry(:key, :value) in things.entries)
          key: key == place ? drop.into(value) : drop.outOf(value),
      };
    });
  }

  List<String> _carries(String item) => item.hashCode % 4 == 0
      ? [
          item,
          for (final list in things.values)
            if (list.contains(item))
              ...list.where((other) => other != item).take(2),
        ]
      : [item];

  Widget _card(BuildContext context, String item) => SizedBox(
    height: 40.0 + 14 * (item.codeUnits.last % 3),
    child: DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFFDDE4DA)),
      child: Center(child: Text(item)),
    ),
  );

  Widget _column(String name) => Expanded(
    child: CustomScrollView(
      slivers: [
        SliverMotionDragList<String>(
          items: things[name]!,
          label: name,
          carries: _carries,
          margin: const EdgeInsets.all(4),
          borderRadius: BorderRadius.zero,
          itemBuilder: _card,
          onDrop: (drop) => _drop(name, drop),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Row(
          children: [_column('left'), if (shows) _column('right')],
        ),
      ),
      SizedBox(
        height: 160,
        width: double.infinity,
        child: MotionDragLayout<String>(
          items: things['tray']!,
          label: 'tray',
          itemBuilder: (context, item) => SizedBox(
            width: 90,
            height: 36,
            child: ColoredBox(
              color: const Color(0xFFCCD8E4),
              child: Center(child: Text(item)),
            ),
          ),
          layoutBuilder: (context, children) =>
              Wrap(spacing: 8, runSpacing: 8, children: children),
          onDrop: (drop) => _drop('tray', drop),
        ),
      ),
      MotionDropTarget<String>(
        label: 'trash',
        onDrop: (drop) => setState(() {
          trash.addAll(drop.items);
          things = {
            for (final MapEntry(:key, :value) in things.entries)
              key: drop.outOf(value),
          };
        }),
        child: const SizedBox(height: 50, width: double.infinity),
      ),
    ],
  );
}

void main() {
  const size = Size(400, 720);

  Future<_PlacesState> open(WidgetTester tester, {int right = 14}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GlassTestApp(home: _Places(right: right)));
    await tester.settleMotion();
    return tester.state(find.byType(_Places));
  }

  /// At rest: every thing the data has shows once in its place, and nothing
  /// else does.
  void expectWhole(WidgetTester tester, _PlacesState state, String at) {
    final places = DragPlaces.of(tester.view);
    expect(places.running, isEmpty, reason: at);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: at);
    expect(tester.takeException(), isNull, reason: at);
    expect(state.all.toSet(), hasLength(state.all.length), reason: at);
    final shown = <String, List<Rect>>{};
    for (final element
        in find
            .descendant(of: find.byType(Overlay), matching: find.byType(Text))
            .evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      (shown[(element.widget as Text).data!] ??= []).add(rect);
    }
    for (final text in shown.keys) {
      expect(state.all, contains(text), reason: '$at: $text');
      expect(shown[text], hasLength(1), reason: '$at: $text');
    }
    for (final MapEntry(key: name, value: list) in state.things.entries) {
      if (name == 'right' && !state.shows) continue;
      Rect? before;
      for (final item in list) {
        final rect = shown[item]?.single;
        if (rect == null) {
          // Only a column has rows out of view.
          expect(name, isNot('tray'), reason: '$at: $item');
          continue;
        }
        if (before != null) {
          expect(
            rect.top > before.top + 1 ||
                (rect.top - before.top).abs() <= 1 && rect.left > before.left,
            isTrue,
            reason: '$at: $item after $before',
          );
        }
        before = rect;
      }
    }
  }

  for (var seed = 0; seed < 40; seed++) {
    testWidgets('at rest nothing is lost or doubled, whatever the data does '
        'under the finger ($seed)', (tester) async {
      final random = math.Random(seed);
      final state = await open(tester);
      var made = 0;
      T pick<T>(Iterable<T> of) => of.elementAt(random.nextInt(of.length));
      Offset anywhere() => Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(glassPumpStep);
        }
      }

      for (var round = 0; round < 6; round++) {
        final log = <String>['seed $seed round $round'];
        final before = {...state.all, ...state.trash};
        final deleted = <String>{};
        final items = state.all.where((item) {
          final found = find.text(item).hitTestable();
          return found.evaluate().isNotEmpty;
        }).toList();
        if (items.isEmpty) break;
        final item = pick(items);
        log.add('lift $item');
        var at = tester.getCenter(find.text(item).hitTestable());
        final gesture = await tester.startGesture(at);
        await frames(34);
        for (var step = 0; step < 6; step++) {
          final to = anywhere();
          final count = 1 + random.nextInt(12);
          for (var i = 1; i <= count; i++) {
            await gesture.moveTo(Offset.lerp(at, to, i / count)!);
            await frames(1);
          }
          at = to;
          final all = state.all.toList();
          switch (random.nextInt(9)) {
            case 0:
              final name = pick(state.things.keys);
              final id = 'n${made++}';
              log.add('add $id to $name');
              before.add(id);
              state.change(() {
                final list = [...state.things[name]!];
                list.insert(random.nextInt(list.length + 1), id);
                state.things = {...state.things, name: list};
              });
            case 1 when all.isNotEmpty:
              // A list that shows says that its thing is gone; one that left
              // the tree cannot, and the app knows.
              final known =
                  state.shows || !state.things['right']!.contains(item);
              final gone = known && random.nextInt(3) == 0 && all.contains(item)
                  ? item
                  : pick(all.where((other) => known || other != item));
              log.add('delete $gone');
              deleted.add(gone);
              state.change(
                () => state.things = {
                  for (final MapEntry(:key, :value) in state.things.entries)
                    key: [
                      for (final other in value)
                        if (other != gone) other,
                    ],
                },
              );
            case 2:
              final name = pick(state.things.keys);
              log.add('shuffle $name');
              state.change(
                () => state.things = {
                  ...state.things,
                  name: [...state.things[name]!]..shuffle(random),
                },
              );
            case 3 when all.isNotEmpty:
              final moved = pick(all);
              final name = pick(state.things.keys);
              log.add('move $moved to $name');
              state.change(
                () => state.things = {
                  for (final MapEntry(:key, :value) in state.things.entries)
                    key: [
                      if (key == name) moved,
                      for (final other in value)
                        if (other != moved) other,
                    ],
                },
              );
            case 4:
              log.add('toggle right');
              state.change(() => state.shows = !state.shows);
            case 5:
              log.add('rest');
              await frames(random.nextInt(50));
            default:
          }
          await frames(1 + random.nextInt(3));
        }
        state.takes = random.nextInt(5) != 0;
        if (random.nextInt(5) == 0) {
          log.add('cancel');
          await gesture.cancel();
        } else {
          log.add('drop at $at, takes ${state.takes}');
          await gesture.up();
        }
        if (random.nextBool()) {
          await frames(random.nextInt(14));
          log.add('shuffle as it lands');
          state.change(
            () => state.things = {
              for (final MapEntry(:key, :value) in state.things.entries)
                key: [...value]..shuffle(random),
            },
          );
        }
        await tester.settleMotion();
        final why = log.join(', ');
        expectWhole(tester, state, why);
        expect(
          {...state.all, ...state.trash},
          before.difference(deleted.difference(state.trash.toSet())),
          reason: why,
        );
      }
    });
  }

  for (var seed = 0; seed < 12; seed++) {
    testWidgets('nothing jumps between two frames as a thing is carried, '
        'dropped or taken home ($seed)', (tester) async {
      final random = math.Random(100 + seed);
      // None of the columns scrolls, which is as fast as the finger is far.
      final state = await open(tester, right: 3);
      final probe = GlassContinuityProbe(tester);
      Future<void> frame({double driven = 0}) async {
        await tester.pump(glassPumpStep);
        probe.sample(step: glassPumpStep, driven: driven);
      }

      for (var i = 0; i < 3; i++) {
        await frame();
      }
      for (var round = 0; round < 4; round++) {
        final items = state.all
            .where(
              (item) => find.text(item).hitTestable().evaluate().isNotEmpty,
            )
            .toList();
        final item = items[random.nextInt(items.length)];
        final log = <String>['lift $item'];
        var at = tester.getCenter(find.text(item).hitTestable());
        final gesture = await tester.startGesture(at);
        for (var i = 0; i < 40; i++) {
          await frame();
        }
        for (var step = 0; step < 4; step++) {
          // Not at the ends, which scroll.
          final to = Offset(
            20 + random.nextDouble() * 360,
            90 + random.nextDouble() * 560,
          );
          final count = 20 + random.nextInt(20);
          for (var i = 1; i <= count; i++) {
            await gesture.moveTo(Offset.lerp(at, to, i / count)!);
            await frame(driven: (to - at).distance / count);
          }
          at = to;
        }
        state.takes = random.nextInt(4) != 0;
        if (random.nextInt(4) == 0) {
          log.add('cancel');
          await gesture.cancel();
        } else {
          log.add('drop at $at, takes ${state.takes}');
          await gesture.up();
        }
        for (var i = 0; i < 90; i++) {
          await frame();
        }
        await tester.settleMotion();
        final jumps = probe.takeJumps();
        expect(
          jumps,
          isEmpty,
          reason: '${log.join(', ')}\n${jumps.join('\n')}',
        );
        expectWhole(tester, state, log.join(', '));
      }
    });
  }
}
