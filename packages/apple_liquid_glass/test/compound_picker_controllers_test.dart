import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => GlassScope(
    renderer: const FlatGlassRenderer(),
    child: Center(child: child),
  ),
);

/// One compound picker under test: how it is built with the controllers,
/// the text of a row of its first wheel and of its second.
typedef _Picker = ({
  String name,
  Widget Function({
    FocusNode? focusNode,
    bool autofocus,
    WidgetStatesController? statesController,
    bool enabled,
  })
  build,
  String first,
  String second,
});

final _pickers = <_Picker>[
  (
    name: 'GlassTimePicker',
    build:
        ({
          focusNode,
          autofocus = false,
          statesController,
          enabled = true,
        }) => GlassTimePicker(
          value: DateTime(2026, 10, 3, 9, 41),
          use24HourFormat: true,
          focusNode: focusNode,
          autofocus: autofocus,
          statesController: statesController,
          onChanged: enabled ? (_) {} : null,
        ),
    first: '09',
    second: '41',
  ),
  (
    name: 'GlassCountDownPicker',
    build:
        ({
          focusNode,
          autofocus = false,
          statesController,
          enabled = true,
        }) => GlassCountDownPicker(
          value: const Duration(hours: 2, minutes: 15),
          focusNode: focusNode,
          autofocus: autofocus,
          statesController: statesController,
          onChanged: enabled ? (_) {} : null,
        ),
    first: '2',
    second: '15',
  ),
  (
    name: 'GlassMonthYearPicker',
    build:
        ({
          focusNode,
          autofocus = false,
          statesController,
          enabled = true,
        }) => GlassMonthYearPicker(
          value: DateTime(2026, 10),
          focusNode: focusNode,
          autofocus: autofocus,
          statesController: statesController,
          onChanged: enabled ? (_) {} : null,
        ),
    first: 'October',
    second: '2026',
  ),
];

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 10),
);

void main() {
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final picker in _pickers) {
    group(picker.name, () {
      testWidgets('its focus node is the first wheel, and Tab goes on to '
          'the next', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final states = WidgetStatesController();
        addTearDown(states.dispose);
        await tester.pumpWidget(
          _app(picker.build(focusNode: focus, statesController: states)),
        );
        expect(states.value, isEmpty);
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(states.value, {WidgetState.focused});
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focus.hasFocus, isFalse);
        expect(states.value, {WidgetState.focused});
        focus.requestFocus();
        await tester.pump();
        focus.unfocus();
        await tester.pump();
        expect(states.value, isEmpty);
      });

      testWidgets('autofocus focuses the first wheel', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        await tester.pumpWidget(
          _app(picker.build(focusNode: focus, autofocus: true)),
        );
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
      });

      testWidgets('its states show disabled without onChanged and keep what '
          'the app writes', (tester) async {
        final states = WidgetStatesController({WidgetState.selected});
        addTearDown(states.dispose);
        await tester.pumpWidget(
          _app(picker.build(statesController: states, enabled: false)),
        );
        await tester.pump();
        expect(states.value, {WidgetState.selected, WidgetState.disabled});
        await tester.pumpWidget(_app(picker.build(statesController: states)));
        await tester.pump();
        expect(states.value, {WidgetState.selected});
      });

      testWidgets('its states show hovered over any wheel', (tester) async {
        final states = WidgetStatesController();
        addTearDown(states.dispose);
        await tester.pumpWidget(_app(picker.build(statesController: states)));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.text(picker.second).last));
        await tester.pump();
        expect(states.value, contains(WidgetState.hovered));
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        expect(states.value, isNot(contains(WidgetState.hovered)));
      });

      testWidgets('its states show dragged while a finger drags a wheel, not '
          'through the glide after it', (tester) async {
        final states = WidgetStatesController();
        addTearDown(states.dispose);
        await tester.pumpWidget(_app(picker.build(statesController: states)));
        final gesture = await tester.startGesture(
          tester.getCenter(find.text(picker.second).last),
        );
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 20));
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 20));
        expect(states.value, contains(WidgetState.dragged));
        await gesture.up();
        await tester.pump();
        expect(states.value, isNot(contains(WidgetState.dragged)));
        await _settle(tester);
        expect(states.value, isEmpty);
      });
    });
  }

  testWidgets("a time picker's states follow it from 24 to 12 hours", (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    Widget time({required bool use24}) => GlassTimePicker(
      value: DateTime(2026, 10, 3, 9, 41),
      use24HourFormat: use24,
      focusNode: focus,
      statesController: states,
      onChanged: (_) {},
    );
    await tester.pumpWidget(_app(time(use24: true)));
    await tester.pumpWidget(_app(time(use24: false)));
    focus.requestFocus();
    await tester.pump();
    expect(states.value, {WidgetState.focused});
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(states.value, {WidgetState.focused});
    }
  });
}
