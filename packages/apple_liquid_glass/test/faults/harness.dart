import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show Probe, glassRoot, phone;

/// What an app does wrong, or at an awkward time, in one of its calls.
enum Fault() {
  /// The call throws.
  throws,

  /// The call takes the widget it came from out of the tree.
  removes,

  /// The call rebuilds the whole page around the widget it came from.
  rebuilds,

  /// The call pushes a page.
  shows,
}

/// What an app that throws on purpose throws.
final class const InjectedError(final String call) implements Exception {
  @override
  String toString() => 'the app failed in "$call"';
}

/// The calls a widget makes into its app, one of which goes wrong.
///
/// A test tells every callback of its widget here ([add], [answer]); the one
/// the harness armed does what it says ([Fault]), and every other call is
/// only written down.
final class AppCalls() extends Probe {
  void Function(String call)? _onCall;
  int? _at;
  int _count = 0;
  bool _ignored = false;

  @override
  bool get ignores => _ignored;

  @override
  void add(String event) {
    _ignored = false;
    super.add(event.replaceAllMapped(_number, _rounded));
    if (_count++ != _at) return;
    _onCall?.call(event);
  }

  /// Tells of a call that wants an answer: [value].
  T answer<T>(String event, T value) {
    add(event);
    return value;
  }

  // A drag's values wander in their last digits as the page rebuilds. One may
  // stand on half a thousandth (5.7425), so they are rounded further down.
  static final _number = RegExp(r'\d+\.\d+');

  static String _rounded(Match match) =>
      double.parse(match[0]!).toStringAsFixed(6);

  void _arm(int at, void Function(String call) onCall) {
    _count = 0;
    _at = at;
    _onCall = onCall;
  }

  void _disarm() => _at = null;

  List<String> _take() {
    final taken = [...events];
    events.clear();
    return taken;
  }
}

/// A widget of the package in an app, and the ways to use it.
final class const Subject(
  /// The name of the test.
  final String name, {

  /// Builds the widget, which tells its calls to the app.
  required final Widget Function(AppCalls app) build,

  /// The ways to use it, by name. A use leaves no finger down, and can be
  /// made again after it.
  required final Map<String, Future<void> Function(WidgetTester tester)> uses,

  /// The calls whose function has more to do, by the first word: an app that
  /// throws there does not get to the rest, unlike one that does nothing.
  final Set<String> stops = const {},

  /// The calls that say an app must not rebuild in them, by the first word:
  /// they only throw.
  final Set<String> mustNotRebuild = const {},

  /// The navigator's routes are glass page routes.
  final bool glassRoutes = false,
});

/// Holds that a fault in any call [subject] makes leaves the library sane.
///
/// Each use is made again and again, each time with another of its calls
/// going wrong. The app's error must reach [FlutterError] or the zone once;
/// after it the screen, its accessibility tree, the overlays, the clock and
/// the next use must be those of an app that did nothing in that call.
void testFaults(Subject subject) {
  for (final MapEntry(key: how, value: use) in subject.uses.entries) {
    testWidgets('${subject.name}, $how: a call that goes wrong', (
      tester,
    ) async {
      final failures = <String>[];
      final fresh = await _run(tester, subject, use);
      if (fresh.errors.isNotEmpty) {
        fail('the use fails by itself: ${fresh.errors}');
      }
      expect(fresh.first, isNotEmpty, reason: 'the use calls no app');
      // One call of each kind: the later ones of a drag repeat it.
      final kinds = <String>{};
      for (final (n, call) in fresh.first.indexed) {
        final word = call.split(' ').first;
        if (!kinds.add(word)) continue;
        for (final fault in Fault.values) {
          if (fault != Fault.throws && subject.mustNotRebuild.contains(word)) {
            continue;
          }
          final twin = switch (fault) {
            Fault.throws => await _run(tester, subject, use, at: n),
            _ => fresh,
          };
          final faulty = await _run(tester, subject, use, at: n, fault: fault);
          failures.addAll([
            for (final difference in faulty.differencesFrom(
              twin,
              fault,
              stops: subject.stops.contains(word),
            ))
              'call $n, "$call", ${fault.name}: $difference',
          ]);
        }
      }
      if (failures.isNotEmpty) fail(failures.join('\n'));
    });
  }
}

/// What a run of a use left.
final class const Outcome({
  required final List<String> errors,
  required final List<String> first,
  required final List<String> left,
  required final List<String> second,
  required final List<String> leftAgain,
}) {
  Iterable<String> differencesFrom(
    Outcome twin,
    Fault fault, {
    required bool stops,
  }) sync* {
    final injected = errors.where((e) => e.startsWith('the app failed'));
    final others = errors.where((e) => !e.startsWith('the app failed'));
    if (others.isNotEmpty) yield 'also fails with $others';
    final expected = fault == Fault.throws ? 1 : 0;
    if (injected.length != expected) {
      yield 'reports ${injected.length} of the app’s errors';
    }
    // A widget that is gone, and a page that covers it, end the use.
    if (fault == Fault.throws || fault == Fault.rebuilds) {
      if (!listEquals(first, twin.first) && !(stops && fault == Fault.throws)) {
        yield 'then calls $first, not ${twin.first}';
      }
      yield* _compare('leaves', left, twin.left);
    }
    // A widget that came back starts over.
    final (next, leftNext) = fault == Fault.removes
        ? (twin.first, twin.left)
        : (twin.second, twin.leftAgain);
    if (fault == Fault.shows && !listEquals(first, twin.first)) {
      // The page ended the first use early, so the next one starts elsewhere.
      if (second.isEmpty) yield 'the next use calls nothing';
      return;
    }
    if (!listEquals(second, next)) {
      yield 'the next use calls $second, not $next';
    }
    yield* _compare('the next use leaves', leftAgain, leftNext);
  }

  static Iterable<String> _compare(
    String what,
    List<String> left,
    List<String> twin,
  ) sync* {
    if (listEquals(left, twin)) return;
    final more = left.where((line) => !twin.contains(line));
    final less = twin.where((line) => !left.contains(line));
    yield '$what ${more.toList()}, not ${less.toList()}';
  }
}

/// Uses what [build] builds twice, [between] changing the app in the middle,
/// which then rebuilds.
Future<Outcome> runTwice(
  WidgetTester tester,
  Widget Function(AppCalls app) build,
  Future<void> Function(WidgetTester tester) use, {
  VoidCallback? between,
}) async {
  // The box Flutter shows for a widget that failed takes all there is.
  final errorBuilder = ErrorWidget.builder;
  ErrorWidget.builder = (_) => const SizedBox(width: 40, height: 16);
  try {
    return await _run(
      tester,
      Subject('', build: build, uses: const {}),
      use,
      between: between,
    );
  } finally {
    ErrorWidget.builder = errorBuilder;
  }
}

Future<Outcome> _run(
  WidgetTester tester,
  Subject subject,
  Future<void> Function(WidgetTester tester) use, {
  int? at,
  Fault? fault,
  VoidCallback? between,
}) async {
  phone.apply(tester);
  final app = AppCalls();
  final errors = <String>[];
  final host = GlobalKey<_HostState>();
  final navigator = GlobalKey<NavigatorState>();
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(_line(details.exception));
  // Errors of futures nobody waits for.
  final zone = Zone.current.fork(
    specification: ZoneSpecification(
      handleUncaughtError: (_, _, _, error, _) => errors.add(_line(error)),
    ),
  );
  // What a call from the platform throws goes back to it, as the engine
  // hands it to the zone.
  Future<void> guarded(Future<void> Function() body) async {
    try {
      await body();
    } on Object catch (error) {
      errors.add(_line(error));
    }
  }

  late final Outcome outcome;
  final handle = tester.ensureSemantics();
  try {
    await zone.run(() async {
      await tester.pumpWidget(
        _Host(
          key: host,
          navigator: navigator,
          subject: subject,
          app: app,
        ),
      );
      await _settle(tester);
      var blank = const <String>[];
      if (fault == Fault.removes) {
        // The same page after the widget went with nothing under way.
        host.currentState!.remove();
        await _settle(tester);
        blank = _left(tester);
        host.currentState!.restore();
        await _settle(tester);
      }
      app._take();
      if (at != null) {
        app._arm(at, (call) {
          switch (fault) {
            case null:
              app._ignored = true;
            case Fault.throws:
              throw InjectedError(call);
            case Fault.removes:
              host.currentState!.remove();
            case Fault.rebuilds:
              host.currentState!.rebuild();
            case Fault.shows:
              final page = PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => const SizedBox.expand(),
              );
              unawaited(navigator.currentState!.push<void>(page));
              // It goes again while the use goes on.
              Timer(const Duration(milliseconds: 100), () {
                if (page.isActive) navigator.currentState!.removeRoute(page);
              });
          }
        });
      }
      await guarded(() => use(tester));
      await _settle(tester);
      app._disarm();
      final first = app._take();
      if (fault == Fault.removes) {
        final without = _left(tester);
        if (!listEquals(without, blank)) {
          errors.add('$without without its widget, not $blank');
        }
        host.currentState!.restore();
        await _settle(tester);
        app._take();
      }
      if (between != null) {
        between();
        host.currentState!.rebuild();
        await _settle(tester);
      }
      final left = _left(tester);
      await guarded(() => use(tester));
      await _settle(tester);
      outcome = Outcome(
        errors: errors,
        first: first,
        left: left,
        second: app._take(),
        leftAgain: _left(tester),
      );
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    });
  } finally {
    FlutterError.onError = previous;
    handle.dispose();
  }
  return outcome;
}

/// The longest any motion of the package lasts, and one pointer's waits.
Future<void> _settle(WidgetTester tester) => tester.pumpMotionFrames(110);

/// What the widgets of the package hold on to: what a screen reader reads,
/// what still moves, and the overlays.
List<String> _left(WidgetTester tester) => [
  if (!MotionClock.instance.isIdle) 'a clock that runs',
  if (tester.binding.transientCallbackCount case final count when count > 0)
    '$count tickers',
  for (final overlay in tester.stateList<OverlayState>(find.byType(Overlay)))
    'an overlay of ${_entriesOf(overlay)}',
  ..._read(tester),
];

int _entriesOf(OverlayState overlay) {
  var count = 0;
  overlay.context.visitChildElements((theater) {
    theater.visitChildren((_) => count++);
  });
  return count;
}

Iterable<String> _read(WidgetTester tester) sync* {
  final root =
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode;
  final lines = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.label.isNotEmpty || data.actions != 0) {
      final flags = data.flagsCollection;
      lines.add(
        [
          'node "${data.label}"',
          if (data.value.isNotEmpty) '= ${data.value}',
          'actions ${data.actions}',
          if (flags.isSelected == Tristate.isTrue) 'selected',
          if (flags.isEnabled == Tristate.isFalse) 'disabled',
          '${node.rect.width.round()} x ${node.rect.height.round()}',
        ].join(' '),
      );
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  if (root != null) visit(root);
  yield* lines;
}

String _line(Object error) => '$error'.split('\n').take(3).join(' ');

class const _Host({
  required final GlobalKey<NavigatorState> navigator,
  required final Subject subject,
  required final AppCalls app,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  final _shown = ValueNotifier((shows: true, build: 0));

  void remove() => _shown.value = (shows: false, build: _shown.value.build);
  void restore() => _shown.value = (shows: true, build: _shown.value.build);
  void rebuild() => _shown.value = (shows: true, build: _shown.value.build + 1);

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    navigatorKey: widget.navigator,
    color: const Color(0xFF000000),
    pageRouteBuilder: widget.subject.glassRoutes
        ? <T>(settings, builder) =>
              GlassPageRoute<T>(builder: builder, settings: settings)
        : <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
    builder: (context, child) =>
        glassRoot(const GlassTraitsOverrideData(), child!),
    home: ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: ValueListenableBuilder(
        valueListenable: _shown,
        builder: (context, shown, _) => shown.shows
            ? Center(child: widget.subject.build(widget.app))
            : const SizedBox.expand(),
      ),
    ),
  );
}
