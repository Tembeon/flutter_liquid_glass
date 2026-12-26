import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A control under a finger: where the finger lands from the control's middle,
/// where it goes, and how the control says what it did.
typedef _Held = ({
  Widget Function(void Function(Object told) tell) build,
  Offset at,
  Offset by,
  bool glides,
});

class const _Follows<T>(
  final T first,
  final Widget Function(T value, ValueChanged<T> set) build,
) extends StatefulWidget {
  @override
  State<_Follows<T>> createState() => _FollowsState<T>();
}

class _FollowsState<T>() extends State<_Follows<T>> {
  late T _value = widget.first;

  @override
  Widget build(BuildContext context) =>
      widget.build(_value, (value) => setState(() => _value = value));
}

final Map<String, _Held> _controls = {
  'a stepper': (
    build: (tell) => _Follows<double>(
      50,
      (value, set) => GlassStepper(
        value: value,
        onChanged: (next) {
          tell(next);
          set(next);
        },
      ),
    ),
    at: const Offset(20, 0),
    by: Offset.zero,
    glides: false,
  ),
  'a button that repeats': (
    build: (tell) => GlassButton(
      onPressed: () => tell('pressed'),
      autorepeat: true,
      child: const Text('More'),
    ),
    at: Offset.zero,
    by: Offset.zero,
    glides: false,
  ),
  'a row with a long press': (
    build: (tell) => GlassListSection(
      children: [
        GlassListRow(
          title: const Text('Row'),
          onPressed: () => tell('pressed'),
          onLongPress: () => tell('long'),
        ),
      ],
    ),
    at: Offset.zero,
    by: Offset.zero,
    glides: false,
  ),
  'a context menu': (
    build: (tell) => GlassContextMenu(
      onOpen: () => tell('opened'),
      menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
      child: const SizedBox(width: 120, height: 80),
    ),
    at: Offset.zero,
    by: Offset.zero,
    glides: false,
  ),
  'a slider': (
    build: (tell) => _Follows<double>(
      0.5,
      (value, set) => GlassSlider(
        value: value,
        onChanged: (next) {
          tell(next);
          set(next);
        },
      ),
    ),
    at: Offset.zero,
    by: const Offset(40, 0),
    glides: true,
  ),
  'a switch': (
    build: (tell) => _Follows<bool>(
      false,
      (value, set) => GlassSwitch(
        value: value,
        onChanged: (next) {
          tell(next);
          set(next);
        },
      ),
    ),
    at: Offset.zero,
    by: const Offset(20, 0),
    glides: false,
  ),
  'a page control': (
    build: (tell) => _Follows<int>(
      2,
      (page, set) => GlassPageControl(
        count: 30,
        page: page,
        onChanged: (next) {
          tell(next);
          set(next);
        },
      ),
    ),
    at: Offset.zero,
    by: const Offset(60, 0),
    glides: false,
  ),
  'a wheel': (
    build: (tell) => SizedBox(
      height: 216,
      child: _Follows<int>(
        3,
        (row, set) => GlassPicker(
          columns: [
            GlassPickerColumn(
              titles: [for (var i = 0; i < 40; i++) '$i'],
              value: row,
              onChanged: (next) {
                tell(next);
                set(next);
              },
            ),
          ],
        ),
      ),
    ),
    at: Offset.zero,
    by: const Offset(0, -60),
    glides: true,
  ),
  'a row that reorders': (
    build: (tell) => GlassListEditing(
      editing: true,
      child: GlassListSection(
        ids: const [0, 1, 2, 3],
        onReorderItem: (from, to) => tell((from, to)),
        children: [
          for (var i = 0; i < 4; i++)
            GlassListRow(
              id: i,
              title: Text('Row $i'),
              accessories: const [GlassListAccessory.reorder()],
            ),
        ],
      ),
    ),
    at: const Offset(145, -20),
    by: const Offset(0, 60),
    glides: false,
  ),
};

void main() {
  Future<List<Object>> show(
    WidgetTester tester,
    _Held held,
    ValueNotifier<bool> shown,
  ) async {
    final told = <Object>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, shows, child) => Offstage(
            offstage: !shows,
            child: TickerMode(enabled: shows, child: child!),
          ),
          child: Center(
            child: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KeyedSubtree(
                    key: const Key('held'),
                    child: held.build(told.add),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    return told;
  }

  Future<void> drag(TestGesture finger, WidgetTester tester, Offset by) async {
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(by / 5);
      await tester.pumpMotionFrames(1);
    }
  }

  for (final MapEntry(key: name, value: held) in _controls.entries) {
    testWidgets('$name whose page is hidden under the finger does nothing '
        'more, there or as the finger lifts or the page comes back', (
      tester,
    ) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      final told = await show(tester, held, shown);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('held'))) + held.at,
      );
      await tester.pumpMotionFrames(12);
      await drag(finger, tester, held.by);
      shown.value = false;
      await tester.pumpMotionFrames(2);
      told.clear();
      await tester.pumpMotionFrames(160);
      await drag(finger, tester, held.by);
      await finger.up();
      await tester.pumpMotionFrames(120);
      expect(told, isEmpty);
      shown.value = true;
      await tester.settleMotion();
      expect(told, isEmpty);

      // The next touch is taken as if none had been cut short.
      told.clear();
      final again = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('held'))) +
            held.at +
            (name == 'a slider' ? held.by : Offset.zero),
      );
      await tester.pumpMotionFrames(60);
      await drag(again, tester, held.by);
      await again.up();
      await tester.settleMotion();
      expect(told, isNotEmpty);
    });

    if (!held.glides) continue;
    testWidgets('$name hidden while it glides stands still until it shows', (
      tester,
    ) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      final told = await show(tester, held, shown);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('held'))) + held.at,
      );
      await drag(finger, tester, held.by);
      await finger.up();
      await tester.pumpMotionFrames(3);
      shown.value = false;
      await tester.pumpMotionFrames(2);
      told.clear();
      await tester.pumpMotionFrames(160);
      expect(told, isEmpty);
      shown.value = true;
      await tester.settleMotion();
      expect(told, isNotEmpty);
    });
  }

  testWidgets(
    "a drag of the app's own that its page hides may rebuild the app",
    (
      tester,
    ) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      final told = <String>[];
      await tester.pumpWidget(
        GlassTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => ValueListenableBuilder(
              valueListenable: shown,
              builder: (context, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
              child: Center(
                child: InputRegion(
                  interactions: [
                    DragInteraction(
                      onStart: (_) => setState(() => told.add('start')),
                      onEnd: (_) => setState(() => told.add('end')),
                      onCancel: (_) => setState(() => told.add('cancel')),
                    ),
                  ],
                  child: const SizedBox.square(dimension: 60),
                ),
              ),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(TickerMode).last),
      );
      await finger.moveBy(const Offset(30, 0));
      await tester.pump();
      shown.value = false;
      await tester.pumpMotionFrames(2);
      expect(tester.takeException(), isNull);
      expect(told, ['start', 'cancel']);
      await finger.up();
      await tester.pumpMotionFrames(2);
      expect(told, ['start', 'cancel']);
    },
  );

  testWidgets('a stepper held while the tab changes, and one held while a page '
      'covers it, stop at the step they made', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final steps = <double>[];
    final tab = GlassTabController();
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: GlassTabScaffold(
          controller: tab,
          tabs: [
            GlassTab(
              id: 'One',
              label: const Text('One'),
              icon: const SizedBox(),
              builder: (context) => Center(
                child: _Follows<double>(
                  50,
                  (value, set) => GlassStepper(
                    value: value,
                    onChanged: (next) {
                      steps.add(next);
                      set(next);
                    },
                  ),
                ),
              ),
            ),
            GlassTab(
              id: 'Two',
              label: const Text('Two'),
              icon: const SizedBox(),
              builder: (context) => const SizedBox(),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final plus =
        tester.getCenter(find.byType(GlassStepper)) + const Offset(20, 0);
    for (final (hide, back) in [
      (() => tab.selectedTab = 'Two', () => tab.selectedTab = 'One'),
      (
        () => navigator.currentState!.push(
          GlassPageRoute<void>(builder: (context) => const SizedBox()),
        ),
        () => navigator.currentState!.pop(),
      ),
    ]) {
      final finger = await tester.startGesture(plus);
      await tester.pumpMotionFrames(60);
      expect(steps, isNotEmpty);
      hide();
      await tester.pumpMotionFrames(60);
      steps.clear();
      await tester.pumpMotionFrames(120);
      expect(steps, isEmpty);
      await finger.up();
      await tester.pumpMotionFrames(10);
      expect(steps, isEmpty);
      back();
      await tester.settleMotion();
      steps.clear();
    }
  });
}
