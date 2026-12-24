import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _region({
  required Key key,
  required FocusNode focus,
  WidgetStatesController? states,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: InputRegion(
      key: key,
      interactions: [PressInteraction()],
      focusNode: focus,
      statesController: states,
      child: const SizedBox(width: 80, height: 40),
    ),
  ),
);

class const _Control({
  required final FocusNode focus,
  final bool on = false,
  final WidgetStatesController? statesController,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Control> createState() => _ControlState();
}

class _ControlState() extends State<_Control> with ControlStates {
  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: [PressInteraction()],
    focusNode: widget.focus,
    statesController: widgetStates,
    states: {if (widget.on) WidgetState.selected},
    child: withStates(
      (context, states) => Text(
        states.contains(WidgetState.focused)
            ? 'focused'
            : states.contains(WidgetState.selected)
            ? 'on'
            : 'plain',
        textDirection: TextDirection.ltr,
      ),
    ),
  );
}

void main() {
  late FocusNode focus;
  late WidgetStatesController states;

  setUp(() {
    focus = FocusNode();
    states = WidgetStatesController();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });

  tearDown(() {
    states.dispose();
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('what stands in a region keeps its state and the focus as the '
      'region comes to bind a key and binds none again', (tester) async {
    addTearDown(focus.dispose);
    var opened = 0;
    Future<void> show({required bool menu}) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InputRegion(
          interactions: [
            PressInteraction(),
            if (menu) SecondaryClickInteraction(onClick: (_, _) => opened++),
          ],
          focusNode: focus,
          child: StatefulBuilder(
            key: const ValueKey('child'),
            builder: (context, setState) => const SizedBox(height: 40),
          ),
        ),
      ),
    );
    final child = find.byKey(const ValueKey('child'));
    await show(menu: false);
    expect(find.byType(Shortcuts), findsNothing);
    focus.requestFocus();
    await tester.pump();
    final state = tester.state(child);
    await show(menu: true);
    await tester.pump();
    expect(find.byType(Shortcuts), findsOneWidget);
    expect(tester.state(child), same(state));
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    expect(opened, 1);
    await show(menu: false);
    await tester.pump();
    expect(find.byType(Shortcuts), findsNothing);
    expect(tester.state(child), same(state));
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets('a region rebuilt under a new key with the same focus node and '
      'states controller still shows its focus, and lets go of it', (
    tester,
  ) async {
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _region(key: const ValueKey(1), focus: focus, states: states),
    );
    focus.requestFocus();
    await tester.pump();
    expect(states.value, {WidgetState.focused});

    await tester.pumpWidget(
      _region(key: const ValueKey(2), focus: focus, states: states),
    );
    expect(focus.hasFocus, isTrue);
    expect(states.value, {WidgetState.focused});
    await tester.pump();
    expect(states.value, {WidgetState.focused});

    focus.unfocus();
    await tester.pump();
    expect(states.value, isEmpty);
  });

  testWidgets('a press the old region held is taken off, its focus is not', (
    tester,
  ) async {
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _region(key: const ValueKey(1), focus: focus, states: states),
    );
    focus.requestFocus();
    await tester.pump();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(InputRegion)),
    );
    await tester.pump();
    expect(states.value, {WidgetState.focused, WidgetState.pressed});
    await tester.pumpWidget(
      _region(key: const ValueKey(2), focus: focus, states: states),
    );
    await tester.pump();
    expect(states.value, {WidgetState.focused});
    await gesture.up();
    await tester.pump();
    expect(states.value, {WidgetState.focused});
  });

  testWidgets('a control rebuilt under a new key shows the focus its node '
      'keeps, on its look and on the controller of the app', (tester) async {
    addTearDown(focus.dispose);
    Widget app(int key) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: _Control(
          key: ValueKey(key),
          focus: focus,
          statesController: states,
        ),
      ),
    );
    await tester.pumpWidget(app(1));
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(find.text('focused'), findsOneWidget);
    await tester.pumpWidget(app(2));
    expect(find.text('focused'), findsOneWidget);
    await tester.pump();
    expect(find.text('focused'), findsOneWidget);
    expect(states.value, {WidgetState.focused});
    focus.unfocus();
    await tester.pump();
    await tester.pump();
    expect(find.text('plain'), findsOneWidget);
    expect(states.value, isEmpty);
  });

  testWidgets('a region given another focus node shows that node’s focus', (
    tester,
  ) async {
    addTearDown(focus.dispose);
    final other = FocusNode();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      _region(key: const ValueKey(1), focus: focus, states: states),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.pumpWidget(
      _region(key: const ValueKey(1), focus: other, states: states),
    );
    await tester.pump();
    expect(other.hasFocus, isFalse);
    expect(states.value, isEmpty);
    other.requestFocus();
    await tester.pump();
    expect(states.value, {WidgetState.focused});
  });

  testWidgets('a control in the place of another, or back after it left, says '
      'of itself only what it says, and leaves what the app put there', (
    tester,
  ) async {
    addTearDown(focus.dispose);
    states.value = {WidgetState.error};
    Widget app(int? key, {required bool on}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: key == null
            ? null
            : _Control(
                key: ValueKey(key),
                focus: focus,
                on: on,
                statesController: states,
              ),
      ),
    );
    Future<void> show(int? key, {required bool on}) async {
      await tester.pumpWidget(app(key, on: on));
      if (key != null) {
        expect(find.text(on ? 'on' : 'plain'), findsOneWidget);
        await tester.pump();
        expect(find.text(on ? 'on' : 'plain'), findsOneWidget);
        expect(states.value, {WidgetState.error, if (on) WidgetState.selected});
      }
    }

    await show(1, on: true);
    await show(2, on: false);
    await show(3, on: true);
    await show(null, on: false);
    await tester.pump();
    await show(4, on: false);
  });

  testWidgets('a zone whose host is rebuilt under a new key still shows the '
      'focus its node keeps', (tester) async {
    addTearDown(focus.dispose);
    final controller = InputZonesController<int>();
    addTearDown(controller.dispose);
    final frames = ValueNotifier(0);
    addTearDown(frames.dispose);
    Widget app(int key) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 80,
          height: 40,
          child: InputZones<int>(
            key: ValueKey(key),
            controller: controller,
            zones: [
              InputZone(
                id: 0,
                focusNode: focus,
                interactions: [PressInteraction()],
              ),
            ],
            frameOf: (_) => const InputZoneFrame(Rect.fromLTWH(0, 0, 80, 40)),
            frames: frames,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(1));
    focus.requestFocus();
    await tester.pump();
    expect(controller.states(0).value, {WidgetState.focused});
    await tester.pumpWidget(app(2));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(controller.states(0).value, {WidgetState.focused});
    expect(controller.focusedZone, 0);
  });
}
