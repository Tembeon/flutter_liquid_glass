import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show motionOnTestClock, toastWindow;

const _page = Key('page');
const _metrics = GlassToastMetrics();

Widget _app({
  Widget? home,
  List<String>? log,
  int? maxShown,
  GlassThemeData theme = const GlassThemeData(),
}) => GlassTestApp(
  theme: theme,
  builder: (context, child) => maxShown == null
      ? GlassToaster(child: child!)
      : GlassToaster(maxShown: maxShown, child: child!),
  home:
      home ??
      GestureDetector(
        key: _page,
        behavior: HitTestBehavior.opaque,
        onTap: () => log?.add('page'),
        child: const SizedBox.expand(),
      ),
);

GlassToastEntry _toast(
  BuildContext context,
  String title, {
  Duration? duration = GlassToaster.duration,
  Widget Function(GlassToastEntry toast)? action,
}) => showGlassToast(
  context: context,
  duration: duration,
  toast: Builder(
    builder: (context) => GlassToast(
      title: Text(title),
      action: action?.call(GlassToastEntry.of(context)),
    ),
  ),
);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_page));

Rect _rect(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(of: find.text(title), matching: find.byType(GlassToast)),
);

// Pumps 90 frames, 1.44 s: the toasts' springs rest while their stays run
// on. A stay is a timer, which a settle would not wait out, so the tests'
// times count from these frames.
Future<void> _pumpRest(WidgetTester tester) => tester.pumpMotionFrames(90);

void main() {
  testWidgets('a toast lays out what has no intrinsic width', (tester) async {
    toastWindow.apply(tester);
    Widget laidOut(String text) =>
        LayoutBuilder(builder: (context, constraints) => Text(text));
    for (final (title, action, beside) in [
      ('Moved', 'Undo', true),
      ('Moved to the archive of the year', 'Undo what I just did now', false),
    ]) {
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassToast(title: laidOut(title), action: laidOut(action)),
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.text(action)).dx >
            tester.getTopRight(find.text(title)).dx,
        beside,
        reason: title,
      );
    }
  });

  testWidgets('a toast whose action a screen reader kept past its time goes '
      'once the screen reader is off', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final navigates = ValueNotifier(true);
    addTearDown(navigates.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, page) => ValueListenableBuilder(
          valueListenable: navigates,
          builder: (context, on, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(accessibleNavigation: on),
            child: GlassToaster(child: page!),
          ),
        ),
        home: const SizedBox.expand(key: _page),
      ),
    );
    final toast = _toast(
      _context(tester),
      'Deleted',
      action: (toast) =>
          GlassButton.plain(onPressed: () {}, child: const Text('Undo')),
    );
    await _pumpRest(tester);
    await tester.pump(GlassToaster.duration * 2);
    await _pumpRest(tester);
    expect(toast.isShown, isTrue);
    navigates.value = false;
    await tester.pump();
    await _pumpRest(tester);
    expect(toast.isShown, isFalse);
  });

  testWidgets('a toast a screen reader kept past its time stays as the text '
      'size changes', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final scale = ValueNotifier<double>(1);
    addTearDown(scale.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, page) => ValueListenableBuilder(
          valueListenable: scale,
          builder: (context, scale, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              accessibleNavigation: true,
              textScaler: TextScaler.linear(scale),
            ),
            child: GlassToaster(child: page!),
          ),
        ),
        home: const SizedBox.expand(key: _page),
      ),
    );
    final toast = _toast(
      _context(tester),
      'Deleted',
      action: (toast) =>
          GlassButton.plain(onPressed: () {}, child: const Text('Undo')),
    );
    await _pumpRest(tester);
    await tester.pump(GlassToaster.duration * 2);
    await _pumpRest(tester);
    scale.value = 1.5;
    await tester.pump();
    await _pumpRest(tester);
    expect(toast.isShown, isTrue);
  });

  testWidgets("an action is in the theme's color, and under Increase Contrast "
      "in the label's, where a button's style gives it none", (tester) async {
    Future<Color?> action({
      bool highContrast = false,
      GlassThemeData theme = const GlassThemeData(),
    }) async {
      toastWindow.apply(tester);
      motionOnTestClock(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        GlassTraitsOverride(
          data: GlassTraitsOverrideData(highContrast: highContrast),
          child: _app(theme: theme),
        ),
      );
      _toast(
        _context(tester),
        'Archived',
        action: (_) =>
            GlassToastAction(onPressed: () {}, child: const Text('Undo')),
      );
      await _pumpRest(tester);
      return tester
          .renderObject<RenderParagraph>(find.text('Undo'))
          .text
          .style
          ?.color;
    }

    const label = Color(0xFF000000);
    expect(await action(), isNot(isSameColorAs(label)));
    expect(await action(highContrast: true), isSameColorAs(label));
    expect(
      await action(
        highContrast: true,
        theme: GlassThemeData(
          styles: [
            GlassButton.styleFrom(foregroundColor: const Color(0xFF7A1F5C)),
          ],
        ),
      ),
      isSameColorAs(const Color(0xFF7A1F5C)),
    );
  });

  testWidgets('an action dismisses its toast and acts, once', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    late GlassToastEntry toast;
    final shown = <bool>[];
    toast = _toast(
      _context(tester),
      'Archived',
      action: (_) => GlassToastAction(
        onPressed: () => shown.add(toast.isShown),
        child: const Text('Undo'),
      ),
    );
    await _pumpRest(tester);
    expect(toast.hasAction, isTrue);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(shown, [false]);
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await _pumpRest(tester);
    expect(shown, [false]);
    expect(find.text('Archived'), findsNothing);
  });

  testWidgets('a toast stands at the top center under the safe area and '
      'leaves after its duration', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final rect = _rect(tester, 'Copied');
    expect(rect.top, 50 + _metrics.margin);
    expect(rect.center.dx, 200);
    expect(rect.height, _metrics.cornerRadius * 2);
    await tester.pump(GlassToaster.duration);
    expect(toast.isShown, isFalse);
    await _pumpRest(tester);
    expect(find.text('Copied'), findsNothing);
  });

  testWidgets('a toast with no duration stays until it is dismissed, and '
      'a second dismissal does nothing', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Offline', duration: null);
    await _pumpRest(tester);
    await tester.pump(const Duration(seconds: 30));
    expect(toast.isShown, isTrue);
    expect(find.text('Offline'), findsOneWidget);
    toast
      ..dismiss()
      ..dismiss();
    expect(toast.isShown, isFalse);
    await _pumpRest(tester);
    expect(find.text('Offline'), findsNothing);
  });

  testWidgets('a toast dismissed from a dispose or a dependency change '
      'leaves after the frame instead of throwing', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toasts = [
      _toast(_context(tester), 'One', duration: null),
      _toast(_context(tester), 'Two', duration: null),
    ];
    await _pumpRest(tester);
    await tester.pumpWidget(
      _app(
        home: _Dismisser(
          key: _page,
          onDependencies: toasts.first.dismiss,
          onDispose: toasts.last.dismiss,
        ),
      ),
    );
    await tester.pumpWidget(_app());
    expect(tester.takeException(), isNull);
    expect(toasts.every((toast) => !toast.isShown), isTrue);
    await _pumpRest(tester);
    expect(find.text('One'), findsNothing);
    expect(find.text('Two'), findsNothing);
  });

  testWidgets('toasts stack down from the top, newest first, and a fourth '
      'dismisses the oldest', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    final first = _toast(context, 'One');
    final second = _toast(context, 'Two');
    final third = _toast(context, 'Three');
    await _pumpRest(tester);
    expect(_rect(tester, 'Three').top, 50 + _metrics.margin);
    expect(
      _rect(tester, 'Two').top,
      _rect(tester, 'Three').bottom + _metrics.gap,
    );
    expect(
      _rect(tester, 'One').top,
      _rect(tester, 'Two').bottom + _metrics.gap,
    );
    _toast(context, 'Four');
    expect(first.isShown, isFalse);
    expect([second.isShown, third.isShown], [isTrue, isTrue]);
    await _pumpRest(tester);
    expect(find.text('One'), findsNothing);
    expect(_rect(tester, 'Four').top, 50 + _metrics.margin);
    expect(
      _rect(tester, 'Two').top,
      _rect(tester, 'Three').bottom + _metrics.gap,
    );
  });

  testWidgets('a toast shown from a build shows after the frame, and a '
      'fourth shown there dismisses the oldest', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    final first = _toast(context, 'One');
    _toast(context, 'Two');
    _toast(context, 'Three');
    await _pumpRest(tester);
    GlassToastEntry? shown;
    await tester.pumpWidget(
      _app(
        home: _ShowsInBuild(
          key: _page,
          show: (context) => shown = _toast(context, 'Four'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(shown?.isShown, isTrue);
    expect(first.isShown, isFalse);
    await _pumpRest(tester);
    expect(find.text('Four'), findsOneWidget);
    expect(find.text('One'), findsNothing);
    expect(_rect(tester, 'Four').top, 50 + _metrics.margin);
  });

  testWidgets("a toast shown from the app's first build, outside a frame, "
      'shows', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    GlassToastEntry? shown;
    final binding = tester.binding;
    binding.attachRootWidget(
      binding.wrapWithDefaultView(
        _app(
          home: _ShowsInBuild(
            key: _page,
            show: (context) => shown = _toast(context, 'Welcome'),
          ),
        ),
      ),
    );
    expect(binding.schedulerPhase, SchedulerPhase.idle);
    binding.buildOwner!.buildScope(binding.rootElement!);
    expect(tester.takeException(), isNull);
    expect(shown?.isShown, isTrue);
    await _pumpRest(tester);
    expect(_rect(tester, 'Welcome').top, 50 + _metrics.margin);
  });

  testWidgets('a toaster of two shows two, and a third dismisses the '
      'oldest', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(maxShown: 2));
    final context = _context(tester);
    final first = _toast(context, 'One');
    final second = _toast(context, 'Two');
    _toast(context, 'Three');
    expect([first.isShown, second.isShown], [isFalse, isTrue]);
    await _pumpRest(tester);
    expect(find.text('One'), findsNothing);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('Three'), findsOneWidget);
  });

  testWidgets('a newer toast dismisses the oldest timed one before one '
      'that stays', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    final retry = _toast(context, 'Retry', duration: null);
    final first = _toast(context, 'One');
    final second = _toast(context, 'Two');
    _toast(context, 'Three');
    expect(retry.isShown, isTrue);
    expect(first.isShown, isFalse);
    expect(second.isShown, isTrue);
  });

  testWidgets('an action runs and dismisses its toast', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final log = <String>[];
    await tester.pumpWidget(_app());
    final toast = _toast(
      _context(tester),
      'Moved to Archive',
      action: (toast) => GlassButton.plain(
        onPressed: () {
          toast.dismiss();
          log.add('undo');
        },
        child: const Text('Undo'),
      ),
    );
    await _pumpRest(tester);
    expect(_rect(tester, 'Moved to Archive').height, _metrics.cornerRadius * 2);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(log, ['undo']);
    expect(toast.isShown, isFalse);
  });

  testWidgets('a toast shown from a page outlives the page, and the '
      "navigator's context shows one too", (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) => GlassToaster(child: child!),
        home: const SizedBox.expand(),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => const SizedBox.expand(key: _page),
        ),
      ),
    );
    await _pumpRest(tester);
    _toast(_context(tester), 'Sent');
    navigator.currentState!.pop();
    await _pumpRest(tester);
    expect(find.byKey(_page), findsNothing);
    expect(find.text('Sent'), findsOneWidget);
    _toast(navigator.currentContext!, 'Saved');
    await _pumpRest(tester);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('a mouse on a toast holds it, and it leaves its duration '
      'after the mouse does', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(200, 600));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(_rect(tester, 'Copied').center);
    await tester.pump(const Duration(seconds: 8));
    expect(toast.isShown, isTrue);
    await mouse.moveTo(const Offset(200, 600));
    await tester.pump(GlassToaster.duration - const Duration(seconds: 1));
    expect(toast.isShown, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(toast.isShown, isFalse);
  });

  testWidgets('a toast stays until the last finger on it has lifted, and '
      'leaves its duration after', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final at = _rect(tester, 'Copied').center;
    final first = await tester.startGesture(at);
    final second = await tester.startGesture(at + const Offset(20, 0));
    await tester.pump(const Duration(seconds: 1));
    await first.up();
    await tester.pump(GlassToaster.duration * 2);
    expect(toast.isShown, isTrue);
    await second.up();
    await tester.pump(GlassToaster.duration - const Duration(seconds: 1));
    expect(toast.isShown, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(toast.isShown, isFalse);
  });

  testWidgets('a newer toast dismisses the oldest one nobody holds, before '
      'the one under a finger', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    var undone = 0;
    await tester.pumpWidget(_app());
    final context = _context(tester);
    final held = _toast(
      context,
      'One',
      action: (_) => GlassToastAction(
        onPressed: () => undone++,
        child: const Text('Undo'),
      ),
    );
    final second = _toast(context, 'Two', duration: null);
    final third = _toast(context, 'Three', duration: null);
    await _pumpRest(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Undo')),
    );
    await tester.pump(glassPumpStep);
    _toast(context, 'Four');
    await tester.pump(glassPumpStep);
    expect(held.isShown, isTrue);
    expect([second.isShown, third.isShown], [isFalse, isTrue]);
    await finger.up();
    await _pumpRest(tester);
    expect(undone, 1);
    expect(held.isShown, isFalse);

    _toast(context, 'Five');
    await _pumpRest(tester);
    expect(third.isShown, isTrue);
    final fingers = [
      for (final title in ['Three', 'Four', 'Five'])
        await tester.startGesture(_rect(tester, title).center),
    ];
    _toast(context, 'Six');
    expect(third.isShown, isFalse);
    for (final finger in fingers) {
      await finger.up();
    }
    await _pumpRest(tester);
  });

  testWidgets('a toast leaves from where it stood and the toasts that stay '
      'stay put, however wide the toast that leaves', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    const long = 'Moved to the archive folder';
    final narrow = _toast(context, 'Copied', duration: null);
    final wide = _toast(context, long, duration: null);
    await _pumpRest(tester);
    final stood = _rect(tester, 'Copied').center.dx;
    final wideStood = _rect(tester, long).center.dx;
    expect(
      _rect(tester, long).width,
      greaterThan(_rect(tester, 'Copied').width + 40),
    );

    wide.dismiss();
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      expect(_rect(tester, 'Copied').center.dx, moreOrLessEquals(stood));
      if (find.text(long).evaluate().isNotEmpty) {
        expect(_rect(tester, long).center.dx, moreOrLessEquals(wideStood));
      }
    }
    await _pumpRest(tester);
    expect(find.text(long), findsNothing);

    narrow.dismiss();
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      expect(_rect(tester, 'Copied').center.dx, moreOrLessEquals(stood));
    }
    await _pumpRest(tester);
    expect(find.text('Copied'), findsNothing);
  });

  testWidgets('touches beside a toast reach the app, and the toast takes '
      'no focus', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final focused = FocusManager.instance.primaryFocus;
    _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    expect(FocusManager.instance.primaryFocus, focused);
    await tester.tapAt(const Offset(20, 400));
    await tester.tapAt(Offset(10, _rect(tester, 'Copied').center.dy));
    expect(log, ['page', 'page']);
  });

  testWidgets("Tab moves between the page's controls and a toast's "
      'action', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        home: Center(
          child: GlassButton.plain(onPressed: () {}, child: const Text('Page')),
        ),
      ),
    );
    final page = tester.element(find.text('Page'));
    Focus.of(page).requestFocus();
    await tester.pump();
    _toast(
      page,
      'Moved to Archive',
      duration: null,
      action: (toast) =>
          GlassButton.plain(onPressed: () {}, child: const Text('Undo')),
    );
    await _pumpRest(tester);
    bool focused(String label) =>
        Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
    expect(focused('Page'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused('Undo'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused('Page'), isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.pump();
    expect(focused('Undo'), isTrue);
  });

  testWidgets('a swipe up dismisses a toast, and a short drag puts it '
      'back', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final rest = _rect(tester, 'Copied');
    await tester.timedDragFrom(
      rest.center,
      const Offset(0, -20),
      const Duration(seconds: 1),
    );
    await _pumpRest(tester);
    expect(toast.isShown, isTrue);
    expect(_rect(tester, 'Copied'), rest);
    await tester.flingFrom(rest.center, const Offset(0, -60), 800);
    await tester.pump();
    expect(toast.isShown, isFalse);
  });

  testWidgets('a toast goes on from a release as fast as the finger moved it', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    for (final reduced in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(_app());
      for (final step in [-12.0, 12.0]) {
        final toast = _toast(_context(tester), 'Copied');
        await _pumpRest(tester);
        double top() => _rect(tester, 'Copied').top;
        final finger = await tester.startGesture(
          _rect(tester, 'Copied').center,
        );
        var time = Duration.zero;
        var held = 0.0;
        for (var i = 0; i < 5; i++) {
          final before = top();
          await finger.moveBy(
            Offset(0, step),
            timeStamp: time += glassPumpStep,
          );
          await tester.pump(glassPumpStep);
          held = top() - before;
        }
        await finger.up(timeStamp: time);
        expect(toast.isShown, step > 0);
        await tester.pump(glassPumpStep);
        final released = top();
        await tester.pump(glassPumpStep);
        expect(
          (top() - released) / held,
          inInclusiveRange(0.4, 1),
          reason: '$step points a frame, reduced $reduced',
        );
        await _pumpRest(tester);
        toast.dismiss();
        await _pumpRest(tester);
      }
    }
  });

  testWidgets('a finger catches a toast on its way back where it stands', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final rest = _rect(tester, 'Copied');
    Future<TestGesture> pull(double by) async {
      final finger = await tester.startGesture(rest.center);
      await finger.moveBy(Offset(0, by.sign * 10));
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(Offset(0, by / 4));
        await tester.pump(glassPumpStep);
      }
      return finger;
    }

    for (final pulled in [-14.0, 60.0]) {
      final finger = await pull(pulled);
      await tester.pump(const Duration(milliseconds: 500));
      await finger.up();
      await tester.pumpMotionFrames(6);
      final at = _rect(tester, 'Copied').top - rest.top;
      expect(at * pulled.sign, greaterThan(3));
      // The slop, then a hair: the toast stays where it was, within the
      // frame it goes on until the finger takes it.
      final again = await tester.startGesture(rest.center);
      await again.moveBy(Offset(0, pulled.sign * 10.01));
      await again.moveBy(Offset(0, pulled.sign * 0.01));
      await tester.pump(Duration.zero);
      expect(
        _rect(tester, 'Copied').top - rest.top,
        moreOrLessEquals(at, epsilon: 1.5),
      );
      await again.cancel();
      await _pumpRest(tester);
      expect(_rect(tester, 'Copied'), rest);
    }
  });

  testWidgets('a toast with an action stays while a screen reader '
      'navigates; one without leaves', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    final undo = _toast(
      context,
      'Moved to Archive',
      action: (toast) =>
          GlassButton.plain(onPressed: () {}, child: const Text('Undo')),
    );
    final notice = _toast(context, 'Copied');
    await _pumpRest(tester);
    await tester.pump(GlassToaster.duration * 2);
    expect(undo.isShown, isTrue);
    expect(notice.isShown, isFalse);
  });

  testWidgets("an app's own toast body with a marked action stays while a "
      'screen reader navigates; one without leaves', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_app());
    final context = _context(tester);
    Widget body(String title, Widget? action) => GlassSurface(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Text(title), ?action],
      ),
    );
    final undo = showGlassToast(
      context: context,
      toast: body(
        'Moved to Archive',
        GlassToastAction(
          child: GlassButton.plain(
            onPressed: () {},
            child: const Text('Undo'),
          ),
        ),
      ),
    );
    final notice = showGlassToast(
      context: context,
      toast: body('Copied', null),
    );
    await _pumpRest(tester);
    expect([undo.hasAction, notice.hasAction], [isTrue, isFalse]);
    await tester.pump(GlassToaster.duration * 2);
    expect(undo.isShown, isTrue);
    expect(notice.isShown, isFalse);
  });

  testWidgets('a toast of the app dismisses itself through its entry', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    final page = _context(tester);
    final toast = showGlassToast(
      context: page,
      duration: null,
      toast: Builder(
        builder: (context) => GlassButton.plain(
          onPressed: GlassToastEntry.of(context).dismiss,
          child: const Text('Close'),
        ),
      ),
    );
    await _pumpRest(tester);
    final inside = tester.element(find.text('Close'));
    expect(GlassToastEntry.maybeOf(inside), same(toast));
    expect(GlassToastEntry.maybeOf(page), isNull);
    expect(
      () => GlassToastEntry.of(page),
      throwsA(
        isFlutterError.having(
          (error) => '$error',
          'says where the entry comes from',
          contains('showGlassToast returns'),
        ),
      ),
    );
    await tester.tap(find.text('Close'));
    expect(toast.isShown, isFalse);
    await _pumpRest(tester);
    expect(find.text('Close'), findsNothing);
  });

  testWidgets('a toast whose action goes before it times out leaves under a '
      'screen reader', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_app());
    final undoable = ValueNotifier(true);
    addTearDown(undoable.dispose);
    final toast = showGlassToast(
      context: _context(tester),
      toast: ValueListenableBuilder(
        valueListenable: undoable,
        builder: (context, undoable, _) => undoable
            ? GlassToast(
                title: const Text('Moved'),
                action: GlassButton.plain(
                  onPressed: () {},
                  child: const Text('Undo'),
                ),
              )
            : const Text('Moved'),
      ),
    );
    await _pumpRest(tester);
    undoable.value = false;
    await tester.pump();
    await tester.pump(GlassToaster.duration * 2);
    expect(toast.isShown, isFalse);
  });

  testWidgets('screen readers hear a toast as it shows and can dismiss it', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    final toast = _toast(_context(tester), 'Copied');
    await _pumpRest(tester);
    final node = find.semantics.byPredicate(
      (node) =>
          node.label == 'Copied' &&
          node.flagsCollection.isLiveRegion &&
          node.getSemanticsData().hasAction(SemanticsAction.dismiss),
    );
    expect(node, findsOne);
    tester.semantics.performAction(node, SemanticsAction.dismiss);
    expect(toast.isShown, isFalse);
    semantics.dispose();
  });

  testWidgets('showGlassToast without a toaster throws', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.expand(key: _page),
      ),
    );
    expect(
      () => _toast(_context(tester), 'Copied'),
      throwsA(isA<FlutterError>()),
    );
  });

  testWidgets('toasts too many for the room a keyboard leaves on a phone in '
      'landscape keep the newest at the top', (tester) async {
    GlassTestWindows.iPhoneLandscape.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    for (final title in ['Copied', 'Saved', 'Sent']) {
      showGlassToast(
        context: _context(tester),
        duration: null,
        toast: GlassToast(title: Text(title), subtitle: const Text('In Mail')),
      );
    }
    await _pumpRest(tester);
    final newest = _rect(tester, 'Sent');
    tester.setGlassKeyboardInset(209);
    await _pumpRest(tester);
    expect(tester.takeException(), isNull);
    expect(_rect(tester, 'Sent'), newest);
  });

  testWidgets('a toaster at the bottom shows its toasts above the keyboard', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, child) => GlassToaster(
          alignment: Alignment.bottomCenter,
          child: child!,
        ),
        home: const SizedBox.expand(key: _page),
      ),
    );
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    _toast(_context(tester), 'Sent');
    await _pumpRest(tester);
    expect(
      _rect(tester, 'Sent').bottom,
      inInclusiveRange(window.height - 330, window.height - 300),
    );
  });
}

class const _ShowsInBuild({
  required final void Function(BuildContext context) show,
  super.key,
}) extends StatefulWidget {
  @override
  State<_ShowsInBuild> createState() => _ShowsInBuildState();
}

class _ShowsInBuildState() extends State<_ShowsInBuild> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (!_shown) {
      _shown = true;
      widget.show(context);
    }
    return const SizedBox.expand();
  }
}

class const _Dismisser({
  required final VoidCallback onDependencies,
  required final VoidCallback onDispose,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Dismisser> createState() => _DismisserState();
}

class _DismisserState() extends State<_Dismisser> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.onDependencies();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
