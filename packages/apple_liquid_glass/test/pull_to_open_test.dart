import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show sheetMotion;
import 'support/device_time.dart';
import 'support/trackpad.dart';

// A source that a finger pulls open (GlassZoomSource.pullToOpen): the route is
// pushed as the pull begins, the touch goes on into it, and a release opens it
// or takes it back by the law that closes it, run the other way.

const _mini = Key('mini');
const _page = Key('page');
const _screen = Rect.fromLTWH(0, 0, 402, 874);
final _miniBar = find.descendant(
  of: find.byType(GlassZoomSource),
  matching: find.byKey(_mini),
);
const _step = Duration(milliseconds: 16);

final class _Finger._(
  final WidgetTester tester,
  final Duration Function() now,
  final TestGesture gesture,
) {
  static Future<_Finger> down(WidgetTester tester, Offset at) async {
    final now = pinDeviceTime(tester);
    final gesture = await tester.createGesture();
    await gesture.down(at, timeStamp: now());
    return _Finger._(tester, now, gesture);
  }

  /// Moves by [by] over [frames] frames, a move in each.
  Future<void> drag(Offset by, {int frames = 10}) async {
    for (var i = 0; i < frames; i++) {
      await gesture.moveBy(by / frames.toDouble(), timeStamp: now());
      await tester.pump(_step);
    }
  }

  Future<void> up() => gesture.up(timeStamp: now());
}

class const _Home({
  required final MotionSource source,
  required final AxisDirection? pull,
  final Alignment alignment = const Alignment(0, 0.9),
  final Route<Object?> Function()? onOpen,
  final Widget? child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFF2F2F7),
    child: Align(
      alignment: alignment,
      child: GlassZoomSource(
        source: source,
        borderRadius: BorderRadius.circular(16),
        pullToOpen: pull,
        openRoute: onOpen ?? () => _player(source),
        child: SizedBox(
          key: _mini,
          width: 370,
          height: 56,
          child: child ?? const Text('Ranunculus'),
        ),
      ),
    ),
  );
}

GlassPageRoute<void> _player(
  MotionSource source, {
  Widget child = const Text('Player'),
}) => GlassPageRoute<void>(
  source: source,
  builder: (_) => ColoredBox(
    key: _page,
    color: const Color(0xFFFFFFFF),
    child: Center(child: child),
  ),
);

Future<({MotionSource source, GlobalKey<NavigatorState> navigator})> _show(
  WidgetTester tester, {
  AxisDirection? pull = AxisDirection.up,
  Alignment alignment = const Alignment(0, 0.9),
  Route<Object?> Function(MotionSource source)? onOpen,
  Widget? child,
  Widget Function(Widget home)? around,
  bool reduceMotion = false,
  TextDirection? textDirection,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
  }
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource(debugLabel: 'mini');
  final home = _Home(
    source: source,
    pull: pull,
    alignment: alignment,
    onOpen: onOpen == null ? null : () => onOpen(source),
    child: child,
  );
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: navigator,
      home: Directionality(
        textDirection: textDirection ?? TextDirection.ltr,
        child: around?.call(home) ?? home,
      ),
    ),
  );
  return (source: source, navigator: navigator);
}

Rect _pageRect(WidgetTester tester) => tester.getRect(find.byKey(_page));

void main() {
  testWidgets('the page is pushed as the pull begins, its top keeps under the '
      'finger, and it opens as the finger lets go', (tester) async {
    final (:source, navigator: _) = await _show(tester);
    final mini = tester.getRect(_miniBar);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(0, -9), frames: 3);
    expect(find.byKey(_page), findsNothing, reason: 'within the slop');
    await finger.drag(const Offset(0, -20), frames: 2);
    expect(find.byKey(_page), findsOneWidget);
    expect(source.isHidden, isTrue);
    await finger.drag(const Offset(0, -271), frames: 30);
    // The finger rests, and the page with it: 300 points up, 10 of them slop.
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    expect(find.byType(GlassZoomSource), findsOneWidget, reason: 'below');
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    expect(find.byType(GlassZoomSource), findsNothing, reason: 'off stage');
  });

  // Pulls [far] points, the slop included, and lets go after [last], a move of
  // its own a frame long, or at rest without one.
  Future<bool> opensAfter(
    WidgetTester tester, {
    required double far,
    double last = 0,
    int lastFrames = 3,
  }) async {
    await _show(tester);
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(Offset(0, -far), frames: 24);
    if (last == 0) {
      await tester.pumpMotionFrames(20);
    } else {
      await finger.drag(Offset(0, -last), frames: lastFrames);
    }
    await finger.up();
    await tester.settleMotion();
    final open = find.byKey(_page).evaluate().isNotEmpty;
    expect(
      find.byType(GlassZoomSource).evaluate().isEmpty,
      open,
      reason: 'what is below is back unless the page covers it',
    );
    return open;
  }

  group('a release', () {
    testWidgets('of a finger that rested opens past 150 points', (
      tester,
    ) async {
      expect(await opensAfter(tester, far: 170), isTrue);
    });
    testWidgets('of a finger that rested short of them goes back, whatever '
        'speed it had before', (tester) async {
      expect(await opensAfter(tester, far: 140), isFalse);
    });
    testWidgets('on a flick opens from anywhere', (tester) async {
      expect(await opensAfter(tester, far: 40, last: 90), isTrue);
    });
    testWidgets('on a flick back closes from far up', (tester) async {
      expect(await opensAfter(tester, far: 500, last: -90), isFalse);
    });
    testWidgets('of a finger that went back a little as it settled opens', (
      tester,
    ) async {
      expect(await opensAfter(tester, far: 500, last: -6), isTrue);
    });
    testWidgets('of a finger that went back near the open page opens', (
      tester,
    ) async {
      expect(await opensAfter(tester, far: 760, last: -24), isTrue);
    });
  });

  testWidgets('the finger turns back into the source, past it on a rubber '
      'band, and out again', (tester) async {
    final (:source, navigator: _) = await _show(tester);
    final mini = tester.getRect(_miniBar);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(0, -410), frames: 20);
    await finger.drag(const Offset(0, 500), frames: 20);
    await tester.pumpMotionFrames(30);
    expect(find.byKey(_page, skipOffstage: false), findsOneWidget);
    final back = _pageRect(tester);
    expect(back.width, moreOrLessEquals(mini.width, epsilon: 0.5));
    expect(back.top, greaterThan(mini.top + 10));
    expect(back.top, lessThan(mini.top + 90));
    await finger.drag(const Offset(0, -390), frames: 20);
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    expect(source.isHidden, isTrue);
  });

  testWidgets('under the finger the content, or the look over it, is whole '
      'wherever the finger rests', (tester) async {
    await _show(tester);
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -11), frames: 1);
    for (var i = 0; i < 20; i++) {
      await finger.drag(const Offset(0, -10), frames: 1);
      await tester.pumpMotionFrames(20);
      final alphas = [
        for (final layer in tester.layers.whereType<OpacityLayer>())
          layer.alpha!,
      ];
      // A whole one draws in no opacity layer.
      expect(alphas.length, lessThan(2), reason: 'at step $i: $alphas');
    }
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a pull that leans too far is none, and one the other way', (
    tester,
  ) async {
    await _show(tester);
    for (final way in const [Offset(60, -30), Offset(0, 60), Offset(60, 0)]) {
      final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
      await finger.drag(way, frames: 6);
      await finger.drag(const Offset(0, -100), frames: 6);
      expect(find.byKey(_page), findsNothing, reason: '$way');
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('a tap, Space, Enter and a screen reader open the page, and the '
      'source is one button', (tester) async {
    final handle = tester.ensureSemantics();
    final (:source, :navigator) = await _show(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ranunculus')),
      isSemantics(label: 'Ranunculus', isButton: true, hasTapAction: true),
    );
    Future<void> opens(Future<void> Function() act, String by) async {
      await act();
      await tester.pump();
      expect(find.byKey(_page), findsOneWidget, reason: by);
      await tester.settleMotion();
      expect(_pageRect(tester), _screen);
      navigator.currentState!.pop();
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing);
      expect(source.isHidden, isFalse);
    }

    await opens(() => tester.tap(_miniBar), 'a tap');
    await opens(
      () async => tester.semantics.tap(find.semantics.byLabel('Ranunculus')),
      'a screen reader',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
      await opens(() => tester.sendKeyEvent(key), key.keyLabel);
    }
    handle.dispose();
  });

  testWidgets('a control in the source keeps its tap and hands on a pull', (
    tester,
  ) async {
    var taps = 0;
    const pause = Key('pause');
    await _show(
      tester,
      child: Align(
        alignment: Alignment.centerRight,
        child: GlassButton(
          key: pause,
          onPressed: () => taps++,
          child: const Text('Pause'),
        ),
      ),
    );
    await tester.tap(find.byKey(pause));
    await tester.settleMotion();
    expect(taps, 1);
    expect(find.byKey(_page), findsNothing);
    final finger = await _Finger.down(
      tester,
      tester.getCenter(find.byKey(pause)),
    );
    await finger.drag(const Offset(0, -300));
    await finger.up();
    await tester.settleMotion();
    expect(taps, 1);
    expect(_pageRect(tester), _screen);
  });

  testWidgets('two fingers on a trackpad pull it open too', (tester) async {
    await _show(tester);
    final mini = tester.getRect(_miniBar);
    final fingers = await TrackpadFingers.down(tester, mini.center);
    await fingers.moveBy(const Offset(0, -300));
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    await fingers.lift();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
  });

  testWidgets('a list around the source keeps its own axis and leaves it the '
      'other', (tester) async {
    for (final (axis, opens) in [
      (Axis.vertical, false),
      (Axis.horizontal, true),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _show(
        tester,
        around: (home) => SingleChildScrollView(
          controller: scroll,
          scrollDirection: axis,
          child: SizedBox(width: 402, height: 1200, child: home),
        ),
        alignment: const Alignment(0, 0.2),
      );
      final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
      await finger.drag(const Offset(0, -260));
      expect(find.byKey(_page).evaluate().isNotEmpty, opens, reason: '$axis');
      expect(scroll.offset > 0, !opens, reason: '$axis');
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('what scrolls along the pull in the source keeps its swipes', (
    tester,
  ) async {
    for (final (what, build) in <(String, Widget Function(ScrollController))>[
      (
        'a list',
        (scroll) => ListView(
          controller: scroll,
          children: [for (var i = 0; i < 20; i++) Text('Line $i')],
        ),
      ),
      (
        'one box',
        (scroll) => SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [for (var i = 0; i < 20; i++) Text('Line $i')],
          ),
        ),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _show(tester, child: build(scroll));
      final at = tester.getCenter(_miniBar);
      final finger = await _Finger.down(tester, at);
      await finger.drag(const Offset(0, -100));
      expect(find.byKey(_page), findsNothing, reason: what);
      expect(scroll.offset, greaterThan(50), reason: what);
      await finger.up();
      await tester.settleMotion();
      scroll.jumpTo(0);
      await trackpadPan(tester, at, const Offset(0, -100));
      expect(find.byKey(_page), findsNothing, reason: '$what, a trackpad');
      expect(scroll.offset, greaterThan(50), reason: '$what, a trackpad');
    }
  });

  testWidgets('a pull toward the side, right to left', (tester) async {
    await _show(
      tester,
      pull: AxisDirection.right,
      alignment: Alignment.centerLeft,
      textDirection: TextDirection.rtl,
      child: const Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text('Ranunculus'),
      ),
      around: (home) => Padding(
        padding: const EdgeInsets.only(right: 332),
        child: home,
      ),
    );
    final mini = tester.getRect(_miniBar);
    expect(mini.right, 70);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(210, 0));
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).left, moreOrLessEquals(0, epsilon: 0.5));
    expect(
      tester.layers.whereType<ClipRRectLayer>().first.clipRRect!.right,
      moreOrLessEquals(mini.right + 200, epsilon: 1),
    );
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
  });

  testWidgets('with Reduce Motion the page follows the finger, and Back fades '
      'it out over the source in its place', (tester) async {
    final (:source, :navigator) = await _show(tester, reduceMotion: true);
    final mini = tester.getRect(_miniBar);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(0, -300));
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    expect(source.isHidden, isTrue);
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    navigator.currentState!.pop();
    await tester.pump();
    expect(source.isHidden, isFalse);
    await tester.pumpMotionFrames(4);
    expect(_pageRect(tester), _screen, reason: 'it fades in place');
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets(
    'with Reduce Motion the page below stands still as a finger opens '
    'a page over it and as that one fades out',
    (tester) async {
      final (source: _, :navigator) = await _show(tester, reduceMotion: true);
      final mini = tester.getRect(_miniBar);
      // The frames that show the page below, until a page covers it or is gone.
      Future<int> frames() async {
        var frames = 0;
        await tester.pumpMotionFrames(1);
        while (_miniBar.evaluate().isNotEmpty &&
            find.byKey(_page).evaluate().isNotEmpty) {
          expect(tester.getRect(_miniBar), mini, reason: 'frame $frames');
          await tester.pumpMotionFrames(1);
          frames++;
          expect(frames, lessThan(200));
        }
        return frames;
      }

      final finger = await _Finger.down(tester, mini.center);
      for (var pulled = 0; pulled < 300; pulled += 30) {
        await finger.drag(const Offset(0, -30));
        expect(tester.getRect(_miniBar), mini, reason: 'pulled $pulled');
      }
      await finger.up();
      expect(await frames(), greaterThan(10));
      await tester.settleMotion();
      expect(_pageRect(tester), _screen);
      navigator.currentState!.pop();
      expect(await frames(), greaterThan(10));
      expect(tester.getRect(_miniBar), mini);
    },
  );

  testWidgets('Back, a pop and a removal under the finger take the page back, '
      'and the finger moves nothing any more', (tester) async {
    for (final way in ['back', 'pop', 'remove']) {
      await tester.pumpWidget(const SizedBox());
      final (:source, :navigator) = await _show(tester);
      final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
      await finger.drag(const Offset(0, -400));
      switch (way) {
        case 'back':
          await tester.binding.handlePopRoute();
        case 'pop':
          navigator.currentState!.pop();
        case 'remove':
          navigator.currentState!.removeRoute(
            ModalRoute.of(tester.element(find.byKey(_page)))!,
          );
      }
      await tester.pump();
      await finger.drag(const Offset(0, -200));
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing, reason: way);
      expect(source.isHidden, isFalse, reason: way);
      await finger.up();
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing, reason: way);
      await tester.tap(_miniBar);
      await tester.settleMotion();
      expect(_pageRect(tester), _screen, reason: 'after $way');
    }
  });

  testWidgets('a page pushed over it under the finger keeps it below, open', (
    tester,
  ) async {
    final (source: _, :navigator) = await _show(tester);
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -100));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => const Text('Over')),
      ),
    );
    await finger.drag(const Offset(0, 80));
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Over'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
  });

  testWidgets('a PopScope of the page does not hold a page the finger never '
      'opened', (tester) async {
    var asked = 0;
    await _show(
      tester,
      onOpen: (source) => _player(
        source,
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (popped, _) => asked += popped ? 0 : 1,
          child: const Text('Player'),
        ),
      ),
    );
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -60), frames: 30);
    await tester.pumpMotionFrames(20);
    await finger.up();
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(asked, 0);
  });

  testWidgets('the source leaves the tree under the finger: the page goes', (
    tester,
  ) async {
    final shows = ValueNotifier(true);
    addTearDown(shows.dispose);
    await _show(
      tester,
      around: (home) => ValueListenableBuilder(
        valueListenable: shows,
        builder: (_, on, _) => on ? home : const SizedBox.expand(),
      ),
    );
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -300));
    shows.value = false;
    await tester.pump();
    await finger.drag(const Offset(0, -100));
    await finger.up();
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('the window turns under the finger: the page goes on between the '
      'source and the page as they are now', (tester) async {
    await _show(tester);
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -110));
    await tester.pumpMotionFrames(30);
    tester.view.physicalSize = Size(
      tester.view.physicalSize.height,
      tester.view.physicalSize.width,
    );
    await tester.pumpMotionFrames(30);
    expect(tester.getSize(find.byKey(_page)).height, isNot(874));
    await finger.drag(const Offset(0, -100));
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), const Rect.fromLTWH(0, 0, 874, 402));
  });

  testWidgets('a hero on both pages stays in its own', (tester) async {
    Widget hero(String name) => Hero(tag: 'cover', child: Text(name));
    final (source: _, :navigator) = await _show(
      tester,
      child: hero('small'),
      onOpen: (source) => _player(source, child: hero('large')),
    );
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -200));
    expect(tester.takeException(), isNull);
    expect(find.text('large'), findsOneWidget);
    await finger.up();
    await tester.settleMotion();
    expect(find.text('large').hitTestable(), findsOneWidget);
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(child: hero('next')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.settleMotion();
    expect(find.text('next'), findsOneWidget);
  });

  testWidgets('a full-screen page is pulled open the same way', (tester) async {
    final (:source, navigator: _) = await _show(
      tester,
      onOpen: (source) => glassFullScreenRoute<void>(
        source: source,
        builder: (_) => const SizedBox.expand(key: _page),
      ),
    );
    final mini = tester.getRect(_miniBar);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(0, -300));
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    expect(source.isHidden, isTrue);
  });

  for (final (name, child) in [
    ('a row', null),
    (
      'a glass button',
      const SizedBox.expand(
        child: GlassButton(onPressed: null, child: Text('Filters')),
      ),
    ),
  ]) {
    for (final reduceMotion in [false, true]) {
      testWidgets(
        'a sheet is pulled open out of $name, back and out again, and '
        'lands at its detent, Reduce Motion ${reduceMotion ? 'on' : 'off'}',
        (tester) async {
          final (:source, :navigator) = await _show(
            tester,
            reduceMotion: reduceMotion,
            child: child,
            onOpen: (source) => glassSheetRoute<void>(
              context: tester.element(_miniBar),
              source: source,
              detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
              builder: (_) => const SizedBox.expand(key: _page),
            ),
          );
          final mini = tester.getRect(_miniBar);
          final finger = await _Finger.down(tester, mini.center);
          await finger.drag(const Offset(0, -110));
          await tester.pumpMotionFrames(30);
          final motion = sheetMotion(tester);
          expect(motion.presence, PresenceStatus.opening);
          expect(
            motion.zoom!.rect.top,
            moreOrLessEquals(mini.top - 100, epsilon: 1),
          );
          expect(motion.dimming, inExclusiveRange(0.1, 0.9));
          expect(source.isHidden, isTrue);
          await finger.drag(const Offset(0, 100));
          await tester.pumpMotionFrames(30);
          expect(
            motion.zoom!.rect.width,
            moreOrLessEquals(mini.width, epsilon: 1),
          );
          expect(motion.dimming, lessThan(0.02));
          await finger.drag(const Offset(0, -200));
          await finger.up();
          await tester.settleMotion();
          expect(motion.presence, PresenceStatus.shown);
          expect(motion.zoom, isNull);
          expect(motion.height, motion.heights.first);
          expect(source.isHidden, !reduceMotion);
          navigator.currentState!.pop();
          await tester.settleMotion();
          expect(find.byKey(_page), findsNothing);
          expect(source.isHidden, isFalse);
          // A short pull takes it back.
          final short = await _Finger.down(tester, mini.center);
          await short.drag(const Offset(0, -80));
          await tester.pumpMotionFrames(10);
          await short.up();
          await tester.settleMotion();
          expect(find.byKey(_page), findsNothing);
          expect(source.isHidden, isFalse);
        },
      );
    }
  }

  testWidgets('a page that slides in opens by itself as the pull begins', (
    tester,
  ) async {
    await _show(
      tester,
      onOpen: (_) => GlassPageRoute<void>(
        builder: (_) => const SizedBox.expand(key: _page),
      ),
    );
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -60));
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
  });

  testWidgets("a tab bar's accessory is pulled open over the bar, from a tab "
      'whose page has a navigator of its own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          bottomAccessory: GlassZoomSource(
            source: source,
            pullToOpen: AxisDirection.up,
            openRoute: () => _player(source),
            child: const SizedBox.expand(
              key: _mini,
              child: Center(child: Text('Ranunculus')),
            ),
          ),
          tabs: [
            for (final name in ['Library', 'Radio'])
              GlassTab(
                id: name,
                label: Text(name),
                icon: const SizedBox.square(dimension: 20),
                builder: (_) => ListView(
                  children: [
                    for (var i = 0; i < 40; i++)
                      SizedBox(height: 44, child: Text('$name $i')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final mini = tester.getRect(_miniBar);
    final finger = await _Finger.down(tester, mini.center);
    await finger.drag(const Offset(0, -300));
    await tester.pumpMotionFrames(30);
    expect(_pageRect(tester).top, moreOrLessEquals(mini.top - 290, epsilon: 1));
    await finger.up();
    await tester.settleMotion();
    expect(_pageRect(tester), _screen);
    // And back by the drag that closes it.
    final back = await _Finger.down(tester, const Offset(200, 300));
    await back.drag(const Offset(0, 300));
    await back.up();
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(tester.getRect(_miniBar), mini);
  });

  testWidgets("the page's navigation bar waits for the release", (
    tester,
  ) async {
    await _show(
      tester,
      onOpen: (source) => GlassPageRoute<void>(
        source: source,
        builder: (_) => const GlassPageScaffold(
          key: _page,
          navigationBar: GlassNavigationBar(title: Text('Now Playing')),
          child: SizedBox.expand(),
        ),
      ),
    );
    final finger = await _Finger.down(tester, tester.getCenter(_miniBar));
    await finger.drag(const Offset(0, -100));
    await tester.pumpMotionFrames(40);
    expect(find.text('Now Playing').hitTestable(), findsNothing);
    await finger.drag(const Offset(0, -200));
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Now Playing'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
  });

  testWidgets('a source that no finger pulls leaves a button in it the touch, '
      'and a drag around it that takes no control none', (tester) async {
    final source = MotionSource();
    const button = Key('button');
    var dragged = false;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: InputRegion(
            interactions: [
              DragInteraction(
                axis: Axis.horizontal,
                onStart: (_) => dragged = true,
              ),
            ],
            child: GlassZoomSource(
              source: source,
              openRoute: () => _player(source),
              child: Align(
                heightFactor: 1,
                child: GlassButton(
                  key: button,
                  onPressed: () {},
                  child: const SizedBox(width: 200, child: Text('Play')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final finger = await _Finger.down(
      tester,
      tester.getCenter(find.byKey(button)),
    );
    await finger.drag(const Offset(-90, 0));
    expect(dragged, isFalse);
    await finger.up();
    await tester.settleMotion();
  });
}
