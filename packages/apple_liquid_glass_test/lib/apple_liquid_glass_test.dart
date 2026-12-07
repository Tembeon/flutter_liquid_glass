/// Test helpers for apps built with `apple_liquid_glass`: actions on its
/// widgets as a user takes them, finders for what its widgets draw, a wait
/// for its motion to settle, and a scope whose glass draws the same on
/// every machine.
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
///   await tester.selectGlassTab('Alarms');
///   await tester.toggleGlassSwitch(find.byType(GlassSwitch));
///   await tester.pickGlassMenuItem(find.text('Repeat'), 'Weekdays');
///   expect(find.text('Weekdays'), findsOneWidget);
/// });
/// ```
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

export 'package:apple_liquid_glass/kinesis/testing.dart' show ManualMotionClock;

export 'src/island_probe.dart';
export 'src/motion_clock.dart';

/// The step [GlassTester.settleMotion] pumps by: a frame at 60 Hz.
const Duration glassFrame = Duration(milliseconds: 16);

/// What the widgets of `apple_liquid_glass` take from a test, as a user
/// gives it.
extension GlassTester on WidgetTester {
  /// Pumps frames of [step] until nothing has asked for a frame and every
  /// motion value has rested ([MotionClock.isSettled]) for [quiet], and
  /// returns how many it pumped.
  ///
  /// The widgets' springs come to rest by their own rule, not after a
  /// number of frames, so this waits for that rest rather than for a fixed
  /// count. A value that waits out a delay without asking for frames, such
  /// as a spring given one, is waited for too. The quiet stretch lets short
  /// timers run out: the 0.05 s a sheet waits after a tap on its top before
  /// it changes its detent, as UIKit's does, or a tap that waits to tell
  /// itself from a double tap. A longer stay, such as a toast's, is not
  /// waited out.
  /// It fails past
  /// [timeout], as a motion that never rests is a bug. Unlike
  /// `pumpAndSettle`, whose 100 ms steps a spring crosses in large jumps, it
  /// steps by real frames.
  Future<int> settleMotion({
    Duration step = glassFrame,
    Duration quiet = _quiet,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final frames = await _settle(step, quiet, timeout);
    if (frames == null) {
      throw FlutterError(
        'The motion did not settle within $timeout: a spring or loop '
        'keeps asking for frames.',
      );
    }
    return frames;
  }

  /// Taps the switch [glassSwitch] finds and waits for its knob to rest.
  Future<void> toggleGlassSwitch(Finder glassSwitch) async {
    await tap(glassSwitch);
    await settleMotion();
  }

  /// Taps the segment of [value] in the segmented control [control] finds
  /// and waits for the lens to rest on it.
  ///
  /// The segment is found by its `GlassSegment.label`, so a segment of an
  /// icon alone is found as one of text.
  Future<void> selectGlassSegment(Finder control, Object? value) async {
    final found = _inside<GlassSegmentedControl<Object?>>(control);
    final segments = widget<GlassSegmentedControl<Object?>>(found).segments;
    final segment = segments.where((segment) => segment.value == value);
    if (segment.isEmpty) {
      throw FlutterError(
        'The segmented control has no segment of $value among '
        '${segments.map((segment) => segment.value)}.',
      );
    }
    final label = find.descendant(
      of: found,
      matching: find.byWidget(segment.first.label),
    );
    await tapAt(getCenter(label.first));
    await settleMotion();
  }

  /// Taps the tab [GlassFinders.glassTab] finds for [tab] and waits.
  ///
  /// Where the tabs stand in a sidebar hidden behind its button, as a
  /// `GlassTabScaffold` keeps them in a narrow window, it taps the button
  /// first and picks the tab from the sidebar that shows.
  Future<void> selectGlassTab(Object tab) async {
    final semantics = ensureSemantics();
    try {
      if (find.glassTab(tab).evaluate().isEmpty) {
        final strings = _strings();
        final button = find
            .bySemanticsLabel(strings.showSidebarLabel)
            .evaluate()
            .where((button) => _shellOf(button)?.widget is! GlassSplitView)
            .firstOrNull;
        if (button != null) {
          await _tapAtCenter(button);
          await settleMotion();
        }
      }
      final target = find.glassTab(tab);
      if (target.evaluate().isEmpty) {
        throw FlutterError('No tab of $tab shows on screen.');
      }
      await tapAt(getCenter(target.first));
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the button that shows or hides a sidebar and waits: the tab
  /// sidebar's of a `GlassTabScaffold` or a `GlassTabSidebar`, or the list
  /// column's of a `GlassSplitView`.
  ///
  /// The buttons are found by what a screen reader reads for them, Show
  /// Sidebar or Hide Sidebar in the app's `GlassLocalizations`. Where
  /// several shells show one, as a scaffold whose tab is a split view does,
  /// [shell] says whose to tap: a finder of the scaffold, the sidebar or
  /// the split view.
  Future<void> toggleGlassSidebar([Finder? shell]) async {
    final semantics = ensureSemantics();
    try {
      final strings = _strings();
      final label = RegExp(
        '^(${RegExp.escape(strings.showSidebarLabel)}|'
        '${RegExp.escape(strings.hideSidebarLabel)})\$',
      );
      final owner = shell == null
          ? null
          : element(
              find
                  .descendant(
                    of: shell,
                    matching: find.byWidgetPredicate(_isShell),
                    matchRoot: true,
                  )
                  .first,
            );
      final buttons = find
          .bySemanticsLabel(label)
          .evaluate()
          .where((button) => owner == null || _shellOf(button) == owner);
      if (buttons.isEmpty) {
        throw FlutterError('No sidebar button shows on screen.');
      }
      if (buttons.map(_shellOf).toSet().length > 1) {
        throw FlutterError(
          'Several shells show a sidebar button: pass the one to toggle.',
        );
      }
      await _tapAtCenter(buttons.first);
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Taps [anchor] to open its menu, picks the entry titled [title] and
  /// waits for the menu to close; [submenus] are the titles of the
  /// submenus to open on the way, outermost first.
  ///
  /// The entries are found with [GlassSemanticsFinders.glassMenuItem], so
  /// an entry titled as the anchor's own text is told apart from it.
  Future<void> pickGlassMenuItem(
    Finder anchor,
    String title, {
    List<String> submenus = const [],
  }) async {
    await tap(anchor);
    await settleMotion();
    await _pickInMenu(title, submenus);
  }

  /// Presses [target], the child of a `GlassContextMenu` or a
  /// `GlassListRow` under a `GlassListContextMenu`, and holds it until its
  /// menu shows, then lifts the finger, which leaves the menu open, and
  /// waits.
  ///
  /// It holds until a menu's entries show rather than for a set time, so
  /// it follows the hold the menu asks for.
  Future<void> openGlassContextMenu(Finder target) async {
    final semantics = ensureSemantics();
    try {
      final gesture = await startGesture(getCenter(target));
      final entries = find.semantics.byPredicate(_isMenuItem);
      var held = Duration.zero;
      while (entries.evaluate().isEmpty) {
        if (held > const Duration(seconds: 3)) {
          await gesture.up();
          throw FlutterError('No menu showed after a hold of $held.');
        }
        await pump(glassFrame);
        held += glassFrame;
      }
      await gesture.up();
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Opens the context menu of [target] as [openGlassContextMenu] does,
  /// picks the entry titled [title] and waits for the menu to close;
  /// [submenus] are the titles of the submenus to open on the way,
  /// outermost first.
  Future<void> pickGlassContextMenuItem(
    Finder target,
    String title, {
    List<String> submenus = const [],
  }) async {
    await openGlassContextMenu(target);
    await _pickInMenu(title, submenus);
  }

  /// Taps the action titled [title] of the alert or the action sheet on
  /// screen and waits for it to close.
  ///
  /// The action is found by what a screen reader reads for it, its title,
  /// among the buttons of the topmost dialog. An action sheet shown as a
  /// popover draws no cancel action; [dismissGlassPresentation] chooses it.
  Future<void> pickGlassAlertAction(String title) async {
    final semantics = ensureSemantics();
    try {
      final dialogs = find.semantics.byPredicate(
        (node) =>
            node.role == SemanticsRole.alertDialog ||
            node.role == SemanticsRole.dialog,
      );
      final action = find.semantics.descendant(
        of: dialogs,
        matching: find.semantics.byPredicate(
          (node) =>
              node.label == title &&
              node.getSemanticsData().flagsCollection.isButton,
        ),
      );
      final found = action.evaluate();
      if (found.isEmpty) {
        throw FlutterError('No alert or action sheet shows an action $title.');
      }
      await tapAt(_onScreen(found.last).center);
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Dismisses the topmost presentation a tap outside dismisses, a popover,
  /// an action sheet (with its cancel action), a menu, a compact date
  /// picker's calendar or a sheet over dimming, and waits for it to close.
  ///
  /// It acts on the dimming around the presentation as a screen reader
  /// does, through the dismissal the dimming offers under its label in the
  /// app's `GlassLocalizations` (Dismiss popover, Dismiss menu and so on),
  /// the same dismissal a finger's tap outside makes.
  Future<void> dismissGlassPresentation() async {
    final semantics = ensureSemantics();
    try {
      final strings = _strings();
      final labels = {
        strings.popoverDismissLabel,
        strings.actionSheetDismissLabel,
        strings.menuDismissLabel,
        strings.datePickerDismissLabel,
        strings.sheetDismissLabel,
      };
      final dimmings = find.semantics
          .byPredicate((node) => labels.contains(node.label))
          .evaluate();
      if (dimmings.isEmpty) {
        throw FlutterError(
          'No presentation that a tap outside dismisses shows on screen.',
        );
      }
      final dimming = dimmings.last;
      final data = dimming.getSemanticsData();
      dimming.owner!.performAction(
        dimming.id,
        data.hasAction(SemanticsAction.tap)
            ? SemanticsAction.tap
            : SemanticsAction.dismiss,
      );
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Swipes the toast [toast] finds up, as a finger sends a toast away, and
  /// waits for it to leave.
  Future<void> dismissGlassToast(Finder toast) async {
    final from = getCenter(toast);
    final gesture = await startGesture(from);
    await _slide(gesture, from, const Offset(0, -60));
    await gesture.up();
    await settleMotion();
  }

  /// Swipes the row [row] finds open on its trailing actions, or its
  /// leading ones, and waits for it to rest open: a quick swipe, which
  /// opens a row however wide its actions, 20 points short of the 0.525 of
  /// the row where a full swipe performs the first action.
  Future<void> swipeGlassRow(Finder row, {bool leading = false}) async {
    final actions = find
        .ancestor(of: row, matching: find.byType(GlassSwipeActions))
        .first;
    final reach = getSize(actions).width * SwipeActionsMotion.commitShare - 20;
    final gesture = await startGesture(getCenter(row));
    await pump(glassFrame);
    await gesture.moveBy(Offset(leading ? reach : -reach, 0));
    await pump(glassFrame);
    await gesture.up();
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

  /// Taps the page control [pageControl] finds, a `GlassPageControl` or a
  /// raw one, on the side of the way to [page], a page a tap, until it
  /// shows [page], and waits after each tap.
  ///
  /// A tap steps toward the side of the current dot it lands on, so it taps
  /// by the end of the control the pages run to: its reading direction's,
  /// or its `direction`'s. The control's page must follow its `onChanged`.
  Future<void> pickGlassPage(Finder pageControl, int page) async {
    final raw = _inside<RawGlassPageControl>(pageControl);
    final count = widget<RawGlassPageControl>(raw).count;
    if (page < 0 || page >= count) {
      throw FlutterError('The page control has no page $page of $count.');
    }
    for (var taps = 0; taps <= count; taps++) {
      final control = widget<RawGlassPageControl>(raw);
      if (control.page == page) return;
      final box = getRect(raw);
      final rtl = Directionality.of(element(raw)) == TextDirection.rtl;
      final forward =
          control.direction ?? (rtl ? AxisDirection.left : AxisDirection.right);
      final toward = page > control.page ? forward : flipAxisDirection(forward);
      final end = switch (toward) {
        AxisDirection.right => box.centerRight - const Offset(6, 0),
        AxisDirection.left => box.centerLeft + const Offset(6, 0),
        AxisDirection.down => box.bottomCenter - const Offset(0, 6),
        AxisDirection.up => box.topCenter + const Offset(0, 6),
      };
      await tapAt(end);
      await settleMotion();
    }
    throw FlutterError(
      'pickGlassPage could not bring the page control to page $page: does '
      'its page follow its onChanged?',
    );
  }

  /// Drags the thumb of the slider [slider] finds, a `GlassSlider` or a
  /// raw one, to [value] and waits for it to rest.
  ///
  /// The finger moves past the pan's slop, which the slider does not
  /// count, and holds still before it lifts, so the release does not
  /// glide; a stepped slider takes the stop nearest [value].
  Future<void> setGlassSlider(Finder slider, double value) async {
    final raw = _inside<RawGlassSlider>(slider);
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
    final raw = _inside<RawGlassWheel>(wheel);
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
      await _slide(gesture, from, Offset(0, -rows * widget.cylinder.row));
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
      final raw = _inside<RawGlassDatePicker>(calendar);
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

  /// Taps the clear button of the field [field] finds, a search field or a
  /// text field that shows one, and waits.
  ///
  /// The button is found by what a screen reader reads for it: the search
  /// field's `clearSemanticLabel`, or Clear text in the app's
  /// `GlassLocalizations`.
  Future<void> clearGlassField(Finder field) async {
    final semantics = ensureSemantics();
    try {
      final search = find.descendant(
        of: field,
        matching: find.byType(GlassSearchField),
        matchRoot: true,
      );
      final label = search.evaluate().isEmpty
          ? null
          : widget<GlassSearchField>(search.first).clearSemanticLabel;
      final button = find.descendant(
        of: field,
        matching: find.bySemanticsLabel(
          label ?? GlassLocalizations.of(element(field)).clearTextLabel,
        ),
      );
      if (button.evaluate().isEmpty) {
        throw FlutterError('The field shows no clear button.');
      }
      await tapAt(getCenter(button.first));
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Drags the content of the scroll view [scrollView] finds by [by]
  /// points toward its end, a positive [by] taking the content under the
  /// top bar of its page, and waits for the bars to follow.
  ///
  /// The finger starts at the middle of the scroll view, clear of the bars,
  /// moves past the drag's slop, which scrolls nothing, then follows the
  /// content until it has moved [by], or to the end it reaches first, and
  /// holds still
  /// before it lifts, so the content does not glide on. The bars see a
  /// finger's scroll, so their edge effects fade as they do under a finger,
  /// where a jump of the content shows them at once.
  Future<void> scrollGlassContent(Finder scrollView, double by) async {
    final scrollable = _inside<Scrollable>(scrollView);
    final state = this.state<ScrollableState>(scrollable);
    final start = state.position.pixels;
    Offset finger(double scroll) => switch (state.axisDirection) {
      AxisDirection.down => Offset(0, -scroll),
      AxisDirection.up => Offset(0, scroll),
      AxisDirection.right => Offset(-scroll, 0),
      AxisDirection.left => Offset(scroll, 0),
    };
    final slop =
        MediaQuery.maybeGestureSettingsOf(element(scrollable))?.touchSlop ??
        kTouchSlop;
    final gesture = await startGesture(getCenter(scrollable));
    await gesture.moveBy(finger(by.sign * (slop + 0.5)));
    await pump(glassFrame);
    double left() {
      final position = state.position;
      final target = (start + by).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      return target - position.pixels;
    }

    var stalled = 0;
    for (var frames = 0; stalled < 8 && frames < 600; frames++) {
      if (left().abs() < 0.01) break;
      final before = state.position.pixels;
      await gesture.moveBy(finger(left().clamp(-12.0, 12.0)));
      await pump(glassFrame);
      stalled = state.position.pixels == before ? stalled + 1 : 0;
    }
    final short = left().abs();
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(Offset.zero);
      await pump(glassFrame);
    }
    await gesture.up();
    await settleMotion();
    if (short >= 0.5) {
      throw FlutterError(
        'The content stopped ${short.toStringAsFixed(1)} short of the scroll '
        'asked for: does its physics scroll, or does something else take '
        'the drag?',
      );
    }
  }

  /// Pulls the content of the scroll view [scrollView] finds down from its
  /// top far enough to start its `GlassSliverRefreshControl`, lifts the
  /// finger and waits for the refresh to end and the content to go back.
  ///
  /// The control spins until the refresh's future completes, so that
  /// future has to complete within [settleMotion]'s timeout: a fake
  /// repository's future, or one completed from a timer, which the test's
  /// fake clock runs.
  Future<void> pullGlassRefresh(Finder scrollView) async {
    final scrollable = _inside<Scrollable>(scrollView);
    final gesture = await startGesture(getCenter(scrollable));
    for (var moved = 0; moved < 1000; moved += 20) {
      await gesture.moveBy(const Offset(0, 20));
      await pump(glassFrame);
    }
    await gesture.up();
    const timeout = Duration(seconds: 10);
    if (await _settle(glassFrame, _quiet, timeout) == null) {
      throw FlutterError(
        'The refresh did not end within $timeout: does the future of its '
        'onRefresh complete?',
      );
    }
  }
}

const _quiet = Duration(milliseconds: 400);

extension on WidgetTester {
  Future<int?> _settle(Duration step, Duration quiet, Duration timeout) async {
    var elapsed = Duration.zero;
    var still = Duration.zero;
    var frames = 0;
    while (still < quiet) {
      if (elapsed > timeout) return null;
      await pump(step);
      elapsed += step;
      frames++;
      final busy =
          binding.hasScheduledFrame || !MotionClock.instance.isSettled;
      still = busy ? Duration.zero : still + step;
    }
    return frames;
  }

  Finder _inside<T extends Widget>(Finder outer) => find
      .descendant(
        of: outer,
        matching: find.byWidgetPredicate((widget) => widget is T),
        matchRoot: true,
      )
      .first;

  // An app's localizations stand below its root: its navigator reads them.
  GlassLocalizations _strings() {
    final navigators = find.byType(Navigator, skipOffstage: false).evaluate();
    return GlassLocalizations.of(
      navigators.isEmpty ? binding.rootElement! : navigators.first,
    );
  }

  Future<void> _tapAtCenter(Element element) => tapAt(
    getCenter(find.byElementPredicate((candidate) => candidate == element)),
  );

  Future<void> _pickInMenu(String title, List<String> submenus) async {
    final semantics = ensureSemantics();
    try {
      for (final submenu in [...submenus, title]) {
        final entry = find.semantics.glassMenuItem(submenu).evaluate();
        if (entry.isEmpty) {
          throw FlutterError('The menu shows no entry $submenu.');
        }
        await tapAt(_onScreen(entry.last).center);
        await settleMotion();
      }
    } finally {
      semantics.dispose();
    }
  }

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

Element? _shellOf(Element element) {
  Element? shell;
  element.visitAncestorElements((ancestor) {
    if (!_isShell(ancestor.widget)) return true;
    shell = ancestor;
    return false;
  });
  return shell;
}

bool _isShell(Widget widget) =>
    widget is GlassTabScaffold ||
    widget is GlassTabSidebar ||
    widget is GlassSplitView;

bool _isMenuItem(SemanticsNode node) => const {
  SemanticsRole.menuItem,
  SemanticsRole.menuItemCheckbox,
  SemanticsRole.menuItemRadio,
}.contains(node.role);

String? _readingOf(GlassTabDestination destination) =>
    destination.semanticLabel ?? glassLabelTextOf(destination.label);

bool _isTabOf(GlassTabDestination destination, Object tab) =>
    destination.id == tab || _readingOf(destination) == tab;

bool _isTab(Element element, Object tab) {
  final widget = element.widget;
  if (widget is GlassTabSidebarRow) {
    return _isTabOf(widget.details.destination, tab);
  }
  final bar = element.findAncestorWidgetOfExactType<GlassTabBar>();
  if (bar == null) return false;
  for (final destination in bar.destinations) {
    if (!_isTabOf(destination, tab)) continue;
    if (identical(destination.label, widget)) return true;
    // A prominent tab's circle draws its glyph alone, read as the tab.
    if (destination.prominent &&
        element is RenderObjectElement &&
        element.renderObject.debugSemantics?.label == _readingOf(destination)) {
      return true;
    }
  }
  return false;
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

  /// Finds the tab of [tab] where it shows: the title a tab bar draws for
  /// it, the circle of a prominent tab, or its row in a tab sidebar, a
  /// `GlassTabSidebarRow`.
  ///
  /// [tab] is a `GlassTabDestination.id` (`GlassTab.id`), or what the tab
  /// reads: its `semanticLabel`, or the text of its label. Unlike
  /// `find.text`, it does not find the same title elsewhere, such as the
  /// navigation bar of the tab's page. A sidebar's rows of an app's own
  /// `rowBuilder` are not found.
  Finder glassTab(Object tab, {bool skipOffstage = true}) => byElementPredicate(
    (element) => _isTab(element, tab),
    description: 'the tab $tab',
    skipOffstage: skipOffstage,
  );

  /// Finds the list row of [row]: its `GlassListRow.value`, or the text of
  /// its title (of its child for a row without one).
  Finder glassListRow(Object row, {bool skipOffstage = true}) =>
      byWidgetPredicate(
        (widget) =>
            widget is GlassListRow &&
            (widget.value == row ||
                glassLabelTextOf(widget.title ?? widget.child) == row),
        description: 'the list row $row',
        skipOffstage: skipOffstage,
      );
}

/// Finders for what the widgets of `apple_liquid_glass` read to assistive
/// technology, for what is not one widget of its own.
extension GlassSemanticsFinders on CommonSemanticsFinders {
  /// Finds the entry titled [title] of a menu on screen, a `GlassMenuItem`
  /// or a `GlassSubmenu`, as a screen reader hears it: a menu item.
  ///
  /// Unlike `find.text`, it does not find the anchor, the page or a context
  /// menu's preview that show the same title. A menu's entries are drawn
  /// together and read one by one, so it finds them in the semantics tree:
  /// `tester.semantics.tap` acts on one, and the actions of [GlassTester]
  /// tap where one shows.
  FinderBase<SemanticsNode> glassMenuItem(String title, {FlutterView? view}) =>
      byPredicate(
        (node) => _isMenuItem(node) && node.label == title,
        describeMatch: (plurality) => switch (plurality) {
          Plurality.one => 'the menu entry $title',
          Plurality.zero || Plurality.many => 'menu entries $title',
        },
        view: view,
      );
}

/// A `GlassScope` whose glass draws the same on every machine, for goldens
/// and pixel tests: the flat renderer, which reads nothing of the GPU.
///
/// The widgets' layout, motion and colors are those of any scope; only
/// liquid glass, whose pixels depend on the GPU, is drawn flat.
///
/// See also:
///
///  * [GlassScope], the app scope it stands in for.
///  * [FlatGlassRenderer], the renderer it draws with.
///  * [GlassTester], the actions a test takes on what it draws.
class const GlassTestScope({
  /// The subtree under test.
  required final Widget child,

  /// The theme.
  final GlassThemeData data = const GlassThemeData(),
  super.key,
}) extends StatelessWidget {
  /// Puts [child] under a scope of [data].
  this;

  @override
  Widget build(BuildContext context) =>
      GlassScope(renderer: const FlatGlassRenderer(), data: data, child: child);
}
