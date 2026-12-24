// Holds the whole library to motion: whatever happens to a screen, at any
// moment of any animation, nothing it draws jumps (support/continuity.dart).
//
// A failure names its scene, its seed, the frame and what was done before it.
// The suite walks the seeds that found a jump since fixed. To walk others, when
// hunting: --dart-define=CONTINUITY_SEEDS=40, from another seed with
// CONTINUITY_FROM, or those of CONTINUITY_LIST=9003,9018, in one scene with
// CONTINUITY_SCENE. Not every jump such a
// walk names is one to fix: a jump small beside what moves, or two changes in
// the frames of one another, takes a look at what was drawn:
// CONTINUITY_TRACE=240-250 prints that of those frames.

import 'dart:io';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/continuity_scenes.dart';
import 'support/device_time.dart';
import 'support/screen_at_rest.dart';

const _seeds = int.fromEnvironment('CONTINUITY_SEEDS');
const _from = int.fromEnvironment('CONTINUITY_FROM');
const _list = String.fromEnvironment('CONTINUITY_LIST');
const _only = String.fromEnvironment('CONTINUITY_SCENE');
const _steps = int.fromEnvironment('CONTINUITY_STEPS', defaultValue: 40);
const _out = String.fromEnvironment('CONTINUITY_OUT');
final _trace = [
  for (final frame in const String.fromEnvironment(
    'CONTINUITY_TRACE',
  ).split('-'))
    ?int.tryParse(frame),
];

/// The seeds of each scene that jumped before the jumps they found were fixed,
/// and one of the scene that never did.
const _walked = {
  'tabs': [6],
  'bars': [9],
  'a menu': [3, 8],
  'a sheet': [13],
  'a popover': [0],
  'a zoom from a row': [7],
  'controls': [0],
  'islands': [8, 13],
  'a column of islands': [0, 3, 8, 11],
  'a layout of islands': [6, 8, 10, 11, 16, 107, 113, 123, 71001],
  'a split view': [13],
  'a chat': [10],
  'a form': [0],
  'swipe rows': [1],
  'a resized split view': [6],
  'a page list': [1, 3, 7, 12],
};

class _Walk(final WidgetTester tester, final Scene scene, int seed) {
  final random = math.Random(seed);
  final stage = Stage();
  final keyboard = GlassTestKeyboard();
  final List<(int, String)> log = [];
  final List<String> found = [];
  late final probe = GlassContinuityProbe(tester)
    // What a popover holds stands there at once under Reduce Motion
    // (`RawGlassPopover`).
    ..cuts = (jump) =>
        jump.frame < reducedUntil && jump.widget.startsWith('"body"') ||
        islands.explains(jump) ||
        // Cut to its room it is another text, in the middle under its title.
        jump.widget.startsWith('"A subtitle"') && jump.value == 'left' ||
        // "One materializing out materializes in from its own start"
        // (`GlassIslandMotion.comeBack`).
        const {'vanishes', 'opacity'}.contains(jump.value) &&
            _back.entries.any(
              (back) =>
                  jump.frame < back.value &&
                  (jump.widget.contains("[<'${back.key}'>]") ||
                      jump.widget.contains('_Bodies < _IslandHost')),
            ) ||
        // "Turned to leave now, it leaves from its full size and presence"
        // (`GlassIslandMotion.holdsAt`).
        jump.frame < turned &&
            jump.value == 'appears' &&
            jump.widget.contains('_IslandHost') ||
        // What a tab's badge says stands there with it.
        jump.widget.startsWith('"3" (RenderParagraph < RichText < _TabItem') ||
        // "A toolbar that a pop brings back shows its items at once"
        // (`BarTransition.toolbarPop`).
        // A page put in place of another by its list changes the bars at once,
        // "added or put in place of another" (`GlassBarHost.presented`), and so
        // does a column that Reduce Motion gives another width.
        jump.frame < poppedUntil &&
            (jump.value == 'appears' ||
                jump.value == 'vanishes' && scene.name != 'bars') &&
            (jump.widget.contains('_BarIslands') ||
                jump.widget.contains('_BarItem') ||
                jump.widget.contains('GlassSearchField'));
  late final TurnedIslands islands;
  int reducedUntil = 0;
  int poppedUntil = 0;
  bool pushed = false;
  Object? top;

  // Until when an island that came back may start over.
  final Map<String, int> _back = {};
  Set<String> _shown = const {};
  int turned = 0;
  bool scrolledUnseen = false;
  int uncut = -1;
  (String?, bool)? front;
  late final Duration Function() now = pinDeviceTime(tester);
  Size size = GlassTestWindows.iPhone.size;
  double raised = 0;
  double text = 1;
  bool dark = false;
  bool cut = false;
  TestGesture? finger;
  Offset at = Offset.zero;

  Future<void> start() async {
    islands = TurnedIslands(stage, scene);
    now();
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(stage.dispose);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(continuityApp(stage, scene, keyboard: keyboard));
    await tester.settleMotion();
    probe.sample();
  }

  // [driven] is how far a finger went before it.
  Future<void> frame([
    Duration step = glassPumpStep,
    double driven = 0,
  ]) async {
    await tester.pump(step);
    final shown = {
      for (final id in const ['a', 'b', 'c', 'd'])
        if (!stage.on('no $id')) id,
    };
    for (final id in shown.difference(_shown)) {
      _back[id] = probe.frame + 4;
    }
    // Within the 0.249 s that a match may hold what comes.
    if (_shown
        .difference(shown)
        .any(
          (id) => probe.frame < (_back[id] ?? 0) + 16,
        )) {
      turned = probe.frame + 4;
    }
    _shown = shown;
    // A tab or the search's page stands in place of another at once, and shows
    // as it was left for up to two frames more.
    final front = (stage.tabs.selectedTab, stage.search.isOpen);
    if (front != this.front && scene.name == 'tabs') uncut = probe.frame + 4;
    // However the toolbar's search ends, the navigation bar is back in place at
    // once (`SearchMotionInternal.toolbarBarSpring`).
    if (scene.name == 'bars' && (this.front?.$2 ?? false) && !front.$2) {
      uncut = probe.frame + 4;
    }
    this.front = front;
    final pushed = stage.navigator.currentState?.canPop() ?? false;
    Object? top = stage.pages;
    stage.nested.currentState?.popUntil((route) {
      top = (route, stage.pages);
      return true;
    });
    if (this.pushed && !pushed || top != this.top) {
      poppedUntil = probe.frame + 4;
    }
    if (stage.reduced && scene.name == 'a resized split view') {
      poppedUntil = probe.frame + 4;
    }
    this
      ..pushed = pushed
      ..top = top;
    // A list that the app scrolls on under a page that covers it is where it
    // would be two frames after it is back, as every muted animation is.
    final unseen = _scrollsUnseen;
    if (scrolledUnseen && !unseen) uncut = probe.frame + 4;
    scrolledUnseen = unseen;
    if (probe.frame < uncut) cut = true;
    if (stage.reduced) reducedUntil = probe.frame + 60;
    final error = tester.takeException();
    if (error != null) {
      log.add((probe.frame, 'ERROR $error'.split('\n').take(6).join(' ')));
      found.add('$error at\n${_told(probe.frame)}');
    }
    probe.sample(step: step, cut: cut, driven: driven);
    cut = false;
    if (_trace case [final from, final to]
        when probe.frame >= from && probe.frame <= to) {
      debugPrint('---- ${probe.frame}\n${probe.drawn.join('\n')}');
    }
  }

  bool get _scrollsUnseen {
    if (!stage.scroll.hasClients) return false;
    final ScrollPosition(:isScrollingNotifier, :context) =
        stage.scroll.positions.first;
    return isScrollingNotifier.value &&
        !TickerMode.valuesOf(context.storageContext).enabled;
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await frame();
    }
  }

  String _told(int frame) => [
    for (final (at, what) in log)
      if (at <= frame && at > frame - 90) '    after $at: $what',
  ].join('\n');

  void collect() {
    for (final jump in probe.takeJumps()) {
      found.add('$jump\n${_told(jump.frame)}');
    }
  }

  Future<void> act() async {
    final pick = random.nextInt(22 + scene.deeds.length);
    if (pick >= 22) return _do(scene.deeds[pick - 22]);
    final (name, action) = switch (pick) {
      < 12 => () {
        final MapEntry(:key, :value) = scene.actions.entries.elementAt(
          random.nextInt(scene.actions.length),
        );
        return (key, () => value(stage));
      }(),
      12 || 13 || 14 || 15 => ('finger', null),
      16 => (
        'dark',
        () {
          dark = !dark;
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
        },
      ),
      17 => ('keyboard', null),
      18 => (
        'reduced',
        () => stage.change(() => stage.reduced = !stage.reduced),
      ),
      19 => ('100 ms', null),
      20 => ('muted', null),
      _ => ('window', null),
    };
    log.add((probe.frame, stage.reduced ? '$name (reduced)' : name));
    switch (name) {
      case 'finger':
        await _finger();
      case 'keyboard':
        await _moveKeyboard(raised > 0 ? 0 : 300);
      case '100 ms':
        await frame(const Duration(milliseconds: 100));
      case 'muted':
        // A menu over what the app stills is gone at once, and what was on its
        // way there stands where it heads, within two frames.
        uncut = probe.frame + 3;
        stage.change(() => stage.muted = true);
        await frames(1 + random.nextInt(6));
        // What was muted shows as it was left for up to two frames, then where
        // it would be (`VisibleTickerMode`).
        stage.change(() => stage.muted = false);
        for (var i = 0; i < 3; i++) {
          cut = true;
          await frame();
        }
      case 'window':
        // What is placed over the window, as glass by its box and a menu by
        // its rows, follows in the frame after the one that lays it out.
        uncut = probe.frame + 3;
        switch (random.nextInt(3)) {
          case 0:
            size = size.flipped;
            GlassTestWindow(
              'w',
              size: size,
              padding: size.width > size.height
                  ? const EdgeInsets.only(left: 62, right: 62, bottom: 21)
                  : const EdgeInsets.only(top: 62, bottom: 34),
              devicePixelRatio: 3,
            ).apply(tester);
            _dropKeyboard();
          case 1:
            text = text == 1 ? 1.35 : 1;
            tester.platformDispatcher.textScaleFactorTestValue = text;
          case _:
            stage.change(() => stage.rtl = !stage.rtl);
        }
        await frame();
      case _:
        if (name == 'dark' || name.startsWith('!')) cut = true;
        if (name.startsWith('!')) {
          uncut = probe.frame + 4;
        }
        action!();
        islands.turned(probe.frame + 1);
    }
  }

  // The keyboard leaves with the window it stood in.
  void _dropKeyboard() {
    raised = 0;
    keyboard
      ..move([const GlassKeyboardReading(height: 0)])
      ..announce(GlassKeyboard.hidden);
    tester.setGlassKeyboardInset(0);
  }

  // As iOS moves it: announced first, then in each frame.
  Future<void> _moveKeyboard(double to) async {
    final heights = [
      for (var i = 1; i <= 16; i++)
        raised + (to - raised) * Curves.easeInOut.transform(i / 16),
    ];
    keyboard
      ..move([
        for (final height in heights)
          GlassKeyboardReading(height: height, moving: true),
        GlassKeyboardReading(height: to),
      ])
      ..announce(
        GlassKeyboard(
          phase: to > 0
              ? GlassKeyboardPhase.showing
              : GlassKeyboardPhase.hiding,
          restHeight: to,
          duration: glassKeyboardDuration,
        ),
      );
    for (final height in heights) {
      tester.setGlassKeyboardInset(height);
      await frame();
    }
    raised = to;
    keyboard.announce(
      to > 0
          ? GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: to)
          : GlassKeyboard.hidden,
    );
  }

  Future<void> _do(Deed deed) async {
    log.add((probe.frame, deed.name));
    switch (deed) {
      case Deed.hold:
        final fields = find.byType(EditableText).evaluate().toList();
        if (fields.isEmpty) return;
        final field = tester.getRect(
          find.byWidget(fields[random.nextInt(fields.length)].widget),
        );
        await _drag(
          field.topLeft +
              Offset(random.nextDouble() * field.width, field.height / 2),
          Offset(random.nextDouble() * 8 - 4, random.nextDouble() * 2 - 1),
          held: 40,
          moves: 10 + random.nextInt(20),
        );
      case Deed.swipe:
        await _drag(
          _anywhere(),
          random.nextInt(3) == 0
              ? Offset(0, random.nextDouble() * 24 - 12)
              : Offset(random.nextDouble() * 40 - 20, 0),
          moves: 6 + random.nextInt(16),
        );
      case Deed.resize:
        uncut = probe.frame + 3;
        size = scene.sizes[random.nextInt(scene.sizes.length)];
        log.add((probe.frame, '$size'));
        GlassTestWindow(
          'w',
          size: size,
          padding: const EdgeInsets.only(top: 24, bottom: 20),
          devicePixelRatio: 2,
        ).apply(tester);
        _dropKeyboard();
        await frame();
    }
  }

  Offset _anywhere() {
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    return Offset(
      window.width * (0.05 + 0.9 * random.nextDouble()),
      window.height * (0.05 + 0.9 * random.nextDouble()),
    );
  }

  Future<void> _drag(
    Offset from,
    Offset by, {
    required int moves,
    int held = 0,
  }) async {
    log.add((probe.frame, 'at $from by $by'));
    final gesture = await tester.startGesture(from);
    await frames(held);
    for (var i = 0; i < moves; i++) {
      final step = by * math.min(1, i / 4);
      await gesture.moveBy(step, timeStamp: now());
      await frame(glassPumpStep, step.distance);
    }
    await gesture.up(timeStamp: now());
  }

  Future<void> _finger() async {
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    final from = Offset(
      window.width * (0.05 + 0.9 * random.nextDouble()),
      window.height * (0.05 + 0.93 * random.nextDouble()),
    );
    final gesture = await tester.startGesture(from);
    final by = switch (random.nextInt(4)) {
      0 || 1 => Offset.zero,
      2 => Offset(random.nextDouble() * 24 - 12, 0),
      _ => Offset(0, random.nextDouble() * 24 - 12),
    };
    log.add((probe.frame, 'at $from by $by'));
    final count = 2 + random.nextInt(by == Offset.zero ? 5 : 16);
    for (var i = 0; i < count; i++) {
      final step = by * math.min(1, i / 4);
      await gesture.moveBy(step, timeStamp: now());
      await frame(glassPumpStep, step.distance);
    }
    await gesture.up(timeStamp: now());
  }

  // Closes what the walk opened, and brings the app's scroll views to their
  // start, as those of an app built there are.
  Future<void> _close() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (stage.menu.isOpen) stage.menu.close();
    stage.search.closeView();
    stage.barSearch.closeView();
    // A page the app pushed may lie between those of its list, which no list
    // builds there.
    final pages = stage.pages;
    stage.change(() => stage.pages = const []);
    await tester.settleMotion();
    for (final key in [stage.navigator, stage.nested]) {
      key.currentState?.popUntil((route) => route.isFirst);
    }
    stage.change(() => stage.pages = pages);
    await tester.settleMotion();
    // A page that goes gives the focus back.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.settleMotion();
    for (final text in [stage.field, stage.notes]) {
      text.selection = const TextSelection.collapsed(offset: -1);
    }
    // A list lays rows out again on the way, and corrects its offset by what
    // they have grown since: it is at its start the second time.
    for (var i = 0; i < 2; i++) {
      for (final state in tester.stateList<ScrollableState>(
        find.byType(Scrollable, skipOffstage: false),
      )) {
        if (state.widget.controller is! FixedExtentScrollController) {
          state.position.jumpTo(state.position.minScrollExtent);
        }
      }
      await tester.settleMotion();
    }
  }

  // At rest, once what the walk opened is closed, the screen is one built there
  // at once.
  Future<void> _compare() async {
    stage
      ..change(() {
        stage
          ..muted = false
          ..reduced = false
          ..renewed += 1;
      })
      ..toast?.dismiss();
    _dropKeyboard();
    await _close();
    await tester.pump(const Duration(seconds: 10));
    await tester.settleMotion();
    final walked = await ScreenAtRest.of(tester);
    // Tab opens a search it comes to.
    await _close();
    await tester.pumpWidget(const SizedBox());
    await tester.settleMotion();
    await tester.pumpWidget(continuityApp(stage, scene, keyboard: keyboard));
    await tester.settleMotion();
    final built = await ScreenAtRest.of(tester);
    final error = tester.takeException();
    found.addAll([
      if (error != null) 'at rest: $error',
      for (final how in walked.differencesFrom(built)) 'at rest: $how',
    ]);
  }

  Future<void> run() async {
    final semantics = tester.ensureSemantics();
    await start();
    for (var step = 0; step < _steps; step++) {
      await act();
      await frames(1 + random.nextInt(24));
      if (random.nextInt(6) == 0) {
        log.add((probe.frame, 'rest'));
        await frames(60);
      }
    }
    await frames(90);
    collect();
    await _compare();
    await tester.pumpWidget(const SizedBox());
    await tester.settleMotion();
    await tester.pump(const Duration(seconds: 10));
    semantics.dispose();
  }
}

void main() {
  for (final scene in continuityScenes) {
    if (_only.isNotEmpty && scene.name != _only) continue;
    for (final seed
        in _list.isNotEmpty
            ? [for (final seed in _list.split(',')) int.parse(seed)]
            : _seeds > 0
            ? [for (var i = 0; i < _seeds; i++) _from + i]
            : _walked[scene.name] ?? const <int>[]) {
      testWidgets('nothing jumps in ${scene.name} ($seed)', (tester) async {
        final walk = _Walk(tester, scene, seed);
        await walk.run();
        if (_out.isNotEmpty) {
          File(_out).writeAsStringSync(
            '==== ${scene.name} $seed\n${walk.found.join('\n')}\n',
            mode: FileMode.append,
          );
        }
        if (walk.found.isNotEmpty) {
          fail('${walk.found.length} jumps:\n${walk.found.join('\n')}');
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  }
}
