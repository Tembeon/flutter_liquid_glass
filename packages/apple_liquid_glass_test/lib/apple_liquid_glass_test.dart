/// Test helpers for apps built with `apple_liquid_glass`: actions on its
/// widgets as a user takes them, a wait for its motion to settle, and a
/// scope whose glass draws the same on every machine.
///
/// Add it to `dev_dependencies` beside `flutter_test`:
///
/// ```dart
/// testWidgets('the alarm turns on', (tester) async {
///   await tester.pumpWidget(
///     WidgetsApp(
///       color: const Color(0xFF000000),
///       pageRouteBuilder: <T>(settings, builder) =>
///           GlassPageRoute<T>(builder: builder, settings: settings),
///       builder: (context, page) => GlassTestScope(child: page!),
///       home: const AlarmPage(),
///     ),
///   );
///   await tester.toggleGlassSwitch(find.byType(GlassSwitch));
///   await tester.pickGlassMenuItem(find.text('Repeat'), 'Weekdays');
///   expect(find.text('Weekdays'), findsOneWidget);
/// });
/// ```
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The step [GlassTester.settleMotion] pumps by: a frame at 60 Hz.
const Duration glassFrame = Duration(milliseconds: 16);

/// What the widgets of `apple_liquid_glass` take from a test, as a user
/// gives it.
extension GlassTester on WidgetTester {
  /// Pumps frames of [step] until nothing has asked for a frame for
  /// [quiet], and returns how many it pumped.
  ///
  /// The widgets' springs come to rest by their own rule, not after a
  /// number of frames, so this waits for that rest rather than for a fixed
  /// count. The quiet stretch lets the motion clock's timers run out too:
  /// a step that waits without asking for frames, such as the 0.05 s a
  /// sheet waits after a tap on its top before it changes its detent, as
  /// UIKit's does, or a tap that waits to tell itself from a double tap.
  /// It fails past
  /// [timeout], as a motion that never rests is a bug. Unlike
  /// `pumpAndSettle`, whose 100 ms steps a spring crosses in large jumps, it
  /// steps by real frames.
  Future<int> settleMotion({
    Duration step = glassFrame,
    Duration quiet = const Duration(milliseconds: 400),
    Duration timeout = const Duration(seconds: 10),
  }) async {
    var elapsed = Duration.zero;
    var still = Duration.zero;
    var frames = 0;
    while (still < quiet) {
      if (elapsed > timeout) {
        throw FlutterError(
          'The motion did not settle within $timeout: a spring or loop '
          'keeps asking for frames.',
        );
      }
      await pump(step);
      elapsed += step;
      frames++;
      still = binding.hasScheduledFrame ? Duration.zero : still + step;
    }
    return frames;
  }

  /// Taps the switch [glassSwitch] finds and waits for its knob to rest.
  Future<void> toggleGlassSwitch(Finder glassSwitch) async {
    await tap(glassSwitch);
    await settleMotion();
  }

  /// Taps [anchor] to open its menu, picks the entry titled [title] and
  /// waits for the menu to close.
  Future<void> pickGlassMenuItem(Finder anchor, String title) async {
    await tap(anchor);
    await settleMotion();
    await tap(find.text(title).last);
    await settleMotion();
  }

  /// Swipes the row [row] finds open on its trailing actions, or its
  /// leading ones, and waits for it to rest open.
  Future<void> swipeGlassRow(Finder row, {bool leading = false}) async {
    await drag(row, Offset(leading ? 200 : -200, 0), touchSlopX: 0);
    await settleMotion();
  }

  /// Swipes the row [row] finds open and taps its action titled [title].
  Future<void> pickGlassSwipeAction(
    Finder row,
    String title, {
    bool leading = false,
  }) async {
    await swipeGlassRow(row, leading: leading);
    await tap(find.text(title));
    await settleMotion();
  }

  /// Taps the plus half of the stepper [stepper] finds, or the minus half
  /// when [up] is false; in right to left the halves trade sides, as the
  /// stepper's do.
  Future<void> stepGlassStepper(Finder stepper, {bool up = true}) async {
    final box = getRect(stepper);
    final rtl = Directionality.of(element(stepper)) == TextDirection.rtl;
    final increments = up != rtl;
    await tapAt(
      Offset(
        increments ? box.right - box.width / 4 : box.left + box.width / 4,
        box.center.dy,
      ),
    );
    await settleMotion();
  }

  /// Drags the thumb of the slider [slider] finds, a `GlassSlider` or a
  /// raw one, to [value] and waits for it to rest.
  ///
  /// The finger moves past the pan's slop, which the slider does not
  /// count, and holds still before it lifts, so the release does not
  /// glide; a stepped slider takes the stop nearest [value].
  Future<void> setGlassSlider(Finder slider, double value) async {
    final raw = _raw<RawGlassSlider>(slider);
    final widget = this.widget<RawGlassSlider>(raw);
    final box = getRect(raw);
    final metrics = widget.metrics;
    final rtl = Directionality.of(element(raw)) == TextDirection.rtl;
    double unit(double v) =>
        ((v - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);
    final along =
        metrics.thumbSize.width / 2 +
        unit(widget.value) * (box.width - metrics.thumbSize.width);
    final from = Offset(
      rtl ? box.right - along : box.left + along,
      box.center.dy,
    );
    var dx = (unit(value) - unit(widget.value)) * box.width;
    if (dx == 0) return;
    dx += dx.sign * SliderMotion.panSlop;
    if (rtl) dx = -dx;
    final gesture = await startGesture(from);
    await _slide(gesture, from, Offset(dx, 0));
    await gesture.up();
    await settleMotion();
  }

  /// Turns the wheel [wheel] finds, a raw wheel or one inside a picker, to
  /// [row] with a finger and waits for it to rest; a looping wheel turns
  /// the shorter way.
  ///
  /// The finger drags slowly and holds still before it lifts, so the wheel
  /// snaps to the row under it without a glide. The wheel's value must
  /// follow its `onChanged`.
  Future<void> pickGlassWheelRow(Finder wheel, int row) async {
    final raw = _raw<RawGlassWheel>(wheel);
    for (var attempt = 0; attempt < 4; attempt++) {
      final widget = this.widget<RawGlassWheel>(raw);
      var rows = row - widget.value;
      if (widget.looping) {
        final count = widget.count;
        rows = ((rows % count) + count) % count;
        if (rows > count / 2) rows -= count;
      }
      if (rows == 0) return;
      final from = getCenter(raw);
      final gesture = await startGesture(from);
      await _slide(gesture, from, Offset(0, -rows * widget.itemExtent));
      await gesture.up();
      await settleMotion();
    }
    throw FlutterError(
      'pickGlassWheelRow could not bring the wheel to row $row: does its '
      'value follow its onChanged?',
    );
  }

  /// Picks [day] on the calendar date picker on screen as a finger does:
  /// taps its month arrows until the month shows, then the day, and waits.
  ///
  /// The arrows and the days are found by what a screen reader reads for
  /// them in the picker's `GlassLocalizations`, so one calendar should be on
  /// screen.
  Future<void> pickGlassDate(Finder calendar, DateTime day) async {
    final semantics = ensureSemantics();
    try {
      final raw = _raw<RawGlassDatePicker>(calendar);
      final words = GlassLocalizations.of(element(raw));
      FinderBase<SemanticsNode> cell(DateTime date) => find.semantics.byLabel(
        RegExp('^${RegExp.escape(words.dayLabel(date, today: false))}'),
      );
      DateTime? shown() {
        final value = widget<RawGlassDatePicker>(raw).value;
        for (var k = 0; k <= 120; k++) {
          for (final step in {k, -k}) {
            final month = DateTime(value.year, value.month + step, 15);
            if (cell(month).evaluate().isNotEmpty) return month;
          }
        }
        return null;
      }

      for (var turns = 0; turns < 240; turns++) {
        final target = cell(day);
        if (target.evaluate().isNotEmpty) {
          await tapAt(_onScreen(target.evaluate().first).center);
          await settleMotion();
          return;
        }
        final month = shown();
        if (month == null) break;
        final later = DateTime(day.year, day.month).isAfter(
          DateTime(month.year, month.month),
        );
        final arrow = find.semantics.byLabel(
          later ? words.nextMonthLabel : words.previousMonthLabel,
        );
        await tapAt(_onScreen(arrow.evaluate().first).center);
        await settleMotion();
      }
      throw FlutterError('pickGlassDate found no way to $day on the calendar.');
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the grabber band at the top of the sheet [inSheet] lies in until
  /// the sheet rests at [detent], as a finger cycles a sheet's detents, and
  /// waits after each tap.
  Future<void> stepGlassSheetTo(Finder inSheet, GlassSheetDetent detent) async {
    final semantics = ensureSemantics();
    try {
      final sheet = GlassSheet.of(element(inSheet));
      if (!sheet.detents.contains(detent)) {
        throw FlutterError('The sheet has no $detent among ${sheet.detents}.');
      }
      final grabber = find.semantics.byLabel(
        GlassLocalizations.of(element(inSheet)).sheetGrabberLabel,
      );
      for (var taps = 0; taps <= sheet.detents.length; taps++) {
        if (sheet.detent == detent) return;
        await tapAt(
          _onScreen(grabber.evaluate().last).topCenter + const Offset(0, 4),
        );
        await settleMotion();
      }
      throw FlutterError('The sheet did not come to $detent.');
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the bar item whose `GlassBarItem.key` is [key] where the bar
  /// draws it and waits; the bar, not the item's own box, takes the touch.
  Future<void> tapGlassBarItem(LocalKey key) async {
    await tapAt(getCenter(find.glassBarItem(key)));
    await settleMotion();
  }

  /// Focuses the field [field] finds, a text or search field, puts [text]
  /// in it as the keyboard would and waits.
  Future<void> typeIntoGlassField(Finder field, String text) async {
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    await tap(editable);
    await enterText(editable, text);
    await settleMotion();
  }
}

extension on WidgetTester {
  Finder _raw<T extends Widget>(Finder outer) => find
      .descendant(of: outer, matching: find.byType(T), matchRoot: true)
      .first;

  // Moves a finger by [by] in small steps a frame apart, then holds it
  // still, moving by nothing each frame, so the velocity the release reads
  // is zero.
  Future<void> _slide(TestGesture gesture, Offset from, Offset by) async {
    const steps = 24;
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(from + by * (i / steps));
      await pump(glassFrame);
    }
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(Offset.zero);
      await pump(glassFrame);
    }
  }

  // A semantics node's rect on screen in logical pixels: its transforms
  // lead to the root's device pixels.
  Rect _onScreen(SemanticsNode node) {
    var rect = node.rect;
    for (SemanticsNode? at = node; at != null; at = at.parent) {
      final transform = at.transform;
      if (transform != null) rect = MatrixUtils.transformRect(transform, rect);
    }
    final ratio = view.devicePixelRatio;
    return Rect.fromLTRB(
      rect.left / ratio,
      rect.top / ratio,
      rect.right / ratio,
      rect.bottom / ratio,
    );
  }
}

/// Finders for the widgets of `apple_liquid_glass`.
extension GlassFinders on CommonFinders {
  /// Finds the item of a navigation bar or toolbar whose `GlassBarItem.key`
  /// is [key], as the bar draws it.
  Finder glassBarItem(LocalKey key, {bool skipOffstage = true}) =>
      byWidgetPredicate(
        (widget) => debugIsGlassBarItem(widget, key),
        description: 'the bar item $key',
        skipOffstage: skipOffstage,
      );
}

/// A `GlassScope` whose glass draws the same on every machine, for goldens
/// and pixel tests: the flat renderer, which reads nothing of the GPU.
///
/// The widgets' layout, motion and colors are those of any scope; only
/// liquid glass, whose pixels depend on the GPU, is drawn flat.
class GlassTestScope extends StatelessWidget {
  /// Puts [child] under a scope of [data].
  const GlassTestScope({
    required this.child,
    this.data = const GlassThemeData(),
    super.key,
  });

  /// The theme.
  final GlassThemeData data;

  /// The subtree under test.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      GlassScope(renderer: const FlatGlassRenderer(), data: data, child: child);
}
