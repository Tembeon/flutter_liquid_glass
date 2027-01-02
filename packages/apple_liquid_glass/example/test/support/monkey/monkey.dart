import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gallery_subject.dart';
import 'letters.dart';
import 'planner.dart';
import 'subject.dart';
import 'view_shot.dart';

/// One step of a run: what it does is [kind], how is drawn from [seed]
/// alone, so a run with steps left out does the rest as it did.
class const MonkeyStep(final String kind, final int seed) {
  factory MonkeyStep.parse(String text) {
    final [kind, seed] = text.split(':');
    return MonkeyStep(kind, int.parse(seed));
  }

  @override
  String toString() => '$kind:$seed';
}

/// A run: an app, a window and the steps taken on them.
class const MonkeyRun(
  final int app,
  final TargetPlatform platform,
  final int window,
  final List<MonkeyStep> steps, {

  /// Whether the device draws every third frame alone, as a busy one does.
  final bool slow = false,
}) {
  /// The run of [seed], of [length] steps.
  factory MonkeyRun.of(int seed, {required int length}) {
    final random = math.Random(seed);
    // Two runs of three on the composed apps, whose end is compared with an
    // app brought there directly.
    final app = switch (seed % 3) {
      0 => 0,
      1 => 1,
      _ => 2 + (seed ~/ 3) % GallerySubject.pages.length,
    };
    final platform = switch (random.nextInt(6)) {
      0 => TargetPlatform.android,
      1 => TargetPlatform.macOS,
      _ => TargetPlatform.iOS,
    };
    return MonkeyRun(app, platform, random.nextInt(_windows.length), [
      for (var i = 0; i < length; i++)
        MonkeyStep(_pick(random), random.nextInt(1 << 30)),
    ], slow: seed % 4 > 0);
  }

  /// The run [toString] wrote.
  factory MonkeyRun.parse(String text) {
    final [app, platform, window, ...steps] = text.trim().split(
      RegExp(r'\s+'),
    );
    return MonkeyRun(
      int.parse(app),
      TargetPlatform.values.byName(platform),
      int.parse(window.replaceAll('s', '')),
      [for (final step in steps) MonkeyStep.parse(step)],
      slow: window.endsWith('s'),
    );
  }

  MonkeyRun withSteps(List<MonkeyStep> steps) =>
      MonkeyRun(app, platform, window, steps, slow: slow);

  MonkeySubject subject() => switch (app) {
    0 => Letters(),
    1 => Planner(),
    _ => GallerySubject(app - 2),
  };

  @override
  String toString() =>
      [app, platform.name, '$window${slow ? 's' : ''}', ...steps].join(' ');

  static const _weights = <String, int>{
    'tap': 26,
    'press': 6,
    'drag': 16,
    'edge': 4,
    'two': 3,
    'trackpad': 3,
    'mouse': 4,
    'wheel': 2,
    'key': 6,
    'text': 2,
    'back': 3,
    'predictive': 3,
    'reader': 8,
    'code': 14,
    'trait': 5,
    'window': 5,
    'keyboard': 3,
    'life': 2,
    'time': 8,
    'rest': 2,
    'gone': 2,
    'ime': 4,
    'pen': 2,
    'pinch': 2,
    'hold': 3,
    'route': 3,
    'reload': 2,
  };

  static String _pick(math.Random random) {
    var at = random.nextInt(_weights.values.reduce((a, b) => a + b));
    for (final MapEntry(:key, :value) in _weights.entries) {
      if ((at -= value) < 0) return key;
    }
    throw StateError('weights');
  }
}

/// What a run broke: the [invariant] and where, the same for every run that
/// breaks it alike, and all there is to tell of it.
class const MonkeyFailure(
  final String invariant,
  final String detail,
  final List<String> log,
) {
  /// [invariant] without the numbers a run gives it.
  String get signature => invariant
      .replaceAll(RegExp(r'#[0-9a-f]{5}\b'), '#')
      .replaceAll(RegExp(r'-?\d+(\.\d+)?'), 'N');

  @override
  String toString() => '$invariant\n$detail\nsteps:\n  ${log.join('\n  ')}';
}

/// A window a run opens in: its size, its safe area, its pixels a point.
typedef _Window = (Size, EdgeInsets, double);

const _windows = <_Window>[
  (Size(402, 874), EdgeInsets.only(top: 62, bottom: 34), 3),
  (Size(402, 874), EdgeInsets.only(top: 62, bottom: 34), 3),
  (Size(320, 568), EdgeInsets.only(top: 20), 2),
  (Size(874, 402), EdgeInsets.only(left: 62, right: 62, bottom: 21), 3),
  (Size(1032, 1376), EdgeInsets.only(top: 24, bottom: 20), 2),
  (Size(1376, 1032), EdgeInsets.only(top: 24, bottom: 20), 2),
  (Size(951, 669), EdgeInsets.only(top: 82, bottom: 34), 3),
  (Size(1200, 800), EdgeInsets.zero, 1),
];

/// Runs [run] and returns what it broke, or null.
Future<MonkeyFailure?> runMonkey(WidgetTester tester, MonkeyRun run) =>
    _Monkey(tester, run).play();

/// The shortest run found within [attempts] tries that breaks what [failure]
/// did, by leaving out ever smaller stretches of steps.
Future<(MonkeyRun, MonkeyFailure)> shrinkMonkey(
  WidgetTester tester,
  MonkeyRun run,
  MonkeyFailure failure, {
  int attempts = 160,
}) async {
  var steps = run.steps;
  var found = failure;
  var tries = 0;
  Future<bool> fails(List<MonkeyStep> candidate) async {
    tries++;
    final got = await runMonkey(tester, run.withSteps(candidate));
    if (got == null || got.signature != failure.signature) return false;
    found = got;
    return true;
  }

  // What came after the step that broke it did not.
  final last = failure.log.length;
  if (last < steps.length && await fails(steps.sublist(0, last))) {
    steps = steps.sublist(0, last);
  }
  var stretch = math.max(1, steps.length ~/ 2);
  while (tries < attempts) {
    var shorter = false;
    for (var at = 0; at < steps.length && tries < attempts;) {
      final candidate = [
        ...steps.take(at),
        ...steps.skip(at + stretch),
      ];
      if (candidate.length < steps.length && await fails(candidate)) {
        steps = candidate;
        shorter = true;
      } else {
        at += stretch;
      }
    }
    if (stretch == 1 && !shorter) break;
    if (!shorter) stretch = math.max(1, stretch ~/ 2);
  }
  return (run.withSteps(steps), found);
}

// Asserts of Flutter's own, by words of the error and of its stack: with
// plain Flutter widgets the same steps break them.
const _flutters = <(String, String)>[
  // A second finger pulls a glow that recedes (Android).
  ("'_displacementTickerLastElapsed == null'", '_GlowController.pull'),
  // A glow pulled on a page another covers, whose tickers are muted.
  ('A ticker was started twice', '_GlowController'),
  // The system goes back in the frame a route is pushed in.
  ("'scope != null'", 'ModalRoute.willPop'),
];

final class _Broken(final String invariant, final String detail)
    implements Exception;

/// A pointer event or another act due at a time of the run.
typedef _Due = (Duration, void Function());

final class _Monkey(final WidgetTester tester, final MonkeyRun run) {
  late final _binding = tester.binding;
  late final _dispatcher = tester.platformDispatcher;
  final _log = <String>[];
  final _errors = <FlutterErrorDetails>[];
  final _due = <_Due>[];
  final _direction = ValueNotifier(TextDirection.ltr);
  late MonkeySubject _subject;

  late Size _size;
  late EdgeInsets _padding;
  late double _ratio;
  double _keyboard = 0;
  bool _folded = false;
  double _text = 1;
  bool _paused = false;
  int _pointers = 0;
  Duration _now = Duration.zero;
  var _hertz = 60;
  static var _pointer = 1000;

  Future<MonkeyFailure?> play() async {
    final reports = FlutterError.onError;
    FlutterError.onError = _errors.add;
    debugDefaultTargetPlatformOverride = run.platform;
    MotionClock.debugReset();
    MotionClock.debugEngineNow = _clock;
    MotionClock.debugPointerClockOffset = () => Duration.zero;
    MonkeyFailure? failure;
    final done = Completer<void>();
    // An error of a future nobody awaits belongs to the run, not the test.
    // ignore: unawaited_futures, it ends with [done]
    runZonedGuarded(
      () async {
        try {
          await _play();
        } on _Broken catch (broken) {
          failure = MonkeyFailure(broken.invariant, broken.detail, _log);
        } on Object catch (error, stack) {
          failure = MonkeyFailure(
            'the run threw ${_firstLine(error)}${_site('$stack')}',
            '$error\n$stack',
            _log,
          );
        }
        done.complete();
      },
      (error, stack) => _errors.add(
        FlutterErrorDetails(exception: error, stack: stack, library: 'a zone'),
      ),
    );
    await done.future;
    // The next run starts with nothing of this one, whatever it broke.
    _due.clear();
    _mouseLeaves();
    if (_paused) _resume();
    final left = failure == null;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    if (left) {
      try {
        _checkErrors();
        _checkLeft();
      } on _Broken catch (broken) {
        failure = MonkeyFailure(broken.invariant, broken.detail, _log);
      }
    }
    _subject.dispose();
    _direction.dispose();
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
    MotionClock.debugEngineNow = null;
    MotionClock.debugPointerClockOffset = null;
    FlutterError.onError = reports;
    debugDefaultTargetPlatformOverride = null;
    return failure;
  }

  Duration _clock() =>
      Duration(microseconds: _binding.clock.now().microsecondsSinceEpoch);

  Future<void> _play() async {
    _subject = run.subject();
    final (size, padding, ratio) = _windows[run.window];
    _size = size;
    _padding = padding;
    _ratio = ratio;
    _applyWindow();
    await _show(_subject);
    if (_subject case final GallerySubject gallery) {
      gallery.open();
      await _advance(const Duration(milliseconds: 900));
    }
    _check();
    for (final step in run.steps) {
      _log.add('$step');
      final random = math.Random(step.seed);
      try {
        _log.last = '$step  ${await _take(step.kind, random)}';
      } on _Broken {
        rethrow;
      } on Object catch (error, stack) {
        _errors.add(FlutterErrorDetails(exception: error, stack: stack));
      }
      await _advance(_pause(random), random: random);
      _check();
    }
    _log.add('the end');
    await _end();
  }

  Future<void> _show(MonkeySubject subject) async {
    await tester.pumpWidget(
      ValueListenableBuilder(
        key: UniqueKey(),
        valueListenable: _direction,
        builder: (context, direction, _) => subject.build(direction),
      ),
    );
    await _advance(const Duration(milliseconds: 500));
  }

  // How long the next step waits: not at all, less than the gesture takes,
  // or until its motion rested.
  Duration _pause(math.Random random) => switch (random.nextInt(5)) {
    0 => Duration.zero,
    1 || 2 => Duration(milliseconds: random.nextInt(120)),
    _ => _logTime(random),
  };

  // From 1 ms to 3 s, the short ones as likely as the long.
  Duration _logTime(math.Random random) => Duration(
    microseconds: (1000 * math.pow(3000, random.nextDouble())).round(),
  );

  /// Lets [time] pass: a frame drawn where one is asked for at each tick of
  /// the display, some dropped, each pointer's events at their times.
  Future<void> _advance(Duration time, {math.Random? random}) async {
    if (random != null && random.nextInt(4) == 0) {
      _hertz = _hertz == 60 ? 120 : 60;
      tester.view.display.refreshRate = _hertz.toDouble();
    }
    final drops = random != null && random.nextInt(5) == 0;
    final frame =
        Duration(microseconds: (1000000 / _hertz).ceil()) * (run.slow ? 3 : 1);
    final end = _now + time;
    while (_now < end) {
      var step = drops && random.nextInt(6) == 0
          ? frame * (2 + random.nextInt(9))
          : frame;
      if (_now + step > end) step = end - _now;
      // Nothing is due and nothing moves: the rest passes at once, timers
      // as they come.
      if (_due.isEmpty && !_binding.hasScheduledFrame && step == frame) {
        await _binding.delayed(step);
        _now += step;
        continue;
      }
      _now += step;
      await _binding.delayed(step);
      _deliver();
      if (_binding.hasScheduledFrame) await tester.pump();
    }
  }

  void _deliver() {
    _due.sort((a, b) => a.$1.compareTo(b.$1));
    while (_due.isNotEmpty && _due.first.$1 <= _now) {
      _due.removeAt(0).$2();
    }
  }

  void _at(Duration after, void Function() act) =>
      _due.add((_now + after, act));

  void _check() {
    _checkErrors();
  }

  void _checkErrors() {
    final taken = tester.takeException();
    _errors.removeWhere(
      (details) => _flutters.any(
        (known) =>
            '${details.exception}'.contains(known.$1) &&
            '${details.exception}${details.stack}'.contains(known.$2),
      ),
    );
    if (_errors.isEmpty && taken == null) return;
    final details = _errors.isEmpty
        ? FlutterErrorDetails(exception: taken as Object)
        : _errors.first;
    _errors.clear();
    throw _Broken(
      '${_firstLine(details.exception)}${_site('${details.stack}')}',
      TextTreeRenderer(
        maxDescendentsTruncatableNode: 5,
      ).render(details.toDiagnosticsNode()).trimRight(),
    );
  }

  static String _firstLine(Object error) {
    final lines = '$error'
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);
    return lines.isEmpty ? '${error.runtimeType}' : lines.first;
  }

  // The first line of [stack] in the package, or in the example.
  static String _site(String stack) {
    for (final line in stack.split('\n')) {
      if (RegExp(
            'package:(apple_liquid_glass|liquid_glass_renderer)[a-z_]*/[^ ]*',
          ).firstMatch(line)
          case final match?) {
        return ' at ${match[0]}';
      }
    }
    return '';
  }

  // What a run leaves once its app is gone.
  void _checkLeft() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.transientCallbackCount > 0 || _binding.hasScheduledFrame) {
      throw _Broken('frames are asked for with the app gone', '');
    }
    for (final (index, held) in _subject.held.indexed) {
      // Reads what a test of a listener left behind has to.
      // ignore: invalid_use_of_protected_member
      if (held.hasListeners) {
        throw _Broken(
          '${held.runtimeType} $index of ${_subject.name} is still listened to',
          '$held',
        );
      }
    }
  }

  // -- The end --------------------------------------------------------------

  Future<void> _end() async {
    await _rest('with everything as the run left it');
    _checkFocus();
    _pop();
    await _rest('with every route popped');
    await _dismiss();
    _subject.settle();
    await _rest('with the search closed');
    _pop();
    await _rest('with every route popped again');
    // A toast's stay, a scroll indicator's.
    await _advance(const Duration(seconds: 7));
    // Again where the rows above were laid out anew and moved the scroll.
    for (var i = 0; i < 3; i++) {
      await _toTop();
      await _rest('scrolled to the top');
    }
    _forgetFocus();
    await _rest('with nothing focused');
    final reached = ViewShot.take(tester);
    final keysGo = _keysGo();
    final direct = _subject.direct();
    final answers = await _answers();
    await tester.pumpWidget(const SizedBox());
    await _advance(const Duration(seconds: 1));
    _checkErrors();
    await _show(direct);
    await _advance(const Duration(seconds: 2));
    _forgetFocus();
    await _rest('brought there directly');
    final fresh = ViewShot.take(tester);
    final alike = listEquals(_keysGo(), keysGo);
    final due = fresh.differenceFrom(reached) == null
        ? await _answers()
        : const <(String, ViewShot)>[];
    await tester.pumpWidget(const SizedBox());
    await _advance(const Duration(seconds: 1));
    direct.dispose();
    if (fresh.differenceFrom(reached) case (final what, final detail)?) {
      throw _Broken('$what than in an app brought there directly', detail);
    }
    // Which of two columns has the keys is what the user did last, and a key
    // goes there: the tap before it is all that has to be answered alike.
    for (final (i, (_, shot)) in due.take(alike ? due.length : 1).indexed) {
      if (shot.differenceFrom(answers[i].$2) case (final what, final detail)?) {
        throw _Broken(
          'after a ${i.isOdd ? 'key' : 'tap'} $what than in an app brought '
              'there directly',
          '${due.take(i + 1).map((answer) => answer.$1).join('\n')}\n'
              '$detail',
        );
      }
    }
  }

  // Nothing is focused and no scope remembers what was, from where Tab would
  // go on. Which page the keys go to stays: each scope goes on to the scope it
  // did, the deepest told first, as each tells the scopes over it too.
  void _forgetFocus() {
    final manager = FocusManager.instance;
    final scopes = [
      manager.rootScope,
      ...manager.rootScope.descendants.whereType<FocusScopeNode>(),
    ];
    final pages = [
      for (final scope in scopes)
        if (scope.focusedChild case final FocusScopeNode page) (scope, page),
    ]..sort((a, b) => b.$1.ancestors.length - a.$1.ancestors.length);
    for (final scope in scopes) {
      final last = scope.focusedChild;
      if (last == null || last is FocusScopeNode) continue;
      last.requestFocus();
      manager.applyFocusChangesIfNeeded();
      last.unfocus();
      manager.applyFocusChangesIfNeeded();
    }
    manager.primaryFocus?.unfocus();
    manager.applyFocusChangesIfNeeded();
    for (final (scope, page) in pages) {
      scope.setFirstFocus(page);
    }
  }

  // Where the scopes stand that the keys go to, the innermost first.
  List<Rect> _keysGo() => [
    for (
      FocusNode? node = FocusManager.instance.primaryFocus;
      node != null;
      node = node.enclosingScope
    )
      if (node.context?.findRenderObject() case RenderBox(hasSize: true))
        node.rect,
  ];

  // What the app at rest does of a few taps and keys, one after another. An app
  // that looks as one brought there directly, and answers otherwise, kept
  // something of the run: a finger it still waits for, a focus, a flag.
  //
  // The gallery's pages move by themselves, so only the composed apps answer.
  Future<List<(String, ViewShot)>> _answers() async {
    if (_subject is GallerySubject) return const [];
    final random = math.Random(run.steps.length);
    final answers = <(String, ViewShot)>[];
    for (var i = 0; i < 6; i++) {
      final pick = random.nextInt(1 << 20);
      final String told;
      if (i.isOdd) {
        const keys = [
          LogicalKeyboardKey.tab,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.escape,
        ];
        final key = keys[pick % keys.length];
        await tester.sendKeyEvent(key);
        told = 'a key: ${key.debugName}';
      } else {
        final nodes = semanticsShown(tester)
            .where((shown) => shown.actions.contains(ui.SemanticsAction.tap))
            .toList();
        if (nodes.isEmpty) break;
        final shown = nodes[pick % nodes.length];
        final at = shown.rect.intersect(Offset.zero & _size).center;
        _finger([at], hold: const Duration(milliseconds: 60));
        told = "a tap on '${shown.name}' at ${_told(at)}";
      }
      await _rest('after $told');
      // A toast's stay.
      await _advance(const Duration(seconds: 7));
      await _rest('after $told');
      answers.add((told, ViewShot.take(tester)));
    }
    return answers;
  }

  // Closes what is no route, a menu, as a screen reader does. A toast stays
  // for as long as one reads, or a mouse rests on it.
  Future<void> _dismiss() async {
    _mouseLeaves();
    // A row left open by a swipe is the user's; here it closes.
    for (final element
        in find
            .byType(GlassSwipeActions, skipOffstage: false)
            .evaluate()
            .toList()) {
      (element.widget as GlassSwipeActions).controller?.close();
    }
    if (_dispatcher.accessibilityFeatures.accessibleNavigation) {
      _wear(reader: false);
      await _rest('with no screen reader');
    }
    for (var i = 0; i < 8; i++) {
      final open = semanticsShown(tester)
          .where(
            (shown) =>
                shown.actions.contains(ui.SemanticsAction.dismiss) &&
                shown.name.startsWith('Dismiss'),
          )
          .lastOrNull;
      if (open == null) return;
      open.node.owner!.performAction(
        open.node.id,
        ui.SemanticsAction.dismiss,
      );
      await _rest('with a menu dismissed');
    }
  }

  void _wear({bool? reduceMotion, bool? bold, bool? contrast, bool? reader}) {
    final was = _dispatcher.accessibilityFeatures;
    _dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      reduceMotion: reduceMotion ?? was.reduceMotion,
      disableAnimations: was.disableAnimations,
      boldText: bold ?? was.boldText,
      highContrast: contrast ?? was.highContrast,
      accessibleNavigation: reader ?? was.accessibleNavigation,
    );
  }

  void _pop() {
    final elements = find
        .byType(Navigator, skipOffstage: false)
        .evaluate()
        .toList();
    if (elements.isEmpty) return;
    ((elements.first as StatefulElement).state as NavigatorState).popUntil(
      (route) => route.isFirst,
    );
  }

  // Scrolls everything up to its start as a finger does: a bar a scroll
  // minimized stays so over a jump of code.
  //
  // The bar follows the finger frame by frame, so one frame passes before it
  // lifts.
  Future<void> _toTop() async {
    final drags = <Drag>[];
    final moved = <ScrollPosition>[];
    for (final element
        in find.byType(Scrollable, skipOffstage: false).evaluate().toList()) {
      final state = (element as StatefulElement).state as ScrollableState;
      final position = state.position;
      if (position is PageMetrics || position is FixedExtentMetrics) continue;
      if (!position.hasContentDimensions || !position.hasPixels) continue;
      if (position.maxScrollExtent <= position.minScrollExtent) continue;
      drags.add(position.drag(DragStartDetails(), () {}));
      moved.add(position);
    }
    // The framework keeps a button hidden from a screen reader where the frame
    // that brings its whole row into view is one a drag starts in or goes past
    // the edge in (flutter/flutter#193778).
    await tester.pump();
    for (final past in const [0, 40]) {
      for (final (i, position) in moved.indexed) {
        final drag = drags[i];
        final down =
            axisDirectionToAxis(position.axisDirection) == Axis.vertical;
        // What one throws leaves the others to theirs.
        try {
          for (var i = 0; i < 4; i++) {
            final by = position.pixels - position.minScrollExtent + past;
            drag.update(
              DragUpdateDetails(
                globalPosition: Offset.zero,
                delta: down ? Offset(0, by) : Offset(by, 0),
                primaryDelta: axisDirectionIsReversed(position.axisDirection)
                    ? -by
                    : by,
              ),
            );
          }
        } on Object catch (error, stack) {
          _errors.add(FlutterErrorDetails(exception: error, stack: stack));
        }
      }
      await tester.pump();
    }
    await _advance(const Duration(milliseconds: 50));
    for (final drag in drags) {
      drag.end(DragEndDetails(primaryVelocity: 0));
    }
  }

  /// Lets every gesture end and every motion rest, and holds the app to
  /// asking for no more frames.
  Future<void> _rest(String when) async {
    if (_paused) _resume();
    var guard = 0;
    while (_due.isNotEmpty && guard++ < 100) {
      await _advance(const Duration(milliseconds: 200));
      _checkErrors();
    }
    const quiet = Duration(milliseconds: 1200);
    var still = Duration.zero;
    var moving = Duration.zero;
    var frames = 0;
    final frame = Duration(microseconds: (1000000 / _hertz).ceil());
    while (still < quiet) {
      await _binding.delayed(frame);
      _now += frame;
      if (_binding.hasScheduledFrame) {
        await tester.pump();
        _checkErrors();
        frames++;
        // A caret blinks twice a second.
        if (!_blinks) still = Duration.zero;
      }
      still += frame;
      moving += frame;
      if (moving > const Duration(seconds: 20)) {
        if (_movesOnPurpose) return;
        throw _Broken(
          'frames are still asked for $when',
          '$frames frames in $moving',
        );
      }
    }
    _checkErrors();
  }

  bool get _blinks {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        focus.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool get _movesOnPurpose =>
      _subject.movesOnPurpose ||
      find.byType(GlassActivityIndicator).evaluate().isNotEmpty;

  void _checkFocus() {
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (focus == null || focus is FocusScopeNode) return;
    if (context == null || !context.mounted) {
      throw _Broken('the focus is on a widget that is gone', '$focus');
    }
    final render = context.findRenderObject();
    if (render == null || !render.attached) {
      throw _Broken('the focus is on nothing laid out', '$focus');
    }
    if (hiddenBy(render) case final hider?) {
      throw _Broken(
        'the focus is on what ${hider.runtimeType} does not paint: '
            '${focus.debugLabel ?? focus.runtimeType}',
        '$focus\n${context.widget}\n$hider',
      );
    }
    if (ModalRoute.of(context) case final route? when !route.isActive) {
      throw _Broken('the focus is on a route that was popped', '$focus $route');
    }
  }

  // -- The steps --------------------------------------------------------------

  Future<String> _take(String kind, math.Random random) async {
    switch (kind) {
      case 'tap':
        final (at, told) = _target(random);
        final taps = random.nextInt(8) == 0 ? 2 : 1;
        for (var i = 0; i < taps; i++) {
          _finger(
            [at],
            hold: Duration(milliseconds: 20 + random.nextInt(120)),
            after: Duration(milliseconds: 160 * i),
          );
        }
        return '${taps == 2 ? 'twice ' : ''}$told';
      case 'press':
        final (at, told) = _target(random);
        final hold = Duration(milliseconds: 350 + random.nextInt(900));
        final to = random.nextBool() ? at : at + _offset(random, 260);
        _finger(
          [at, to],
          hold: hold,
          moving: Duration(milliseconds: 60 + random.nextInt(500)),
          cancels: random.nextInt(12) == 0,
        );
        return '$told for $hold, then to $to';
      case 'drag':
        final (at, told) = _target(random);
        final by = _pull(random);
        final moving = Duration(milliseconds: 30 + random.nextInt(570));
        final back = random.nextInt(4) == 0;
        final cancels = random.nextInt(14) == 0;
        _finger(
          [at, at + by, if (back) at + by * random.nextDouble()],
          moving: moving,
          cancels: cancels,
        );
        return '$told by $by in $moving${back ? ' and back' : ''}'
            '${cancels ? ', cancelled' : ''}';
      case 'edge':
        final left = random.nextBool();
        final y = _size.height * random.nextDouble();
        final from = Offset(left ? 3 : _size.width - 3, y);
        final by = Offset(
          (left ? 1 : -1) * _size.width * random.nextDouble(),
          random.nextDouble() * 40 - 20,
        );
        final moving = Duration(milliseconds: 60 + random.nextInt(600));
        _finger([from, from + by], moving: moving);
        return 'from $from by $by in $moving';
      case 'two':
        final (at, told) = _target(random);
        final by = _pull(random);
        final apart = Offset(30 + random.nextDouble() * 90, 0);
        final pinch = random.nextBool();
        final moving = Duration(milliseconds: 60 + random.nextInt(500));
        _finger([at - apart, at - apart + by], moving: moving);
        _finger(
          [at + apart, at + apart + (pinch ? -by : by)],
          moving: moving,
          after: Duration(milliseconds: random.nextInt(80)),
        );
        return '$told by $by${pinch ? ', pinching' : ''}';
      case 'trackpad':
        final (at, told) = _target(random);
        final by = _pull(random);
        _trackpad(at, by, Duration(milliseconds: 60 + random.nextInt(500)));
        return '$told by $by';
      case 'mouse':
        final (at, told) = _target(random);
        return _mouse(at, random, told);
      case 'wheel':
        final (at, told) = _target(random);
        final by = Offset(0, (random.nextInt(9) - 4) * 60);
        _send(
          PointerScrollEvent(
            timeStamp: _clock(),
            position: at,
            scrollDelta: by,
          ),
        );
        return '$told by $by';
      case 'key':
        return await _key(random);
      case 'text':
        final text = const [
          'fern',
          'a',
          '',
          'Letter 3',
          'ivy \u{1F33F}',
        ][random.nextInt(5)];
        if (!tester.testTextInput.hasAnyClients) return 'nothing to type in';
        tester.testTextInput.enterText(text);
        return "'$text'";
      case 'back':
        _binding.handlePopRoute().ignore();
        return 'the system asks to go back';
      case 'predictive':
        return _predictive(random);
      case 'reader':
        return _reader(random);
      case 'code':
        final code = _subject.code;
        final (name, act) = code[random.nextInt(code.length)];
        act();
        return name;
      case 'trait':
        return _trait(random);
      case 'window':
        return _window(random);
      case 'keyboard':
        return _keyboardMoves(random);
      case 'life':
        return _life(random);
      case 'time':
        final time = _logTime(random);
        await _advance(time, random: random);
        return '$time at $_hertz Hz';
      case 'gone':
        // The app's own code takes the whole of it away and shows it again,
        // as a sign-out does, in the middle of what it was at.
        //
        // Not while it sleeps: with no frame between the two, WidgetsApp hands
        // the navigator of its key on, whose first page keeps showing the
        // home of the app that is gone.
        if (_paused) return 'the app sleeps and stays';
        await tester.pumpWidget(const SizedBox());
        final away = _pause(random);
        await _advance(away);
        await _show(_subject);
        return 'the app is gone for $away';
      case 'ime':
        return _composes(random);
      case 'pen':
        final (at, told) = _target(random);
        final by = random.nextBool() ? Offset.zero : _pull(random);
        final moving = Duration(milliseconds: 60 + random.nextInt(400));
        _finger(
          [at, at + by],
          moving: moving,
          kind: random.nextInt(4) == 0
              ? PointerDeviceKind.invertedStylus
              : PointerDeviceKind.stylus,
        );
        return '$told by $by';
      case 'pinch':
        final (at, told) = _target(random);
        final scale = 0.3 * math.pow(10.0, random.nextDouble()).toDouble();
        final turn = random.nextInt(3) == 0 ? random.nextDouble() - 0.5 : 0.0;
        _trackpad(
          at,
          _offset(random, 40),
          Duration(milliseconds: 60 + random.nextInt(500)),
          scale: scale,
          rotation: turn,
        );
        return '$told to ${scale.toStringAsFixed(2)}';
      case 'hold':
        // A finger that rests while the app goes on under it.
        final (at, told) = _target(random);
        final hold = Duration(milliseconds: 1500 + random.nextInt(4000));
        final by = random.nextInt(3) == 0 ? _pull(random) : Offset.zero;
        _finger(
          [at, if (by != Offset.zero) at + by],
          hold: hold,
          moving: const Duration(milliseconds: 200),
        );
        return '$told for $hold, then by $by';
      case 'route':
        return _changesRoutes(random);
      case 'reload':
        _binding.buildOwner!.reassemble(_binding.rootElement!);
        for (final view in _binding.renderViews) {
          view.reassemble();
        }
        // No pointer is heard before the frame of a reload.
        await tester.pump();
        return 'a hot reload';
      case 'rest':
        await _rest('after step ${_log.length}');
        _checkFocus();
        return 'until all is still';
    }
    throw ArgumentError(kind);
  }

  Offset _offset(math.Random random, double most) => Offset(
    (random.nextDouble() * 2 - 1) * most,
    (random.nextDouble() * 2 - 1) * most,
  );

  // A drag along one axis, mostly, from a few points to the window's side.
  Offset _pull(math.Random random) {
    final far = 12.0 * math.pow(50, random.nextDouble());
    final off = random.nextDouble() * 12 - 6;
    return switch (random.nextInt(9)) {
      0 || 1 => Offset(far, off),
      2 || 3 => Offset(-far, off),
      4 || 5 => Offset(off, far),
      6 || 7 => Offset(off, -far),
      _ => _offset(random, 300),
    };
  }

  /// Where a step points: on something that takes actions four times of
  /// five, else anywhere.
  (Offset, String) _target(math.Random random) {
    final pick = random.nextInt(1 << 20);
    final x = random.nextDouble();
    final y = random.nextDouble();
    if (random.nextInt(5) > 0) {
      final nodes = semanticsShown(
        tester,
      ).where((shown) => shown.actions.isNotEmpty).toList();
      if (nodes.isNotEmpty) {
        final shown = nodes[pick % nodes.length];
        final rect = shown.rect.intersect(Offset.zero & _size);
        final at =
            rect.topLeft +
            Offset(
              rect.width * (0.2 + x * 0.6),
              rect.height * (0.2 + y * 0.6),
            );
        return (at, "on '${shown.name}' at ${_told(at)}");
      }
    }
    final at = Offset(_size.width * x, _size.height * y);
    return (at, 'at ${_told(at)}');
  }

  static String _told(Offset at) =>
      '${at.dx.toStringAsFixed(1)},${at.dy.toStringAsFixed(1)}';

  void _send(PointerEvent event) => _binding.handlePointerEvent(event);

  /// A finger that comes down at the first of [path] after [after], holds
  /// there for [hold], moves through the rest over [moving], an event every
  /// 8 ms, and lifts, or is taken away where it [cancels].
  void _finger(
    List<Offset> path, {
    Duration hold = Duration.zero,
    Duration moving = Duration.zero,
    Duration after = Duration.zero,
    bool cancels = false,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) {
    if (_pointers >= 4) return;
    _pointers++;
    final test = TestPointer(_pointer++, kind);
    _at(after, () => _send(test.down(path.first, timeStamp: _clock())));
    final start = after + hold;
    const every = Duration(milliseconds: 8);
    final legs = path.length - 1;
    if (legs > 0) {
      final count = math.max(
        1,
        moving.inMicroseconds ~/ every.inMicroseconds,
      );
      for (var i = 1; i <= count; i++) {
        final share = i / count * legs;
        final leg = math.min(share.floor(), legs - 1);
        final at = Offset.lerp(path[leg], path[leg + 1], share - leg)!;
        _at(
          start + every * i,
          () => _send(test.move(at, timeStamp: _clock())),
        );
      }
    }
    _at(start + moving + const Duration(milliseconds: 1), () {
      _pointers--;
      _send(
        cancels
            ? test.cancel(timeStamp: _clock())
            : test.up(timeStamp: _clock()),
      );
      // A pen hovers where it was until it is taken away.
      if (kind != PointerDeviceKind.touch) {
        _send(test.removePointer(timeStamp: _clock()));
      }
    });
  }

  void _trackpad(
    Offset at,
    Offset by,
    Duration moving, {
    double scale = 1,
    double rotation = 0,
  }) {
    if (_pointers >= 4) return;
    _pointers++;
    final test = TestPointer(_pointer++, PointerDeviceKind.trackpad);
    _at(Duration.zero, () => _send(test.panZoomStart(at, timeStamp: _clock())));
    final count = math.max(1, moving.inMilliseconds ~/ 8);
    for (var i = 1; i <= count; i++) {
      _at(
        Duration(milliseconds: 8 * i),
        () => _send(
          test.panZoomUpdate(
            at,
            pan: by * (i / count),
            scale: 1 + (scale - 1) * i / count,
            rotation: rotation * i / count,
            timeStamp: _clock(),
          ),
        ),
      );
    }
    _at(moving + const Duration(milliseconds: 9), () {
      _pointers--;
      _send(test.panZoomEnd(timeStamp: _clock()));
    });
  }

  TestPointer? _mousePointer;

  // The one mouse there is, over [at].
  TestPointer _mouseAt(Offset at) {
    if (_mousePointer case final mouse?) {
      _send(mouse.hover(at, timeStamp: _clock()));
      return mouse;
    }
    final mouse = TestPointer(_pointer++, PointerDeviceKind.mouse);
    _mousePointer = mouse;
    _send(mouse.addPointer(location: at, timeStamp: _clock()));
    _send(mouse.hover(at, timeStamp: _clock()));
    return mouse;
  }

  void _mouseLeaves() {
    if (_mousePointer case final mouse?) {
      if (mouse.isDown) _send(mouse.up(timeStamp: _clock()));
      _send(mouse.removePointer(timeStamp: _clock()));
    }
    _mousePointer = null;
  }

  String _mouse(Offset at, math.Random random, String told) {
    if (_mousePointer?.isDown ?? false) return 'its button is down';
    switch (random.nextInt(5)) {
      case 0:
        final mouse = _mouseAt(at);
        _send(mouse.down(at, buttons: kSecondaryButton, timeStamp: _clock()));
        _at(const Duration(milliseconds: 60), () {
          if (mouse.isDown) _send(mouse.up(timeStamp: _clock()));
        });
        return 'a right click $told';
      case 1:
        final mouse = _mouseAt(at);
        final by = random.nextInt(3) == 0 ? Offset.zero : _pull(random);
        _send(mouse.down(at, buttons: kPrimaryButton, timeStamp: _clock()));
        for (var i = 1; i <= 25; i++) {
          _at(Duration(milliseconds: 8 * i), () {
            if (!mouse.isDown) return;
            _send(mouse.move(at + by * (i / 25), timeStamp: _clock()));
            if (i == 25) _send(mouse.up(timeStamp: _clock()));
          });
        }
        return 'a drag $told by $by';
      case 2 when _mousePointer != null:
        _mouseLeaves();
        return 'the pointer leaves';
      case _:
        _mouseAt(at);
        return 'the pointer moves $told';
    }
  }

  Future<String> _key(math.Random random) async {
    const keys = [
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageDown,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.keyF,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.contextMenu,
    ];
    const held = [
      null,
      null,
      null,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.controlLeft,
    ];
    final key = keys[random.nextInt(keys.length)];
    final modifier = held[random.nextInt(held.length)];
    final times = random.nextInt(4) == 0 ? 3 : 1;
    if (modifier != null) await tester.sendKeyDownEvent(modifier);
    for (var i = 0; i < times; i++) {
      await tester.sendKeyEvent(key);
    }
    if (modifier != null) await tester.sendKeyUpEvent(modifier);
    return '${modifier == null ? '' : '${modifier.debugName} + '}'
        '${key.debugName}${times > 1 ? ' $times times' : ''}';
  }

  // What an input method does of a field: composes at the selection, commits,
  // moves the selection, or takes an action of its keyboard.
  String _composes(math.Random random) {
    final input = tester.testTextInput;
    if (!input.hasAnyClients) return 'nothing to compose in';
    final state = input.editingState;
    final was = state == null
        ? TextEditingValue.empty
        : TextEditingValue.fromJSON(state);
    final selection = was.selection.isValid
        ? was.selection
        : TextSelection.collapsed(offset: was.text.length);
    void write(String text, {bool composing = false}) {
      final over = composing || !was.composing.isValid
          ? (was.composing.isValid ? was.composing : selection)
          : was.composing;
      input.updateEditingValue(
        TextEditingValue(
          text: over.textBefore(was.text) + text + over.textAfter(was.text),
          selection: TextSelection.collapsed(offset: over.start + text.length),
          composing: composing
              ? TextRange(start: over.start, end: over.start + text.length)
              : TextRange.empty,
        ),
      );
    }

    switch (random.nextInt(6)) {
      case 0 || 1:
        final text = const ['n', 'ni', 'に', 'にほ', 'にほん'][random.nextInt(5)];
        write(text, composing: true);
        return "composes '$text'";
      case 2:
        write('日本');
        return "commits '日本'";
      case 3:
        // Between characters: no keyboard puts an end inside an emoji.
        final characters = was.text.characters;
        final ends = [
          for (var i = 0; i < 2; i++)
            characters
                .take(random.nextInt(characters.length + 1))
                .string
                .length,
        ];
        input.updateEditingValue(
          was.copyWith(
            selection: TextSelection(
              baseOffset: ends.first,
              extentOffset: ends.last,
            ),
            composing: TextRange.empty,
          ),
        );
        return 'selects $ends';
      case 4:
        write('\n');
        return 'a new line';
      case _:
        final action = const [
          TextInputAction.done,
          TextInputAction.next,
          TextInputAction.search,
          TextInputAction.previous,
        ][random.nextInt(4)];
        input.receiveAction(action).ignore();
        return 'the action ${action.name}';
    }
  }

  // What an app's code does of its routes without a pop.
  String _changesRoutes(math.Random random) {
    final navigator = _subject.navigator?.currentState;
    if (navigator == null) return 'no navigator';
    late Route<Object?> top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    Route<Object?> page() => GlassPageRoute<Object?>(
      title: 'Notice',
      builder: (context) => GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Notice')),
        child: Center(
          child: GlassButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Understood'),
          ),
        ),
      ),
    );
    switch (random.nextInt(5)) {
      case 0 || 1 when !top.isFirst:
        navigator.removeRoute(top);
        return 'removes $top';
      case 2 when !top.isFirst:
        navigator.pushReplacement(page()).ignore();
        return 'a page in place of $top';
      case 3:
        navigator.pushAndRemoveUntil(page(), (route) => route.isFirst).ignore();
        return 'a page over the first alone';
      case _:
        navigator.push(page()).ignore();
        return 'a page';
    }
  }

  bool _backing = false;

  String _predictive(math.Random random) {
    if (_backing) return 'one is under way';
    _backing = true;
    final edge = random.nextInt(2);
    final to = random.nextDouble();
    final moving = Duration(milliseconds: 40 + random.nextInt(500));
    final commits = random.nextBool();
    void send(String method, [double? progress]) {
      final message = const StandardMethodCodec().encodeMethodCall(
        MethodCall(
          method,
          progress == null
              ? null
              : <String, Object?>{
                  'touchOffset': <double>[5, _size.height / 2],
                  'progress': progress,
                  'swipeEdge': edge,
                },
        ),
      );
      _binding.defaultBinaryMessenger
          .handlePlatformMessage(
            SystemChannels.backGesture.name,
            message,
            (_) {},
          )
          .ignore();
    }

    send('startBackGesture', 0);
    for (var i = 1; i <= 10; i++) {
      _at(
        moving * (i / 10),
        () => send('updateBackGestureProgress', to * i / 10),
      );
    }
    _at(
      moving + const Duration(milliseconds: 1),
      () {
        _backing = false;
        send(commits ? 'commitBackGesture' : 'cancelBackGesture');
      },
    );
    return 'from edge $edge to ${to.toStringAsFixed(2)} in $moving, '
        '${commits ? 'committed' : 'cancelled'}';
  }

  String _reader(math.Random random) {
    final nodes = semanticsShown(
      tester,
    ).where((shown) => shown.actions.isNotEmpty).toList();
    if (nodes.isEmpty) return 'nothing to act on';
    final shown = nodes[random.nextInt(1 << 20) % nodes.length];
    final action =
        shown.actions[random.nextInt(1 << 20) % shown.actions.length];
    if ((_pointers > 0 || (_mousePointer?.isDown ?? false)) &&
        action.name.startsWith('scroll')) {
      // Flutter's Scrollable asserts that it does not.
      return 'no scroll of what a finger may hold';
    }
    Object? arguments;
    if (action == ui.SemanticsAction.customAction) {
      final ids = shown.node.getSemanticsData().customSemanticsActionIds;
      if (ids == null || ids.isEmpty) return 'no custom action';
      arguments = ids[random.nextInt(1 << 20) % ids.length];
    } else if (action == ui.SemanticsAction.setText) {
      arguments = 'read';
    } else if (action == ui.SemanticsAction.setSelection) {
      arguments = {'base': 0, 'extent': 0};
    } else if (action == ui.SemanticsAction.moveCursorBackwardByCharacter ||
        action == ui.SemanticsAction.moveCursorForwardByCharacter ||
        action == ui.SemanticsAction.moveCursorBackwardByWord ||
        action == ui.SemanticsAction.moveCursorForwardByWord) {
      arguments = random.nextBool();
    } else if (action == ui.SemanticsAction.scrollToOffset) {
      return 'no offset to scroll to';
    }
    shown.node.owner!.performAction(shown.node.id, action, arguments);
    return "${action.name} on '${shown.name}'"
        '${arguments == null ? '' : ' with $arguments'}';
  }

  String _trait(math.Random random) {
    final dispatcher = _dispatcher;
    switch (random.nextInt(5)) {
      case 0:
        _text = const [0.8, 1.0, 1.35, 2.0, 3.1][random.nextInt(5)];
        dispatcher.textScaleFactorTestValue = _text;
        return 'text at $_text';
      case 1:
        final dark = dispatcher.platformBrightness == Brightness.dark;
        dispatcher.platformBrightnessTestValue = dark
            ? Brightness.light
            : Brightness.dark;
        return 'brightness ${dark ? 'light' : 'dark'}';
      case 2:
        _direction.value = _direction.value == TextDirection.ltr
            ? TextDirection.rtl
            : TextDirection.ltr;
        return 'read ${_direction.value.name}';
      case _:
        _wear(
          reduceMotion: random.nextBool(),
          bold: random.nextInt(4) == 0,
          contrast: random.nextInt(4) == 0,
          reader: random.nextInt(4) == 0,
        );
        final features = dispatcher.accessibilityFeatures;
        return 'reduce motion ${features.reduceMotion}, bold '
            '${features.boldText}, contrast ${features.highContrast}, '
            'reader ${features.accessibleNavigation}';
    }
  }

  void _applyWindow() {
    final display = tester.view.display;
    display
      ..size = _size * _ratio
      ..devicePixelRatio = _ratio
      ..refreshRate = _hertz.toDouble();
    tester.view
      ..physicalSize = _size * _ratio
      ..devicePixelRatio = _ratio
      ..viewPadding = _physical(_padding)
      ..viewInsets = _physical(EdgeInsets.only(bottom: _keyboard))
      ..padding = _physical(
        _padding.copyWith(bottom: math.max(0, _padding.bottom - _keyboard)),
      )
      ..displayFeatures = [
        if (_folded)
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(
              (_size.width / 2 - 20) * _ratio,
              0,
              40 * _ratio,
              _size.height * _ratio,
            ),
            type: ui.DisplayFeatureType.fold,
            state: ui.DisplayFeatureState.postureHalfOpened,
          ),
      ];
  }

  FakeViewPadding _physical(EdgeInsets insets) => FakeViewPadding(
    left: insets.left * _ratio,
    top: insets.top * _ratio,
    right: insets.right * _ratio,
    bottom: insets.bottom * _ratio,
  );

  String _window(math.Random random) {
    switch (random.nextInt(4)) {
      case 0:
        _size = _size.flipped;
        // A phone's cutout is at the top of a tall window and by the sides of a
        // wide one; a tablet's status bar stays at the top.
        final cutout = math.max(_padding.top, _padding.left);
        final sides = cutout > 30 && _size.width > _size.height;
        _padding = EdgeInsets.fromLTRB(
          sides ? cutout : 0,
          sides ? 0 : cutout,
          sides ? cutout : 0,
          _padding.bottom,
        );
        _keyboard = 0;
        _applyWindow();
        return 'turns to $_size';
      case 1:
        _folded = !_folded;
        _applyWindow();
        return _folded ? 'folds half open' : 'opens flat';
      case 2:
        final (size, padding, ratio) =
            _windows[random.nextInt(_windows.length)];
        _size = size;
        _padding = padding;
        _ratio = ratio;
        _keyboard = 0;
        _applyWindow();
        return 'becomes $_size';
      case _:
        final from = _size;
        final to = Size(
          300 + random.nextInt(900).toDouble(),
          320 + random.nextInt(900).toDouble(),
        );
        final count = 1 + random.nextInt(20);
        for (var i = 1; i <= count; i++) {
          _at(Duration(milliseconds: 16 * i), () {
            _size = Size.lerp(from, to, i / count)!;
            _applyWindow();
          });
        }
        return 'is dragged from $from to $to in $count frames';
    }
  }

  String _keyboardMoves(math.Random random) {
    final from = _keyboard;
    final to = from > 0 ? 0.0 : math.min(291, _size.height * 0.5).toDouble();
    final count = 1 + random.nextInt(18);
    for (var i = 1; i <= count; i++) {
      _at(Duration(milliseconds: 16 * i), () {
        _keyboard = i == count ? to : from + (to - from) * i / count;
        _applyWindow();
      });
    }
    return 'from $from to $to in $count frames';
  }

  String _life(math.Random random) {
    if (_paused) {
      _resume();
      return 'the app resumes';
    }
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      _binding.handleAppLifecycleStateChanged(state);
    }
    _paused = true;
    final away = _logTime(random);
    _at(away, () {
      if (_paused) _resume();
    });
    return 'the app pauses for $away';
  }

  void _resume() {
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      _binding.handleAppLifecycleStateChanged(state);
    }
    _paused = false;
  }
}
