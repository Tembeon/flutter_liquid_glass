import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A control whose lens the test reads, with the item at [selected] chosen by
// the app or by a tap.
class _Control(final Widget Function(_Control control) build) {
  late GlassSelectorDetails _details;
  late StateSetter _set;
  int selected = 0;

  GlassFrame get lens => _details.lens.value;

  void choose(int index) => _set(() => selected = index);

  Widget look(BuildContext context, GlassSelectorDetails details) {
    _details = details;
    return details.items();
  }

  Widget app({
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
  }) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: GlassTestScope(
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        child: Center(
          child: SizedBox(
            width: 402,
            child: Center(
              child: StatefulBuilder(
                builder: (context, set) {
                  _set = set;
                  return build(this);
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

_Control _tabs(int count) => _Control(
  (control) => GlassTabBar(
    destinations: [
      for (var i = 0; i < count; i++)
        GlassTabDestination(
          icon: const SizedBox.square(dimension: 24),
          label: Text('Item $i'),
        ),
    ],
    selectedIndex: control.selected,
    onDestinationSelected: control.choose,
    style: GlassTabBarStyle(builder: control.look),
  ),
);

_Control _column() => _Control(
  (control) => RawGlassSelector(
    layout: const TabColumnSelectorLayout(),
    itemCount: 3,
    selectedIndex: control.selected,
    onChanged: control.choose,
    itemLabels: const ['Item 0', 'Item 1', 'Item 2'],
    itemBuilder: (context, item) => SizedBox.square(
      key: ValueKey('Item ${item.index}'),
      dimension: 24,
    ),
    builder: control.look,
  ),
);

_Control _segments() => _Control(
  (control) => SizedBox(
    width: 300,
    child: GlassSegmentedControl<int>(
      segments: [
        for (var i = 0; i < 3; i++) GlassSegment(value: i, label: Text('$i')),
      ],
      value: control.selected,
      onChanged: control.choose,
      style: GlassSegmentedControlStyle(builder: control.look),
    ),
  ),
);

double _along(Rect from, Rect to, Rect at) {
  final way = to.center - from.center;
  final gone = at.center - from.center;
  return (gone.dx * way.dx + gone.dy * way.dy) / way.distanceSquared;
}

void main() {
  for (final (name, control, last) in [
    ('a bar of 3 tabs', () => _tabs(3), 2),
    ('a bar of 5 tabs', () => _tabs(5), 4),
    ('a column of tabs', _column, 2),
    ('a segmented control', _segments, 2),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'the lens of $name the app sends to another item keeps its size on '
        'the way, $direction',
        (tester) async {
          final probe = control();
          await tester.pumpWidget(probe.app(direction: direction));
          for (final item in [1, last, 0]) {
            final from = probe.lens.rect!;
            probe.choose(item);
            await tester.pump();
            final frames = <GlassFrame>[];
            for (var i = 0; i < 90; i++) {
              await tester.pump(glassPumpStep);
              frames.add(probe.lens);
            }
            final to = frames.last.rect!;
            expect((to.center - from.center).distance, greaterThan(40));
            var farthest = 0.0;
            for (final (i, frame) in frames.indexed) {
              final reason = 'to $item, frame $i';
              expect(frame.lift, 0, reason: reason);
              expect(
                frame.rect!.size,
                within(distance: 0.01, from: to.size),
                reason: reason,
              );
              farthest = math.max(farthest, _along(from, to, frame.rect!));
            }
            expect(farthest, inInclusiveRange(1.004, 1.008));
          }
        },
      );
    }
  }

  testWidgets('a tap stretches the lens also after the app sent it, and an '
      'item the app chooses on the way sends it back to its size', (
    tester,
  ) async {
    final probe = _tabs(5);
    await tester.pumpWidget(probe.app());
    final size = probe.lens.rect!.size;
    // A lift makes the lens as much wider as taller.
    double stretch() {
      final Size(:width, :height) = probe.lens.rect!.size;
      return width - size.width - (height - size.height);
    }

    probe.choose(4);
    await tester.pump();
    await tester.settleMotion();
    expect(stretch(), closeTo(0, 0.01));

    await tester.tapAt(tester.getCenter(find.text('Item 0').first));
    await tester.pump();
    await tester.pumpMotionFrames(12);
    expect(stretch(), greaterThan(5));

    var before = stretch();
    probe.choose(3);
    await tester.pump();
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      expect((stretch() - before).abs(), lessThan(5), reason: 'frame $i');
      if (i > 45) expect(stretch(), closeTo(0, 0.5), reason: 'frame $i');
      before = stretch();
    }
    expect(stretch(), closeTo(0, 0.01));
  });

  testWidgets('under Reduce Motion the lens the app sends keeps its size too', (
    tester,
  ) async {
    final probe = _tabs(5);
    await tester.pumpWidget(probe.app(reduceMotion: true));
    final size = probe.lens.rect!.size;
    probe.choose(4);
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      expect(probe.lens.rect!.size, within(distance: 0.01, from: size));
    }
  });
}
