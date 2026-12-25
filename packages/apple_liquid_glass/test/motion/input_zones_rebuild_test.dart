// A control of many parts builds with its page, and its parts with it: what
// each costs where nothing of it changed, and that a change still arrives.

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/work_meter.dart';

const _days = 31;

final class _Values() extends Interaction {
  int adjusted = 0;

  @override
  Set<InputKind> get takes => const {InputKind.adjustment};

  @override
  bool accepts(PointerDownInput down) => false;

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is AdjustInput) adjusted++;
    return InteractionUpdate.none;
  }
}

void main() {
  late StateSetter build;
  late String Function(int day) labelOf;
  late List<Interaction> Function(int day) interactionsOf;
  late TextDirection direction;
  late NavigationMode navigation;
  late List<int> order;
  final presses = [
    for (var day = 0; day < _days; day++)
      <Interaction>[PressInteraction(onTap: (_) {})],
  ];

  Widget host() => StatefulBuilder(
    builder: (context, setState) {
      build = setState;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(navigationMode: navigation),
        child: Directionality(
          textDirection: direction,
          child: InputZones<int>(
            zones: [
              for (final day in order)
                InputZone(
                  id: day,
                  interactions: interactionsOf(day),
                  semantics: SemanticsProperties(
                    label: labelOf(day),
                    button: true,
                  ),
                ),
            ],
            frameOf: (day) =>
                InputZoneFrame(Rect.fromLTWH(day * 20, 0, 20, 40)),
            frames: const AlwaysStoppedAnimation(0),
            child: const SizedBox(width: 20.0 * _days, height: 40),
          ),
        ),
      );
    },
  );

  setUp(() {
    labelOf = (day) => 'Day $day';
    interactionsOf = (day) => presses[day];
    direction = TextDirection.ltr;
    navigation = NavigationMode.traditional;
    order = [for (var day = 0; day < _days; day++) day];
  });

  Future<void> show(WidgetTester tester) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (_, _) => FocusScope(
        autofocus: true,
        child: Align(alignment: Alignment.topLeft, child: host()),
      ),
    ),
  );

  testWidgets('parts that did not change build one widget each as their '
      'control does', (tester) async {
    await show(tester);
    await tester.pumpAndSettle();
    final meter = await WorkMeter.watch(() async {
      build(() {});
      await tester.pump();
    });
    expect(meter.rebuilt, hasLength(lessThan(_days + 10)));
  });

  testWidgets('a label that changed is read', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester);
    await tester.pumpAndSettle();
    build(() => labelOf = (day) => 'Tag $day');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Day 3'), findsNothing);
    expect(find.bySemanticsLabel('Tag 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a part that comes to take the keys of a value has them, the '
      'other way round where the text runs the other way', (tester) async {
    await show(tester);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    final values = _Values();
    final taken = [values];
    build(() => interactionsOf = (day) => day == 0 ? taken : presses[day]);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(values.adjusted, 1);
    build(() => direction = TextDirection.rtl);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(values.adjusted, 2);
  });

  testWidgets(
    'a value leaves the arrows up and down to the focus once the app is '
    'moved by arrows alone',
    (tester) async {
      final values = _Values();
      final taken = [values];
      interactionsOf = (day) => day == 0 ? taken : presses[day];
      await show(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(values.adjusted, 1);
      build(() => navigation = NavigationMode.directional);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(values.adjusted, 1);
    },
  );

  testWidgets('Tab goes through the parts in the order they have now', (
    tester,
  ) async {
    await show(tester);
    await tester.pumpAndSettle();
    build(() => order = order.reversed.toList());
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    final first = tester.binding.focusManager.primaryFocus!.debugLabel;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    final second = tester.binding.focusManager.primaryFocus!.debugLabel;
    expect([first, second], ['InputZone 30', 'InputZone 29']);
  });
}
