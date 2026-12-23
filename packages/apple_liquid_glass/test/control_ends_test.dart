import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';

/// What holds a control as the app takes it away.
enum _Hold() {
  press,
  longPress,
  dragAcross,
  dragDown,
  keys,
}

/// What the app does to a control under the finger.
enum _End() {
  disabled,
  removed,
  moved,
}

/// The controls that report the start and the end of a change too, which the
/// registry's leave out.
final List<Entry> _reporting = [
  Entry(
    'GlassSlider with a start and an end',
    covers: const [],
    kind: Kind.value,
    width: 300,
    build: (probe, {required enabled}) => Held<double>(
      probe: probe,
      initial: 0.5,
      builder: (context, value, set) => GlassSlider(
        value: value,
        semanticLabel: 'Volume',
        onChanged: enabled ? set : null,
        onChangeStart: (_) => probe.add('start'),
        onChangeEnd: (_) => probe.add('end'),
      ),
    ),
  ),
  Entry(
    'GlassStepper with a start and an end',
    covers: const [],
    kind: Kind.value,
    build: (probe, {required enabled}) => Held<double>(
      probe: probe,
      initial: 5,
      builder: (context, value, set) => GlassStepper(
        value: value,
        max: 10,
        semanticLabel: 'Quantity',
        onChanged: enabled ? set : null,
        onChangeStart: (_) => probe.add('start'),
        onChangeEnd: (_) => probe.add('end'),
      ),
    ),
  ),
];

/// What fails today: disabled, a menu that is open closes in the build, and
/// for a frame its node is left without its rows, which Flutter asserts
/// against. Remove the line with the bug.
const _known = {('GlassPopUpButton', _End.disabled): 'a menu cannot be empty'};

void main() {
  for (final entry in [..._reporting, ...registry]) {
    if (entry.id.startsWith('reference.')) continue;
    if (entry.kind == Kind.overlay || entry.kind == Kind.display) continue;
    testWidgets('${entry.id} ends well under a finger or a key', (
      tester,
    ) async {
      for (final hold in _Hold.values) {
        for (final end in _End.values) {
          if (end == _End.disabled && !entry.canDisable) continue;
          final reason = await guarded(
            tester,
            () => _holdAndEnd(tester, entry, hold, end),
          );
          expect(
            reason,
            anyOf(isNull, _known[(entry.id, end)]),
            reason: '${hold.name}, ${end.name}',
          );
        }
      }
    });
  }
}

Future<void> _holdAndEnd(
  WidgetTester tester,
  Entry entry,
  _Hold hold,
  _End end,
) async {
  phone.apply(tester);
  final probe = Probe();
  final key = GlobalKey();
  Widget at(_End? end) => app(
    Entry(
      entry.id,
      covers: const [],
      kind: entry.kind,
      width: entry.width,
      height: entry.height,
      glassRoutes: entry.glassRoutes,
      build: (probe, {required enabled}) {
        if (end == _End.removed) return const SizedBox.square(dimension: 10);
        final control = KeyedSubtree(
          key: key,
          child: entry.build(probe, enabled: enabled),
        );
        return end == _End.moved
            ? Padding(padding: const EdgeInsets.all(1), child: control)
            : control;
      },
    ),
    probe,
    enabled: end != _End.disabled,
  );

  await tester.pumpWidget(at(null));
  await tester.pumpMotionFrames(30);
  TestGesture? finger;
  if (hold == _Hold.keys) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpMotionFrames(2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
  } else {
    finger = await tester.startGesture(
      tester.getCenter((entry.part ?? subject).first),
    );
    await tester.pumpMotionFrames(hold == _Hold.longPress ? 80 : 12);
    final step = switch (hold) {
      _Hold.dragAcross => const Offset(-8, 0),
      _Hold.dragDown => const Offset(0, 8),
      _ => null,
    };
    for (var i = 0; step != null && i < 6; i++) {
      await finger.moveBy(step);
      await tester.pumpMotionFrames(1);
    }
  }

  await tester.pumpWidget(at(end));
  await tester.pumpMotionFrames(12);
  if (finger == null) {
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
  } else {
    await finger.moveBy(const Offset(-5, 5));
    await finger.up();
  }
  await tester.pumpMotionFrames(30);
  await tester.pumpWidget(at(null));
  await tester.pumpMotionFrames(30);

  expect(
    probe.building,
    isEmpty,
    reason: 'a callback came while the tree was built, where setState throws',
  );
  if (probe.states case final states? when end != _End.removed) {
    expect(states, isNot(contains(WidgetState.pressed)));
    expect(states, isNot(contains(WidgetState.dragged)));
  }
}
