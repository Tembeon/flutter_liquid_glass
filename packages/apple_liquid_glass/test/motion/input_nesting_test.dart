import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Center(child: child),
);

/// A row that activates, with a switch inside it that activates too: the
/// shape of a pressable list row in a swipe container, or a switch in a
/// pressable row.
class const _Nested({
  required final FocusNode outerFocus,
  required final FocusNode innerFocus,
  required final List<String> log,
}) extends StatefulWidget {
  @override
  State<_Nested> createState() => _NestedState();
}

class _NestedState() extends State<_Nested> {
  late final _outer = [PressInteraction(onTap: (t) => widget.log.add('row'))];
  late final _inner = [
    PressInteraction(onTap: (t) => widget.log.add('switch')),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _outer,
    focusNode: widget.outerFocus,
    child: SizedBox(
      width: 200,
      height: 60,
      child: Center(
        child: InputRegion(
          interactions: _inner,
          focusNode: widget.innerFocus,
          child: const SizedBox(width: 50, height: 30),
        ),
      ),
    ),
  );
}

/// Claims nothing and says nothing of a cancel, as an app's own may.
final class _Quiet() extends Interaction {
  @override
  InteractionUpdate handle(InteractionInput input) => InteractionUpdate.none;
}

class _Member(final List<String> log) extends GestureArenaMember {
  @override
  void acceptGesture(int pointer) => log.add('won');

  @override
  void rejectGesture(int pointer) => log.add('lost');
}

void main() {
  testWidgets('a touch the system cancels leaves no gesture arena behind', (
    tester,
  ) async {
    final log = <String>[];
    Widget region(Widget child) => InputRegion(
      interactions: [_Quiet()],
      child: child,
    );
    await tester.pumpWidget(
      _app(region(region(const SizedBox(width: 50, height: 30)))),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SizedBox)),
      pointer: 7,
    );
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.cancel();
    await tester.pump();
    // An arena still there would take no member more.
    final arena = tester.binding.gestureArena;
    arena
      ..add(7, _Member(log))
      ..close(7);
    await tester.pump();
    expect(log, ['won']);
  });

  group('nested activation', () {
    late FocusNode outer;
    late FocusNode inner;

    setUp(() {
      outer = FocusNode(debugLabel: 'row');
      inner = FocusNode(debugLabel: 'switch');
    });

    tearDown(() {
      outer.dispose();
      inner.dispose();
    });

    testWidgets('Space and Enter activate the focused inner region, not the '
        'one around it', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(_Nested(outerFocus: outer, innerFocus: inner, log: log)),
      );
      inner.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(log, ['switch', 'switch']);

      outer.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(log, ['switch', 'switch', 'row']);
    });

    testWidgets('an app override above both still hears the inner '
        'activation, and its calling action reaches the inner region', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          Actions(
            actions: {ActivateIntent: _Logging(log)},
            child: _Nested(outerFocus: outer, innerFocus: inner, log: log),
          ),
        ),
      );
      inner.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(log, ['app', 'switch']);
    });

    testWidgets('a focused zone inside a region activates itself', (
      tester,
    ) async {
      final log = <String>[];
      final zones = InputZonesController<int>();
      addTearDown(zones.dispose);
      final frames = ValueNotifier(0);
      addTearDown(frames.dispose);
      final rowPress = [PressInteraction(onTap: (t) => log.add('row'))];
      final zonePress = [PressInteraction(onTap: (t) => log.add('zone'))];
      await tester.pumpWidget(
        _app(
          InputRegion(
            interactions: rowPress,
            focusNode: outer,
            child: InputZones<int>(
              zones: [InputZone(id: 0, interactions: zonePress)],
              frameOf: (id) =>
                  const InputZoneFrame(Rect.fromLTWH(10, 10, 40, 40)),
              frames: frames,
              controller: zones,
              child: const SizedBox(width: 200, height: 60),
            ),
          ),
        ),
      );
      zones.requestFocus(0);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(log, ['zone']);
      outer.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(log, ['zone', 'row']);
    });

    testWidgets('the value keys step an adjustable region only while it has '
        'the focus, not while a region inside it does', (tester) async {
      final log = <String>[];
      final adjust = [
        CommandInteraction(onAdjust: (input) => log.add('${input.command}')),
      ];
      final press = [PressInteraction(onTap: (t) => log.add('inner'))];
      await tester.pumpWidget(
        _app(
          InputRegion(
            interactions: adjust,
            focusNode: outer,
            child: SizedBox(
              width: 200,
              height: 60,
              child: Center(
                child: InputRegion(
                  interactions: press,
                  focusNode: inner,
                  child: const SizedBox(width: 50, height: 30),
                ),
              ),
            ),
          ),
        ),
      );
      inner.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(log, isEmpty);
      outer.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(log, ['${ValueCommand.increase}']);
    });
  });
}

/// An app's override that logs, then runs what it overrides.
class _Logging(final List<String> log) extends Action<ActivateIntent> {
  @override
  Object? invoke(ActivateIntent intent) {
    log.add('app');
    return callingAction?.invoke(intent);
  }
}
