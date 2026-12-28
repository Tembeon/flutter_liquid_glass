import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _place = Key('control');

/// What a finger does before it goes along the row.
enum _Landing({
  required final PointerDeviceKind kind,
  required final int rests,
  final bool scrolls = true,
}) {
  quick(kind: PointerDeviceKind.touch, rests: 1),
  rested(kind: PointerDeviceKind.touch, rests: 14),
  outsideAList(kind: PointerDeviceKind.touch, rests: 1, scrolls: false),
  mouse(kind: PointerDeviceKind.mouse, rests: 14),
}

typedef _Control = Widget Function(ValueChanged<Object> say);

typedef _End = ({GlassSwipeSide? open, List<Object> said, double scrolled});

Widget _answers(
  ValueChanged<Object> say, {
  int? selected,
  bool momentary = false,
  bool drags = false,
  Map<int, ValueListenable<double>>? shares,
}) => RawGlassSelector(
  itemCount: 3,
  selectedIndex: selected,
  onChanged: say,
  onReselected: momentary ? null : say,
  layout: SegmentedSelectorLayout(
    momentary: momentary,
    allowsContinuousInteraction: drags,
  ),
  itemBuilder: (_, item) {
    shares?[item.index] = item.lensShare;
    return SizedBox(
      height: 44,
      child: Center(child: Text('Answer ${item.index}')),
    );
  },
  builder: (_, details) => Stack(
    children: [
      Positioned.fill(child: GlassSelectorBody(details: details)),
      details.items(lens: GlassSelectorLens(details: details)),
    ],
  ),
);

Widget _segments(ValueChanged<Object> say, {bool drags = false}) =>
    GlassSegmentedControl<int>(
      segments: const [
        GlassSegment(value: 0, label: Text('A')),
        GlassSegment(value: 1, label: Text('B')),
        GlassSegment(value: 2, label: Text('C')),
      ],
      value: 2,
      onChanged: say,
      allowsContinuousInteraction: drags,
    );

Widget _button(ValueChanged<Object> say) => GlassButton(
  onPressed: () => say('pressed'),
  child: const SizedBox(width: 200, child: Text('Reply')),
);

Widget _switch(ValueChanged<Object> say) =>
    GlassSwitch(value: true, onChanged: say);

Widget _stepper(ValueChanged<Object> say) =>
    GlassStepper(value: 5, max: 10, onChanged: say);

Widget _momentary(ValueChanged<Object> say) => GlassSegmentedControl.momentary(
  segments: const [
    GlassSegment(value: 0, label: Text('A')),
    GlassSegment(value: 1, label: Text('B')),
    GlassSegment(value: 2, label: Text('C')),
  ],
  onChanged: say,
);

void main() {
  Future<_End> drag(
    WidgetTester tester,
    _Control control, {
    required Offset by,
    double at = 0.8,
    _Landing landing = _Landing.quick,
    TextDirection direction = TextDirection.ltr,
    GlassContinuityProbe? probe,
  }) async {
    final said = <Object>[];
    final swipe = GlassSwipeActionsController();
    final scroll = ScrollController();
    addTearDown(swipe.dispose);
    addTearDown(scroll.dispose);
    final row = GlassSwipeActions(
      controller: swipe,
      trailing: [
        GlassSwipeAction(title: 'Archive', onPressed: () {}),
        GlassSwipeAction(title: 'Reply', onPressed: () {}),
      ],
      child: Center(
        heightFactor: 2,
        child: SizedBox(
          width: 330,
          child: Center(
            heightFactor: 1,
            child: KeyedSubtree(key: _place, child: control(said.add)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        textDirection: direction,
        home: landing.scrolls
            ? ListView(
                controller: scroll,
                children: [row, const SizedBox(height: 3000)],
              )
            : Align(alignment: Alignment.topCenter, child: row),
      ),
    );
    await tester.settleMotion();
    final rect = tester.getRect(find.byKey(_place));
    final along = rect.width * at;
    final finger = await tester.startGesture(
      Offset(
        direction == TextDirection.ltr ? rect.left + along : rect.right - along,
        rect.center.dy,
      ),
      kind: landing.kind,
    );
    await tester.pumpMotionFrames(landing.rests);
    probe?.sample();
    final step =
        Offset(
          direction == TextDirection.ltr ? by.dx : -by.dx,
          by.dy,
        ) /
        12;
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(step);
      await tester.pump(glassPumpStep);
      probe?.sample(driven: step.distance);
    }
    final end = (
      open: swipe.openSide,
      said: said,
      scrolled: landing.scrolls ? scroll.offset : 0.0,
    );
    await finger.up();
    await probe?.pump(60);
    await tester.settleMotion();
    return end;
  }

  const sideways = Offset(-96, 0);

  final letsGo = <String, (_Control, double)>{
    'the selected item of a selector that only taps': (
      (say) => _answers(say, selected: 2),
      0.8,
    ),
    'another item of a selector that only taps': (
      (say) => _answers(say, selected: 0),
      0.8,
    ),
    'a selector that only taps and shows no selection': (_answers, 0.8),
    'a segmented control that only taps': (_segments, 0.8),
    'a button': (_button, 0.8),
    'a stepper': (_stepper, 0.75),
  };
  for (final MapEntry(key: name, value: (control, at)) in letsGo.entries) {
    testWidgets('a swipe of the row begins on $name, which hears of no tap', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final landing in _Landing.values) {
          final reason = '${landing.name}, ${direction.name}';
          final end = await drag(
            tester,
            control,
            by: sideways,
            at: at,
            landing: landing,
            direction: direction,
          );
          expect(end.open, GlassSwipeSide.trailing, reason: reason);
          expect(end.said, isEmpty, reason: reason);
        }
      }
    });

    testWidgets('a finger that rested on $name does not scroll the list', (
      tester,
    ) async {
      final end = await drag(
        tester,
        control,
        by: const Offset(0, -96),
        at: at,
        landing: _Landing.rested,
      );
      expect(end.scrolled, 0);
      expect(end.open, isNull);
    });
  }

  final keeps = <String, (_Control, double)>{
    'the selected item of a selector': (
      (say) => _answers(say, selected: 2, drags: true),
      0.8,
    ),
    'another item of a selector': (
      (say) => _answers(say, selected: 0, drags: true),
      0.8,
    ),
    'a segmented control': ((say) => _segments(say, drags: true), 0.8),
    "a slider's thumb": (
      (say) => GlassSlider(value: 0.8, onChanged: say),
      0.78,
    ),
  };
  for (final MapEntry(key: name, value: (control, at)) in keeps.entries) {
    testWidgets('$name keeps the finger that drags it along the row', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final landing in _Landing.values) {
          final reason = '${landing.name}, ${direction.name}';
          final end = await drag(
            tester,
            control,
            by: sideways,
            at: at,
            landing: landing,
            direction: direction,
          );
          expect(end.open, isNull, reason: reason);
        }
      }
      final down = await drag(
        tester,
        control,
        by: const Offset(0, -96),
        at: at,
        landing: _Landing.rested,
      );
      expect(down.scrolled, 0);
    });
  }

  testWidgets('a page control keeps a finger that scrubs it, and leaves the '
      'row one that does not rest', (tester) async {
    for (final axis in [AxisDirection.right, AxisDirection.down]) {
      Widget dots(ValueChanged<Object> say) => GlassPageControl(
        count: 6,
        page: 3,
        direction: axis,
        onChanged: say,
      );
      final quick = await drag(tester, dots, by: sideways, at: 0.5);
      expect(quick.open, GlassSwipeSide.trailing, reason: axis.name);
      expect(quick.said, isEmpty, reason: axis.name);
      final rested = await drag(
        tester,
        dots,
        by: sideways,
        at: 0.5,
        landing: _Landing.rested,
      );
      expect(rested.open, isNull, reason: axis.name);
    }
  });

  testWidgets('a switch leaves the row a finger that does not rest, and hears '
      'of no toggle', (tester) async {
    for (final direction in TextDirection.values) {
      for (final landing in _Landing.values) {
        final reason = '${landing.name}, ${direction.name}';
        final end = await drag(
          tester,
          _switch,
          by: sideways,
          at: 0.6,
          landing: landing,
          direction: direction,
        );
        final rests = landing.rests > 1;
        expect(
          end.open,
          rests ? isNull : GlassSwipeSide.trailing,
          reason: reason,
        );
        expect(end.said, rests ? [false] : isEmpty, reason: reason);
      }
      final down = await drag(
        tester,
        _switch,
        by: const Offset(0, -96),
        at: 0.6,
        landing: _Landing.rested,
        direction: direction,
      );
      expect(down.scrolled, 0);
    }
  });

  testWidgets('a momentary segmented control calls its segment and leaves the '
      'finger to the row', (tester) async {
    for (final direction in TextDirection.values) {
      for (final landing in _Landing.values) {
        final reason = '${landing.name}, ${direction.name}';
        final end = await drag(
          tester,
          _momentary,
          by: sideways,
          landing: landing,
          direction: direction,
        );
        expect(end.open, GlassSwipeSide.trailing, reason: reason);
        expect(end.said, [2], reason: reason);
      }
    }
  });

  testWidgets('a control that leaves its finger to a swipe has it toward a '
      'side with no actions', (tester) async {
    for (final direction in TextDirection.values) {
      final toggled = await drag(
        tester,
        (say) => GlassSwitch(value: false, onChanged: say),
        by: -sideways,
        at: 0.4,
        direction: direction,
      );
      expect(toggled.open, isNull, reason: direction.name);
      expect(toggled.said, [true], reason: direction.name);
      final stepped = await drag(
        tester,
        _stepper,
        by: const Offset(40, 0),
        at: 0.2,
        direction: direction,
      );
      expect(stepped.open, isNull, reason: direction.name);
      expect(stepped.said, [6], reason: direction.name);
    }
  });

  testWidgets('a menu keeps the finger that rested on its button, and one '
      'that did not swipes the row', (tester) async {
    Widget menu(ValueChanged<Object> say) => GlassMenuAnchor(
      onOpen: () => say('opened'),
      menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
      builder: (_, controller, _) =>
          GlassButton(onPressed: controller.open, child: const Text('More')),
    );
    final quick = await drag(tester, menu, by: sideways);
    expect(quick.open, GlassSwipeSide.trailing);
    expect(quick.said, isEmpty);
    final rested = await drag(
      tester,
      menu,
      by: sideways,
      landing: _Landing.rested,
    );
    expect(rested.open, isNull);
    expect(rested.said, ['opened']);
  });

  testWidgets('a finger that goes toward a side with no actions stays with the '
      'control', (tester) async {
    for (final direction in TextDirection.values) {
      for (final landing in [_Landing.rested, _Landing.mouse]) {
        final end = await drag(
          tester,
          (say) => _answers(say, selected: 2),
          by: -sideways,
          at: 0.2,
          landing: landing,
          direction: direction,
        );
        final reason = '${landing.name}, ${direction.name}';
        expect(end.open, isNull, reason: reason);
        expect(end.said, [1], reason: reason);
      }
    }
  });

  testWidgets('nothing jumps as the row takes the finger from a lens it lifted '
      'or a button it pressed', (tester) async {
    for (final control in <_Control>[
      (say) => _answers(say, selected: 2),
      (say) => _answers(say, selected: 0),
      _segments,
      _button,
      _stepper,
    ]) {
      final probe = GlassContinuityProbe(tester);
      final end = await drag(
        tester,
        control,
        by: sideways,
        landing: _Landing.rested,
        probe: probe,
      );
      expect(end.open, GlassSwipeSide.trailing);
      expect(probe.takeJumps(), isEmpty);
    }
    final probe = GlassContinuityProbe(tester);
    final end = await drag(
      tester,
      _switch,
      by: sideways,
      at: 0.6,
      probe: probe,
    );
    expect(end.open, GlassSwipeSide.trailing);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a button is pressed by a finger that moves less than a swipe', (
    tester,
  ) async {
    for (final landing in _Landing.values) {
      final said = <Object>[];
      await drag(
        tester,
        (say) => _button((value) {
          say(value);
          said.add(value);
        }),
        by: const Offset(-20, 0),
        landing: landing,
      );
      expect(said, ['pressed'], reason: landing.name);
    }
  });

  testWidgets('the lens of a selector that only taps stays on its item under a '
      'finger, and the release selects the item under it', (tester) async {
    for (final reduced in [false, true]) {
      for (final (from, to, said) in [(0, 2, 2), (2, 0, 0), (1, 2, 2)]) {
        final heard = <Object>[];
        final shares = <int, ValueListenable<double>>{};
        await tester.pumpWidget(
          GlassTestApp(
            key: UniqueKey(),
            traits: GlassTraitsOverrideData(reduceMotion: reduced),
            home: Center(
              child: SizedBox(
                width: 330,
                child: _answers(heard.add, selected: from, shares: shares),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final reason = 'from $from to $to, Reduce Motion: $reduced';
        final start = tester.getCenter(find.text('Answer $from').first);
        final end = tester.getCenter(find.text('Answer $to').first);
        final finger = await tester.startGesture(start);
        await tester.pumpMotionFrames(12);
        for (var i = 0; i < 12; i++) {
          await finger.moveBy((end - start) / 12);
          await tester.pump(glassPumpStep);
          expect(shares[from]!.value, 1, reason: reason);
        }
        expect(heard, isEmpty, reason: reason);
        await finger.up();
        await tester.settleMotion();
        expect(heard, [said], reason: reason);
        expect(shares[from]!.value, 1, reason: reason);
      }
    }
  });
}
