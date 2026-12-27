// The bars of a page that goes off a page of another kind, which has none: no
// other slot shows them, so the page stays for them, all the way out.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

GlassBarItem _words(String name) => GlassBarItem(
  key: ValueKey(name),
  label: Text(name),
  onPressed: () {},
);

Widget _glassPage(String name, {String? tool, VoidCallback? onTap}) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(name)),
      toolbar: tool == null ? null : GlassToolbar(items: [_words(tool)]),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(key: ValueKey(name), child: Text('$name page')),
      ),
    );

void main() {
  late GlobalKey<NavigatorState> navigator;
  late int taps;
  late Duration Function() now;
  setUp(() {
    navigator = GlobalKey();
    taps = 0;
  });

  void push(Route<void> route) =>
      unawaited(navigator.currentState!.push(route));

  Route<void> other({Duration fades = const Duration(milliseconds: 300)}) =>
      PageRouteBuilder<void>(
        reverseTransitionDuration: fades,
        pageBuilder: (_, _, _) => GestureDetector(
          onTap: () => taps++,
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  Future<void> show(
    WidgetTester tester, {
    required Widget home,
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
  }) async {
    now = pinDeviceTime(tester);
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        navigatorKey: navigator,
        textDirection: direction,
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: home,
      ),
    );
    await tester.settleMotion();
  }

  // A finger throws the page off: it is out some five frames later.
  Future<void> throwOff(WidgetTester tester, {bool rtl = false}) async {
    final step = Offset(rtl ? -40 : 40, 0);
    final finger = await tester.startGesture(Offset(rtl ? 397 : 5, 400));
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(step, timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    await finger.up(timeStamp: now());
  }

  // Where the toolbar's words stand in each frame until they have gone.
  Future<List<Rect>> toolFrames(WidgetTester tester) async {
    final frames = <Rect>[];
    final tool = find.text('Answer');
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      if (tool.evaluate().isEmpty) break;
      frames.add(tester.getRect(tool));
    }
    return frames;
  }

  for (final direction in TextDirection.values) {
    testWidgets('a toolbar goes as over a glass page, ${direction.name}', (
      tester,
    ) async {
      final gone = <List<Rect>>[];
      for (final below in [other(), null]) {
        await show(tester, home: _glassPage('Mail'), direction: direction);
        push(
          below ?? GlassPageRoute(builder: (_) => _glassPage('Letters')),
        );
        await tester.settleMotion();
        push(
          GlassPageRoute(builder: (_) => _glassPage('Letter', tool: 'Answer')),
        );
        await tester.settleMotion();
        await throwOff(tester, rtl: direction == TextDirection.rtl);
        gone.add(await toolFrames(tester));
        await tester.settleMotion();
        expect(find.text('Letter page'), findsNothing);
      }
      expect(gone.first.length, greaterThan(12));
      for (final (i, frame) in gone.first.indexed) {
        expect(gone.last[i], rectMoreOrLessEquals(frame, epsilon: 1e-3));
      }
    });
  }

  for (final reduceMotion in [false, true]) {
    testWidgets(
      'nothing of it goes in one frame'
      '${reduceMotion ? ' under Reduce Motion' : ''}',
      (tester) async {
        // With no glass page under it the bars go with the page that has them.
        for (final home in [
          _glassPage('Mail', tool: 'Write'),
          const ColoredBox(color: Color(0xFFFFFFFF)),
        ]) {
          await show(tester, home: home, reduceMotion: reduceMotion);
          if (home is GlassPageScaffold) push(other());
          await tester.settleMotion();
          push(
            GlassPageRoute(
              builder: (_) => _glassPage('Letter', tool: 'Answer'),
            ),
          );
          await tester.settleMotion();
          await throwOff(tester);
          final probe = GlassContinuityProbe(tester);
          await probe.pump(60);
          expect(probe.takeJumps(), isEmpty);
          expect(find.text('Letter page'), findsNothing);
        }
      },
    );
  }

  testWidgets('a page that its transition leaves in sight goes as over a glass '
      'page', (tester) async {
    final gone = <Object>[];
    for (final below in [
      other(),
      GlassPageRoute<void>(builder: (_) => _glassPage('Letters')),
    ]) {
      await show(tester, home: _glassPage('Mail'));
      push(below);
      await tester.settleMotion();
      push(
        GlassPageRoute(
          style: const GlassPageStyle(
            motion: GlassPresentationMotionStyle(
              transition: ContentTransition.pose(
                insert: MotionPose(offsetFraction: Offset(0.25, 0)),
              ),
              close: TimingCurve.linear(duration: 0.07),
            ),
          ),
          builder: (_) => _glassPage('Letter', tool: 'Answer'),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      navigator.currentState!.pop();
      await probe.pump(60);
      gone.add([
        for (final jump in probe.takeJumps())
          if (jump.widget.startsWith('"Letter page"')) '$jump',
      ]);
    }
    expect(gone.first, hasLength(1));
    expect(gone.first, gone.last);
  });

  testWidgets('a page with no toolbar is gone once it is out', (tester) async {
    for (final swiped in [false, true]) {
      final frames = <int>[];
      for (final below in [
        other(),
        GlassPageRoute<void>(builder: (_) => _glassPage('Letters')),
      ]) {
        await show(tester, home: _glassPage('Mail'));
        push(below);
        await tester.settleMotion();
        push(GlassPageRoute(builder: (_) => _glassPage('Letter')));
        await tester.settleMotion();
        swiped ? await throwOff(tester) : navigator.currentState!.pop();
        var frame = 0;
        while (find.text('Letter page').evaluate().isNotEmpty && frame < 90) {
          await tester.pump(glassPumpStep);
          frame++;
        }
        frames.add(frame);
      }
      expect(frames.first, closeTo(frames.last, 1));
      expect(frames.first, lessThan(40));
    }
  });

  testWidgets('the page below has the touches while the page stays', (
    tester,
  ) async {
    await show(tester, home: _glassPage('Mail'));
    push(other());
    await tester.settleMotion();
    push(GlassPageRoute(builder: (_) => _glassPage('Letter', tool: 'Answer')));
    await tester.settleMotion();
    await throwOff(tester);
    for (var i = 0; i < 7; i++) {
      await tester.pump(glassPumpStep);
    }
    expect(tester.getCenter(find.text('Letter page')).dx, greaterThan(602));
    await tester.tapAt(const Offset(200, 300));
    expect(taps, 1);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(navigator.currentState!.canPop(), isFalse);
    expect(find.text('Letter page'), findsNothing);
  });

  for (final gap in [1, 4, 7, 10, 13, 16]) {
    testWidgets('the bars go on from there as the page of another kind goes '
        '$gap frames after the finger', (tester) async {
      for (final fades in [300, 700]) {
        await show(tester, home: _glassPage('Mail', tool: 'Write'));
        push(other(fades: Duration(milliseconds: fades)));
        await tester.settleMotion();
        push(
          GlassPageRoute(builder: (_) => _glassPage('Letter', tool: 'Answer')),
        );
        await tester.settleMotion();
        await throwOff(tester);
        final probe = GlassContinuityProbe(tester);
        await probe.pump(gap);
        navigator.currentState!.pop();
        await probe.pump(90);
        expect(probe.takeJumps(), isEmpty, reason: '$fades ms');
        expect(find.text('Letter page'), findsNothing);
      }
    });
  }

  testWidgets('another page over it does not keep it', (tester) async {
    for (final next in [
      other,
      () => GlassPageRoute<void>(builder: (_) => _glassPage('Next')),
      () => GlassPageRoute<void>(
        builder: (_) => _glassPage('Next', tool: 'Send'),
      ),
    ]) {
      for (final gap in [0, 1, 6, 10]) {
        await show(tester, home: _glassPage('Mail'));
        push(other());
        await tester.settleMotion();
        push(
          GlassPageRoute(builder: (_) => _glassPage('Letter', tool: 'Answer')),
        );
        await tester.settleMotion();
        await throwOff(tester);
        for (var i = 0; i < gap; i++) {
          await tester.pump(glassPumpStep);
        }
        push(next());
        await tester.settleMotion();
        expect(find.text('Letter page', skipOffstage: false), findsNothing);
      }
    }
  });
}
