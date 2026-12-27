import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'glass_shown.dart';

Widget _app(
  Widget child, {
  GlassRenderer renderer = const FlatGlassRenderer(),
  GlassThemeData theme = const GlassThemeData(),
  TextDirection direction = TextDirection.ltr,
  double? width = 300,
  Key? key,
}) => MediaQuery(
  key: key,
  data: const MediaQueryData(),
  child: Directionality(
    textDirection: direction,
    child: GlassScope(
      renderer: renderer,
      theme: theme,
      child: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

Widget _keys(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => _app(child, direction: direction),
    );

const _segments = [
  GlassSegment(value: 'a', label: Text('One')),
  GlassSegment(value: 'b', label: Text('Two')),
  GlassSegment(value: 'c', label: Text('Three')),
];

class const _Controlled({
  final ValueChanged<String>? onChanged,
  final ValueChanged<String>? onReselected,
}) extends StatefulWidget {
  @override
  State<_Controlled> createState() => _ControlledState();
}

class _ControlledState() extends State<_Controlled> {
  String value = 'a';

  @override
  Widget build(BuildContext context) => GlassSegmentedControl<String>(
    segments: _segments,
    value: value,
    onChanged: (next) {
      widget.onChanged?.call(next);
      setState(() => value = next);
    },
    onReselected: widget.onReselected,
  );
}

class _Probe() {
  int builds = 0;
  GlassSelectorDetails? details;

  Widget build(BuildContext context, GlassSelectorDetails details) {
    builds++;
    this.details = details;
    return details.items();
  }

  GlassFrame get lens => details!.lens.value;
}

Offset _at(WidgetTester tester, String label) =>
    tester.getCenter(find.text(label));

void main() {
  testWidgets('a label that is no text takes the height of the control', (
    tester,
  ) async {
    const label = ValueKey('label');
    for (final (widget, height) in const [
      (SizedBox.expand(key: label), 32.0),
      (FittedBox(key: label, child: SizedBox.square(dimension: 200)), 32.0),
      (SizedBox.square(key: label, dimension: 100), 32.0),
      (
        FractionallySizedBox(heightFactor: 0.5, child: SizedBox(key: label)),
        16,
      ),
    ]) {
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassSegmentedControl<int>(
              segments: [
                GlassSegment(value: 0, label: widget),
                const GlassSegment(value: 1, label: Text('B')),
              ],
              value: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(label)).height, height);
    }
  });

  testWidgets('two segments of one value are named as the mistake', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSegmentedControl<int>(
          value: 0,
          onChanged: (_) {},
          segments: const [
            GlassSegment(value: 0, label: Text('Day')),
            GlassSegment(value: 0, label: Text('Week')),
          ],
        ),
      ),
    );
    expect(
      tester.takeException(),
      isA<AssertionError>().having(
        (error) => error.message,
        'message',
        contains('GlassSegmentedControl'),
      ),
    );
  });

  testWidgets('a momentary control with the keyboard: the arrows move the '
      'focus only, Space acts on the focused segment', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(
      _keys(
        GlassSegmentedControl<String>.momentary(
          autofocus: true,
          segments: const [
            GlassSegment(value: 'a', label: Text('A')),
            GlassSegment(value: 'b', label: Text('B')),
            GlassSegment(value: 'c', label: Text('C')),
          ],
          onChanged: picked.add,
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(glassPumpStep);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(glassPumpStep);
    expect(picked, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(glassPumpStep);
    expect(picked, ['c']);
  });

  testWidgets('a momentary control calls with the touched segment at the '
      'down and keeps no selection, its lens flashes there and leaves at '
      '0.2 s, and the same segment calls again', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>.momentary(
          segments: const [
            GlassSegment(value: 'a', label: Text('A')),
            GlassSegment(value: 'b', label: Text('B')),
          ],
          onChanged: picked.add,
        ),
      ),
    );
    int? selected() => tester
        .widget<RawGlassSelector>(find.byType(RawGlassSelector))
        .selectedIndex;
    GlassFrame lens() => tester
        .widget<GlassSelectorLens>(find.byType(GlassSelectorLens))
        .details
        .lens
        .value;
    final left = tester.getTopLeft(find.byType(RawGlassSelector)).dx;
    expect(lens().opacity, 0);
    final touch = await tester.startGesture(_at(tester, 'B'));
    expect(picked, ['b']);
    await tester.pump(glassPumpStep);
    expect(selected(), isNull);
    expect(lens().opacity, greaterThan(0));
    expect(lens().rect!.center.dx, closeTo(_at(tester, 'B').dx - left, 1));
    await touch.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(picked, ['b']);
    expect(lens().opacity, 0);
    await tester.tapAt(_at(tester, 'B'));
    await tester.pump(glassPumpStep);
    expect(picked, ['b', 'b']);
    await tester.settleMotion();
    expect(selected(), isNull);
    expect(lens().opacity, 0);
  });

  testWidgets('a tap selects on release and the lens travels there', (
    tester,
  ) async {
    final probe = _Probe();
    final values = <String>[];
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: values.add,
          style: GlassSegmentedControlStyle(builder: probe.build),
        ),
      ),
    );
    final start = probe.lens.rect!.center.dx;
    await tester.tapAt(_at(tester, 'Three'));
    await tester.settleMotion();
    expect(values, ['c']);
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: _segments,
          value: 'c',
          onChanged: values.add,
          style: GlassSegmentedControlStyle(builder: probe.build),
        ),
      ),
    );
    await tester.settleMotion();
    expect(probe.lens.rect!.center.dx, closeTo(start + 200, 1));
    expect(probe.lens.lift, 0);
  });

  testWidgets('a drag lifts the lens and carries it without building; the '
      'release selects where it lands', (tester) async {
    final probe = _Probe();
    final values = <String>[];
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: values.add,
          style: GlassSegmentedControlStyle(builder: probe.build),
        ),
      ),
    );
    final gesture = await tester.startGesture(_at(tester, 'One'));
    await tester.pump(glassPumpStep);
    final built = probe.builds;
    for (var i = 0; i < 25; i++) {
      await gesture.moveBy(const Offset(8, 0));
      await tester.pump(glassPumpStep);
    }
    expect(probe.lens.lift, greaterThan(0.9));
    expect(probe.lens.rect!.center.dx, greaterThan(150));
    expect(probe.builds - built, lessThanOrEqualTo(2));
    await gesture.up();
    await tester.settleMotion();
    expect(values, ['c']);
    expect(probe.lens.lift, 0);
  });

  testWidgets('a dragged lens stops at a disabled segment and a release '
      'beyond it selects nothing; a tap still selects across it', (
    tester,
  ) async {
    final probe = _Probe();
    final values = <String>[];
    Widget control(String disabled) => _app(
      GlassSegmentedControl<String>(
        key: ValueKey(disabled),
        segments: [
          for (final (value, label) in [
            ('a', 'One'),
            ('b', 'Two'),
            ('c', 'Three'),
          ])
            GlassSegment(
              value: value,
              label: Text(label),
              enabled: value != disabled,
            ),
        ],
        value: 'a',
        onChanged: values.add,
        style: GlassSegmentedControlStyle(builder: probe.build),
      ),
    );
    for (final (disabled, before, wallOf) in [
      ('c', 'Two', 'Three'),
      ('b', 'One', 'Two'),
    ]) {
      await tester.pumpWidget(control(disabled));
      await tester.settleMotion();
      final rest = probe.lens.rect!.center.dx;
      final left = tester.getTopLeft(find.byKey(ValueKey(disabled))).dx;
      final wall = (_at(tester, before).dx + _at(tester, wallOf).dx) / 2 - left;
      final gesture = await tester.startGesture(_at(tester, 'One'));
      await tester.pump(glassPumpStep);
      var furthest = 0.0;
      for (var i = 0; i < 160; i++) {
        if (i < 130) await gesture.moveBy(const Offset(2, 0));
        await tester.pump(glassPumpStep);
        furthest = math.max(furthest, probe.lens.rect!.center.dx);
      }
      expect(furthest, lessThan(wall + 3));
      expect(probe.lens.lift, greaterThan(0.9));
      expect(probe.lens.rect!.center.dx, closeTo(wall, 1));
      await gesture.moveTo(_at(tester, 'Three'));
      await tester.pump(glassPumpStep);
      await gesture.up();
      await tester.settleMotion();
      expect(values, isEmpty);
      expect(probe.lens.lift, 0);
      expect(probe.lens.rect!.center.dx, closeTo(rest, 0.5));
    }
    await tester.tapAt(_at(tester, 'Three'));
    await tester.settleMotion();
    expect(values, ['c']);
  });

  testWidgets('a release more than 70 points away selects nothing', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpWidget(_app(_Controlled(onChanged: values.add)));
    final gesture = await tester.startGesture(_at(tester, 'Two'));
    await tester.pump(glassPumpStep);
    await gesture.moveTo(_at(tester, 'Two') + const Offset(0, 90));
    await tester.pump(glassPumpStep);
    await gesture.up();
    await tester.settleMotion();
    expect(values, isEmpty);

    final near = await tester.startGesture(_at(tester, 'Two'));
    await tester.pump(glassPumpStep);
    await near.moveTo(_at(tester, 'Two') + const Offset(0, 60));
    await tester.pump(glassPumpStep);
    await near.up();
    await tester.settleMotion();
    expect(values, ['b']);
  });

  testWidgets('with nothing selected there is no lens; a tap selects and the '
      'lens appears at rest', (tester) async {
    final probe = _Probe();
    final values = <String>[];
    Widget control(String? value) => _app(
      GlassSegmentedControl<String>(
        segments: _segments,
        value: value,
        onChanged: values.add,
        style: GlassSegmentedControlStyle(builder: probe.build),
      ),
    );
    await tester.pumpWidget(control(null));
    expect(probe.details!.selectedIndex, isNull);
    await tester.tapAt(_at(tester, 'Two'));
    await tester.pump();
    expect(values, ['b']);
    await tester.pumpWidget(control('b'));
    await tester.pump(glassPumpStep);
    expect(probe.details!.selectedIndex, 1);
    expect(probe.lens.rect!.center.dx, closeTo(150, 1));
    expect(probe.lens.lift, 0);
  });

  testWidgets('null selects the segment whose value it is, by a tap and from '
      'the app, and none on a momentary control', (tester) async {
    var brightness = Brightness.dark as Brightness?;
    final picked = <Brightness?>[];
    const segments = <GlassSegment<Brightness?>>[
      GlassSegment(value: null, label: Text('System')),
      GlassSegment(value: Brightness.light, label: Text('Light')),
      GlassSegment(value: Brightness.dark, label: Text('Dark')),
    ];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassSegmentedControl<Brightness?>(
            segments: segments,
            value: brightness,
            onChanged: (value) {
              picked.add(value);
              setState(() => brightness = value);
            },
          ),
        ),
      ),
    );
    await tester.settleMotion();
    Set<String> selected() => {
      for (final name in ['System', 'Light', 'Dark'])
        if (find.semantics
                .byLabel(name)
                .evaluate()
                .single
                .flagsCollection
                .isSelected ==
            Tristate.isTrue)
          name,
    };
    expect(selected(), {'Dark'});
    await tester.tap(find.text('System').first);
    await tester.settleMotion();
    expect(picked, [null]);
    expect(selected(), {'System'});
    await tester.tap(find.text('Light').first);
    await tester.settleMotion();
    expect(picked, [null, Brightness.light]);
    expect(selected(), {'Light'});

    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<Brightness?>.momentary(
          key: UniqueKey(),
          segments: segments,
          onChanged: picked.add,
        ),
      ),
    );
    await tester.settleMotion();
    expect(selected(), isEmpty);
  });

  testWidgets('the first segment an app selects where none was has the lens '
      'at rest', (tester) async {
    final probe = _Probe();
    Widget control(String? value) => _app(
      GlassSegmentedControl<String>(
        segments: _segments,
        value: value,
        onChanged: (_) {},
        style: GlassSegmentedControlStyle(builder: probe.build),
      ),
    );
    await tester.pumpWidget(control(null));
    await tester.pumpWidget(control('c'));
    for (var i = 0; i < 4; i++) {
      expect(probe.lens.rect!.center.dx, closeTo(250, 1));
      await tester.pump(glassPumpStep);
    }
  });

  testWidgets('a tap on the selected segment reselects it', (tester) async {
    final reselected = <String>[];
    final changed = <String>[];
    await tester.pumpWidget(
      _app(_Controlled(onChanged: changed.add, onReselected: reselected.add)),
    );
    await tester.tapAt(_at(tester, 'One'));
    await tester.settleMotion();
    expect(reselected, ['a']);
    expect(changed, isEmpty);
  });

  testWidgets('a disabled segment takes no tap; the arrow keys skip it and '
      'select the segment they reach, which Enter and Space select again', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <String>[];
    var value = 'a';
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _keys(
          GlassSegmentedControl<String>(
            segments: const [
              GlassSegment(value: 'a', label: Text('One')),
              GlassSegment(value: 'b', label: Text('Two'), enabled: false),
              GlassSegment(value: 'c', label: Text('Three')),
            ],
            value: value,
            focusNode: focus,
            onChanged: (next) {
              values.add(next);
              setState(() => value = next);
            },
          ),
        ),
      ),
    );
    await tester.tapAt(_at(tester, 'Two'));
    await tester.settleMotion();
    expect(values, isEmpty);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(values, ['c']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(values, ['c']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.settleMotion();
    expect(values, ['c', 'a']);
  });

  testWidgets('its focus node enters at the selected segment, or at the one '
      'focused last while the selected one is disabled', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final other = FocusNode();
    addTearDown(other.dispose);
    final values = <String>[];
    Widget control({required String value, required bool cEnabled}) => _keys(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Focus(focusNode: other, child: const SizedBox(width: 10, height: 10)),
          GlassSegmentedControl<String>(
            segments: [
              const GlassSegment(value: 'a', label: Text('One')),
              const GlassSegment(value: 'b', label: Text('Two')),
              GlassSegment(
                value: 'c',
                label: const Text('Three'),
                enabled: cEnabled,
              ),
            ],
            value: value,
            focusNode: focus,
            onChanged: values.add,
          ),
        ],
      ),
    );
    await tester.pumpWidget(control(value: 'b', cEnabled: true));
    focus.requestFocus();
    await tester.pump();
    other.requestFocus();
    await tester.pumpWidget(control(value: 'c', cEnabled: false));
    await tester.settleMotion();
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(values, ['b']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Home and End select the ends; a key the app binds to '
      'ActivateIntent selects the focused segment again', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <String>[];
    var value = 'b';
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _keys(
          Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.keyS): ActivateIntent(),
            },
            child: GlassSegmentedControl<String>(
              segments: _segments,
              value: value,
              focusNode: focus,
              onChanged: (next) {
                values.add(next);
                setState(() => value = next);
              },
              onReselected: (again) => values.add('again $again'),
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.settleMotion();
    expect(values, ['c', 'again c']);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.settleMotion();
    expect(values, ['c', 'again c', 'a', 'again a']);
  });

  testWidgets('a finger that slides takes the touch from the item it went '
      'down on and rebuilds no item while it carries the lens', (
    tester,
  ) async {
    var builds = 0;
    final states = <int, Set<WidgetState>>{};
    final changed = <int>[];
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 3,
          selectedIndex: 0,
          onChanged: changed.add,
          itemBuilder: (context, item) {
            builds++;
            if (!item.states.contains(WidgetState.selected)) {
              states[item.index] = item.states;
            }
            return Text('${item.index}');
          },
          builder: (context, details) => details.items(),
        ),
      ),
    );
    final gesture = await tester.startGesture(_at(tester, '0'));
    await tester.pump();
    expect(states[0], {WidgetState.pressed});
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(3, 0));
      await tester.pump(glassPumpStep);
    }
    expect(states[0], isEmpty);
    builds = 0;
    for (var i = 0; i < 60; i++) {
      await gesture.moveBy(const Offset(3, 0));
      await tester.pump(glassPumpStep);
    }
    expect(builds, 0);
    await gesture.up();
    await tester.settleMotion();
    expect(changed, [2]);
  });

  testWidgets("a tap in a segment's 44 point extension selects it; one "
      'beyond does not', (tester) async {
    final values = <String>[];
    await tester.pumpWidget(
      _app(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: _Controlled(onChanged: values.add),
        ),
      ),
    );
    final box = tester.getRect(find.byType(GlassSegmentedControl<String>));
    expect(box.height, 32);
    await tester.tapAt(Offset(_at(tester, 'Two').dx, box.bottom + 5));
    await tester.settleMotion();
    expect(values, ['b']);
    await tester.tapAt(Offset(_at(tester, 'Three').dx, box.top - 5));
    await tester.settleMotion();
    expect(values, ['b', 'c']);
    await tester.tapAt(Offset(_at(tester, 'One').dx, box.bottom + 7));
    await tester.settleMotion();
    expect(values, ['b', 'c']);
  });

  testWidgets('right to left, the first segment sits at the right', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpWidget(
      _app(_Controlled(onChanged: values.add), direction: TextDirection.rtl),
    );
    expect(_at(tester, 'One').dx, greaterThan(_at(tester, 'Three').dx));
    await tester.tapAt(_at(tester, 'Three'));
    await tester.settleMotion();
    expect(values, ['c']);
  });

  testWidgets('segments read as a group of buttons, one selected', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final values = <String>[];
    await tester.pumpWidget(_app(_Controlled(onChanged: values.add)));
    expect(
      find.semantics.byLabel('One').evaluate().single,
      matchesSemantics(
        label: 'One',
        isButton: true,
        isInMutuallyExclusiveGroup: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
        textDirection: TextDirection.ltr,
        rect: const Rect.fromLTRB(0, 0, 100, 44),
      ),
    );
    // The zones take their box sizes in the frame after they appear.
    await tester.pump();
    expect(
      tester
          .getRect(find.bySemanticsLabel('One'))
          .shift(
            -tester.getTopLeft(find.byType(GlassSegmentedControl<String>)),
          ),
      const Rect.fromLTRB(0, -6, 100, 38),
    );
    expect(
      find.semantics.byLabel('Two').evaluate().single,
      matchesSemantics(
        label: 'Two',
        isButton: true,
        isInMutuallyExclusiveGroup: true,
        hasSelectedState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
        textDirection: TextDirection.ltr,
        rect: const Rect.fromLTRB(0, 0, 100, 44),
      ),
    );
    expect(
      tester
          .getRect(find.bySemanticsLabel('Two'))
          .shift(
            -tester.getTopLeft(find.byType(GlassSegmentedControl<String>)),
          ),
      const Rect.fromLTRB(100, -6, 200, 38),
    );
    tester.semantics.tap(find.semantics.byLabel('Two'));
    await tester.settleMotion();
    expect(values, ['b']);
    semantics.dispose();
  });

  testWidgets('a pressed segment that is not selected dims its label', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_Controlled(onChanged: (_) {})));
    double opacityOf(String label) {
      RenderObject? node = tester.renderObject(find.text(label));
      while (node != null && node.debugLayer is! OffsetLayer) {
        node = node.parent;
      }
      final layer = node?.debugLayer;
      return layer is OpacityLayer ? layer.alpha! / 255 : 1;
    }

    final gesture = await tester.startGesture(_at(tester, 'Three'));
    await tester.pumpMotionFrames(40);
    final row = tester.layers.whereType<OpacityLayer>().map(
      (layer) => layer.alpha! / 255,
    );
    expect(row, contains(closeTo(0.2, 0.01)));
    expect(opacityOf('One'), 1);
    await gesture.up();
    await tester.settleMotion();
    expect(
      tester.layers.whereType<OpacityLayer>().where(
        (layer) => layer.alpha! < 255,
      ),
      isEmpty,
    );
  });

  testWidgets('the dimmed label returns once the finger leaves the reach', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpWidget(_app(_Controlled(onChanged: values.add)));
    Iterable<double> dimmed() => tester.layers
        .whereType<OpacityLayer>()
        .map((layer) => layer.alpha! / 255)
        .where((alpha) => alpha < 1);

    final bottom = tester
        .getRect(find.byType(GlassSegmentedControl<String>))
        .bottom;
    final start = _at(tester, 'Three');
    final gesture = await tester.startGesture(start);
    await tester.pumpMotionFrames(40);
    await gesture.moveTo(Offset(start.dx, bottom + 60));
    await tester.pumpMotionFrames(20);
    expect(dimmed(), contains(closeTo(0.2, 0.01)));

    await gesture.moveTo(Offset(start.dx, bottom + 75));
    await tester.pump(glassPumpStep);
    await gesture.moveTo(Offset(start.dx, bottom + 80));
    await tester.pumpMotionFrames(30);
    expect(dimmed(), isEmpty, reason: 'back over 0.47 s');

    await gesture.moveTo(Offset(start.dx, bottom + 40));
    await tester.pumpMotionFrames(30);
    expect(
      dimmed(),
      contains(closeTo(0.2, 0.01)),
      reason: 'the finger came back into reach',
    );

    await gesture.moveTo(Offset(start.dx, bottom + 150));
    await gesture.up();
    await tester.settleMotion();
    expect(values, isEmpty);
  });

  testWidgets('labels keep their size and weight under any text size and '
      'Bold Text', (tester) async {
    Future<TextStyle> labelUnder(MediaQueryData data) async {
      await tester.pumpWidget(
        MediaQuery(
          data: data,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl<String>(
                  segments: _segments,
                  value: 'a',
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final text = find.text('Two').first;
      final context = tester.element(text);
      expect(MediaQuery.textScalerOf(context), TextScaler.noScaling);
      expect(MediaQuery.boldTextOf(context), isFalse);
      return DefaultTextStyle.of(context).style;
    }

    final plain = await labelUnder(const MediaQueryData());
    final large = await labelUnder(
      const MediaQueryData(textScaler: TextScaler.linear(3.1), boldText: true),
    );
    expect(large.fontSize, plain.fontSize);
    expect(large.fontWeight, plain.fontWeight);
  });

  testWidgets('a disabled segment draws its label in the measured gray; a '
      'disabled control keeps its labels and dims as a whole', (tester) async {
    Color labelColor(String text) =>
        DefaultTextStyle.of(tester.element(find.text(text).first)).style.color!;

    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: const [
            GlassSegment(value: 'a', label: Text('One')),
            GlassSegment(value: 'b', label: Text('Two'), enabled: false),
          ],
          value: 'a',
          onChanged: (_) {},
        ),
      ),
    );
    expect(labelColor('Two'), isSameColorAs(const Color(0x73868686)));
    expect(labelColor('One'), isSameColorAs(const Color(0xFF000000)));
    expect(
      tester.widgetList<Opacity>(find.byType(Opacity)).map((o) => o.opacity),
      everyElement(1),
    );

    await tester.pumpWidget(
      _app(
        const GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: null,
        ),
      ),
    );
    expect(labelColor('Two'), isSameColorAs(const Color(0xFF000000)));
  });

  testWidgets('disabled it is dim', (tester) async {
    await tester.pumpWidget(
      _app(
        const GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: null,
        ),
      ),
    );
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.5);
  });

  testWidgets('the theme styles the track and the lens', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: (_) {},
        ),
        theme: GlassThemeData(
          styles: [
            GlassSegmentedControl.styleFrom(
              backgroundColor: const Color(0xFF123456),
              thumbColor: const Color(0xFF654321),
            ),
          ],
        ),
      ),
    );
    final surfaces = tester.widgetList<GlassSurface>(
      find.byType(GlassSurface),
    );
    expect(surfaces.first.glass.tint, isSameColorAs(const Color(0xFF123456)));
    expect(surfaces.last.glass.tint, isSameColorAs(const Color(0xFF654321)));
  });

  testWidgets('a label is built twice, for the row and for the copy the lens '
      'shows, and a selection builds none again', (tester) async {
    var builds = 0;
    final label = Builder(
      builder: (context) {
        builds++;
        return const Text('A');
      },
    );
    final segments = [
      GlassSegment(value: 0, label: label),
      GlassSegment(value: 1, label: label),
      GlassSegment(value: 2, label: label),
    ];
    Widget control(int value) => _app(
      GlassSegmentedControl<int>(
        segments: segments,
        value: value,
        onChanged: (_) {},
      ),
    );
    await tester.pumpWidget(control(0));
    expect(builds, 6);
    builds = 0;
    await tester.pumpWidget(control(1));
    await tester.settleMotion();
    expect(builds, 0);
  });

  testWidgets('segments that share the width they are given measure no label', (
    tester,
  ) async {
    // A LayoutBuilder answers no question about its natural size.
    final label = LayoutBuilder(builder: (context, _) => const Text('A'));
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<int>(
          segments: [
            GlassSegment(value: 0, label: label),
            GlassSegment(value: 1, label: label),
          ],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(RawGlassSelector)).width, 300);
  });

  testWidgets('a segment is as wide as the wider of its two looks and keeps '
      'its width as it is selected', (tester) async {
    Future<List<double>> widths(
      TextStyle regular,
      TextStyle selected,
      int value,
    ) async {
      final probe = _Probe();
      final widths = <double>[];
      await tester.pumpWidget(
        _app(
          key: UniqueKey(),
          width: null,
          GlassSegmentedControl<int>(
            segments: const [
              GlassSegment(value: 0, label: Text('Day')),
              GlassSegment(value: 1, label: Text('Month')),
            ],
            value: value,
            onChanged: (_) {},
            proportionalWidth: true,
            style: GlassSegmentedControl.styleFrom(
              textStyle: regular,
              selectedTextStyle: selected,
              builder: probe.build,
            ),
          ),
        ),
      );
      widths
        ..add(tester.getSize(find.byType(RawGlassSelector)).width)
        ..add(probe.lens.rect!.width);
      return widths;
    }

    const small = TextStyle(fontSize: 13);
    const large = TextStyle(fontSize: 20);
    for (final value in [0, 1]) {
      final wide = await widths(large, large, value);
      expect(await widths(small, large, value), wide);
      expect(await widths(large, small, value), wide);
      expect(await widths(small, small, value), isNot(wide));
    }
  });

  testWidgets('sized by content, a longer label gets a wider segment; '
      'without a bound every segment is as wide as the widest label '
      'needs', (tester) async {
    const segments = [
      GlassSegment(value: 'a', label: Text('A')),
      GlassSegment(value: 'b', label: Text('A much longer label')),
    ];
    final probe = _Probe();
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: segments,
          value: 'a',
          onChanged: (_) {},
          proportionalWidth: true,
          style: GlassSegmentedControlStyle(builder: probe.build),
        ),
      ),
    );
    expect(probe.lens.rect!.width, lessThan(120));
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: GlassSegmentedControl<String>(
            segments: segments,
            value: 'a',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(RawGlassSelector));
    expect(size.height, 32);
    final long = tester
        .renderObject<RenderParagraph>(find.text('A much longer label').first)
        .getMaxIntrinsicWidth(double.infinity);
    expect(size.width, greaterThanOrEqualTo(2 * (long + 18)));
  });

  testWidgets('a segment goes from under a finger that holds it', (
    tester,
  ) async {
    final picked = <int>[];
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    Widget control(int count) => _app(
      GlassSegmentedControl<int>(
        segments: [
          for (var i = 0; i < count; i++)
            GlassSegment(value: i, label: Text('S$i')),
        ],
        value: 0,
        onChanged: picked.add,
        statesController: states,
      ),
    );
    await tester.pumpWidget(control(3));
    final finger = await tester.startGesture(_at(tester, 'S2'));
    await tester.pump(glassPumpStep);
    expect(states.value, {WidgetState.pressed});
    await tester.pumpWidget(control(2));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await finger.up();
    await tester.pumpAndSettle();
    expect(states.value, isEmpty);
    picked.clear();
    await tester.tapAt(_at(tester, 'S1'));
    await tester.pumpAndSettle();
    expect(picked, [1]);
  });

  testWidgets('a control whose value does not follow returns to it', (
    tester,
  ) async {
    final probe = _Probe();
    await tester.pumpWidget(
      _app(
        GlassSegmentedControl<String>(
          segments: _segments,
          value: 'a',
          onChanged: (_) {},
          style: GlassSegmentedControlStyle(builder: probe.build),
        ),
      ),
    );
    final start = probe.lens.rect!.center.dx;
    await tester.tapAt(_at(tester, 'Three'));
    await tester.settleMotion();
    await tester.settleMotion();
    expect(probe.lens.rect!.center.dx, closeTo(start, 1));
  });

  testWidgets('a segment the parent picks under the finger shows once the '
      'finger leaves', (tester) async {
    final probe = _Probe();
    Widget control(String value) => _app(
      GlassSegmentedControl<String>(
        segments: _segments,
        value: value,
        onChanged: (_) {},
        style: GlassSegmentedControlStyle(builder: probe.build),
      ),
    );
    await tester.pumpWidget(control('a'));
    final start = probe.lens.rect!.center.dx;
    final gesture = await tester.startGesture(_at(tester, 'One'));
    await tester.pump(glassPumpStep);
    await tester.pumpWidget(control('c'));
    // The finger stays down: 1.92 s in which the new value must not show.
    await tester.pumpMotionFrames(120);
    expect(probe.lens.rect!.center.dx, closeTo(start, 1));
    await gesture.up();
    await tester.settleMotion();
    expect(probe.lens.rect!.center.dx, greaterThan(start + 150));
  });

  testWidgets('a change raised while the framework builds does not throw '
      'and reaches the app as the frame ends', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <String>[];
    var value = 'a';
    var follow = false;
    var raise = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _keys(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StatefulBuilder(
                builder: (context, setRaiser) {
                  rebuild = setRaiser;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      if (raise) {
                        raise = false;
                        Actions.invoke(
                          FocusManager.instance.primaryFocus!.context!,
                          const ActivateIntent(),
                        );
                      }
                      return const SizedBox();
                    },
                  );
                },
              ),
              GlassSegmentedControl<String>(
                segments: _segments,
                value: value,
                focusNode: focus,
                onChanged: (next) {
                  values.add(next);
                  if (follow) setState(() => value = next);
                },
              ),
            ],
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(values, ['b']);
    expect(value, 'a');
    follow = true;
    rebuild(() => raise = true);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(values, ['b', 'b']);
    expect(value, 'b');
  });

  testWidgets('on liquid glass the lens gets a glass layer only while '
      'lifted', (tester) async {
    await tester.pumpWidget(
      _app(
        _Controlled(onChanged: (_) {}),
        renderer: const LiquidGlassRenderer(),
      ),
    );
    expect(findShown(LiquidGlassLayer), findsNothing);
    final gesture = await tester.startGesture(_at(tester, 'One'));
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(6, 0));
      await tester.pump(glassPumpStep);
    }
    expect(findShown(LiquidGlassLayer), findsOneWidget);
    await gesture.up();
    await tester.settleMotion();
    expect(findShown(LiquidGlassLayer), findsNothing);
  });

  testWidgets('the item states reach a raw selector, once for the row '
      'under the lens and once for the selected copy inside it', (
    tester,
  ) async {
    final seen = <(int, bool), Set<WidgetState>>{};
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 2,
          selectedIndex: 0,
          onChanged: (_) {},
          disabledItems: const {1},
          itemBuilder: (context, item) {
            seen[(item.index, item.states.contains(WidgetState.selected))] =
                item.states;
            return Text('${item.index}');
          },
          builder: (context, details) => details.items(),
        ),
      ),
    );
    expect(seen[(0, false)], isEmpty);
    expect(seen[(0, true)], {WidgetState.selected});
    expect(seen[(1, false)], {WidgetState.disabled});
    expect(seen[(1, true)], {WidgetState.selected, WidgetState.disabled});
    final gesture = await tester.startGesture(_at(tester, '0'));
    await tester.pump();
    expect(seen[(0, false)], {WidgetState.pressed});
    expect(seen[(0, true)], {WidgetState.selected, WidgetState.pressed});
    await gesture.up();
    await tester.settleMotion();
    expect(seen[(0, false)], isEmpty);
  });

  testWidgets('the lens draws over the regular items and under the selected '
      'copy it masks', (tester) async {
    const lens = Color(0xFF00FF00);
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 2,
          selectedIndex: 0,
          onChanged: (_) {},
          itemBuilder: (context, item) => Text('${item.index}'),
          builder: (context, details) =>
              details.items(lens: const ColoredBox(color: lens)),
        ),
      ),
    );
    expect(
      find.byType(RawGlassSelector),
      paints
        ..paragraph()
        ..paragraph()
        ..rect(color: lens)
        ..clipRSuperellipse()
        ..paragraph(),
    );
  });

  testWidgets('a lifted lens draws under the selected copies it masks', (
    tester,
  ) async {
    const lens = Color(0xFF00FF00);
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 2,
          selectedIndex: 0,
          onChanged: (_) {},
          itemBuilder: (context, item) => Text('${item.index}'),
          builder: (context, details) =>
              details.items(lens: const ColoredBox(color: lens)),
        ),
      ),
    );
    final gesture = await tester.startGesture(_at(tester, '0'));
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump(glassPumpStep);
    }
    expect(
      find.byType(RawGlassSelector),
      paints
        ..paragraph()
        ..paragraph()
        ..rect(color: lens)
        ..clipRSuperellipse()
        ..paragraph(),
    );
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('the selected copies paint through the content of the lens '
      'renderer, resting and lifted', (tester) async {
    late GlassSelectorDetails details;
    final shown = _RecordingContent();
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 3,
          selectedIndex: 1,
          onChanged: (_) {},
          itemBuilder: (context, item) => Text('Item ${item.index}'),
          builder: (context, d) {
            details = d;
            return d.items(lens: _ShowingLens(d.lensContent!, shown));
          },
        ),
      ),
    );
    final selector = find.byType(RawGlassSelector);
    tester.renderObject(selector).markNeedsPaint();
    await tester.pump(glassPumpStep);
    expect(shown.frames.last.lift, 0);
    expect(selector, paints..paragraph());

    final gesture = await tester.startGesture(_at(tester, 'Item 1'));
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump(glassPumpStep);
    }
    final frame = details.lens.value;
    expect(frame.lift, greaterThan(GlassFrame.restingLift));
    expect(shown.frames.last, frame);
    expect(shown.sizes.last, tester.getSize(selector));
    // The renderer's content painted the copies it was handed.
    expect(shown.painted, shown.frames.length);
    await gesture.up();
    await tester.settleMotion();
  });

  test('a style lerps its colors and merges state by state', () {
    final a = GlassSegmentedControl.styleFrom(
      backgroundColor: const Color(0xFF000000),
    );
    final b = GlassSegmentedControl.styleFrom(
      backgroundColor: const Color(0xFFFFFFFF),
      thumbColor: const Color(0xFF00FF00),
    );
    final half = a.lerp(b, 0.5);
    expect(
      half.backgroundColor!.resolve({}),
      isSameColorAs(const Color(0xFF808080)),
    );
    final merged = a.merge(b);
    expect(merged.backgroundColor!.resolve({}), const Color(0xFF000000));
    expect(merged.thumbColor!.resolve({}), const Color(0xFF00FF00));
    expect(listEquals([a], [a]), isTrue);
  });

  testWidgets('a segmented selector of another size lays out and rests its '
      'lens by its own metrics', (tester) async {
    const big = GlassSegmentedControlMetrics(height: 44, inset: 4, padding: 12);
    expect(big.lensHeight, 36);
    MotionSelection<GlassFrame>? lens;
    await tester.pumpWidget(
      _app(
        RawGlassSelector(
          itemCount: 3,
          selectedIndex: 1,
          onChanged: (_) {},
          layout: const SegmentedSelectorLayout(metrics: big),
          itemBuilder: (context, item) => Text('${item.index}'),
          builder: (context, details) {
            lens = details.lens;
            return details.items();
          },
        ),
      ),
    );
    await tester.pump();
    expect(tester.getSize(find.byType(RawGlassSelector)), const Size(300, 44));
    expect(lens!.value.rect, const Rect.fromLTWH(104, 4, 92, 36));
  });
}

class const _ShowingLens(
  final ValueNotifier<GlassLensContent?> report,
  final GlassLensContent content,
) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    report.value = content;
    return const SizedBox.expand();
  }
}

class _RecordingContent() implements GlassLensContent {
  final frames = <GlassFrame>[];
  final sizes = <Size>[];
  int painted = 0;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required GlassFrame frame,
    required Size size,
    required PaintingContextCallback content,
  }) {
    frames.add(frame);
    sizes.add(size);
    content(context, offset);
    painted++;
  }
}
