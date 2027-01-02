import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the package says to an app that got something wrong, each message
/// once, read as one text in test/error_messages.txt: what was given, what is
/// allowed and what to write instead. After a change of a message, write it
/// again with `UPDATE_ERRORS=1` and read the diff as someone who has never seen
/// the package.
void main() {
  final said = <String, String>{};

  String messageOf(Object error) => switch (error) {
    final FlutterError error => '$error',
    AssertionError(:final message) => '$message',
    ArgumentError(:final message) => '$message',
    StateError(:final message) => message,
    _ => '$error',
  };

  for (final MapEntry(key: name, value: provoke) in _made.entries) {
    test('$name says what is wrong', () {
      try {
        provoke();
      } on Object catch (error) {
        said[name] = messageOf(error);
        return;
      }
      fail('$name took it');
    });
  }

  for (final MapEntry(key: name, value: provoke) in {
    ..._shown,
    ..._bare,
  }.entries) {
    testWidgets('$name says what is wrong', (tester) async {
      final shown = Builder(builder: provoke);
      await tester.pumpWidget(
        GlassTestScope(
          child: _bare.containsKey(name) ? shown : GlassApp(home: shown),
        ),
      );
      await tester.pump();
      final error = tester.takeException();
      expect(error, isNotNull, reason: '$name took it');
      said[name] = messageOf(error as Object);
      await tester.pumpWidget(const SizedBox());
      tester.takeException();
    });
  }

  tearDownAll(() {
    final file = File('test/error_messages.txt');
    final names = {..._made, ..._shown, ..._bare}.keys;
    final text = [
      for (final name in names)
        if (said[name] case final message?) '$name\n  ${_indented(message)}\n',
    ].join('\n');
    if (Platform.environment['UPDATE_ERRORS'] == '1') {
      file.writeAsStringSync(text);
    }
    if (said.length < names.length) return;
    expect(
      text,
      file.readAsStringSync(),
      reason:
          'a message changed: UPDATE_ERRORS=1 flutter test '
          'test/error_messages_test.dart, and read the diff',
    );
  });
}

// The widgets above the context are Flutter's and the test's own: of that chain
// only the widget it was asked from is kept.
String _indented(String message) => message
    .trim()
    .split('\n')
    .join('\n  ')
    .replaceAll(RegExp('#[0-9a-f]{5}'), '#')
    .replaceAll(RegExp(' ← .* ← ⋯'), ' ← ⋯');

// Keeps a wrong value out of the analyzer's constants.
T _given<T>(T value) => value;

Widget _box(BuildContext context) => const SizedBox();

const _row = GlassListRow(title: Text('Row'));

final Map<String, void Function()> _made = {
  'Spring(duration: 300)': () => Spring(duration: _given(300)),
  'Spring(bounce: 2)': () => Spring(bounce: _given(2)),
  'Spring.response(dampingRatio: -1)': () =>
      Spring.response(0.3, dampingRatio: _given(-1)),
  'Spring.mass(mass: 0)': () =>
      Spring.mass(mass: _given(0), stiffness: 1, damping: 1),
  'Spring.settling(dampingRatio: 0)': () =>
      Spring.settling(duration: 1, dampingRatio: _given(0)),
  'TimingCurve(duration: -1)': () => TimingCurve(duration: _given(-1)),
  'KeyframeStop(2, 0)': () => KeyframeStop(_given(2), 0),
  'MotionKeyframes(duration: 0)': () => MotionKeyframes<double>(
    duration: _given(0),
    stops: const [KeyframeStop(0, 0)],
  ),
  'MotionKeyframes(repeatCount: 0)': () => MotionKeyframes<double>(
    duration: 1,
    repeatCount: _given(0),
    stops: const [KeyframeStop(0, 0)],
  ),
  'MotionKeyframes(stops: [])': () =>
      const MotionKeyframes<double>(duration: 1, stops: []).valueAt(0),
  'MotionPose(blur: -1)': () => MotionPose(blur: _given(-1)),
  'MotionValue<int>': () => MotionValue<int>(0),
  'MotionValue(double.nan)': () => MotionValue<double>(double.nan),
  'LayoutPlanner.flip(stagger: -1)': () =>
      LayoutPlanner.flip(stagger: _given(-1)),
  'RubberBand(1, 0)': () => RubberBand(_given(1), 0, dimension: 10),
  'ScrollDeceleration(2)': () => ScrollDeceleration(_given(2)),
  'ScrollDeceleration.zoomDuration(0, 1)': () =>
      ScrollDeceleration.zoomDuration(0, 1),
  'PagingPhysics(velocityThreshold: -1)': () =>
      PagingPhysics(velocityThreshold: _given(-1)),
  'Projection.stopIndexFor(stops: [])': () =>
      Projection.normal.stopIndexFor(0, 0, const []),
  'SnapScrollPhysics(extent: 0)': () => SnapScrollPhysics(extent: _given(0)),
  'SymbolEffectOptions(speed: 0)': () => SymbolEffectOptions(speed: _given(0)),
  'SymbolEffectRepeat.times(0)': () => SymbolEffectRepeat.times(_given(0)),
  'PulseSymbolEffect(minOpacity: 2)': () =>
      PulseSymbolEffect(minOpacity: _given(2)),
  'SymbolEffectMotion.add of a held effect that repeats': () =>
      SymbolEffectMotion().add(
        0,
        const ScaleSymbolEffect(),
        options: const SymbolEffectOptions(
          repeat: SymbolEffectRepeat.times(2),
        ),
      ),
  'CommandInteraction()': CommandInteraction.new,
  'DwellInteraction(duration: -1)': () =>
      DwellInteraction(duration: _given(-1)),
  'LongPressInteraction(armAfter: 2)': () =>
      LongPressInteraction(armAfter: _given(2)),
  'PointInteraction(duration: -1)': () => PointInteraction(
    duration: _given(-1),
    onStart: (_) {},
  ),
  'TurnInteraction(innerRadius: -1)': () => TurnInteraction(
    innerRadius: _given(-1),
  ),
  'MotionAnimator.finish while it runs': () {
    final animator = MotionAnimator(animation: Spring.snappy)..start();
    try {
      animator.finish(MotionAnimatorPosition.end);
    } finally {
      animator.dispose();
    }
  },
  'ColumnFold([])': () => ColumnFold(const [], form: 0, width: 0),
  'NavigationPopMotion(0)': () => NavigationPopMotion(_given(0)),
  'PageControlMotion.count = -1': () =>
      PageControlMotion(count: 3, page: 0).count = -1,
  'GlassFrame(blur: -1)': () => GlassFrame(
    shape: const LiquidOval(),
    blur: _given(-1),
  ),
  'GlassBarColumn(reservedWidth: -1)': () => GlassBarColumn(
    side: GlassBarColumnSide.left,
    reservedWidth: _given(-1),
  ),
  'GlassWidthRange(preferred: 100)': () =>
      GlassWidthRange(min: 200, preferred: _given(100), max: 400),
  'GlassWidthRange.fraction(300)': () =>
      GlassWidthRange.fraction(_given(300), min: 200, max: 400),
  'GlassApp.router()': () => GlassApp.router(builder: (_, child) => child!),
  'GlassSlider(min: 1, max: 0)': () => RawGlassSlider(
    value: 0,
    min: _given(1),
    max: 0,
    onChanged: (_) {},
    builder: (_, _) => const SizedBox(),
  ),
  'GlassStepper(step: 0)': () =>
      GlassStepper(value: 1, step: _given(0), onChanged: (_) {}),
  'GlassStepper(min: 5, max: 1)': () =>
      GlassStepper(value: 1, min: _given(5), max: _given(1), onChanged: (_) {}),
  'GlassProgressView(value: 40)': () => GlassProgressView(value: _given(40)),
  'GlassProgressView(total: 0)': () =>
      GlassProgressView(value: 0, total: _given(0)),
  'GlassTimePicker(minuteInterval: 7)': () => GlassCompactDatePicker(
    value: DateTime(2026),
    minuteInterval: _given(7),
    onChanged: (_) {},
  ),
  'GlassTextField(obscureText: true, maxLines: 3)': () =>
      GlassTextField(obscureText: true, maxLines: _given(3)),
  'GlassTextField(initialValue:, controller:)': () => GlassTextField(
    initialValue: _given('Ann'),
    controller: TextEditingController(),
  ),
  'GlassListRow()': () => GlassListRow(title: _given(null)),
  'GlassListRow(indentationLevel: -1)': () =>
      GlassListRow(title: const Text('Row'), indentationLevel: _given(-1)),
  'GlassListSection(ids: one too few)': () =>
      GlassListSection(ids: const ['a'], children: const [_row, _row]),
  'GlassListSection(onReorderItem:) without ids': () =>
      GlassListSection(onReorderItem: (_, _) {}, children: const [_row]),
  'GlassListSection(outlineLevelOf:) without ids': () =>
      GlassListSection(outlineLevelOf: (_) => 0, children: const [_row]),
  'GlassLoupe(zoom: 0)': () => GlassLoupe(
    at: ValueNotifier(Offset.zero),
    open: ValueNotifier<double>(0),
    zoom: _given(0),
    child: const SizedBox(),
  ),
  'GlassBarItem()': () => GlassBarItem(icon: _given(null)),
  'GlassSafeAreaBar(edge: left)': () => GlassSafeAreaBar(
    edge: _given(AxisDirection.left),
    bar: const SizedBox(),
    child: const SizedBox(),
  ),
  'GlassPageView(pageSpacing: -1)': () =>
      GlassPageView(pageSpacing: _given(-1), children: const [SizedBox()]),
  'GlassZoomSource(pullToOpen:) without openRoute': () => GlassZoomSource(
    source: MotionSource(),
    pullToOpen: _given(AxisDirection.up),
    child: const SizedBox(),
  ),
  'GlassMenuAnchor()': () => GlassMenuAnchor(menuChildren: _given(const [])),
  'GlassTabScaffold(search:, action:)': () => GlassTabScaffold(
    tabs: const [],
    search: GlassTabBarSearch(controller: GlassSearchController()),
    action: GlassTabBarAction(
      icon: const SizedBox(),
      semanticLabel: 'New',
      onPressed: () {},
    ),
  ),
  'GlassToaster(maxShown: 0)': () =>
      GlassToaster(maxShown: _given(0), child: const SizedBox()),
  'RawGlassToaster(maxShown: 0)': () =>
      RawGlassToaster(maxShown: _given(0), child: const SizedBox()),
  'RawGlassWheel(itemCount: 0)': () => RawGlassWheel(
    itemCount: _given(0),
    value: 0,
    rowBuilder: (_, _) => const SizedBox(),
    onChanged: (_) {},
  ),
  'GlassMenuController.open with no menu': () => GlassMenuController().open(),
  'GlassSwipeActionsController.open with no row': () =>
      GlassSwipeActionsController().open(),
  'GlassRefreshController.beginRefreshing with no control': () =>
      GlassRefreshController().beginRefreshing(),
};

final Map<String, WidgetBuilder> _shown = {
  'showGlassSheet(detents: [])': (context) {
    glassSheetRoute<void>(
      context: context,
      detents: const [],
      builder: _box,
    );
    return const SizedBox();
  },
  'showGlassAlert() in a build': (context) {
    showGlassAlert<String>(context: context, title: const Text('Hi')).ignore();
    return const SizedBox();
  },
  'GlassSheet.of() outside a sheet': (context) {
    GlassSheet.of(context);
    return const SizedBox();
  },
  'GlassListSection(ids: two alike)': (context) => GlassListSection(
    ids: const ['a', 'a'],
    children: const [_row, _row],
  ),
  'GlassSegmentedControl(two values alike)': (context) =>
      GlassSegmentedControl<int>(
        segments: const [
          GlassSegment(value: 1, label: Text('One')),
          GlassSegment(value: 1, label: Text('Uno')),
        ],
        value: 1,
        onChanged: (_) {},
      ),
  'GlassTabScaffold(two ids alike)': (context) => const GlassTabScaffold(
    tabs: [
      GlassTab(id: 'a', icon: SizedBox(), label: Text('A'), builder: _box),
      GlassTab(id: 'a', icon: SizedBox(), label: Text('B'), builder: _box),
    ],
  ),
  'GlassListRow(delete and insert)': (context) => GlassListSection(
    children: [
      GlassListRow(
        title: const Text('Row'),
        accessories: [
          GlassListAccessory.delete(onPressed: () {}),
          GlassListAccessory.insert(onPressed: () {}),
        ],
      ),
    ],
  ),
};

// Shown in no app, so with no toaster and no navigator above.
final Map<String, WidgetBuilder> _bare = {
  'showGlassToast() without a toaster': (context) {
    showGlassToast(
      context: context,
      toast: const GlassToast(title: Text('Saved')),
    );
    return const SizedBox();
  },
  'showGlassAlert() with no navigator': (context) {
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => showGlassAlert<String>(
        context: context,
        title: const Text('Hi'),
      ).ignore(),
    );
    return const SizedBox();
  },
};
