import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';
import 'support/walk_from.dart';

/// One control under the walk: what the app says of it, what it told the app,
/// and what has to hold of the two.
abstract class _Control(final String name) {
  final box = GlobalKey();
  final states = WidgetStatesController();
  final focus = FocusNode();
  bool enabled = true;
  int key = 0;

  /// Whether the app takes what the control tells it.
  bool follows = true;
  final List<String> faults = [];

  /// The control goes and one like it takes its place: what the one that goes
  /// still says is not the new one's (`ends_walk_test.dart` holds that it ends
  /// what it began).
  void replaced() => key++;

  /// Has the app take a change of its own.
  late void Function(VoidCallback change) set;

  // What it tells is held against what the app had built it with: it learns
  // of a change in the build that follows it.
  void hears(String what, {bool ok = true}) {
    if (!ok) faults.add('$name told $what');
  }

  Widget build();

  /// Changes one thing the app says of the control's own.
  String change(math.Random random);

  /// What shows at rest, against what the app says; null where they agree.
  String? atRest(WidgetTester tester);

  void dispose() {
    states.dispose();
    focus.dispose();
  }
}

class _Slider(final bool stepped) extends _Control {
  this : super(stepped ? 'stepped slider' : 'slider');

  double min = 0;
  double max = 1;
  double value = 0.4;
  double? least;
  double? most;
  bool changing = false;
  late GlassSliderDetails details;

  Widget look(BuildContext context, GlassSliderDetails details) {
    this.details = details;
    return const SizedBox.expand();
  }

  @override
  void replaced() {
    super.replaced();
    changing = false;
  }

  @override
  Widget build() => _built(key, min, max, least, most);

  Widget _built(
    int key,
    double min,
    double max,
    double? least,
    double? most,
  ) => GlassSlider(
    key: ValueKey(key),
    value: value,
    min: min,
    max: max,
    enabledMin: least,
    enabledMax: most,
    ticks: stepped ? 9 : 0,
    style: GlassSliderStyle(builder: look),
    statesController: states,
    focusNode: focus,
    onChangeStart: (value) {
      if (key != this.key) return;
      if (changing) faults.add('$name began twice');
      changing = true;
    },
    onChangeEnd: (value) {
      if (key != this.key) return;
      if (!changing) faults.add('$name ended what had not begun');
      changing = false;
    },
    onChanged: !enabled
        ? null
        : (next) {
            hears(
              '$next of $min to $max, $least to $most',
              ok: next >= (least ?? min) - 1e-9 && next <= (most ?? max) + 1e-9,
            );
            if (follows) set(() => value = next);
          },
  );

  @override
  String change(math.Random random) {
    switch (random.nextInt(4)) {
      case 0:
        value = min + random.nextDouble() * (max - min);
        return 'value $value';
      case 1:
        max = [1.0, 2.0, 10.0][random.nextInt(3)];
        value = value.clamp(min, max);
        least = most = null;
        return 'max $max';
      case 2:
        most = min + (0.3 + 0.7 * random.nextDouble()) * (max - min);
        least = null;
        return 'most $most';
      default:
        least = min + 0.3 * random.nextDouble() * (max - min);
        most = null;
        return 'least $least';
    }
  }

  @override
  String? atRest(WidgetTester tester) {
    if (changing) return '$name never ended its change';
    final at = tester.getRect(find.byKey(box));
    final rtl =
        Directionality.of(tester.element(find.byKey(box))) == TextDirection.rtl;
    final shown = details.thumb.value.rect!.center.dx;
    final from = rtl ? at.width - shown : shown;
    var unit = ((value - min) / (max - min)).clamp(0.0, 1.0);
    if (stepped) unit = (unit * 8 - 0.5).ceil() / 8;
    final should = 18.5 + unit * (at.width - 37);
    return (from - should).abs() < 0.5
        ? null
        : '$name shows its thumb at $from, not at $should of $value';
  }
}

class _Stepper() extends _Control {
  this : super('stepper');

  double value = 5;
  double max = 20;
  bool changing = false;

  @override
  void replaced() {
    super.replaced();
    changing = false;
  }

  @override
  Widget build() => _built(key, max);

  Widget _built(int key, double max) => GlassStepper(
    key: ValueKey(key),
    value: value,
    max: max,
    statesController: states,
    focusNode: focus,
    onChangeStart: (_) {
      if (key != this.key) return;
      if (changing) faults.add('$name began twice');
      changing = true;
    },
    onChangeEnd: (_) {
      if (key != this.key) return;
      if (!changing) faults.add('$name ended what had not begun');
      changing = false;
    },
    onChanged: !enabled
        ? null
        : (next) {
            hears('$next of $max', ok: next >= 0 && next <= max);
            if (follows) set(() => value = next);
          },
  );

  @override
  String change(math.Random random) {
    if (random.nextBool()) {
      value = random.nextInt(max.toInt() + 1).toDouble();
      return 'value $value';
    }
    max = 3.0 + random.nextInt(20);
    value = math.min(value, max);
    return 'max $max';
  }

  @override
  String? atRest(WidgetTester tester) =>
      changing ? '$name never ended its change' : null;
}

class _Switch() extends _Control {
  this : super('switch');

  bool value = false;

  @override
  Widget build() => _built(value);

  Widget _built(bool value) => GlassSwitch(
    key: ValueKey(key),
    value: value,
    statesController: states,
    focusNode: focus,
    onChanged: !enabled
        ? null
        : (next) {
            hears('$next over $value', ok: next != value);
            if (follows) set(() => this.value = next);
          },
  );

  @override
  String change(math.Random random) {
    value = !value;
    return 'value $value';
  }

  @override
  String? atRest(WidgetTester tester) =>
      states.value.contains(WidgetState.selected) == value
      ? null
      : '$name shows ${states.value} over $value';
}

class _Segments() extends _Control {
  this : super('segments');

  int count = 3;
  int value = 0;

  @override
  Widget build() => _built(count);

  Widget _built(int count) => GlassSegmentedControl<int>(
    key: ValueKey(key),
    segments: [
      for (var i = 0; i < count; i++)
        GlassSegment(value: i, label: Text('S$i'), enabled: i != 1),
    ],
    value: value,
    statesController: states,
    focusNode: focus,
    onChanged: !enabled
        ? null
        : (next) {
            hears('$next of $count', ok: next < count && next != 1);
            if (follows) set(() => value = next);
          },
  );

  @override
  String change(math.Random random) {
    if (random.nextBool()) {
      value = random.nextInt(count);
      return 'value $value';
    }
    count = 2 + random.nextInt(4);
    value = math.min(value, count - 1);
    return 'count $count';
  }

  @override
  String? atRest(WidgetTester tester) {
    final selected = [
      for (var i = 0; i < count; i++)
        if (tester
                .getSemantics(find.bySemanticsLabel('S$i'))
                .flagsCollection
                .isSelected ==
            Tristate.isTrue)
          i,
    ];
    return selected.length == 1 && selected.single == value
        ? null
        : '$name reads $selected selected of $value';
  }
}

class _Pages() extends _Control {
  this : super('pages');

  int count = 12;
  int value = 3;
  late ValueListenable<GlassPageControlPose> pose;

  Widget look(BuildContext context, GlassPageControlDetails details) {
    pose = details.pose;
    return const SizedBox.expand();
  }

  @override
  Widget build() => _built(count);

  Widget _built(int count) => GlassPageControl(
    style: GlassPageControlStyle(builder: look),
    key: ValueKey(key),
    count: count,
    page: value,
    statesController: states,
    focusNode: focus,
    onChanged: !enabled
        ? null
        : (next) {
            hears('$next of $count', ok: next >= 0 && next < count);
            if (follows) set(() => value = next);
          },
  );

  @override
  String change(math.Random random) {
    if (random.nextBool()) {
      value = random.nextInt(count);
      return 'value $value';
    }
    count = 1 + random.nextInt(30);
    value = math.min(value, count - 1);
    return 'count $count';
  }

  @override
  String? atRest(WidgetTester tester) => pose.value.page == value
      ? null
      : '$name shows ${pose.value.page} of $value';
}

class _Wheel(final bool looping) extends _Control {
  this : super(looping ? 'looping wheel' : 'wheel');

  int count = 12;
  int value = 3;

  @override
  Widget build() => _built(count);

  Widget _built(int count) => GlassPicker(
    key: ValueKey(key),
    columns: [
      GlassPickerColumn(
        titles: [for (var i = 0; i < count; i++) 'R$i'],
        value: value,
        looping: looping,
        statesController: states,
        focusNode: focus,
        onChanged: !enabled
            ? null
            : (next) {
                hears('$next of $count', ok: next >= 0 && next < count);
                if (follows) set(() => value = next);
              },
      ),
    ],
  );

  @override
  String change(math.Random random) {
    if (random.nextBool()) {
      value = random.nextInt(count);
      return 'value $value';
    }
    count = 1 + random.nextInt(30);
    value = math.min(value, count - 1);
    return 'count $count';
  }

  @override
  String? atRest(WidgetTester tester) {
    final wheel = tester.widget<ListWheelScrollView>(
      find.descendant(
        of: find.byKey(box, skipOffstage: false),
        matching: find.byType(ListWheelScrollView, skipOffstage: false),
        skipOffstage: false,
      ),
    );
    final row = (wheel.controller! as FixedExtentScrollController).selectedItem;
    return row % count == value ? null : '$name shows ${row % count} of $value';
  }
}

class _Button() extends _Control {
  this : super('button');

  bool repeats = true;

  @override
  Widget build() => GlassButton(
    key: ValueKey(key),
    autorepeat: repeats,
    statesController: states,
    focusNode: focus,
    onPressed: !enabled ? null : () => hears('a press'),
    child: const Text('Go'),
  );

  @override
  String change(math.Random random) {
    repeats = !repeats;
    return 'repeats $repeats';
  }

  @override
  String? atRest(WidgetTester tester) => null;
}

class _Calendar() extends _Control {
  this : super('calendar');

  DateTime value = DateTime(2026, 10, 14);
  DateTime? maximum;

  // The month that has to show: of the day the app set last, or the one the
  // user has turned to since.
  late DateTime month = _monthOf(_shown);

  DateTime get _shown => switch (maximum) {
    final most? when value.isAfter(most) => most,
    _ => value,
  };

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  @override
  void replaced() {
    super.replaced();
    month = _monthOf(_shown);
  }

  @override
  Widget build() => _built(maximum);

  Widget _built(DateTime? maximum) => GlassDatePicker(
    key: ValueKey(key),
    value: value,
    maximumDate: maximum,
    today: DateTime(2026, 10, 3),
    statesController: states,
    focusNode: focus,
    onChanged: !enabled
        ? null
        : (next) {
            hears(
              '$next up to $maximum',
              ok: maximum == null || !next.isAfter(maximum),
            );
            if (follows) set(() => value = next);
          },
    onDisplayedMonthChanged: (next) => month = next,
  );

  @override
  String change(math.Random random) {
    final before = _shown;
    final said = _changed(random);
    final beyond = switch (maximum) {
      final most? => month.isAfter(most),
      null => false,
    };
    if (_shown != before || beyond) month = _monthOf(_shown);
    return said;
  }

  String _changed(math.Random random) {
    if (random.nextBool()) {
      value = DateTime(2026, 1 + random.nextInt(24), 1 + random.nextInt(28));
      return 'value $value';
    }
    maximum = random.nextBool()
        ? null
        : DateTime(2026, 1 + random.nextInt(24), 1 + random.nextInt(28));
    return 'maximum $maximum';
  }

  @override
  String? atRest(WidgetTester tester) {
    final title = const DefaultGlassLocalizations().monthYear(month);
    return find.text(title, skipOffstage: false).evaluate().isNotEmpty
        ? null
        : '$name does not show $title';
  }
}

class const _Page(final _Control control, {super.key}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  bool shown = true;
  double scale = 1;
  TextDirection direction = TextDirection.ltr;
  bool reduced = false;

  void change(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) {
    final control = widget.control..set = change;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: reduced,
      ),
      child: Directionality(
        textDirection: direction,
        child: Offstage(
          offstage: !shown,
          child: TickerMode(
            enabled: shown,
            child: Center(
              child: SizedBox(
                width: 330,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KeyedSubtree(key: control.box, child: control.build()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _keys = [
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
  LogicalKeyboardKey.pageUp,
  LogicalKeyboardKey.pageDown,
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.tab,
];

int _pointer = 9000;

/// How many walks each control takes.
const _seeds = int.fromEnvironment('SEEDS', defaultValue: 12);

Future<void> _walk(WidgetTester tester, _Control control, int seed) async {
  final random = math.Random(seed);
  final now = pinDeviceTime(tester);
  final page = GlobalKey<_PageState>();
  final log = <String>[];
  addTearDown(control.dispose);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  await tester.pumpWidget(
    GlassTestApp(home: _Page(control, key: page)),
  );
  await tester.settleMotion();
  final fingers = <TestGesture>[];
  final held = <LogicalKeyboardKey>{};

  void check() {
    String why(Object what) =>
        '$what\n${log.reversed.take(14).toList().reversed.join('\n')}';
    final fault = tester.takeException();
    if (fault != null) fail(why(fault as Object));
    if (control.faults.isNotEmpty) fail(why(control.faults));
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      check();
    }
  }

  Rect rect() {
    final box = control.box.currentContext!.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  Offset somewhere() {
    final at = rect();
    return at.topLeft +
        Offset(
          random.nextDouble() * at.width,
          random.nextDouble() * at.height,
        );
  }

  for (var step = 0; step < 60; step++) {
    final state = page.currentState!;
    switch (random.nextInt(16)) {
      case 0 || 1 || 2 when fingers.length < 2 && state.shown:
        final at = control is _Slider && random.nextInt(3) > 0
            ? _thumbOf(control, rect(), state.direction)
            : somewhere();
        final finger = await tester.createGesture(pointer: _pointer++);
        await finger.down(at, timeStamp: now());
        fingers.add(finger);
        log.add('a finger lands at $at');
      case 3 || 4 || 5 when fingers.isNotEmpty:
        final finger = fingers[random.nextInt(fingers.length)];
        final by = Offset(
          (random.nextDouble() - 0.5) * 60,
          (random.nextDouble() - 0.5) * 60,
        );
        log.add('a finger moves by ${by * 4}');
        for (var i = 0; i < 4; i++) {
          await finger.moveBy(by, timeStamp: now());
          await frames(1);
        }
      case 6 || 7 when fingers.isNotEmpty:
        final finger = fingers.removeAt(random.nextInt(fingers.length));
        if (random.nextInt(5) == 0) {
          await finger.cancel();
          log.add('a finger is cancelled');
        } else {
          await finger.up(timeStamp: now());
          log.add('a finger lifts');
        }
      case 8:
        final key = _keys[random.nextInt(_keys.length)];
        if (held.remove(key)) {
          await tester.sendKeyUpEvent(key);
          log.add('${key.keyLabel} up');
        } else {
          if (random.nextBool() && control.enabled) {
            control.focus.requestFocus();
          }
          held.add(key);
          await tester.sendKeyDownEvent(key);
          for (var i = random.nextInt(4); i > 0; i--) {
            await frames(2);
            await tester.sendKeyRepeatEvent(key);
          }
          log.add('${key.keyLabel} down');
        }
      case 9 || 10 || 11:
        state.change(() => log.add(control.change(random)));
      case 12:
        state.change(() {
          control.enabled = !control.enabled;
          log.add('enabled ${control.enabled}');
        });
      case 13:
        state.change(() {
          switch (random.nextInt(4)) {
            case 0:
              state.scale = [1.0, 2.0, 3.1][random.nextInt(3)];
              log.add('scale ${state.scale}');
            case 1:
              state.direction = state.direction == .ltr ? .rtl : .ltr;
              log.add('${state.direction}');
            case 2:
              state.reduced = !state.reduced;
              log.add('reduced ${state.reduced}');
            default:
              control.follows = !control.follows;
              log.add('follows ${control.follows}');
          }
        });
      case 14:
        state.change(() {
          state.shown = !state.shown;
          log.add('shown ${state.shown}');
        });
      case 15 when random.nextInt(3) == 0:
        state.change(() {
          control.replaced();
          log.add('a new key');
        });
      default:
    }
    await frames(random.nextInt(12));
  }

  // At rest it shows what the app says, holds nothing and asks for nothing.
  for (final key in held) {
    await tester.sendKeyUpEvent(key);
  }
  for (final finger in fingers) {
    await finger.up(timeStamp: now());
  }
  log.add('all lets go');
  final state = page.currentState!;
  state.change(() => state.shown = true);
  await frames(30);
  await tester.settleMotion();
  check();
  String why(String what) =>
      '$what\n${log.reversed.take(14).toList().reversed.join('\n')}';
  expect(tester.binding.hasScheduledFrame, isFalse, reason: why('no rest'));
  // A finger held on the segments at a large text size leaves them open in a
  // bubble, over which the control still shows what the app says.
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  if (navigator.canPop()) {
    navigator.pop();
    await tester.settleMotion();
    check();
  }
  expect(control.atRest(tester), isNull, reason: why('at rest'));
  expect(
    control.states.value.intersection(const {
      WidgetState.pressed,
      WidgetState.dragged,
      WidgetState.hovered,
    }),
    isEmpty,
    reason: why('holds'),
  );
  expect(
    control.states.value.contains(WidgetState.disabled),
    !control.enabled,
    reason: why('disabled'),
  );
}

Offset _thumbOf(_Slider slider, Rect rect, TextDirection direction) {
  final unit = ((slider.value - slider.min) / (slider.max - slider.min)).clamp(
    0.0,
    1.0,
  );
  final x = 19 + unit * (rect.width - 38);
  return Offset(
    direction == .ltr ? rect.left + x : rect.right - x,
    rect.center.dy,
  );
}

void main() {
  for (final MapEntry(key: name, value: make) in <String, _Control Function()>{
    'a slider': () => _Slider(false),
    'a stepped slider': () => _Slider(true),
    'a stepper': _Stepper.new,
    'a switch': _Switch.new,
    'segments': _Segments.new,
    'a page control': _Pages.new,
    'a wheel': () => _Wheel(false),
    'a looping wheel': () => _Wheel(true),
    'a repeating button': _Button.new,
    'a calendar': _Calendar.new,
  }.entries) {
    for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
      testWidgets('$name keeps to what its app says whatever changes while '
          'fingers and keys hold it ($seed)', (tester) async {
        MotionClock.debugReset();
        await _walk(tester, make(), seed);
      });
    }
  }
}
