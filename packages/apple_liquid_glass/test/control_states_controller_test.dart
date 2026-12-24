import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Shows what [states] holds, rebuilt by a listener as an app's widget is.
class const _Beside(final WidgetStatesController states)
    extends StatefulWidget {
  @override
  State<_Beside> createState() => _BesideState();
}

class _BesideState() extends State<_Beside> {
  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.states.addListener(_changed);
  }

  @override
  void dispose() {
    widget.states.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(_named(widget.states.value));
}

String _named(Set<WidgetState> states) =>
    'on: ${([for (final state in states) state.toString()]..sort()).join(' ')}';

final _day = DateTime(2026, 10, 14, 9, 41);

void main() {
  void change(int? value) {}
  final controls = <String, Widget Function(bool on, WidgetStatesController)>{
    'a switch turned on': (on, states) =>
        GlassSwitch(value: on, statesController: states, onChanged: (_) {}),
    'a toggle turned on': (on, states) => GlassButton(
      isSelected: on,
      statesController: states,
      onPressed: () {},
      child: const Text('Go'),
    ),
    'a button enabled': (on, states) => GlassButton(
      statesController: states,
      onPressed: on ? () {} : null,
      child: const Text('Go'),
    ),
    'a segmented control enabled': (on, states) => GlassSegmentedControl<int>(
      groupValue: 0,
      statesController: states,
      onChanged: on ? change : null,
      segments: const [
        GlassSegment(value: 0, label: Text('Day')),
        GlassSegment(value: 1, label: Text('Week')),
      ],
    ),
    'a slider enabled': (on, states) => GlassSlider(
      value: 0.5,
      statesController: states,
      onChanged: on ? (_) {} : null,
    ),
    'a stepper enabled': (on, states) => GlassStepper(
      value: 1,
      statesController: states,
      onChanged: on ? (_) {} : null,
    ),
    'a field enabled': (on, states) =>
        GlassTextField(enabled: on, statesController: states),
    'a calendar enabled': (on, states) => GlassDatePicker(
      value: _day,
      statesController: states,
      onChanged: on ? (_) {} : null,
    ),
    'a bar item enabled': (on, states) => SizedBox(
      height: 400,
      child: GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'Add',
              statesController: states,
              onPressed: on ? () {} : null,
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    ),
    'a compact date picker enabled': (on, states) => GlassCompactDatePicker(
      value: _day,
      statesController: states,
      onChanged: on ? (_) {} : null,
    ),
    'time wheels enabled': (on, states) => GlassTimePicker(
      value: _day,
      statesController: states,
      onChanged: on ? (_) {} : null,
    ),
  };
  for (final MapEntry(key: name, value: control) in controls.entries) {
    for (final first in [true, false]) {
      testWidgets('$name in a build tells the widget '
          '${first ? 'before' : 'after'} it that listens', (tester) async {
        final states = WidgetStatesController();
        final on = ValueNotifier(false);
        addTearDown(states.dispose);
        addTearDown(on.dispose);
        final beside = _Beside(states);
        final built = ValueListenableBuilder(
          valueListenable: on,
          builder: (context, on, _) => control(on, states),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Column(children: first ? [beside, built] : [built, beside]),
          ),
        );
        await tester.pump();
        expect(find.text(_named(states.value)), findsOneWidget);
        final before = states.value;
        on.value = true;
        await tester.pump();
        expect(states.value, isNot(before));
        await tester.pump();
        expect(find.text(_named(states.value)), findsOneWidget);
      });
    }
  }

  for (final MapEntry(key: name, value: control) in {
    'a stepper': (WidgetStatesController states) => GlassStepper(
      value: 1,
      statesController: states,
      onChanged: (_) {},
    ),
    'a calendar': (WidgetStatesController states) => GlassDatePicker(
      value: _day,
      statesController: states,
      onChanged: (_) {},
    ),
    'a compact date picker': (WidgetStatesController states) =>
        GlassCompactDatePicker(
          value: _day,
          statesController: states,
          onChanged: (_) {},
        ),
    'a time picker': (WidgetStatesController states) => GlassTimePicker(
      value: _day,
      statesController: states,
      onChanged: (_) {},
    ),
  }.entries) {
    testWidgets('$name that leaves the tree under the mouse takes its hover '
        "along, and leaves the app's own states", (tester) async {
      final states = WidgetStatesController({WidgetState.error});
      addTearDown(states.dispose);
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Column(
            children: [
              _Beside(states),
              ValueListenableBuilder(
                valueListenable: shown,
                builder: (context, shown, _) => shown
                    ? KeyedSubtree(
                        key: const Key('control'),
                        child: control(states),
                      )
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('control'))));
      await tester.pump();
      expect(states.value, {WidgetState.error, WidgetState.hovered});
      shown.value = false;
      await tester.pump();
      expect(states.value, {WidgetState.error});
      await tester.pump();
      expect(find.text(_named(states.value)), findsOneWidget);
    });
  }

  testWidgets("a bar item leaves the app's own states on its controller", (
    tester,
  ) async {
    final states = WidgetStatesController({WidgetState.error});
    addTearDown(states.dispose);
    Widget app({required bool enabled}) => GlassTestApp(
      home: GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'Add',
              statesController: states,
              onPressed: enabled ? () {} : null,
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(app(enabled: false));
    expect(states.value, {WidgetState.error, WidgetState.disabled});
    await tester.pumpWidget(app(enabled: true));
    expect(states.value, {WidgetState.error});
  });

  testWidgets('an alert that opens with an action disabled tells the widget '
      "that listens on the action's controller", (tester) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) => Column(
            children: [
              _Beside(states),
              GlassButton(
                onPressed: () => showGlassAlert(
                  context: context,
                  title: const Text('Delete?'),
                  actions: [
                    GlassAlertAction(
                      value: 'delete',
                      enabled: false,
                      statesController: states,
                      child: const Text('Delete'),
                    ),
                    const GlassAlertAction(value: 'no', child: Text('No')),
                  ],
                ).ignore(),
                child: const Text('Ask'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ask'));
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(states.value, {WidgetState.disabled});
    expect(find.text(_named(states.value)), findsOneWidget);
  });

  testWidgets('a menu that opens with a row disabled, and closes, tells the '
      "widget that listens on the row's controller", (tester) async {
    final states = WidgetStatesController();
    final menu = GlassMenuController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            _Beside(states),
            GlassMenuAnchor(
              controller: menu,
              menuChildren: [
                GlassMenuItem(
                  title: 'Copy',
                  enabled: false,
                  statesController: states,
                ),
                GlassMenuItem(title: 'Paste', onPressed: () {}),
              ],
              child: const Text('More'),
            ),
          ],
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(states.value, {WidgetState.disabled});
    expect(find.text(_named(states.value)), findsOneWidget);
    menu.close();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(states.value, isEmpty);
    expect(find.text(_named(states.value)), findsOneWidget);
  });

  testWidgets('a button shows its own look in the build that changes it, and '
      "an app's own state stays on its controller", (tester) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    // An app that answers a state with one of its own, as it hears it.
    states.addListener(
      () => states.update(
        WidgetState.error,
        states.value.contains(WidgetState.selected),
      ),
    );
    final looks = <Set<WidgetState>>[];
    Widget app({required bool selected, WidgetStatesController? on}) =>
        GlassTestApp(
          home: RawGlassButton(
            isSelected: selected,
            statesController: on ?? states,
            onPressed: () {},
            builder: (context, details) {
              looks.add(details.states);
              return details.label;
            },
            child: const Text('Go'),
          ),
        );
    await tester.pumpWidget(app(selected: false));
    looks.clear();
    await tester.pumpWidget(app(selected: true));
    expect(looks.first, {WidgetState.selected});
    expect(states.value, {WidgetState.selected, WidgetState.error});
    await tester.pump();
    expect(looks.last, {WidgetState.selected, WidgetState.error});

    final other = WidgetStatesController({WidgetState.scrolledUnder});
    addTearDown(other.dispose);
    await tester.pumpWidget(app(selected: true, on: other));
    expect(other.value, {WidgetState.scrolledUnder, WidgetState.selected});
    expect(looks.last, {WidgetState.scrolledUnder, WidgetState.selected});

    final finger = await tester.startGesture(tester.getCenter(find.text('Go')));
    await tester.pump(glassPumpStep);
    expect(other.value, contains(WidgetState.pressed));
    expect(looks.last, contains(WidgetState.pressed));
    await tester.pumpWidget(const SizedBox());
    await finger.up();
    await tester.pump();
    expect(other.value, isNot(contains(WidgetState.pressed)));
  });

  testWidgets("an app's own selected stays on its controller after a control "
      'that said the same of itself has left it', (tester) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    Widget app(int key, {required bool selected}) => GlassTestApp(
      home: GlassButton(
        key: ValueKey(key),
        isSelected: selected,
        statesController: states,
        onPressed: () {},
        child: const Text('Go'),
      ),
    );
    await tester.pumpWidget(app(0, selected: true));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(1, selected: false));
    await tester.pump();
    expect(states.value, isEmpty, reason: 'what the first said of itself');
    states.update(WidgetState.selected, true);
    await tester.pump();
    await tester.pumpWidget(app(2, selected: false));
    await tester.pump();
    expect(states.value, {WidgetState.selected});
  });
}
