import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/src/finders.dart';
import 'package:apple_liquid_glass_test/src/frame_work.dart';
import 'package:apple_liquid_glass_test/src/whole_image.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, clampDouble, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/rendering.dart'
    show debugPlansImagesAsFrames;

/// The step of every pump [GlassTester] makes, [GlassTester.settleMotion]'s
/// by default: 16 ms of the binding's test time, about a frame of a 60 Hz
/// display.
const Duration glassPumpStep = Duration(milliseconds: 16);

/// What the widgets of `apple_liquid_glass` take from a test, as a user
/// gives it.
///
/// Its actions end in [settleMotion], so they wait on the motion of the
/// binding's clock ([MotionClock.instance], which the pumps run); a tree
/// on a `ManualMotionClock` moves only as `MotionClockTester.runMotionClock`
/// runs it. Motion without an end by design, such as an activity indicator
/// or an active `MotionIdle`, is not waited for.
///
/// An action fails where a finger could not do it: on a control scrolled out
/// of the window or covered, whose touch would land on something else, on a
/// disabled one, which would do nothing, and on a finder of no control or of
/// several. It names the control and what takes its touch. Bring a control
/// on screen first, with [scrollGlassTo]. A test that a disabled control
/// does nothing touches it with flutter_test's `tap`.
extension GlassTester on WidgetTester {
  /// The pointer the actions use, a finger ([PointerDeviceKind.touch]) unless
  /// a test sets another; it is a finger again at the test's end.
  ///
  /// With [PointerDeviceKind.mouse] they act as on a desktop: they click and
  /// drag with the test's one mouse, which hovers over what it presses and
  /// rests there after, open a context menu with its secondary button, and
  /// scroll with its wheel. What a mouse does not do, such as pulling a list
  /// for a refresh, fails.
  PointerDeviceKind get glassPointer =>
      _pointers[this] ?? PointerDeviceKind.touch;

  set glassPointer(PointerDeviceKind kind) {
    if (!const {
      PointerDeviceKind.touch,
      PointerDeviceKind.stylus,
      PointerDeviceKind.mouse,
    }.contains(kind)) {
      throw ArgumentError.value(kind, 'glassPointer', 'presses nothing');
    }
    if (_pointers[this] == null) addTearDown(() => _pointers[this] = null);
    _pointers[this] = kind;
  }

  /// Pumps frames of [step] until nothing has asked for a frame and every
  /// motion value on the binding's clock has rested
  /// ([MotionClock.isSettled]) for [quiet], and returns how many frames the
  /// motion asked for: the quiet stretch at the end does not count, so a
  /// test that holds "rests within n frames" compares this with n.
  ///
  /// The widgets' springs come to rest by their own rule, not after a
  /// number of frames, so this waits for that rest rather than for a fixed
  /// count. A value that waits out a delay without asking for frames, such
  /// as a spring given one, is waited for too. The quiet stretch lets the
  /// short waits of an input run out, which the clock schedules and does
  /// not count as motion: a tap on a sheet's top that waits
  /// `SheetTuning.dragHandleTapDelay` before it changes the detent, or a tap
  /// that waits up to `kDoubleTapTimeout` to tell itself from a double tap.
  /// A longer stay, such as a toast's, is not waited out.
  ///
  /// Motion that has no end by design is left out, as nothing waits for it on
  /// a device either: an activity indicator, a `MotionIdle`, keyframes or a
  /// symbol effect that repeats forever, a part of your own whose
  /// `MotionPart.isEndless` says so. It stands still unless something else
  /// draws a frame, and goes on after. So a screen with a spinner or typing
  /// dots settles once everything else has. What such a screen waits for is not
  /// waited out: pump that time, or complete it.
  ///
  /// It fails past [timeout] and names what its last frames built and
  /// painted, as any other motion that never rests is a bug, such as an
  /// `AnimationController` that repeats. It also fails when
  /// motion that has not rested runs on a `ManualMotionClock`, which its
  /// pumps never move: after the first frame for [MotionClock.instance],
  /// after the quiet stretch for the clock of a `MotionClockScope`. Unlike
  /// `pumpAndSettle`, whose 100 ms steps a spring crosses in large jumps, it
  /// steps by real frames.
  Future<int> settleMotion({
    Duration step = glassPumpStep,
    Duration quiet = const Duration(milliseconds: 400),
    Duration timeout = const Duration(seconds: 10),
  }) async {
    assert(step > Duration.zero, 'time stands still in steps of $step');
    final rested = MotionClock.debugEndlessRests;
    MotionClock.debugEndlessRests = true;
    try {
      return await _settle(step: step, quiet: quiet, timeout: timeout);
    } finally {
      MotionClock.debugEndlessRests = rested;
    }
  }

  Future<int> _settle({
    required Duration step,
    required Duration quiet,
    required Duration timeout,
  }) async {
    var elapsed = Duration.zero;
    var still = Duration.zero;
    var frames = 0;
    var asked = 0;
    while (still < quiet) {
      if (elapsed > timeout) {
        final work = await countFrameWork(this, () => pumpMotionFrames(12));
        throw FlutterError(
          'The motion did not settle within $timeout: '
          '${_whatMoves(work)}',
        );
      }
      final wasBusy =
          binding.hasScheduledFrame || !MotionClock.instance.isSettled;
      await pump(step);
      elapsed += step;
      frames++;
      if (wasBusy) asked = frames;
      if (MotionClock.instance case final ManualMotionClock clock
          when !clock.isSettled) {
        throw _onManualClock('MotionClock.instance is a ManualMotionClock');
      }
      final busy = binding.hasScheduledFrame || !MotionClock.instance.isSettled;
      still = busy ? Duration.zero : still + step;
    }
    final scopes = widgetList<MotionClockScope>(find.byType(MotionClockScope));
    if (scopes.any(
      (scope) => scope.clock is ManualMotionClock && !scope.clock.isSettled,
    )) {
      throw _onManualClock(
        'the tree moves on the ManualMotionClock of a MotionClockScope',
      );
    }
    return asked;
  }

  /// Pumps [count] frames of [step] and returns, whether or not anything
  /// still moves: how a test samples motion mid-flight, such as six frames
  /// into a sheet's rise.
  ///
  /// To wait until the motion rests, use [settleMotion]. A tree on the
  /// `ManualMotionClock` of a `MotionClockScope` moves only as
  /// `MotionClockTester.runMotionClock` runs it. flutter_test's `pumpFrames`
  /// is another thing: it attaches a widget as the root anew and pumps for a
  /// duration.
  Future<void> pumpMotionFrames(
    int count, {
    Duration step = glassPumpStep,
  }) async {
    assert(count >= 0, 'pumps a count of frames, $count is none');
    for (var i = 0; i < count; i++) {
      await pump(step);
    }
  }

  /// Compares what the view shows of the widget [finder] finds with the
  /// golden file [key], as `matchesGoldenFile(key)` does, once the glass on
  /// screen is ready.
  ///
  /// It waits in three steps. First for the glass's shaders
  /// (`precacheGlass`): liquid glass draws flat until they load,
  /// which takes real time, not test time. Then for 200 ms of real time,
  /// for what glass loads off the frame once it is first painted. Then for
  /// the motion to rest ([settleMotion]): a spring still moving would put a
  /// control between two states.
  ///
  /// It captures the scene of the whole view, then cuts out the rectangle
  /// of [finder]'s widget, rounded out to whole device pixels. A capture of
  /// the widget alone, which `matchesGoldenFile` makes from the nearest
  /// repaint boundary, shows glass over nothing: glass draws what lies
  /// under it, outside the widget's own layers.
  ///
  /// The capture does not depend on the machine's settings: under
  /// `flutter test` a `GlassScope` reads none of the platform's, so its
  /// traits are those its `traits` give, with the defaults of a fresh
  /// phone. Shadows draw as flutter_test draws them, sharp unless the test
  /// turns `debugDisableShadows` off before it pumps the screen.
  ///
  /// The load is the process's, and a load started in a test's fake time
  /// completes only in that test: where a test before this one pumped liquid
  /// glass and this call came after it, this fails after 10 s. Such a file
  /// calls `setUpGlassGoldens`, or awaits `precacheGlass()` in `setUpAll`,
  /// outside any test.
  ///
  /// ```dart
  /// testWidgets('the alarms page', (tester) async {
  ///   GlassTestWindows.iPhone.apply(tester);
  ///   await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
  ///   await tester.expectGlassGolden(
  ///     find.byType(AlarmPage),
  ///     'goldens/alarms.png',
  ///   );
  /// });
  /// ```
  Future<void> expectGlassGolden(Finder finder, Object key) async {
    _oneOf(finder, 'widget to picture');
    await _loadGlass(this);
    await runAsync(() => Future<void>.delayed(_glassLoadWait));
    await settleMotion();
    final image = await _captureView(this, finder);
    try {
      await expectLater(image, matchesGoldenFile(key));
    } finally {
      image.dispose();
    }
  }

  /// Taps the switch [glassSwitch] finds and waits for its knob to rest.
  Future<void> toggleGlassSwitch(Finder glassSwitch) async {
    final raw = _inside<RawGlassSwitch>(glassSwitch);
    if (widget<RawGlassSwitch>(raw).onChanged == null) {
      _failDisabled(raw, 'it has no onChanged');
    }
    await _tap(_reached(raw));
    await settleMotion();
  }

  /// Taps the segment of [value] in the segmented control [control] finds
  /// and waits for the lens to rest on it.
  ///
  /// The segment is found by its place among the control's segments, as a
  /// screen reader reads them, so segments that show one label, such as two
  /// of one icon, are told apart, and a segment of an icon alone is found
  /// as one of text, in either reading direction.
  Future<void> selectGlassSegment(Finder control, Object? value) async {
    final found = _inside<GlassSegmentedControl<Object?>>(control);
    final segments = widget<GlassSegmentedControl<Object?>>(found).segments;
    final index = segments.indexWhere((segment) => segment.value == value);
    if (index < 0) {
      throw FlutterError(
        'The segmented control has no segment of $value among '
        '${segments.map((segment) => segment.value)}.',
      );
    }
    await _tapSelectorItem(found, index, name: 'segment of $value');
    await settleMotion();
  }

  /// Taps item [index] of the `RawGlassSelector` [selector] finds, or the
  /// one inside it, and waits for the selector to rest.
  ///
  /// The item is found by its place among the selector's items, as a screen
  /// reader reads them, whatever it shows and in either reading direction;
  /// a tab bar collapsed into its circle offers only the selected one, there,
  /// so no item of it can be told by its place.
  Future<void> selectGlassSelectorItem(Finder selector, int index) async {
    final raw = _inside<RawGlassSelector>(selector);
    final count = widget<RawGlassSelector>(raw).itemCount;
    if (index < 0 || index >= count) {
      throw FlutterError('The selector has no item $index of $count.');
    }
    await _tapSelectorItem(raw, index, name: 'item $index');
    await settleMotion();
  }

  /// Taps the tab [GlassFinders.glassTab] finds for [tab], its id or what it
  /// reads, and waits.
  ///
  /// Where the tabs stand in a sidebar hidden behind its button, as a
  /// `GlassTabScaffold` keeps them in a narrow window, it taps the button
  /// first and picks the tab from the sidebar that shows, and where the tab's
  /// group is collapsed there, it taps the group's header before. Where the
  /// tab's bar shows its search, it leaves the search as a finger does, as
  /// [closeGlassSearch] does: it ends the typing by the close button and
  /// taps the circle the tabs turned into, which shows the selected tab; any
  /// other tab it then taps in the bar turned back. A bar minimized into its
  /// circle it opens by a tap on the circle first. It fails where a page
  /// hides the bar (`GlassPageScaffold.hidesTabBar`), and where a bar leaves
  /// the tab out (`GlassTabDestination.sidebarOnly`).
  Future<void> selectGlassTab(String tab) async {
    final semantics = await _readSemantics();
    try {
      final searching = find.ancestor(
        of: find.glassTab(tab),
        matching: _searchingTabBars,
      );
      if (searching.evaluate().isNotEmpty) {
        final bar = element(searching.first);
        await _leaveTabBarSearch(searching.first);
        final GlassTabBar(:destinations, :selectedIndex) =
            bar.widget as GlassTabBar;
        final label = selectedIndex == null
            ? null
            : destinations[selectedIndex].label;
        if (find
            .glassTab(tab)
            .evaluate()
            .any((element) => identical(element.widget, label))) {
          return;
        }
      }
      if (find.glassTab(tab).evaluate().isEmpty) {
        final strings = _strings();
        final button = find
            .bySemanticsLabel(strings.showSidebarLabel)
            .evaluate()
            .where((button) => _shellOf(button)?.widget is! GlassSplitView)
            .firstOrNull;
        if (button != null) {
          await _tap(_reached(_the(button), name: 'the sidebar button'));
          await settleMotion();
        }
      }
      if (glassGroupHiding(tab) case final group?) {
        await toggleGlassTabGroup(group.id);
      }
      final target = find.glassTab(tab);
      if (target.evaluate().isEmpty) {
        throw FlutterError(
          'No tab of $tab shows on screen. selectGlassTab takes the id of a '
          'tab or what it reads, its semanticLabel or its label'
          '${_shown(glassTabsShown())}.',
        );
      }
      await _expandTabBar(target, tab);
      final column = find.ancestor(
        of: target.first,
        matching: find.byWidgetPredicate(isGlassTabColumn),
      );
      await _tap(
        column.evaluate().isEmpty
            ? _reached(target.first)
            : _reached(
                column,
                at: getCenter(target.first),
                name: 'the tab of $tab',
              ),
      );
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the header of [group] in a tab sidebar, which hides its rows or shows
  /// them again, and waits.
  ///
  /// [group] is a `GlassTabGroup.id`, or what the header reads, as
  /// `find.glassTabGroup` takes it.
  Future<void> toggleGlassTabGroup(String group) async {
    final header = find.glassTabGroup(group);
    if (header.evaluate().isEmpty) {
      throw FlutterError(
        'No header of the tab group $group shows on screen. '
        'toggleGlassTabGroup takes the id of a group or what its header reads'
        '${_shown(glassTabGroupsShown())}.',
      );
    }
    if (!widget<GlassTabSidebarRow>(header.first).details.group!.collapsible) {
      throw FlutterError(
        'The tab group $group does not collapse: its GlassTabGroup.collapsible '
        'is false.',
      );
    }
    await _tap(_reached(header.first, name: 'the header of $group'));
    await settleMotion();
  }

  /// Taps the button that shows or hides a sidebar and waits: the tab
  /// sidebar's of a `GlassTabScaffold` or a `GlassTabSidebar`, or the list
  /// column's of a `GlassSplitView`.
  ///
  /// The buttons are found by what a screen reader reads for them, Show
  /// Sidebar or Hide Sidebar in the app's `GlassLocalizations`. Where
  /// several shells show one, as a scaffold whose tab is a split view does,
  /// [shell] says whose to tap: a finder of the scaffold, its sidebar, a
  /// sidebar of your own or the split view.
  Future<void> toggleGlassSidebar([Finder? shell]) async {
    final semantics = await _readSemantics();
    try {
      final found = shell == null
          ? null
          : element(
              _single(
                shell,
                'widget that is or holds a GlassTabScaffold, a '
                'GlassTabSidebar or a GlassSplitView',
                (found) => find
                    .descendant(
                      of: found,
                      matching: find.byWidgetPredicate(_isShell),
                      matchRoot: true,
                    )
                    .evaluate()
                    .firstOrNull,
              ),
            );
      // A sidebar with no button of its own is its scaffold's.
      final owner = switch (found?.widget) {
        GlassTabSidebar(onToggle: null) => _shellOf(found!) ?? found,
        _ => found,
      };
      final buttons = find.glassSidebarButton().evaluate().where(
        (button) => owner == null || _shellOf(button) == owner,
      );
      if (buttons.isEmpty) {
        throw FlutterError('No sidebar button shows on screen.');
      }
      if (buttons.map(_shellOf).toSet().length > 1) {
        throw FlutterError(
          'Several shells show a sidebar button: pass the one to toggle.',
        );
      }
      await _tap(
        _reached(_the(buttons.first), name: 'the sidebar button'),
      );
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
  /// an entry titled as the anchor's own text is told apart from it. A menu
  /// too long to show whole is scrolled to the entry.
  Future<void> pickGlassMenuItem(
    Finder anchor,
    String title, {
    List<String> submenus = const [],
  }) async {
    await _tap(_reached(_oneOf(anchor, "menu's anchor")));
    await settleMotion();
    await _pickInMenu(title, submenus);
  }

  /// Presses [target], the child of a `GlassContextMenu`, a `GlassListRow`
  /// under a `GlassListContextMenu` or a row of a tab sidebar with
  /// `menuChildren` (`find.glassTab`, `find.glassTabGroup`), and holds it until
  /// its menu shows, then lifts the finger, which leaves the menu open, and
  /// waits.
  ///
  /// It holds until a menu's entries show rather than for a set time, so
  /// it follows the hold the menu asks for, and fails when none shows
  /// within 3 s.
  Future<void> openGlassContextMenu(Finder target) async {
    final semantics = await _readSemantics();
    try {
      _oneOf(target, 'child of a context menu');
      final at = _reached(target);
      final entries = find.semantics.byPredicate(isGlassMenuItem);
      if (_byMouse) {
        await _secondaryClick(at);
        await settleMotion();
        if (entries.evaluate().isNotEmpty) return;
        throw FlutterError(
          'No menu showed after a click of the secondary button: is '
          '${_nameOf(element(target))} in an enabled GlassContextMenu, or a '
          'GlassListRow under a GlassListContextMenu?',
        );
      }
      final gesture = await _press(at);
      var held = Duration.zero;
      while (entries.evaluate().isEmpty) {
        if (held > const Duration(seconds: 3)) {
          await gesture.up();
          throw FlutterError(
            'No menu showed after a hold of $held: is '
            '${_nameOf(element(target))} in an enabled GlassContextMenu, or a '
            'GlassListRow under a GlassListContextMenu?',
          );
        }
        await pump(glassPumpStep);
        held += glassPumpStep;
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

  /// Presses [anchor], a menu button or another `GlassMenuAnchor`'s child,
  /// holds it until its menu shows, slides the finger onto the entry
  /// titled [title] and lifts it there, as a finger picks from a menu
  /// without letting go, and waits for the menu to close; [submenus] are
  /// the titles of the submenus on the way, outermost first, whose rows
  /// the finger rests on until their cards open.
  ///
  /// The finger slides off the `GlassMenuAnchor` around [anchor] first (or
  /// off [anchor] where none is), past the edge nearer the entry: a finger
  /// that held a menu open chooses nothing until it has left what it held,
  /// as on the platform.
  ///
  /// It holds until the menu's entries show rather than for a set time,
  /// and fails when none shows within 3 s, or a submenu's card does not
  /// open within 3 s of the finger resting on its row.
  Future<void> holdAndSlideGlassMenu(
    Finder anchor,
    String title, {
    List<String> submenus = const [],
  }) async {
    final semantics = await _readSemantics();
    try {
      _oneOf(anchor, "menu's anchor");
      final menuAnchor = find.ancestor(
        of: anchor,
        matching: find.byWidgetPredicate(
          (widget) => widget is GlassMenuAnchor || widget is RawGlassMenuAnchor,
        ),
        matchRoot: true,
      );
      final source = getRect(
        menuAnchor.evaluate().isEmpty ? anchor : menuAnchor.first,
      );
      var at = _reached(anchor);
      final gesture = await _press(at);
      await _holdUntil(
        gesture,
        find.semantics.byPredicate(isGlassMenuItem),
        'No menu showed on ${_nameOf(element(anchor))}, which lies in no '
        'enabled GlassMenuAnchor or menu button',
      );
      await settleMotion();
      final path = [...submenus, title];
      for (final (index, entry) in path.indexed) {
        final found = find.semantics.glassMenuItem(entry).evaluate();
        if (found.isEmpty) {
          await gesture.up();
          throw FlutterError(
            'The menu shows no entry $entry${_among(
              find.semantics.byPredicate(isGlassMenuItem),
            )}.',
          );
        }
        final to = _onScreen(found.last).center;
        if (_isDisabled(found.last)) {
          await gesture.up();
          throw FlutterError(_disabledEntry(entry));
        }
        if (found.last.flagsCollection.isHidden) {
          await gesture.up();
          throw FlutterError(
            'The entry $entry lies outside the part of the menu that shows, '
            'and a finger that slides over a menu does not scroll it: '
            'pickGlassMenuItem scrolls to an entry.',
          );
        }
        if (index == 0) {
          final off = Offset(
            at.dx,
            to.dy >= at.dy ? source.bottom + 2 : source.top - 2,
          );
          await _slide(gesture, at, off - at);
          at = off;
        }
        await _slide(gesture, at, to - at);
        at = to;
        if (index < submenus.length) {
          await _holdUntil(
            gesture,
            find.semantics.glassMenuItem(path[index + 1]),
            'The submenu $entry opened no card',
          );
          await settleMotion();
        }
      }
      await gesture.up();
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the action titled [title] of the alert or the action sheet on
  /// screen, scrolling a long one to it, and waits for it to close.
  ///
  /// The action is found by what a screen reader reads for it, its title,
  /// among the buttons of the topmost dialog. An action sheet shown as a
  /// popover draws no cancel action; [dismissGlassPresentation] chooses it.
  Future<void> pickGlassAlertAction(String title) async {
    final semantics = await _readSemantics();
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
      final at = await _scrolledTo(
        () => action.evaluate().lastOrNull,
        missing:
            'No alert or action sheet shows an action $title${_among(
              find.semantics.descendant(
                of: dialogs,
                matching: find.semantics.byPredicate(
                  (node) => node.getSemanticsData().flagsCollection.isButton,
                ),
              ),
            )}.',
        cutOff: 'The action $title lies past the edge of its card.',
        disabled: 'The action $title is disabled: its enabled is false.',
      );
      await _tap(at);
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
  /// does, through the dismissal the dimming offers under its label (Dismiss
  /// popover, Dismiss menu and so on, or an app's presentation's own
  /// `barrierLabel`), the same dismissal a finger's tap outside makes. On
  /// Windows and Linux, where Flutter's dimming offers none, it taps the
  /// dimming beside the presentation.
  Future<void> dismissGlassPresentation() async {
    final semantics = await _readSemantics();
    try {
      final labels = {
        for (final barrier in find.byType(ModalBarrier).evaluate())
          if (barrier.widget case ModalBarrier(
            barrierSemanticsDismissible: true,
            :final semanticsLabel?,
          ))
            semanticsLabel,
      };
      final dimmings = find.semantics
          .byPredicate((node) => labels.contains(node.label))
          .evaluate();
      if (dimmings.isEmpty) {
        // Flutter's dimming offers no dismissal to a screen reader on Windows
        // and Linux.
        await _tap(
          _besidePresentation() ??
              (throw FlutterError(
                'No presentation that a tap outside dismisses shows on '
                'screen.',
              )),
        );
        await settleMotion();
        return;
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

  /// Sends Back to the app, as Android's back button does, which closes the
  /// full screen on top (`showGlassFullScreen`), and waits.
  ///
  /// A full screen has no dimming for [dismissGlassPresentation] to act on:
  /// Back is the dismissal a user has, which its route takes even where
  /// `isDismissible` is false. A `PopScope` in it that vetoes Back keeps
  /// it up and calls its `onDismissAttempt`. Back reaches the topmost route
  /// of the app's navigator, which is where a full screen goes unless its
  /// `level` says otherwise. It fails when the app takes no Back.
  Future<void> closeGlassFullScreen() async {
    const navigation = SystemChannels.navigation;
    Object? took;
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      navigation.name,
      navigation.codec.encodeMethodCall(const MethodCall('popRoute')),
      (reply) {
        if (reply != null) took = navigation.codec.decodeEnvelope(reply);
      },
    );
    if (took != true) {
      throw FlutterError('The app took no Back: nothing it shows closes.');
    }
    await settleMotion();
  }

  /// Swipes the toast [toast] finds away, as a finger does, and waits for it to
  /// leave: up, or the way the `RawGlassToaster` it is on sends its toasts
  /// (`RawGlassToaster.dismissDirection`).
  Future<void> dismissGlassToast(Finder toast) async {
    final found = _oneOf(toast, 'toast');
    final from = _reached(found);
    final gesture = await _press(from);
    final direction = element(
      toast.first,
    ).findAncestorWidgetOfExactType<RawGlassToaster>()?.dismissDirection;
    await _slide(gesture, from, switch (direction) {
      null || AxisDirection.up => const Offset(0, -60),
      AxisDirection.down => const Offset(0, 60),
      AxisDirection.left => const Offset(-60, 0),
      AxisDirection.right => const Offset(60, 0),
    });
    await gesture.up();
    await settleMotion();
    if (toast.evaluate().isNotEmpty) {
      throw FlutterError(
        'A swipe sent ${_nameOf(element(toast.first))} nowhere: the finder '
        'finds no toast that showGlassToast or RawGlassToaster.show shows.',
      );
    }
  }

  /// Rests a mouse on what [child] finds until the `GlassTooltip` or
  /// `RawGlassTooltip` at or around it shows its hint, and waits; returns the
  /// mouse, still resting.
  ///
  /// The mouse rests on [at], a point in the box of what [child] finds from
  /// its top left, as `GlassTooltip.configurationAt` reads a point in the
  /// tooltip's child, or on the box's center. A child that names several
  /// regions shows the hint of the region under [at].
  ///
  /// It waits the tooltip's `GlassTooltipStyle.waitDuration` or
  /// `RawGlassTooltip.waitDuration` (`GlassTooltip.waitDuration` by default)
  /// and a frame. Move the mouse
  /// (`TestGesture.moveTo`) to take the hint away. A test has one mouse, as
  /// flutter_test gives every mouse one device: a later call moves it, and
  /// the test's end removes it, so a test that adds a mouse of its own
  /// removes that one first.
  Future<TestGesture> showGlassTooltip(Finder child, {Offset? at}) async {
    final tooltip = find
        .ancestor(
          of: child,
          matching: find.byWidgetPredicate(
            (widget) => widget is GlassTooltip || widget is RawGlassTooltip,
          ),
          matchRoot: true,
        )
        .evaluate()
        .firstOrNull;
    if (tooltip == null) {
      throw FlutterError(
        'The finder finds no GlassTooltip and none around it.',
      );
    }
    final box = renderObject<RenderBox>(child);
    final point = _reached(
      _the(tooltip),
      at: box.localToGlobal(at ?? box.size.center(Offset.zero)),
    );
    final wait = widget<RawGlassTooltip>(
      find
          .descendant(
            of: find.byElementPredicate(
              (element) => identical(element, tooltip),
            ),
            matching: find.byType(RawGlassTooltip),
            matchRoot: true,
          )
          .first,
    ).waitDuration;
    // A mouse that rests there already, as after a click, enters anew.
    if (_mice[this] case final mouse?) {
      await mouse.moveTo(const Offset(-1, -1));
      await pump(glassPumpStep);
    }
    final mouse = await _mouseAt(point);
    for (var waited = Duration.zero; waited <= wait; waited += glassPumpStep) {
      await pump(glassPumpStep);
    }
    await settleMotion();
    return mouse;
  }

  /// Swipes the row [row] finds, inside a `GlassSwipeActions` or a raw one,
  /// open on the actions of [side], and waits for it to rest open: a quick
  /// swipe, which opens a row however wide its actions, 20 points short of
  /// where a full swipe performs the first action
  /// (`SwipeActionsMotion.commitShare` of the row). The swipe runs toward
  /// the other side's edge, which in right to left is the other way, as
  /// the row's own drag reads it.
  Future<void> swipeGlassRow(
    Finder row, {
    GlassSwipeSide side = GlassSwipeSide.trailing,
  }) async {
    final actions = _swipeActionsOf(row);
    if (_actionsOn(actions, side).isEmpty) {
      throw FlutterError(
        '${_nameOf(element(actions))} has no ${side.name} actions.',
      );
    }
    final reach = getSize(actions).width * SwipeActionsMotion.commitShare - 20;
    final ltr = Directionality.of(element(actions)) == TextDirection.ltr;
    final rightward = (side == GlassSwipeSide.leading) == ltr;
    final step = Offset((rightward ? reach : -reach) / 4, 0);
    final (gesture, time) = await _stampedDrag(_reached(row), [
      for (var i = 0; i < 4; i++) step,
    ]);
    await gesture.up(timeStamp: time);
    await settleMotion();
  }

  /// Swipes the row [row] finds open on the actions of [side] and taps its
  /// action titled [title].
  Future<void> pickGlassSwipeAction(
    Finder row,
    String title, {
    GlassSwipeSide side = GlassSwipeSide.trailing,
  }) async {
    final actions = _swipeActionsOf(row);
    final titles = [
      for (final action in _actionsOn(actions, side)) action.title,
    ];
    if (!titles.contains(title)) {
      throw FlutterError(
        '${_nameOf(element(actions))} has no ${side.name} action $title'
        '${titles.isEmpty ? '' : ' among ${titles.join(', ')}'}.',
      );
    }
    await swipeGlassRow(row, side: side);
    await _tapLabeled(actions, title, 'The row did not open on $title.');
    await settleMotion();
  }

  /// Closes the open row [row] finds, inside a `GlassSwipeActions`, a raw
  /// one or a `GlassListRow` whose delete control opened it, with a tap on
  /// its content away from its actions, and waits for it to rest closed.
  ///
  /// The open row takes that tap from its content, so the row's own
  /// `onPressed` does not hear it.
  Future<void> closeGlassSwipeActions(Finder row) async {
    final candidates = [
      ...find
          .ancestor(of: row, matching: find.byType(RawGlassSwipeActions))
          .evaluate(),
      ...find
          .descendant(
            of: row,
            matching: find.byType(RawGlassSwipeActions),
            matchRoot: true,
          )
          .evaluate(),
    ];
    for (final element in candidates) {
      final actions = _the(element);
      final content = find
          .descendant(
            of: actions,
            matching: find.byWidget(
              widget<RawGlassSwipeActions>(actions).child,
            ),
          )
          .first;
      final bounds = getRect(actions);
      final shown = getRect(content).intersect(bounds);
      if (shown.width >= bounds.width - 0.5) continue;
      await _tap(shown.center);
      await settleMotion();
      return;
    }
    _oneOf(row, 'row');
    throw FlutterError('The row is not open on its swipe actions.');
  }

  /// Deletes the row [row] finds, a `GlassListRow` in a list that edits
  /// with a `GlassListAccessory.delete`, as a finger does: taps its minus,
  /// which opens the row on its Delete action, taps that action and waits.
  ///
  /// The minus is found by what a screen reader reads for it, Delete and the
  /// row's title in the app's `GlassLocalizations`. Where the accessory has a
  /// `confirm`, the Delete action asks it before it deletes.
  Future<void> deleteGlassRow(Finder row) async {
    final listRow = _rowOf(row);
    final label = GlassLocalizations.of(element(listRow)).deleteLabel;
    await _tapLabeled(
      listRow,
      _rowControlLabel(listRow, label),
      'The row shows no delete control: its list does not edit, or the row '
      'lists no GlassListAccessory.delete.',
    );
    await settleMotion();
    final action = find.descendant(
      of: find.descendant(
        of: listRow,
        matching: find.byType(RawGlassSwipeActions),
      ),
      matching: find.text(label),
    );
    if (action.evaluate().isEmpty) {
      throw FlutterError('The delete control opened no Delete action.');
    }
    await _tap(_reached(action.first));
    await settleMotion();
  }

  /// Taps the plus of the row [row] finds, a `GlassListRow` in a list that
  /// edits with a `GlassListAccessory.insert`, and waits.
  ///
  /// The plus is found by what a screen reader reads for it, Insert and the
  /// row's title in the app's `GlassLocalizations`.
  Future<void> insertGlassRow(Finder row) async {
    final listRow = _rowOf(row);
    await _tapLabeled(
      listRow,
      _rowControlLabel(
        listRow,
        GlassLocalizations.of(element(listRow)).insertLabel,
      ),
      'The row shows no insert control: its list does not edit, or the row '
      'lists no GlassListAccessory.insert.',
    );
    await settleMotion();
  }

  /// Taps the row [row] finds, a `GlassListRow` in a list that edits and
  /// selects (`GlassListEditing.selection`), and waits: the tap selects the
  /// row, or deselects it when it is selected.
  ///
  /// It fails where the row's list does not edit and select, as there the
  /// tap would press the row instead.
  Future<void> selectGlassRow(Finder row) async {
    final listRow = _rowOf(row);
    final editing = GlassListEditing.maybeOf(element(listRow));
    if (editing == null || !editing.editing || !editing.selects) {
      throw FlutterError(
        "The row's list does not edit and select: it needs a "
        'GlassListEditing that is editing, with a selection.',
      );
    }
    await _tap(_reached(listRow));
    await settleMotion();
  }

  /// Drags the row [row] finds by its reorder control [by] points down its
  /// list, or up for a negative [by], drops it and waits for the rows to
  /// rest.
  ///
  /// The finger moves in small steps a frame apart and holds still before
  /// it lifts, so the row lands where the finger left it: one row further
  /// for each row height of [by], about. The row's list must reorder
  /// (`GlassSliverListSection.onReorderItem`) and edit, where a
  /// `GlassListRow` shows its reorder control.
  Future<void> reorderGlassRow(Finder row, double by) async {
    Iterable<Element> handlesIn(Finder outer) => find
        .descendant(
          of: outer,
          matching: find.byType(RawGlassReorderHandle),
          matchRoot: true,
        )
        .evaluate();
    var handles = handlesIn(row);
    if (handles.isEmpty) handles = handlesIn(_rowOf(row));
    final handle = handles.where(
      (handle) => switch (handle.widget) {
        RawGlassReorderHandle(enabled: true) => RawGlassList.reordersOf(handle),
        _ => false,
      },
    );
    if (handle.isEmpty) {
      throw FlutterError(
        'The row shows no reorder control that drags: its list does not '
        'reorder, or it does not edit.',
      );
    }
    final from = _reached(
      _the(handle.first),
      name: "the row's reorder control",
    );
    final gesture = await _press(from);
    await pump(glassPumpStep);
    await _slide(gesture, from, Offset(0, by));
    await gesture.up();
    await settleMotion();
  }

  /// Lifts what [item] finds, a thing that can be dragged and dropped
  /// (`MotionDragSource`, a row of a list section with a `GlassListDrag`, an
  /// item of a `SliverMotionDragList` or a `MotionDragLayout`), with a context
  /// menu or without, and returns the finger that holds it.
  ///
  /// A finger holds still until the thing lifts, and a mouse drags it a few
  /// points. Then move the gesture ([TestGesture.moveTo]) a frame at a time and
  /// lift it to drop the thing: for a test that looks at what shows on the way.
  /// [dragGlassItem] does all of it.
  Future<TestGesture> liftGlassItem(Finder item) async {
    final from = _reached(item.first, name: 'the item');
    final lifted = _liftedOf(item.first);
    final before = (item.evaluate().length, getCenter(lifted.first));
    final gesture = await _press(from);
    for (var i = 0; i < 40 && !_byMouse; i++) {
      await pump(glassPumpStep);
    }
    // Past the 20 points that take a thing along before its context menu opens.
    const nudge = Offset(0, 24);
    await gesture.moveBy(nudge);
    await pump(glassPumpStep);
    // What is lifted goes with the finger, or a copy of it does.
    if ((item.evaluate().length, getCenter(lifted.first)) == before) {
      await gesture.up();
      throw FlutterError(
        'A finger held on ${_nameOf(element(item.first))} lifted nothing: it '
        'is in no MotionDragSource, SliverMotionDragList or MotionDragLayout '
        'that lets it be picked up.',
      );
    }
    return gesture;
  }

  /// Drags what [item] finds, as [liftGlassItem] lifts it, onto what [onto]
  /// finds, drops it there and waits until it has landed.
  ///
  /// The finger lets go at [at] in the box of [onto] as that stood before the
  /// drag. Over a row of a list the item takes the row's place; to put it last,
  /// let go below the last row, as with `at: const Alignment(0, 5)`.
  Future<void> dragGlassItem(
    Finder item, {
    required Finder onto,
    Alignment at = Alignment.center,
  }) async {
    final from = getCenter(item.first);
    final to = at.withinRect(getRect(onto.first).deflate(1));
    final gesture = await liftGlassItem(item);
    await _slide(gesture, from, to - from);
    await gesture.up();
    await settleMotion();
  }

  /// Taps the outline chevron of the row [row] finds, a `GlassListRow` with
  /// a `GlassListAccessory.outlineDisclosure`, and waits: the chevron's
  /// `onPressed` usually expands or collapses the row.
  Future<void> toggleGlassOutlineRow(Finder row) async {
    final chevron = _outlineChevron(_rowOf(row));
    if (chevron.evaluate().isEmpty) {
      throw FlutterError(
        'The row shows no outline chevron: it lists no '
        'GlassListAccessory.outlineDisclosure, or its list edits.',
      );
    }
    await _tap(_reached(chevron.first, name: "the row's outline chevron"));
    await settleMotion();
  }

  /// Taps the info button of the row [row] finds, a `GlassListRow` with a
  /// `GlassListAccessory.detail`, and waits.
  ///
  /// The button is found by what a screen reader reads for it: the
  /// accessory's `semanticLabel`, or More info and the row's title in the app's
  /// `GlassLocalizations`. An outline row's chevron, which stands in the
  /// same place, is toggled by [toggleGlassOutlineRow].
  Future<void> tapGlassRowDetail(Finder row) async {
    final listRow = _rowOf(row);
    if (_outlineChevron(listRow).evaluate().isNotEmpty) {
      throw FlutterError(
        'The row shows an outline chevron, not an info button: '
        'toggleGlassOutlineRow taps it.',
      );
    }
    final raw = find
        .descendant(of: listRow, matching: find.byType(RawGlassListRow))
        .first;
    await _tapLabeled(
      listRow,
      widget<RawGlassListRow>(raw).infoSemanticLabel!,
      'The row shows no info button: it lists no GlassListAccessory.detail, '
      'or its list edits.',
    );
    await settleMotion();
  }

  /// Taps [half] of the stepper [stepper] finds, its plus half by default;
  /// in right to left the halves trade sides, as the stepper's do.
  Future<void> stepGlassStepper(
    Finder stepper, {
    GlassStepperHalf half = GlassStepperHalf.increment,
  }) async {
    final raw = _inside<RawGlassStepper>(stepper);
    final zones = widget<InputZones<GlassStepperHalf>>(
      find.descendant(
        of: raw,
        matching: find.byType(InputZones<GlassStepperHalf>),
      ),
    ).zones;
    if (!zones.singleWhere((zone) => zone.id == half).enabled) {
      _failDisabled(raw, _whyNoStep(widget<RawGlassStepper>(raw), half));
    }
    final box = getRect(raw);
    final direction = Directionality.of(element(raw));
    await _tap(_reached(raw, at: half.rectIn(box, direction).center));
    await settleMotion();
  }

  /// Taps the page control [pageControl] finds, a `GlassPageControl` or a
  /// raw one, on the side of the way to [page], a page a tap, until it
  /// shows [page], and waits after each tap.
  ///
  /// A tap steps toward the side of the current dot it lands on, so it taps
  /// by the end of the control the pages run to: its reading direction's,
  /// or its `direction`'s. The control's page must follow its `onChanged`.
  Future<void> selectGlassPage(Finder pageControl, int page) async {
    final raw = _inside<RawGlassPageControl>(pageControl);
    final count = widget<RawGlassPageControl>(raw).count;
    if (page < 0 || page >= count) {
      throw FlutterError('The page control has no page $page of $count.');
    }
    if (widget<RawGlassPageControl>(raw).onChanged == null) {
      _failDisabled(raw, 'it has no onChanged');
    }
    for (var taps = 0; taps <= count; taps++) {
      final control = widget<RawGlassPageControl>(raw);
      if (control.page == page) return;
      final box = getRect(raw);
      final forward = control.directionIn(
        Directionality.maybeOf(element(raw)),
      );
      final toward = page > control.page ? forward : flipAxisDirection(forward);
      final end = switch (toward) {
        AxisDirection.right => box.centerRight - const Offset(6, 0),
        AxisDirection.left => box.centerLeft + const Offset(6, 0),
        AxisDirection.down => box.bottomCenter - const Offset(0, 6),
        AxisDirection.up => box.topCenter + const Offset(0, 6),
      };
      await _tap(_reached(raw, at: end));
      await settleMotion();
    }
    throw FlutterError(
      'selectGlassPage could not bring the page control to page $page: does '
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
    if (widget.onChanged == null) _failDisabled(raw, 'it has no onChanged');
    if (value < widget.min || value > widget.max) {
      throw FlutterError(
        '${_nameOf(element(raw))} has no value $value: it runs from '
        '${widget.min} to ${widget.max}.',
      );
    }
    final box = getRect(raw);
    final metrics = widget.metrics;
    final rtl = Directionality.of(element(raw)) == TextDirection.rtl;
    double unit(double v) =>
        ((v - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);
    final along = metrics.thumbCenterAt(box.width, unit(widget.value));
    final from = Offset(
      rtl ? box.right - along : box.left + along,
      box.center.dy,
    );
    var dx = (unit(value) - unit(widget.value)) * box.width;
    if (dx == 0) return;
    dx += dx.sign * SliderMotion.panSlop;
    if (rtl) dx = -dx;
    final gesture = await _press(_reached(raw, at: from));
    await _slide(gesture, from, Offset(dx, 0));
    await gesture.up();
    await settleMotion();
  }

  /// Turns the wheel [wheel] finds, a raw wheel or one inside a picker, to
  /// [row] with a finger and waits for it to rest; a looping wheel turns
  /// the shorter way.
  ///
  /// The finger drags slowly and holds still before it lifts, so the wheel
  /// snaps to the row under it without a glide. A mouse turns it with its own
  /// wheel, a notch a row. The wheel's value must follow its `onChanged`; it
  /// fails when 4 turns do not bring the wheel to [row].
  Future<void> selectGlassWheelRow(Finder wheel, int row) async {
    final raw = _inside<RawGlassWheel>(wheel);
    final RawGlassWheel(
      itemCount: count,
      :onChanged,
      cylinder: GlassPickerCylinder(row: extent),
    ) = widget<RawGlassWheel>(
      raw,
    );
    if (row < 0 || row >= count) {
      throw FlutterError('The wheel has no row $row of $count.');
    }
    if (onChanged == null) _failDisabled(raw, 'it has no onChanged');
    for (var drags = 0; ; drags++) {
      final widget = this.widget<RawGlassWheel>(raw);
      var rows = row - widget.value;
      if (widget.looping) {
        final count = widget.itemCount;
        rows = ((rows % count) + count) % count;
        if (rows > count / 2) rows -= count;
      }
      if (rows == 0) return;
      if (drags == 4) break;
      if (_byMouse) {
        await _turnBy(_reached(raw), rows);
      } else {
        final gesture = await _press(_reached(raw));
        await _dragScroll(gesture, _inside<Scrollable>(raw), rows * extent);
        await gesture.up();
      }
      await settleMotion();
    }
    throw FlutterError(
      'selectGlassWheelRow could not bring the wheel to row $row: does its '
      'value follow its onChanged?',
    );
  }

  /// Picks [day] on the calendar date picker [calendar] finds as a finger
  /// does: taps its month arrows until the month shows, then the day, and
  /// waits.
  ///
  /// The arrows and the days are found by what a screen reader reads for
  /// them in the picker's `GlassLocalizations`, where [calendar]'s picker
  /// shows, so another calendar on screen is left alone. It reads the month
  /// shown within 120 months of the picker's value, and fails when 240
  /// turns do not bring [day] on screen.
  Future<void> selectGlassDate(Finder calendar, DateTime day) async {
    final semantics = await _readSemantics();
    try {
      final raw = _inside<RawGlassDatePicker>(calendar);
      if (widget<RawGlassDatePicker>(raw).onChanged == null) {
        _failDisabled(raw, 'it has no onChanged');
      }
      final words = GlassLocalizations.of(element(raw));
      final area = getRect(raw);
      FinderBase<SemanticsNode> inCalendar(RegExp label) =>
          find.semantics.byPredicate(
            (node) =>
                label.hasMatch(node.label) &&
                area.contains(_onScreen(node).center),
          );
      FinderBase<SemanticsNode> cell(DateTime date) => inCalendar(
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

      for (var turns = 0; ; turns++) {
        final target = cell(day);
        if (target.evaluate().isNotEmpty) {
          final shown = target.evaluate().first;
          if (_isDisabled(shown)) {
            _failDisabled(
              raw,
              'its minimumDate, maximumDate or selectableDayPredicate leaves '
              'it out',
              part: 'day ${shown.label}',
            );
          }
          await _tap(_reached(raw, at: _onScreen(shown).center));
          await settleMotion();
          return;
        }
        if (turns == 240) break;
        final month = shown();
        if (month == null) break;
        final later = DateTime(day.year, day.month).isAfter(
          DateTime(month.year, month.month),
        );
        final label = later ? words.nextMonthLabel : words.previousMonthLabel;
        final arrow = inCalendar(RegExp('^${RegExp.escape(label)}\$'));
        final turn = arrow.evaluate().firstOrNull;
        if (turn == null || _isDisabled(turn)) {
          throw FlutterError(
            'selectGlassDate found no way to $day: the calendar does not turn '
            'past ${month.year}-${month.month}. Is $day outside its '
            'minimumDate and maximumDate?',
          );
        }
        await _tap(_reached(raw, at: _onScreen(turn).center));
        await settleMotion();
      }
      _reached(raw);
      throw FlutterError(
        'selectGlassDate found no way to $day on the calendar.',
      );
    } finally {
      semantics.dispose();
    }
  }

  /// Taps the drag handle band at the top of the sheet [inSheet] lies in until
  /// the sheet rests at [detent], as a finger cycles a sheet's detents, and
  /// waits after each tap.
  ///
  /// The drag handle is found as a screen reader finds it, which reaches only
  /// the topmost sheet: a sheet under another is not stepped. In a window
  /// compact in height, such as a phone in landscape, every detent has one
  /// height and the sheet no drag handle: there it fails, but for the detent
  /// the sheet rests at.
  Future<void> selectGlassSheetDetent(
    Finder inSheet,
    GlassSheetDetent detent,
  ) async {
    final semantics = await _readSemantics();
    try {
      final found = _inSheet(inSheet);
      final sheet = GlassSheet.of(element(found));
      if (!sheet.detents.contains(detent)) {
        throw FlutterError('The sheet has no $detent among ${sheet.detents}.');
      }
      final label = GlassLocalizations.of(element(found)).sheetDragHandleLabel;
      final dragHandle = find.semantics.byLabel(label);
      for (var taps = 0; taps <= sheet.detents.length; taps++) {
        if (sheet.detent == detent) return;
        final handle = dragHandle.evaluate().lastOrNull;
        if (handle == null) throw FlutterError(_whyNoDragHandle(found, sheet));
        await _tap(
          _onScreen(handle).topCenter + const Offset(0, 4),
        );
        await settleMotion();
      }
      throw FlutterError(
        'The sheet did not come to $detent: it rests at ${sheet.detent}.',
      );
    } finally {
      semantics.dispose();
    }
  }

  /// Drags the sheet [inSheet] lies in by [by] points, down where positive,
  /// from just below its top edge, as a finger drags a sheet, holds still
  /// before lifting and waits: the sheet settles on the detent nearest to
  /// where it was let go, or goes away when let go low enough.
  ///
  /// Over plain content the sheet moves by [by]: the finger travels the
  /// drag's slop on top (`InteractionSession.panHysteresis`), as the sheet
  /// follows a finger less the slop. Over a control or a list the drag
  /// starts past the gesture arena's larger slop and the sheet comes a few
  /// points short. The sheet's frame is the dialog a screen reader hears
  /// it as.
  Future<void> dragGlassSheet(Finder inSheet, double by) async {
    final sheet = _inSheet(inSheet);
    final top = _grip(sheet, await _sheetFrame(sheet));
    final travel = by + by.sign * InteractionSession.panHysteresis;
    final (gesture, time) = await _stampedDrag(top, [
      for (var i = 0; i < 24; i++) Offset(0, travel / 24),
      for (var i = 0; i < 8; i++) Offset.zero,
    ]);
    await gesture.up(timeStamp: time);
    await settleMotion();
  }

  /// Flings the sheet [inSheet] lies in from just below its top edge, the
  /// finger lifting at [velocity] points a second, down where positive,
  /// and waits for the sheet to settle where the release carries it.
  ///
  /// The finger jumps past the drag's slop, then moves a frame's worth of
  /// [velocity] each frame for eight frames, its events stamped a frame
  /// apart, and lifts with the last move, so the sheet reads [velocity] as
  /// the release's.
  Future<void> flingGlassSheet(Finder inSheet, double velocity) async {
    final sheet = _inSheet(inSheet);
    final top = _grip(sheet, await _sheetFrame(sheet));
    final step = velocity * glassPumpStep.inMicroseconds / 1e6;
    final (gesture, time) = await _stampedDrag(top, [
      Offset(0, velocity.sign * 20),
      for (var i = 0; i < 8; i++) Offset(0, step),
    ]);
    await gesture.up(timeStamp: time);
    await settleMotion();
  }

  /// Drags the sheet [inSheet] lies in down by its whole height, as a
  /// finger drags a sheet away, holds still before lifting and waits for
  /// it to go.
  ///
  /// Let go at the bottom of the screen a sheet goes whatever its
  /// detents. A sheet that zoomed out of a source is dragged as
  /// [dragGlassZoomClosed] drags it. It fails when the sheet stays, as one
  /// shown with `isDismissible` false or under a `PopScope` that vetoes it
  /// does, springing back to its detent.
  Future<void> dragGlassSheetAway(Finder inSheet) async {
    _inSheet(inSheet);
    if (_zoomedSheet(inSheet)) {
      await dragGlassZoomClosed(inSheet);
      return;
    }
    final frame = await _sheetFrame(inSheet);
    await dragGlassSheet(inSheet, frame.height);
    if (inSheet.evaluate().isNotEmpty &&
        GlassSheet.maybeOf(element(inSheet)) != null) {
      throw FlutterError(
        'The sheet did not go: it is not dismissible, or a PopScope in it '
        'vetoes the dismissal.',
      );
    }
  }

  /// Taps the bar item [GlassFinders.glassBarItem] finds for [item], its key
  /// or its title, where the bar draws it and waits; the bar, not the item's
  /// own box, takes the touch.
  Future<void> tapGlassBarItem(Object item) async {
    final found = find.glassBarItem(item);
    if (found.evaluate().isEmpty) {
      throw FlutterError(
        'No bar item of $item shows on screen. tapGlassBarItem takes the key '
        'of an item or what it reads, its semanticLabel or its label'
        '${_shown(glassBarItemsShown())}.',
      );
    }
    final shown = _oneOf(
      found,
      item is LocalKey
          ? 'shown bar item of the key $item'
          : 'shown bar item titled $item',
    );
    final semantics = await _readSemantics();
    try {
      final at = getCenter(shown);
      final off = find.semantics
          .byPredicate(
            (node) => _isDisabled(node) && _onScreen(node).contains(at),
          )
          .evaluate();
      if (off.isNotEmpty) {
        throw FlutterError(
          'The bar item $item is disabled: it has no onPressed and no menu.',
        );
      }
      await _tap(_reachedInBar(shown, 'the bar item $item'));
    } finally {
      semantics.dispose();
    }
    await settleMotion();
  }

  /// Taps the back button of the navigation bar on screen, which
  /// `find.backButton()` finds as it finds Flutter's, and waits for the page
  /// under it to come to rest, as flutter_test's `pageBack` does with
  /// Flutter's back buttons.
  ///
  /// It fails unless exactly one back button shows.
  Future<void> popGlassPage() async {
    final back = find.backButton();
    final shown = back.evaluate().length;
    if (shown != 1) {
      throw FlutterError(
        shown == 0
            ? 'No navigation bar shows a back button.'
            : '$shown back buttons show: popGlassPage taps one.',
      );
    }
    await _tap(_reachedInBar(back, 'the back button'));
    await settleMotion();
  }

  /// Swipes the topmost page back from its leading edge, as a finger pops a
  /// `GlassPageRoute`, and waits for the page under it to come to rest.
  ///
  /// The finger crosses the whole page as [startGlassPageBackSwipe] drags it
  /// and holds still before it lifts, so the page pops for where it was let
  /// go, not for its speed.
  Future<void> swipeGlassPageBack() async {
    final gesture = await startGlassPageBackSwipe(1);
    await gesture.up();
    await settleMotion();
  }

  /// Starts a swipe back on the topmost page and holds it once the page has
  /// come [progress] of its width, returning the finger: the test moves it
  /// on, or lifts it (`TestGesture.up`) and waits with [settleMotion].
  ///
  /// The page is the topmost of the innermost navigator on screen, a
  /// column's in a split view. The finger touches 4 points in from its
  /// leading edge, halfway down, or beside a sidebar that floats over that
  /// edge, and jumps past the swipe's slop
  /// (`NavigationPopMotion.edgeHysteresis`, or `contentHysteresis` away from
  /// the edge) in one move, then slides on in small steps and holds still.
  /// It fails where no page follows: on the first page, and on one whose
  /// `PopScope` refuses to pop.
  Future<TestGesture> startGlassPageBackSwipe(double progress) async {
    final navigator = find.byType(Navigator).last;
    final pages = state<NavigatorState>(navigator);
    final page = getRect(navigator);
    final rtl = Directionality.of(element(navigator)) == TextDirection.rtl;
    final inward = rtl ? -1.0 : 1.0;
    final edge = Offset(rtl ? page.right - 4 : page.left + 4, page.center.dy);
    // A sidebar floats over the page's edge on an iPad: the swipe starts
    // beside it.
    final top = _topRoute(pages);
    final touch =
        [
          for (var into = 0.0; into < page.width / 2; into += 8)
            edge + Offset(inward * into, 0),
        ].firstWhere(
          (point) => switch (_elementAt(point)) {
            final over? => ModalRoute.of(over) == top,
            null => false,
          },
          orElse: () => edge,
        );
    var travel = progress * page.width;
    var jump = math.min(travel, NavigationPopMotion.edgeHysteresis + 1);
    if (touch != edge) {
      // Away from the edge the page follows from where the swipe begins.
      jump = NavigationPopMotion.contentHysteresis;
      travel += jump;
    }
    final gesture = await _press(touch);
    await pump(glassPumpStep);
    await gesture.moveBy(Offset(inward * jump, 0));
    await pump(glassPumpStep);
    if (jump < travel && !pages.userGestureInProgress) {
      final why = _whyNoSwipe(pages, touch);
      await gesture.up();
      await settleMotion();
      throw FlutterError('The page on top does not follow a swipe back: $why');
    }
    await _slide(
      gesture,
      touch + Offset(inward * jump, 0),
      Offset(inward * (travel - jump), 0),
    );
    return gesture;
  }

  /// Focuses the field [field] finds, a text or search field, replaces its
  /// text with [text] as flutter_test's `enterText` does, and waits.
  Future<void> enterGlassText(Finder field, String text) async {
    final editable = _editableIn(field);
    _failUntyped(editable);
    await _tap(_reached(field, at: getCenter(editable)));
    await enterText(editable, text);
    await settleMotion();
  }

  /// Enters [text] in the field [field] finds as [enterGlassText] does,
  /// then sends the action of the keyboard's action key, as a finger on it
  /// does, and waits.
  ///
  /// The action is the field's `textInputAction`, or the one the field's
  /// keyboard shows without it: done, or a new line for a field of several
  /// lines, which submits nothing.
  Future<void> submitGlassText(Finder field, String text) async {
    await enterGlassText(field, text);
    final editable = widget<EditableText>(_editableIn(field));
    await testTextInput.receiveAction(
      editable.textInputAction ??
          (editable.keyboardType == TextInputType.multiline
              ? TextInputAction.newline
              : TextInputAction.done),
    );
    await settleMotion();
  }

  /// Taps the clear button of the field [field] finds, a search field or a
  /// text field that shows one, and waits.
  ///
  /// The button is found by what a screen reader reads for it: the search
  /// field's `clearSemanticLabel`, or Clear text in the app's
  /// `GlassLocalizations`.
  Future<void> clearGlassField(Finder field) async {
    final semantics = await _readSemantics();
    try {
      _editableIn(field);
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
      await _tap(_reached(button.first, name: "the field's clear button"));
      await settleMotion();
    } finally {
      semantics.dispose();
    }
  }

  /// Raises the loupe of the field [field] finds, a text or search field, as
  /// a finger does, and returns that finger, still down: a tap on the middle
  /// of the field's text, which focuses it, then a long press there, held
  /// until the loupe rests over the caret.
  ///
  /// The press is held frame by frame ([glassPumpStep]) past the longest
  /// delay before a loupe rises, Flutter's `kLongPressTimeout`, so the motion
  /// clock the press waits on runs through it.
  ///
  /// Move the finger to move the caret under the loupe, and lift it
  /// (`TestGesture.up`), then [settleMotion], to take the loupe away.
  ///
  /// The loupe rises where the test runs as iOS or Android, as Flutter's
  /// magnifier does: under a `TargetPlatformVariant` of them, or flutter_test's
  /// default Android; elsewhere it fails. The field needs an `Overlay` above
  /// it, such as the `Navigator` of a `WidgetsApp` with a home page, to show
  /// the loupe in.
  Future<TestGesture> raiseGlassLoupe(Finder field) async {
    if (_byMouse) {
      throw FlutterError(
        'A mouse raises no loupe: set glassPointer to a touch for it.',
      );
    }
    final editable = _editableIn(field);
    _failDisabledField(editable);
    Offset middle() {
      final state = this.state<EditableTextState>(editable);
      final text = state.renderEditable;
      final caret = text.getLocalRectForCaret(
        TextPosition(offset: state.textEditingValue.text.length ~/ 2),
      );
      return text.localToGlobal(caret.center);
    }

    await _tap(_reached(field, at: middle()));
    await settleMotion();
    final gesture = await _press(_reached(field, at: middle()));
    var held = Duration.zero;
    while (held <= kLongPressTimeout) {
      await pump(glassPumpStep);
      held += glassPumpStep;
    }
    await settleMotion();
    if (find.byType(GlassTextLoupe).evaluate().isEmpty) {
      await gesture.up();
      await settleMotion();
      throw FlutterError(switch (defaultTargetPlatform) {
        TargetPlatform.iOS || TargetPlatform.android =>
          'No loupe rose over ${_nameOf(_fieldAround(editable))}: the field '
              'needs an Overlay above it, such as an app of a home page has.',
        final platform =>
          'No loupe rises on ${platform.name}: run the test as iOS or '
              'Android, with a TargetPlatformVariant.',
      });
    }
    return gesture;
  }

  /// Opens a search as a finger does and waits: taps its field, or the
  /// search tab of a `GlassTabBar`, which shows no field until it opens.
  ///
  /// Each placement starts its search on the field's focus: the navigation
  /// bar's stacked search, a toolbar's search item (`GlassBarItem.search`)
  /// and the tab bar's search tab, which focuses its field once it has
  /// turned into it, as the one under iPhone Duo's column of tabs does. Where
  /// several searches show, [search] finds the one to open: its field, its
  /// `GlassToolbar`, or a widget around its field or its search tab, such as
  /// its bar; a field of the app's own, given to `GlassBarItem.search`, is
  /// found through [search] alone. The search tab is the last magnifier
  /// (`GlassSearchIcon`) its bar shows, as it stands after every tab.
  Future<void> openGlassSearch([Finder? search]) async {
    final fields = find
        .descendant(
          of: search == null ? find.byType(GlassSearchField) : _fieldOf(search),
          matching: find.byType(EditableText),
        )
        .hitTestable();
    final shown = fields.evaluate().length;
    if (shown > 1) {
      throw FlutterError(
        '$shown search fields show: openGlassSearch opens the one its '
        'search finds.',
      );
    }
    if (shown == 1) {
      await _tap(getCenter(fields));
      await settleMotion();
      return;
    }
    final tab = find
        .descendant(
          of: search ?? find.byElementPredicate(hasGlassSearchTab),
          matching: find.byType(GlassSearchIcon),
        )
        .hitTestable();
    if (tab.evaluate().isEmpty) {
      throw FlutterError('No search field or search tab shows.');
    }
    await _tap(getCenter(tab.last));
    await settleMotion();
  }

  static Finder _the(Element element) =>
      find.byElementPredicate((candidate) => identical(candidate, element));

  // [search], where it finds a toolbar, as the toolbar's search field: the
  // field stands in the bar the toolbar's page shares, not under the
  // toolbar.
  Finder _fieldOf(Finder search) {
    final items = [
      for (final element in search.evaluate())
        if (element.widget case GlassToolbar(:final items))
          ...items.whereType<GlassBarSearchItem>(),
    ];
    if (items.isEmpty) return search;
    return find.byWidgetPredicate(
      (widget) => items.any(
        (item) => switch (item.field) {
          final field? => identical(widget, field),
          null =>
            widget is GlassSearchField &&
                identical(widget.controller, item.controller),
        },
      ),
    );
  }

  /// Ends the open search as a finger does and waits for its field to turn
  /// back and its query to clear, as `GlassSearchController.closeView` ends
  /// it.
  ///
  /// It taps the search's close button, the button that shows a
  /// `GlassCloseIcon`: a glass button, which takes touches only while its
  /// search is open, or a toolbar's, which shows only then; where several
  /// show, the last. A tab bar's close button only ends the typing, as on
  /// iOS, so a tab bar's search then goes on to the selected tab, which its
  /// circle beside the field shows: it taps the circle where the bar's
  /// selector draws it, which its `RawGlassSelector.collapse` says. Beside a
  /// tab sidebar, and beside iPhone Duo's column of bars on the inner display,
  /// the search page stays, and [selectGlassTab] leaves it; beside the column
  /// on the cover the close button brings back the tab the search was opened
  /// from.
  Future<void> closeGlassSearch() async {
    final buttons = find
        .ancestor(
          of: find.byType(GlassCloseIcon),
          matching: find.byType(GlassButton),
        )
        .hitTestable();
    // A toolbar's close button stands in the row of its open field.
    final rows = [
      for (final element in find.byType(GlassToolbar).evaluate())
        if ((element.widget as GlassToolbar).items.any(
          (item) => item is GlassBarSearchItem && item.controller.isOpen,
        ))
          for (final field in _fieldOf(_the(element)).evaluate())
            getRect(_the(field)),
    ];
    final onBars = [
      for (final element in find.byType(GlassCloseIcon).evaluate())
        if (element.findAncestorWidgetOfExactType<GlassButton>() == null)
          if (getCenter(_the(element)) case final center
              when rows.any(
                (row) => center.dy >= row.top && center.dy <= row.bottom,
              ))
            element,
    ];
    final close = [...buttons.evaluate(), ...onBars];
    final typing = close.isNotEmpty;
    if (typing) {
      await _tap(getCenter(_the(close.last)));
      await settleMotion();
    }
    final searching = _searchingTabBars;
    if (searching.evaluate().isEmpty) {
      if (!typing) throw FlutterError('No search is open.');
      return;
    }
    await _leaveTabBarSearch(searching.first);
  }

  // The tab bars whose search is open.
  Finder get _searchingTabBars => find.byWidgetPredicate(
    (widget) =>
        widget is GlassTabBar &&
        switch (widget.trailing) {
          GlassTabBarSearch(:final controller) => controller.isOpen,
          _ => false,
        },
  );

  // Leaves the open search of the tab bar [bar] finds as a finger does:
  // where the field still types, which leaves the circle no touch, the
  // bar's close button ends the typing; then a tap on the circle the tabs
  // turned into, where the bar's selector draws it, closes the search onto
  // the selected tab. The circle shows the selected tab's glyph and reads as
  // that tab, while the tabs' titles stand where the bar stood.
  Future<void> _leaveTabBarSearch(Finder bar) async {
    final selector = find
        .descendant(of: bar, matching: find.byType(RawGlassSelector))
        .first;
    GlassSelectorCollapse? collapse() =>
        widget<RawGlassSelector>(selector).collapse;
    if (collapse() case final circle? when !circle.takesFinger) {
      final close = find
          .ancestor(
            of: find.descendant(of: bar, matching: find.byType(GlassCloseIcon)),
            matching: find.byType(GlassButton),
          )
          .hitTestable();
      if (close.evaluate().isNotEmpty) {
        await _tap(getCenter(close.last));
        await settleMotion();
      }
    }
    final circle = collapse();
    if (circle == null || !circle.takesFinger) {
      throw FlutterError(
        "The tab bar's circle beside its search takes no tap.",
      );
    }
    final box = renderObject<RenderBox>(selector);
    await _tap(box.localToGlobal(circle.circleIn(box.size).center));
    await settleMotion();
  }

  /// Drags the content of the scroll view [scrollView] finds by [by]
  /// points toward its end, a positive [by] taking the content under the
  /// top bar of its page, and waits for the bars to follow. A list with
  /// `reverse: true`, such as a chat, has its end at the top: a positive [by]
  /// brings its older messages down.
  ///
  /// The finger starts at the middle of the scroll view, clear of the bars and
  /// of a picker's wheel there,
  /// moves past the drag's slop, which scrolls nothing, then follows the
  /// content until it has moved [by], or to the end it reaches first, and
  /// holds still before it lifts, so the content does not glide on. The
  /// bars see a finger's scroll, so their edge effects fade as they do
  /// under a finger, where a jump of the content shows them at once.
  ///
  /// This is how a test drives what a scroll does to the bars: a positive
  /// [by] collapses a large title into the bar and minimizes a tab bar whose
  /// `minimizeBehavior` minimizes on a scroll down; a negative one brings
  /// them back. Neither has an action of its own.
  ///
  /// The finger moves for at most 600 frames and stops once the content
  /// has not moved for 8 of them; it fails when the content stops half a
  /// point or more short of [by].
  Future<void> scrollGlassContent(Finder scrollView, double by) async {
    final scrollable = _inside<Scrollable>(scrollView);
    final double short;
    if (_byMouse) {
      short = await _wheelBy(scrollable, by);
    } else {
      final gesture = await _press(_clearOf(scrollable));
      short = await _dragScroll(gesture, scrollable, by);
      await gesture.up();
    }
    await settleMotion();
    if (short >= 0.5) {
      throw FlutterError(
        'The content stopped ${short.toStringAsFixed(1)} short of the scroll '
        'asked for: does its physics scroll, or does something else take '
        'the drag?',
      );
    }
  }

  /// Scrolls with a finger until what [target] finds stands clear of the
  /// bars, in the middle of its scroll view or as near as the content goes,
  /// and waits; where a finger reaches it already, nothing moves.
  ///
  /// It scrolls every scroll view around the target, the outermost first. A
  /// target its list has not built yet is searched for in [scrollView], or in
  /// the scroll view under the middle of the page on top: toward the end of
  /// the content, then toward its start. It fails where the target does not
  /// show up on the way, and where something lies over the scroll view.
  ///
  /// flutter_test's `ensureVisible` leaves a control at the edge of its scroll
  /// view, which on a page with glass bars lies under a bar.
  Future<void> scrollGlassTo(Finder target, {Finder? scrollView}) async {
    if (target.evaluate().isEmpty) {
      await _scrollUntilBuilt(target, scrollView);
    }
    final found = _oneOf(target, 'widget to scroll to');
    // A large title that folds on the way moves the content under the finger.
    for (var tries = 0; tries < 4; tries++) {
      if (_clearInScrollView(found)) return;
      // What each scroll view brings into view: its inner one's window, and
      // the innermost the target. A finger reaches an inner one only once
      // those around it show it.
      final reveals = <(Finder, RenderAbstractViewport, RenderObject)>[];
      var inner = renderObject(found);
      for (final around in _scrollablesAround(found)) {
        final viewport = RenderAbstractViewport.maybeOf(inner.parent);
        if (viewport == null) break;
        reveals.add((around, viewport, inner));
        inner = viewport;
      }
      for (final (around, viewport, shown) in reveals.reversed) {
        final position = state<ScrollableState>(around).position;
        final by =
            clampDouble(
              viewport.getOffsetToReveal(shown, 0.5).offset,
              position.minScrollExtent,
              position.maxScrollExtent,
            ) -
            position.pixels;
        if (by.abs() >= 0.5) await scrollGlassContent(around, by);
      }
    }
    if (_clearInScrollView(found)) return;
    throw FlutterError(
      'scrollGlassTo could not bring ${_nameOf(element(found))} clear: '
      '${_whyUnreached(element(found), getCenter(found))}',
    );
  }

  /// Pulls the content of the scroll view [scrollView] finds down from its
  /// top far enough to start its `GlassSliverRefreshControl`, lifts the
  /// finger and waits for the refresh to end and the content to go back.
  ///
  /// The control spins until the refresh's future completes, so that
  /// future has to complete within [timeout], which [settleMotion] waits
  /// out: a fake repository's future, or one completed from a timer, which
  /// the test's fake clock runs.
  Future<void> pullGlassRefresh(
    Finder scrollView, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final scrollable = _inside<Scrollable>(scrollView);
    final control = find.descendant(
      of: scrollable,
      matching: find.byType(RawGlassSliverRefreshControl, skipOffstage: false),
      skipOffstage: false,
    );
    if (control.evaluate().isEmpty) {
      throw FlutterError(
        '${_nameOf(element(scrollable), public: true)} holds no '
        'GlassSliverRefreshControl to pull.',
      );
    }
    if (_byMouse) {
      throw FlutterError(
        'A mouse pulls no content down for a refresh: set glassPointer to a '
        'touch for it.',
      );
    }
    final position = state<ScrollableState>(scrollable).position;
    final gesture = await _press(_reached(scrollable));
    for (var moved = 0; moved < 1000; moved += 20) {
      await gesture.moveBy(const Offset(0, 20));
      await pump(glassPumpStep);
    }
    if (position.pixels >= position.minScrollExtent) {
      final at = position.pixels - position.minScrollExtent;
      final fits = !position.physics.shouldAcceptUserOffset(position);
      final inSheet = GlassSheet.maybeOf(element(scrollable)) != null;
      await gesture.up();
      await settleMotion();
      throw FlutterError(
        at > 0
            ? 'No refresh started: the content is scrolled '
                  '${at.toStringAsFixed(0)} points down after a pull of 1000. '
                  'Scroll it to its top first, with scrollGlassContent.'
            : fits
            ? 'No refresh started: the content fits its window, and its '
                  'physics take no drag there, on a device either. Give it '
                  'an AlwaysScrollableScrollPhysics around its physics.'
            : inSheet
            ? 'No refresh started: the sheet around the content takes a pull '
                  'at its top and moves with it, on a device too.'
            : 'No refresh started: the content does not follow a pull past '
                  'its top. Its physics clamp, as every scroll view does by '
                  'default on Android, the platform of a test: give it '
                  'BouncingScrollPhysics or GlassPageScrollPhysics, or run '
                  'the test as iOS with a TargetPlatformVariant.',
      );
    }
    await gesture.up();
    await settleMotion(timeout: timeout);
  }

  /// Drags the zoomed page or sheet [inPage] lies in down, holds still
  /// before lifting and waits for it to zoom back into its source.
  ///
  /// The page has to be pushed with a `GlassPageRoute.source` or shown with
  /// `showGlassFullScreen`'s `source`, the sheet shown with
  /// `showGlassSheet`'s: only what zoomed out of a source follows a finger
  /// down, shrinking. A page is dragged from where [inPage] stands by 240
  /// points, well past the 150 that dismiss it; a sheet from just below its
  /// top edge by its height and 240 points more, past its smallest detent
  /// and on by 240. The action fails when the page or the sheet stays, as
  /// one a `PopScope` holds or one that may not be dismissed does, and as a
  /// page does whose scroll view [inPage] lies in stands scrolled down: the
  /// scroll view keeps that drag.
  Future<void> dragGlassZoomClosed(Finder inPage) async {
    _oneOf(inPage, 'widget on a page or in a sheet');
    final route = ModalRoute.of(element(inPage));
    final (from, travel) = switch (route) {
      GlassPageRoute(source: _?) => (getCenter(inPage), _zoomTravel),
      _ when _zoomedSheet(inPage) => switch (await _sheetFrame(inPage)) {
        final frame => (
          _grip(inPage, frame),
          frame.height + _zoomTravel,
        ),
      },
      PresentationRouteMixin(:final presentation)
          when presentation.source != null =>
        (getCenter(inPage), _zoomTravel),
      _ => throw FlutterError(
        'The finder finds nothing on a page or a sheet that zoomed out of a '
        'source: push the page with a GlassPageRoute that names its source, '
        'or show the full-screen page or the sheet with one.',
      ),
    };
    final before = getRect(inPage);
    final under = _widgetsAt(from);
    final (gesture, time) = await _stampedDrag(from, [
      for (var i = 0; i < 24; i++) Offset(0, travel / 24),
      for (var i = 0; i < 8; i++) Offset.zero,
    ]);
    final followed = getRect(inPage).top - before.top;
    await gesture.up(timeStamp: time);
    await settleMotion();
    if (route?.isActive ?? false) {
      throw FlutterError(
        followed < _zoomTravel / 10
            ? 'It never followed the finger: what it lies in moved '
                  "${followed.toStringAsFixed(1)} of the finger's "
                  '${travel.toStringAsFixed(0)} points. Something under the '
                  'finger at $from kept the drag, or it may not be dismissed. '
                  'Under the finger: $under.'
            : 'It came back instead of closing: it followed the finger '
                  '${followed.toStringAsFixed(1)} points, then a PopScope '
                  'held it, or it may not be dismissed.',
      );
    }
  }

  static const double _zoomTravel = 240;

  // Whether [inSheet] lies in a sheet shown out of a source.
  bool _zoomedSheet(Finder inSheet) =>
      GlassSheet.maybeOf(element(inSheet)) != null &&
      switch (ModalRoute.of(element(inSheet))) {
        PresentationRouteMixin(:final presentation) =>
          presentation.source != null,
        _ => false,
      };

  /// Touches [title] on the section index [index] finds, as a finger picks
  /// a section, lifts the finger and waits for the list to land on the
  /// section.
  ///
  /// The touch lands on the middle of the title's touch band on the
  /// index's strip. It fails when the index has no such title or picks
  /// another one, as titles cut off past the strip's ends do.
  Future<void> pickGlassIndexTitle(Finder index, String title) async {
    final raw = _inside<RawGlassSectionIndex>(index);
    final shown = widget<RawGlassSectionIndex>(raw);
    final titles = shown.titles;
    final at = titles.indexOf(title);
    if (at < 0) {
      throw FlutterError('The index has no title "$title" among $titles.');
    }
    final label =
        shown.semanticLabel ??
        GlassLocalizations.of(element(raw)).sectionIndexLabel;
    final strip = getRect(
      find
          .descendant(
            of: raw,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is InputRegion && widget.semantics?.label == label,
            ),
          )
          .first,
    );
    final pitch = shown.metrics.touchPitch;
    final first = strip.height / 2 - titles.length * pitch / 2;
    await _tap(
      Offset(strip.center.dx, strip.top + first + (at + 0.5) * pitch),
    );
    await settleMotion();
    final semantics = await _readSemantics();
    try {
      final picked = find.semantics.byLabel(label).evaluate();
      final value = picked.isEmpty
          ? null
          : picked.first.getSemanticsData().value;
      if (value != title) {
        final got = value == null || value.isEmpty ? 'nothing' : '"$value"';
        throw FlutterError(
          'The index picked $got where "$title" was asked for: is the title '
          "cut off past the strip's ends?",
        );
      }
    } finally {
      semantics.dispose();
    }
  }
}

TestFailure _onManualClock(String where) => TestFailure(
  'settleMotion waits on frames of the binding, which no ManualMotionClock '
  'takes, but $where and its motion has not rested: run that clock with '
  'runMotionClock.',
);

const _glassLoadWait = Duration(milliseconds: 200);
const _glassLoadLimit = Duration(seconds: 10);

var _glassLoaded = false;

Future<void> _loadGlass(WidgetTester tester) async {
  if (_glassLoaded) return;
  unawaited(precacheGlass().whenComplete(() => _glassLoaded = true));
  final waited = Stopwatch()..start();
  while (!_glassLoaded) {
    if (waited.elapsed > _glassLoadLimit) {
      throw FlutterError(
        'The glass did not load within $_glassLoadLimit. A test before this '
        'one pumped liquid glass, and a load started in a test completes '
        'only in that test: await precacheGlass() in setUpAll, outside any '
        'test.',
      );
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<ui.Image> _captureView(WidgetTester tester, Finder finder) async {
  final rect = tester.getRect(finder);
  var root = tester.renderObject(finder);
  for (var up = root.parent; up != null; up = up.parent) {
    root = up;
  }
  final view = (root as RenderView).flutterView;
  final layer = root.debugLayer! as OffsetLayer;
  final whole = Offset.zero & view.physicalSize;
  // In a task of its own: from Flutter 3.52 on, a Flutter GPU pass of the last
  // frame waits for the next one where the engine rasters on Dart's thread,
  // as in flutter_tester, and an image taken before it lacks the glass's
  // shape. A task handles the first message that waits, so a timer that fired
  // in this task may be handled before the pass: the first wait ends the task,
  // the second outlasts the tasks behind it.
  final scene = (await tester.runAsync(() async {
    await Future<void>(() {});
    await Future<void>.delayed(const Duration(milliseconds: 1));
    // Of the whole view at its own pixels, so its glass draws as in the frame.
    final asFrame = debugPlansImagesAsFrames;
    debugPlansImagesAsFrames = true;
    try {
      return await wholeImage(layer, whole);
    } finally {
      debugPlansImagesAsFrames = asFrame;
    }
  }))!;
  final ratio = view.devicePixelRatio;
  final cut = Rect.fromLTRB(
    (rect.left * ratio).floorToDouble(),
    (rect.top * ratio).floorToDouble(),
    (rect.right * ratio).ceilToDouble(),
    (rect.bottom * ratio).ceilToDouble(),
  ).intersect(whole);
  if (cut == whole) return scene;
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    scene,
    cut,
    Offset.zero & cut.size,
    Paint()
      ..blendMode = BlendMode.src
      ..filterQuality = FilterQuality.none,
  );
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(cut.width.toInt(), cut.height.toInt());
  } finally {
    picture.dispose();
    scene.dispose();
  }
}

extension on WidgetTester {
  // Semantics on, with the tree a screen reader reads. A test that runs
  // without them (`semanticsEnabled: false`) has none before a frame builds
  // it.
  Future<SemanticsHandle> _readSemantics() async {
    final builds = !binding.semanticsEnabled;
    final handle = ensureSemantics();
    if (builds) await pump();
    return handle;
  }

  // The one [T] [outer] finds, or the first inside what it finds.
  Finder _inside<T extends Widget>(Finder outer) => _single(
    outer,
    'widget that is or holds a ${'$T'.split('<').first}',
    (found) => find
        .descendant(
          of: found,
          matching: find.byWidgetPredicate((widget) => widget is T),
          matchRoot: true,
        )
        .evaluate()
        .firstOrNull,
  );

  // What [pick] takes from each widget [outer] finds, where that is one
  // widget; [what] names it in the failure where it is none or several.
  Finder _single(Finder outer, String what, Element? Function(Finder) pick) {
    final picked = {
      for (final element in outer.evaluate()) ?pick(GlassTester._the(element)),
    };
    if (picked.length != 1) {
      final found = picked.isEmpty ? 'none' : '${picked.length}';
      final lazy =
          outer.evaluate().isEmpty &&
          find
              .byWidgetPredicate((widget) => widget is Scrollable)
              .evaluate()
              .isNotEmpty;
      throw FlutterError(
        'An action takes one $what, and the finder finds $found: $outer.'
        '${lazy ? ' A list builds only the rows near its window: where it is '
                  'in one, bring it there first, with scrollGlassTo.' : ''}',
      );
    }
    return GlassTester._the(picked.single);
  }

  // Fails as [control], or the [part] of it, is disabled, for what [why]
  // says.
  Never _failDisabled(Finder control, String why, {String? part}) =>
      throw FlutterError(
        '${part == null ? '' : 'The $part of '}${_nameOf(element(control))} '
        'is disabled: $why. A finger on it does nothing, so the action fails; '
        'a test that it does nothing touches it with tester.tap.',
      );

  bool _isDisabled(SemanticsNode node) =>
      node.flagsCollection.isEnabled == ui.Tristate.isFalse;

  // The one editable text at or inside what [field] finds.
  Finder _editableIn(Finder field) {
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
      matchRoot: true,
    );
    final found = editable.evaluate().length;
    if (found == 1) return editable;
    throw FlutterError(
      'An action on text takes one widget that is or holds a text field, and '
      'the finder finds ${found == 0 ? 'none' : '$found fields'}: $field.',
    );
  }

  // Fails where the field around [editable] is disabled.
  void _failDisabledField(Finder editable) {
    for (final around
        in find
            .ancestor(
              of: editable,
              matching: find.byWidgetPredicate(
                (widget) => switch (widget) {
                  RawGlassTextField(:final enabled) ||
                  RawGlassSearchField(:final enabled) => !enabled,
                  _ => false,
                },
              ),
            )
            .evaluate()) {
      _failDisabled(GlassTester._the(around), 'its enabled is false');
    }
  }

  // Fails where the keyboard does not type into [editable].
  void _failUntyped(Finder editable) {
    _failDisabledField(editable);
    if (!widget<EditableText>(editable).readOnly) return;
    throw FlutterError(
      'The keyboard does not type into ${_nameOf(_fieldAround(editable))}: '
      'its readOnly is true.',
    );
  }

  Element _fieldAround(Finder editable) =>
      find
          .ancestor(
            of: editable,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is RawGlassTextField || widget is RawGlassSearchField,
            ),
          )
          .evaluate()
          .firstOrNull ??
      element(editable);

  // [at], or the middle of what [finder] finds, once a finger there touches
  // it: it fails where the touch would land on something else, as one on a
  // row scrolled away or a control under a sheet does, and says on what. A
  // widget that takes no touch itself, such as the bare child of a context
  // menu, is touched where what lies around it is the first to hear the
  // finger. [name] names it where its own widget has no name of its own.
  Offset _reached(Finder finder, {Offset? at, String? name}) {
    final point = at ?? getCenter(finder);
    final box = renderObject(finder);
    final hit = [
      for (final entry in hitTestOnBinding(point).path)
        if (entry.target case final RenderObject target) target,
    ];
    if (hit.any((target) => _isUnder(target, box))) return point;
    if (hit.firstOrNull case final first?
        when first is! RenderView &&
            _isUnder(box, first) &&
            !_isKept(box, point, under: first)) {
      return point;
    }
    final reached = element(finder);
    throw FlutterError(
      'A finger does not reach ${name ?? _nameOf(reached)} at $point: '
      '${_whyUnreached(reached, point)}',
    );
  }

  // Whether something between [box] and [under] keeps a finger at [point] from
  // it: a clip, such as a scroll view's, or an [IgnorePointer].
  bool _isKept(RenderObject box, Offset point, {required RenderObject under}) {
    for (var child = box; !identical(child, under); child = child.parent!) {
      if (child
          case RenderIgnorePointer(ignoring: true) ||
              RenderAbsorbPointer(absorbing: true)) {
        return true;
      }
      final parent = child.parent;
      if (parent is! RenderBox) continue;
      final clip = parent.describeApproximatePaintClip(child);
      if (clip != null && !clip.contains(parent.globalToLocal(point))) {
        return true;
      }
    }
    return false;
  }

  String _whyUnreached(Element element, Offset point) {
    final window = Offset.zero & view.physicalSize / view.devicePixelRatio;
    if (!window.contains(point)) {
      return 'it lies outside the window, $window. Bring it on screen first, '
          'with scrollGlassTo.';
    }
    String? why;
    element.visitAncestorElements((around) {
      why = switch (around.widget) {
        IgnorePointer(ignoring: true) || AbsorbPointer(absorbing: true) =>
          'the ${_nameOf(around)} around it keeps touches from it.',
        Scrollable() when !getRect(GlassTester._the(around)).contains(point) =>
          'it is scrolled out of the ${_nameOf(around, public: true)} it lies '
              'in. Bring it on screen first, with scrollGlassTo.',
        _ => null,
      };
      return why == null;
    });
    return why ??
        _routeOver(element, point) ??
        _menuOver(element, point) ??
        'something else takes the touch there: ${_widgetsAt(point)}.';
  }

  // That what a touch at [point] lands on belongs to a page or a
  // presentation over the one of [element], and what that one shows.
  String? _routeOver(Element element, Offset point) {
    final over = _elementAt(point);
    if (over == null) return null;
    final route = ModalRoute.of(over);
    // The dimming around a presentation lies in no route of its own.
    final dims = over.findAncestorWidgetOfExactType<ModalBarrier>() != null;
    if (route == null ? !dims : _routesAround(element).contains(route)) {
      return null;
    }
    bool isOver(ModalRoute<Object?>? shown) => route == null
        ? shown != ModalRoute.of(element) && (shown?.isCurrent ?? false)
        : shown == route;
    final shown = find
        .byType(Text)
        .evaluate()
        .where((text) => isOver(ModalRoute.of(text)))
        .map((text) => glassLabelTextOf(text.widget))
        .nonNulls
        .firstOrNull;
    return 'the page, sheet, menu or alert over it'
        '${shown == null ? '' : ' that shows "$shown"'} takes the touch. '
        'Close that first.';
  }

  // That a menu [element] is not in is open and takes a touch at [point], on
  // its card or beside it. A menu has no route: it shows from its anchor.
  String? _menuOver(Element element, Offset point) {
    final over = _elementAt(point);
    if (over == null) return null;
    final shown = PresentationHandle.maybeOf(over);
    if (shown == null || shown == PresentationHandle.maybeOf(element)) {
      return null;
    }
    if (over.findAncestorWidgetOfExactType<GlassMenuAnchor>() == null &&
        over.findAncestorWidgetOfExactType<GlassContextMenu>() == null) {
      return null;
    }
    return 'a menu is open and takes the touch. Close it first. '
        'pickGlassMenuItem and pickGlassContextMenuItem open the menu they '
        'pick from: call one in place of what opened this one.';
  }

  // The routes [element] lies in, its own first, then those of the
  // navigators around it, as a tab's page lies in the app's.
  Set<ModalRoute<Object?>> _routesAround(Element element) {
    final routes = <ModalRoute<Object?>>{};
    for (
      BuildContext? at = element;
      at != null;
      at = at.findAncestorStateOfType<NavigatorState>()?.context
    ) {
      if (ModalRoute.of(at) case final route?) routes.add(route);
    }
    return routes;
  }

  // What the glass widgets are built of, which names none of them.
  static const _glassParts = {
    'GlassBody',
    'GlassContainer',
    'GlassGround',
    'GlassGroup',
    'GlassIsland',
    'GlassSurface',
  };

  // The widgets a touch at [position] lands on: the topmost, then those
  // around it a reader knows, the glass widgets and the app's keyed ones, or
  // else what the app wrote around it.
  String _widgetsAt(Offset position) {
    final topmost = _elementAt(position);
    if (topmost == null) return 'nothing';
    final known = <String>[];
    final written = <String>[];
    var named = topmost;
    topmost.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      final name = widget.toStringShort();
      if (name.startsWith('_')) return true;
      if ('${named.widget.runtimeType}'.startsWith('_')) {
        named = ancestor;
      } else if (widget.key is ValueKey ||
          name.startsWith('Glass') && !_glassParts.contains(name)) {
        known.add(name);
      } else if (debugIsWidgetLocalCreation(widget)) {
        written.add(name);
      }
      return known.length < 3 && widget is! Navigator;
    });
    return [
      named.widget.toStringShort(),
      ...(known.isEmpty ? written : known).take(3),
    ].join(' in ');
  }

  // The topmost widget a touch at [position] lands on.
  Element? _elementAt(Offset position) {
    for (final entry in hitTestOnBinding(position).path) {
      if (entry.target case RenderObject(
        debugCreator: DebugCreator(:final element),
      )) {
        return element;
      }
    }
    return null;
  }

  // What still moves after a wait for it ran out, as its last frames, [work],
  // show it.
  String _whatMoves(GlassFrameWork work) {
    if (work.rebuiltFrom.isNotEmpty || work.repainted.isNotEmpty) {
      return 'something moves on without an end. The last $work';
    }
    return MotionClock.instance.isSettled
        ? 'frames are asked for that build and paint nothing: an animation '
              'runs whose value nothing on screen shows, such as an '
              'AnimationController without a listener.'
        : 'a motion waits out a delay longer than that, or moves something '
              'that does not paint. A longer timeout waits it out. A motion '
              'whose Motion.holds is true, as while a finger is down, never '
              'rests: let it go first, or step it with pumpMotionFrames.';
  }

  // An app's localizations stand below its root: its navigator reads them.
  GlassLocalizations _strings() {
    final navigators = find.byType(Navigator, skipOffstage: false).evaluate();
    return GlassLocalizations.of(
      navigators.isEmpty ? binding.rootElement! : navigators.first,
    );
  }

  bool get _byMouse => glassPointer == PointerDeviceKind.mouse;

  // Taps or clicks at [point] with the test's pointer.
  Future<void> _tap(Offset point) async {
    final gesture = await _press(point);
    await gesture.up();
  }

  // Presses [point] with the test's pointer and holds it.
  Future<TestGesture> _press(Offset point) async {
    if (!_byMouse) return await startGesture(point, kind: glassPointer);
    final mouse = await _mouseAt(point);
    await mouse.down(point);
    return mouse;
  }

  // The test's one mouse, moved to [point]: flutter_test gives every mouse one
  // device, which the mouse tracker takes once.
  Future<TestGesture> _mouseAt(Offset point) async {
    var mouse = _mice[this];
    if (mouse == null) {
      final added = await createGesture(kind: PointerDeviceKind.mouse);
      _mice[this] = mouse = added;
      await added.addPointer(location: point);
      addTearDown(() async {
        _mice[this] = null;
        await added.removePointer();
      });
    }
    await mouse.moveTo(point);
    return mouse;
  }

  // Clicks the mouse's secondary button at [point].
  Future<void> _secondaryClick(Offset point) async {
    await _mouseAt(point);
    final button = TestPointer(
      nextPointer,
      PointerDeviceKind.mouse,
      null,
      kSecondaryButton,
    );
    await sendEventToBinding(button.down(point));
    await sendEventToBinding(button.up());
  }

  // Turns the mouse's wheel over [scrollable] by [by] toward its end.
  Future<double> _wheelBy(Finder scrollable, double by) async {
    final position = state<ScrollableState>(scrollable).position;
    final target = clampDouble(
      position.pixels + by,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final at = _clearOf(scrollable);
    await _mouseAt(at);
    for (var turns = 0; turns < 600; turns++) {
      final left = target - position.pixels;
      if (left.abs() < 0.01) break;
      final before = position.pixels;
      await sendEventToBinding(
        PointerScrollEvent(
          position: at,
          scrollDelta: -_fingerFor(scrollable, left.clamp(-60.0, 60.0)),
        ),
      );
      await pump(glassPumpStep);
      if (position.pixels == before) break;
    }
    return (target - position.pixels).abs();
  }

  // What a notch of a mouse's wheel scrolls on Windows.
  static const double _notch = 100;

  // Turns the mouse's wheel over the picker's wheel at [at] by a notch for
  // each of [rows].
  Future<void> _turnBy(Offset at, int rows) async {
    await _mouseAt(at);
    for (var turned = 0; turned < rows.abs(); turned++) {
      await sendEventToBinding(
        PointerScrollEvent(
          position: at,
          scrollDelta: Offset(0, _notch * rows.sign),
        ),
      );
      await pump(glassPumpStep);
    }
  }

  // The one widget [finder] finds, which [what] names in the failure where it
  // finds none or several.
  Finder _oneOf(Finder finder, String what) =>
      _single(finder, what, (found) => found.evaluate().firstOrNull);

  // Why the sheet around [inSheet] offers no drag handle to tap.
  String _whyNoDragHandle(Finder inSheet, GlassSheet sheet) {
    final at =
        'The sheet rests at ${sheet.detent}, and no finger moves it to '
        'another of its detents: ';
    if (GlassEnvironment.of(element(inSheet)).verticalSizeClass ==
        GlassSizeClass.compact) {
      final window = view.physicalSize / view.devicePixelRatio;
      return '${at}the window, $window, is compact in height, as a phone in '
          'landscape is, where every detent has one height. Test them in a '
          'taller window, such as GlassTestWindows.iPhone.';
    }
    final top = getRect(inSheet).center;
    return '$at${_routeOver(element(inSheet), top) ?? 'its drag handle does '
            'not show to a screen reader.'}';
  }

  // The one widget [inSheet] finds, once it lies in a sheet.
  Finder _inSheet(Finder inSheet) => _single(
    inSheet,
    'widget inside an open sheet',
    (found) => GlassSheet.maybeOf(element(found)) == null
        ? null
        : found.evaluate().first,
  );

  // The middle of [item], drawn by a bar that hears its touches, once a
  // finger there touches the bar: a box around the item, smaller than the
  // page both the bar and what covers it stand on.
  Offset _reachedInBar(Finder item, String name) {
    final at = getCenter(item);
    final touched = {
      for (final entry in hitTestOnBinding(at).path) entry.target,
    };
    RenderObject? up = renderObject(item);
    while (up != null && !touched.contains(up)) {
      up = up.parent;
    }
    final window = view.physicalSize / view.devicePixelRatio;
    if (up case RenderBox(:final size)
        when size.width * size.height < window.width * window.height / 2) {
      return at;
    }
    return _reached(item, name: name);
  }

  // The swipe actions around the row [row] finds, or the only ones in it, as
  // where it is a widget of the app's that builds the row.
  Finder _swipeActionsOf(Finder row) => _single(
    row,
    'widget that is, holds or lies in a GlassSwipeActions',
    (found) {
      final actions = find.byType(RawGlassSwipeActions);
      return find
              .ancestor(of: found, matching: actions)
              .evaluate()
              .firstOrNull ??
          find
              .descendant(of: found, matching: actions, matchRoot: true)
              .evaluate()
              .singleOrNull;
    },
  );

  // What goes with the finger as [item] is lifted: itself, or what the only
  // drag source in it lifts, as where it is a widget of the app's that builds
  // the source.
  Finder _liftedOf(Finder item) {
    final sources = find.byWidgetPredicate(
      (widget) => widget is MotionDragSource,
    );
    if (find.ancestor(of: item, matching: sources).evaluate().isNotEmpty) {
      return item;
    }
    final held = find
        .descendant(of: item, matching: sources, matchRoot: true)
        .evaluate()
        .singleOrNull;
    return held == null
        ? item
        : find.byWidget((held.widget as MotionDragSource).child);
  }

  List<GlassSwipeAction> _actionsOn(Finder actions, GlassSwipeSide side) {
    final raw = widget<RawGlassSwipeActions>(actions);
    return side == GlassSwipeSide.leading ? raw.leading : raw.trailing;
  }

  // The list row [row] finds, or the one around what it finds, such as the
  // row's title.
  Finder _rowOf(Finder row) => _single(
    row,
    'widget that is, holds or lies in a GlassListRow',
    (found) {
      final rows = find.byType(GlassListRow);
      return find
              .descendant(of: found, matching: rows, matchRoot: true)
              .evaluate()
              .firstOrNull ??
          find.ancestor(of: found, matching: rows).evaluate().firstOrNull;
    },
  );

  // The outline chevron of [listRow]: of the row's marks, only it turns.
  Finder _outlineChevron(Finder listRow) => find.descendant(
    of: listRow,
    matching: find.byWidgetPredicate(
      (widget) => widget is GlassListRowMark && widget.turn != null,
    ),
  );

  // What a screen reader reads for the control [name] of [listRow].
  String _rowControlLabel(Finder listRow, String name) {
    final row = widget<GlassListRow>(listRow);
    return GlassLocalizations.of(
      element(listRow),
    ).rowControlLabel(name, glassLabelTextOf(row.title ?? row.child));
  }

  // Taps the control inside [outer] a screen reader reads as [label], or
  // fails with [missing].
  Future<void> _tapLabeled(Finder outer, String label, String missing) async {
    final semantics = await _readSemantics();
    try {
      final control = find.descendant(
        of: outer,
        matching: find.bySemanticsLabel(label),
      );
      if (control.evaluate().isEmpty) throw FlutterError(missing);
      final touched = control.hitTestable();
      if (touched.evaluate().isEmpty) {
        _reached(control.first, name: 'the control $label');
      }
      if (_isDisabled(getSemantics(touched.first))) {
        _failDisabled(outer, 'its row is not enabled', part: 'control $label');
      }
      await _tap(getCenter(touched.first));
    } finally {
      semantics.dispose();
    }
  }

  // Opens the bar of the tab [target] finds where it is minimized into its
  // circle, which offers a screen reader the selected tab alone; a hidden
  // bar offers it none. A sidebar's row and a prominent tab stand in no
  // selector.
  Future<void> _expandTabBar(Finder target, String tab) async {
    final bar = find.ancestor(
      of: target.first,
      matching: find.byType(RawGlassSelector),
    );
    if (bar.evaluate().isEmpty) return;
    final items = _selectorItems(bar);
    if (items.isEmpty) throw FlutterError('The tab bar of $tab is hidden.');
    if (items.length < widget<RawGlassSelector>(bar).itemCount) {
      await _tap(_onScreen(items.single).center);
      await settleMotion();
    }
  }

  // The items of the raw selector [raw] finds that a screen reader reads.
  List<SemanticsNode> _selectorItems(Finder raw) {
    final area = getRect(raw);
    return [
      for (final node in semantics.simulatedAccessibilityTraversal())
        if (_isSelectorItem(node) && area.contains(_onScreen(node).center))
          node,
    ];
  }

  // Taps the item of the raw selector inside [outer] that a screen reader
  // reads [index]-th: its items read in index order, from the right in
  // right to left as they stand.
  Future<void> _tapSelectorItem(
    Finder outer,
    int index, {
    required String name,
  }) async {
    final semantics = await _readSemantics();
    try {
      final raw = _inside<RawGlassSelector>(outer);
      final selector = widget<RawGlassSelector>(raw);
      final count = selector.itemCount;
      if (selector.onChanged == null && selector.onReselected == null) {
        _failDisabled(outer, 'it has no onChanged');
      }
      if (selector.disabledItems.contains(index)) {
        _failDisabled(outer, 'it is not enabled', part: name);
      }
      final items = _selectorItems(raw);
      if (items.length != count) {
        _reached(raw);
        throw FlutterError(
          'The selector offers ${items.length} of its $count items to a '
          'screen reader, so its item $index cannot be told: is it a tab bar '
          'collapsed into its circle?',
        );
      }
      await _tap(_reached(raw, at: _onScreen(items[index]).center));
    } finally {
      semantics.dispose();
    }
  }

  Future<void> _pickInMenu(String title, List<String> submenus) async {
    final semantics = await _readSemantics();
    try {
      for (final entry in [...submenus, title]) {
        await _tap(await _scrolledToEntry(entry));
        await settleMotion();
      }
    } finally {
      semantics.dispose();
    }
  }

  // The labels of what [shown] finds, for a failure that looked for another.
  String _among(FinderBase<SemanticsNode> shown) {
    final labels = {
      for (final node in shown.evaluate())
        if (node.label.isNotEmpty) node.label,
    };
    return labels.isEmpty ? ': none is open' : ' among ${labels.join(', ')}';
  }

  // The [names] a finder takes now, for a failure that gave it another.
  String _shown(Set<String> names) =>
      names.isEmpty ? '; none shows' : ': ${names.join(', ')}';

  // The middle of the menu entry titled [title], once it shows.
  Future<Offset> _scrolledToEntry(String title) => _scrolledTo(
    () => find.semantics.glassMenuItem(title).evaluate().lastOrNull,
    missing:
        'The menu shows no entry $title${_among(
          find.semantics.byPredicate(isGlassMenuItem),
        )}.',
    cutOff:
        'The entry $title is cut off by its card, which does not scroll to '
        'it.',
    disabled: _disabledEntry(title),
  );

  String _disabledEntry(String title) =>
      'The menu entry $title is disabled: its enabled is false.';

  // The middle of what [node] finds in a presentation, once a finger has
  // scrolled it there: what lies past the edge of a scroll view is in the
  // semantics tree, hidden. It fails with [missing] where there is no such
  // node, with [cutOff] where nothing scrolls to it and with [disabled] where
  // a finger on it does nothing.
  Future<Offset> _scrolledTo(
    SemanticsNode? Function() node, {
    required String missing,
    required String cutOff,
    required String disabled,
  }) async {
    while (true) {
      final found = node();
      if (found == null) throw FlutterError(missing);
      final at = _onScreen(found).center;
      if (!found.flagsCollection.isHidden) {
        if (_isDisabled(found)) throw FlutterError(disabled);
        return at;
      }
      final view = find
          .byType(Scrollable)
          .evaluate()
          .map(GlassTester._the)
          .where(
            (list) {
              final position = state<ScrollableState>(list).position;
              final box = getRect(list);
              return position.physics.shouldAcceptUserOffset(position) &&
                  position.axis == Axis.vertical &&
                  at.dx >= box.left &&
                  at.dx <= box.right;
            },
          )
          .lastOrNull;
      if (view == null) throw FlutterError(cutOff);
      final position = state<ScrollableState>(view).position;
      final by = clampDouble(
        at.dy - getCenter(view).dy,
        // scrollGlassContent gives up a drag past 600 steps of 12 points, so
        // a list of thousands takes several.
        math.max(-4000, -position.extentBefore),
        math.min(4000, position.extentAfter),
      );
      if (by.abs() < 0.5) throw FlutterError(cutOff);
      await scrollGlassContent(view, by);
    }
  }

  // A place on the dimming of the presentation on top that a tap dismisses, or
  // null where none shows.
  Offset? _besidePresentation() {
    final dimmings = {
      for (final barrier in find.byType(ModalBarrier).evaluate())
        if (barrier.widget case ModalBarrier(barrierSemanticsDismissible: true))
          ?barrier.renderObject,
    };
    final window = view.physicalSize / view.devicePixelRatio;
    for (var y = 12.0; dimmings.isNotEmpty && y < window.height; y += 24) {
      for (var x = 12.0; x < window.width; x += 24) {
        final touched = _elementAt(Offset(x, y))?.renderObject;
        if (touched != null &&
            dimmings.any((dimming) => _isUnder(touched, dimming))) {
          return Offset(x, y);
        }
      }
    }
    // An open menu and a compact picker's calendar hear every touch over
    // their dimming: the corner farthest from what they show lies outside.
    final entry = find.semantics
        .byPredicate(isGlassMenuItem)
        .evaluate()
        .lastOrNull;
    final calendar = find.byType(RawGlassDatePicker).evaluate().lastOrNull;
    final from = switch ((entry, calendar)) {
      (final entry?, _) => _onScreen(entry).center,
      (_, final calendar?) => getCenter(GlassTester._the(calendar)),
      _ => null,
    };
    if (dimmings.isEmpty || from == null) return null;
    return Offset(
      from.dx < window.width / 2 ? window.width - 12 : 12,
      from.dy < window.height / 2 ? window.height - 12 : 12,
    );
  }

  // Holds [gesture] still, a frame at a time, until [shows] finds
  // something, or lifts it and fails with [missing] after 3 s.
  Future<void> _holdUntil(
    TestGesture gesture,
    FinderBase<SemanticsNode> shows,
    String missing,
  ) async {
    var held = Duration.zero;
    while (shows.evaluate().isEmpty) {
      if (held > const Duration(seconds: 3)) {
        await gesture.up();
        throw FlutterError('$missing after a hold of $held.');
      }
      await pump(glassPumpStep);
      held += glassPumpStep;
    }
  }

  // Where a finger takes the sheet around [inSheet], just below the top edge
  // of its [frame], once nothing lies over the sheet.
  Offset _grip(Finder inSheet, Rect frame) {
    final top = frame.topCenter + const Offset(0, 8);
    if (_routeOver(element(inSheet), top) case final over?) {
      throw FlutterError('A finger does not reach the sheet at $top: $over');
    }
    return top;
  }

  Route<Object?>? _topRoute(NavigatorState pages) {
    Route<Object?>? top;
    pages.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  // Why a swipe from [touch] moves no page of [pages].
  String _whyNoSwipe(NavigatorState pages, Offset touch) {
    final route = _topRoute(pages);
    if (route == null || route.isFirst) {
      return 'it is the first page of its navigator, with none under it.';
    }
    if (route is! GlassPageRoute) {
      return 'it is a ${route.runtimeType}, and only a GlassPageRoute takes '
          'the swipe.';
    }
    if (!route.canDismiss(DismissTrigger.interaction)) {
      return 'a PopScope on it refuses to pop, which turns the swipe off, as '
          'on iOS.';
    }
    return 'something else takes the touch at its leading edge, $touch: '
        '${_widgetsAt(touch)}.';
  }

  // The frame on screen of the sheet [inSheet] lies in: the node under
  // the dialog a screen reader hears the sheet as, whose own node covers
  // the screen.
  Future<Rect> _sheetFrame(Finder inSheet) async {
    GlassSheet.of(element(inSheet));
    final semantics = await _readSemantics();
    try {
      SemanticsNode? node = getSemantics(inSheet);
      while (node != null &&
          node.parent?.getSemanticsData().role != SemanticsRole.dialog) {
        node = node.parent;
      }
      if (node == null) {
        throw FlutterError('The sheet reads as no dialog to a screen reader.');
      }
      return _onScreen(node);
    } finally {
      semantics.dispose();
    }
  }

  // Touches [from] and moves the finger by each of [moves], a frame apart,
  // its events stamped a frame apart so the velocity a lift reads is that
  // of the last moves; returns the finger and the time stamp of its last
  // move, for its lift.
  Future<(TestGesture, Duration)> _stampedDrag(
    Offset from,
    List<Offset> moves,
  ) async {
    var time = Duration.zero;
    final gesture = _pointers[this] == PointerDeviceKind.mouse
        ? await _mouseAt(from)
        : await createGesture(kind: glassPointer);
    await gesture.down(from, timeStamp: time);
    await pump(glassPumpStep);
    for (final move in moves) {
      time += glassPumpStep;
      await gesture.moveBy(move, timeStamp: time);
      await pump(glassPumpStep);
    }
    return (gesture, time);
  }

  // The scroll views around what [finder] finds, the innermost first.
  List<Finder> _scrollablesAround(Finder finder) {
    final around = <Finder>[];
    element(finder).visitAncestorElements((ancestor) {
      if (ancestor.widget is Scrollable) around.add(GlassTester._the(ancestor));
      return true;
    });
    return around;
  }

  // Whether a finger on the middle of what [finder] finds touches its scroll
  // view there, and no bar over it; true outside a scroll view.
  bool _clearInScrollView(Finder finder) {
    final around = _scrollablesAround(finder).firstOrNull;
    if (around == null) return true;
    final view = renderObject(around);
    return hitTestOnBinding(getCenter(finder)).path.any(
      (entry) => switch (entry.target) {
        final RenderObject target => _isUnder(target, view),
        _ => false,
      },
    );
  }

  bool _isUnder(RenderObject target, RenderObject ancestor) {
    for (RenderObject? up = target; up != null; up = up.parent) {
      if (identical(up, ancestor)) return true;
    }
    return false;
  }

  // Where a finger drags the content of [scrollable]: its middle, or the
  // nearest place above or below that no scroll view inside it takes, such as
  // the wheel of a picker, which the drag would turn.
  Offset _clearOf(Finder scrollable) {
    final middle = _reached(scrollable);
    final view = element(scrollable);
    final box = getRect(scrollable);
    bool isFree(Offset point) {
      Element? nearest;
      _elementAt(point)?.visitAncestorElements((ancestor) {
        if (ancestor.widget is Scrollable) nearest = ancestor;
        return nearest == null;
      });
      return identical(nearest, view);
    }

    for (var off = 0.0; off < box.height / 2; off += 24) {
      for (final point in [
        middle + Offset(0, off),
        middle - Offset(0, off),
      ]) {
        if (isFree(point)) return point;
      }
    }
    return middle;
  }

  // Scrolls [scrollView], or the scroll view under the middle of the window,
  // toward its end and then toward its start until [target] is built.
  Future<void> _scrollUntilBuilt(Finder target, Finder? scrollView) async {
    Element? under;
    if (scrollView == null) {
      final window = view.physicalSize / view.devicePixelRatio;
      final middle = _elementAt(window.center(Offset.zero));
      // The outermost of its page, not a picker's wheel inside it.
      middle?.visitAncestorElements((ancestor) {
        if (ancestor.widget case Scrollable(axis: Axis.vertical)) {
          under = ancestor;
        }
        return ancestor.widget is! Navigator;
      });
    }
    final found = switch ((scrollView, under)) {
      (final given?, _) => _inside<Scrollable>(given),
      (_, final under?) => GlassTester._the(under),
      _ => throw FlutterError(
        'scrollGlassTo finds nothing to scroll for: $target. No scroll view '
        'lies under the middle of the window; name one as its scrollView.',
      ),
    };
    final position = state<ScrollableState>(found).position;
    for (final toward in [1.0, -1.0]) {
      while (_byMouse && target.evaluate().isEmpty) {
        final before = position.pixels;
        await _wheelBy(found, toward * _searchStep);
        if (position.pixels == before) break;
      }
      if (_byMouse) {
        await settleMotion();
        if (target.evaluate().isNotEmpty) return;
        continue;
      }
      final gesture = await _press(_clearOf(found));
      var stalled = 0;
      while (target.evaluate().isEmpty && stalled < 8) {
        final before = position.pixels;
        await gesture.moveBy(_fingerFor(found, toward * _searchStep));
        await pump(glassPumpStep);
        // Past its end the content stretches, or stands still.
        final ended = toward > 0
            ? position.extentAfter < 0.5
            : position.extentBefore < 0.5;
        stalled = ended || position.pixels == before ? stalled + 1 : 0;
      }
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(Offset.zero);
        await pump(glassPumpStep);
      }
      await gesture.up();
      await settleMotion();
      if (target.evaluate().isNotEmpty) return;
    }
    throw FlutterError(
      'scrollGlassTo scrolled ${_nameOf(element(found), public: true)} from '
      'end to end, and nothing showed up for: $target.',
    );
  }

  // How far a finger that looks for a row moves in a frame.
  static const double _searchStep = 80;

  // The move of a finger that scrolls [scrollable] by [by] toward its end.
  Offset _fingerFor(Finder scrollable, double by) =>
      switch (state<ScrollableState>(scrollable).axisDirection) {
        AxisDirection.down => Offset(0, -by),
        AxisDirection.up => Offset(0, by),
        AxisDirection.right => Offset(-by, 0),
        AxisDirection.left => Offset(by, 0),
      };

  // Moves [gesture] until the content of [scrollable] has scrolled by [by]
  // toward its end, or to the end it reaches first, then holds it still;
  // returns how far short of that the content stopped. It follows the
  // content, not the finger: a drag's slop, which scrolls nothing, is larger
  // where a sheet or another scroll view around also listens for the drag.
  Future<double> _dragScroll(
    TestGesture gesture,
    Finder scrollable,
    double by,
  ) async {
    final state = this.state<ScrollableState>(scrollable);
    final start = state.position.pixels;
    Offset finger(double scroll) => _fingerFor(scrollable, scroll);
    final slop =
        MediaQuery.maybeGestureSettingsOf(element(scrollable))?.touchSlop ??
        kTouchSlop;
    await gesture.moveBy(finger(by.sign * (slop + 0.5)));
    await pump(glassPumpStep);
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
      await pump(glassPumpStep);
      stalled = state.position.pixels == before ? stalled + 1 : 0;
    }
    final short = left().abs();
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(Offset.zero);
      await pump(glassPumpStep);
    }
    return short;
  }

  // Moves a finger by [by] in small steps a frame apart, then holds it
  // still, moving by nothing each frame, so the velocity the release reads
  // is zero.
  Future<void> _slide(TestGesture gesture, Offset from, Offset by) async {
    const steps = 24;
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(from + by * (i / steps));
      await pump(glassPumpStep);
    }
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(Offset.zero);
      await pump(glassPumpStep);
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

// Why [half], which [stepper] disables, steps nothing.
String _whyNoStep(RawGlassStepper stepper, GlassStepperHalf half) {
  final RawGlassStepper(
    :value,
    :min,
    :max,
    :onChanged,
    :onIncrement,
    :onDecrement,
  ) = stepper;
  final up = half == GlassStepperHalf.increment;
  if (onIncrement != null || onDecrement != null) {
    return up ? 'it has no onIncrement' : 'it has no onDecrement';
  }
  if (onChanged == null) return 'it has no onChanged';
  return up
      ? 'a step up from $value passes its max, $max'
      : 'a step down from $value passes its min, $min';
}

// The widget of [element] as an app names it: a raw control by the glass
// widget that builds it, and with [public] a widget of the framework's by
// the one the app wrote.
String _nameOf(Element element, {bool public = false}) {
  final type = '${element.widget.runtimeType}';
  var named = element;
  if (type.startsWith('Raw') || public) {
    var left = 12;
    element.visitAncestorElements((around) {
      final match = public
          ? debugIsWidgetLocalCreation(around.widget)
          : 'Raw${around.widget.runtimeType}'.split('<').first ==
                type.split('<').first;
      if (match) named = around;
      return !match && --left > 0;
    });
  }
  return named.widget.toStringShort();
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

bool _isSelectorItem(SemanticsNode node) {
  final data = node.getSemanticsData();
  return data.role == SemanticsRole.tab ||
      data.flagsCollection.isButton &&
          data.flagsCollection.isInMutuallyExclusiveGroup;
}

// The mouse of a test, which every action that needs one shares.
final _mice = Expando<TestGesture>();

bool _isShell(Widget widget) =>
    widget is GlassTabScaffold ||
    widget is GlassTabSidebar ||
    widget is GlassSplitView;

// The pointer a test gave its actions.
final _pointers = Expando<PointerDeviceKind>();
