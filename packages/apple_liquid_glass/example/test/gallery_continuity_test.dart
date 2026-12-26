// Jumps the walk of gallery_walk_test.dart found in the pages of the gallery,
// each cut down to the touch that made it.

import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/components/alert_page.dart';
import 'package:apple_liquid_glass_example/components/page_control_page.dart';
import 'package:apple_liquid_glass_example/components/sheet_page.dart';
import 'package:apple_liquid_glass_example/components/switch_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/leaf_gauge.dart';
import 'package:apple_liquid_glass_example/greenhouse/pour_button.dart';
import 'package:apple_liquid_glass_example/looks/drop_search.dart';
import 'package:apple_liquid_glass_example/looks/leaf_dots.dart';
import 'package:apple_liquid_glass_example/moments/add_row_page.dart';
import 'package:apple_liquid_glass_example/moments/island_page.dart';
import 'package:apple_liquid_glass_example/moments/player_page.dart';
import 'package:apple_liquid_glass_example/scenes/lava_page.dart';
import 'package:apple_liquid_glass_example/scenes/lens_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens [page] drawn flat, and returns a probe that has read it at rest.
Future<GlassContinuityProbe> _open(
  WidgetTester tester,
  Widget page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GalleryApp(
      settings: const GallerySettings(renderer: GalleryRenderer.flat),
      home: Directionality(textDirection: direction, child: page),
    ),
  );
  await tester.pumpMotionFrames(60);
  final probe = GlassContinuityProbe(tester);
  await probe.pump(3);
  return probe;
}

extension on GlassContinuityProbe {
  Future<void> tap(Finder target) async {
    final finger = await tester.startGesture(tester.getCenter(target));
    await pump(3);
    await finger.up();
  }
}

Finder _label(String label) => find.bySemanticsLabel(label).first;

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a tapped button that becomes a row is seen all the way', (
    tester,
  ) async {
    final probe = await _open(tester, const AddRowPage());
    await probe.tap(_label('Add a row'));
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
  });

  for (final direction in TextDirection.values) {
    testWidgets('each row that is done fades where it stands, the last too '
        '(${direction.name})', (tester) async {
      final probe = await _open(
        tester,
        const AddRowPage(),
        direction: direction,
      );
      for (var i = 0; i < 4; i++) {
        await probe.tap(find.bySemanticsLabel(RegExp('^Done')).first);
        await probe.pump(60);
      }
      expect(find.bySemanticsLabel(RegExp('^Done')), findsNothing);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets('a player pulled past its end goes back from where it is let '
      'go of', (tester) async {
    await _open(tester, const PlayerPage());
    // As on a device, a touch has the time of the frames.
    Duration now() => Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    MotionClock.debugEngineNow = now;
    MotionClock.debugPointerClockOffset = () => Duration.zero;
    addTearDown(() {
      MotionClock.debugEngineNow = null;
      MotionClock.debugPointerClockOffset = null;
    });
    final finger = await tester.createGesture();
    await finger.down(const Offset(200, 810), timeStamp: now());
    for (var i = 1; i <= 64; i++) {
      await finger.moveBy(const Offset(0, -14), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    // Above that of the capsule it came out of.
    double name() => [
      for (final name in find.text('Harbors').evaluate())
        tester.getTopLeft(find.byWidget(name.widget)).dy,
    ].reduce(math.min);
    var last = name();
    expect(last, lessThan(700), reason: 'it is open');
    await finger.moveBy(const Offset(0, -14), timeStamp: now());
    await tester.pump(glassPumpStep);
    final speed = last - name();
    last = name();
    await finger.up(timeStamp: now());
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      expect(last - name(), lessThan(speed + 0.5), reason: 'frame $i');
      last = name();
    }
    // Taken there again, it stays there.
    await finger.down(const Offset(200, 780), timeStamp: now());
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(const Offset(0, -14), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    await finger.up(timeStamp: now());
    await tester.pump(glassPumpStep);
    last = name();
    final second = await tester.createGesture(pointer: 7);
    await second.down(const Offset(200, 780), timeStamp: now());
    for (var i = 0; i < 6; i++) {
      await second.moveBy(const Offset(0, -6), timeStamp: now());
      await tester.pump(glassPumpStep);
      expect((last - name()).abs(), lessThan(6), reason: 'frame $i');
      last = name();
    }
    await second.up(timeStamp: now());
  });

  testWidgets('the buttons under a status island stay in place as one turns '
      'from Start to End', (tester) async {
    final probe = await _open(tester, const IslandPage());
    await probe.tap(find.text('Start timer'));
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a status island that another one pushes aside changes what it '
      'says by and by', (tester) async {
    final probe = await _open(tester, const IslandPage());
    await probe.tap(find.text('Start timer'));
    await probe.pump(40);
    await probe.tap(find.text('Start call'));
    await probe.pump(2);
    // The timer's icon stands alone in a round island now, and goes with the
    // timer's time that was beside it.
    expect(find.byIcon(CupertinoIcons.timer_fill), findsNWidgets(2));
    await probe.pump(90);
    expect(find.byIcon(CupertinoIcons.timer_fill), findsOneWidget);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a player that a finger takes as it fades in under Reduce Motion '
      'goes on from where it stands', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
          disableAnimations: true,
          reduceMotion: true,
        );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final probe = await _open(tester, const PlayerPage());
    await probe.tap(_label('Harbors, Mira Lund'));
    await probe.pump(12);
    final finger = await tester.startGesture(const Offset(200, 480));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 6));
      await tester.pump(glassPumpStep);
      probe.sample(driven: 6);
    }
    await finger.up();
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the name of a player turns white by and by as it opens', (
    tester,
  ) async {
    await _open(tester, const PlayerPage());
    await tester.tap(_label('Harbors, Mira Lund'));
    await tester.pump(glassPumpStep);
    // The capsule's own name has the color of its place.
    double light() => [
      for (final name in tester.widgetList<Text>(find.text('Harbors')))
        name.style?.color?.r ?? 0.0,
    ].reduce(math.max);
    var last = light();
    expect(last, lessThan(0.1));
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      expect((light() - last).abs(), lessThan(0.5), reason: 'frame $i');
      last = light();
    }
    expect(last, 1);
  });

  testWidgets('the dots over the photos of the page control bench stand on a '
      'dark platter', (tester) async {
    await _open(tester, const PageControlPage());
    final control = find.byType(GlassPageControl).first;
    expect(
      GlassTraits.of(tester.element(control)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('a drop of the lamp grows and shrinks away', (tester) async {
    final probe = await _open(tester, const LavaPage());
    await probe.tap(_label('Add a drop'));
    await probe.pump(40);
    await probe.tap(_label('Take a drop'));
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a drop that runs against an end of its jar rounds by and by', (
    tester,
  ) async {
    final probe = await _open(tester, const LavaPage());
    for (final way in [1.0, -1.0, 1.0]) {
      final finger = await tester.startGesture(Offset(200, 437 - way * 150));
      for (var i = 0; i < 75; i++) {
        await finger.moveBy(Offset(0, way * 4));
        await probe.pump(1);
      }
      await finger.up();
      await probe.pump(100);
    }
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a lens goes from outline to outline, and a second one comes '
      'and goes', (tester) async {
    final probe = await _open(tester, const LensPage());
    for (final target in [
      find.text('Capsule'),
      find.text('Squircle'),
      _label('Add a lens'),
      find.text('Circle'),
      _label('Remove the second lens'),
    ]) {
      await probe.tap(target);
      // Before the last has come to rest.
      await probe.pump(12);
    }
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('water that starts to rise raises its waves by and by', (
    tester,
  ) async {
    final level = MotionValue<double>(0.38);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: LeafGauge(
            level: level,
            size: const Size(300, 320),
            child: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    withAnimation(
      const TimingCurve.linear(duration: 1),
      () => level.target = 1,
    );
    await probe.pump(20);
    withSpring(Spring.smooth, () => level.target = level.value);
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets("the sheet bench's button stays in place as its sheet opens", (
    tester,
  ) async {
    await _open(tester, const SheetPage());
    final button = find.text('Open the sheet');
    final at = tester.getCenter(button);
    expect(find.text('Raise it from here'), findsNothing);
    await tester.tap(button);
    await tester.settleMotion();
    expect(find.text('Raise it from here').hitTestable(), findsOneWidget);
    expect(tester.getCenter(button), at);
  });

  testWidgets('a leaf of a page control closes as the next one opens', (
    tester,
  ) async {
    final page = ValueNotifier(0);
    addTearDown(page.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: page,
            builder: (_, page, _) => RawGlassPageControl(
              count: 5,
              page: page,
              semanticLabel: 'Page',
              onChanged: (_) {},
              builder: (context, details) =>
                  LeafDots(details: details, color: const Color(0xFF7BE495)),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    for (final to in [1, 2, 0]) {
      page.value = to;
      await probe.pump(8);
    }
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('what a pill of the greenhouse says goes over into its card and '
      'back', (tester) async {
    final probe = await _open(tester, const GreenhousePage());
    await probe.tap(find.text('70%'));
    await probe.pump(1);
    expect(find.text('70%'), findsOneWidget);
    await probe.pump(120);
    expect(find.text('70%'), findsNothing);
    await probe.tap(_label('Close Light'));
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the reading of the greenhouse keeps its size as it fills up', (
    tester,
  ) async {
    final probe = await _open(tester, const GreenhousePage());
    double size() => tester.getRect(find.textContaining('%').first).height;
    final small = size();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PourButton)),
    );
    await probe.pump(300);
    await finger.up();
    expect(find.text('100%').hitTestable(), findsWidgets);
    expect(size(), small);
  });

  testWidgets('a search field keeps its text in place as its magnifier runs '
      'into it', (tester) async {
    final probe = await _open(
      tester,
      Center(
        child: SizedBox(
          width: 300,
          child: DropSearch(
            placeholder: 'Search plants',
            accent: const Color(0xFF2FA866),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await probe.tap(find.text('Search plants'));
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('an alert that goes with the page it was asked on leaves that '
      'alone', (tester) async {
    await _open(tester, const AlertPage());
    await tester.tap(find.text('Ask'));
    await tester.pumpMotionFrames(60);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpMotionFrames(3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sheet goes on under a finger once its page is gone', (
    tester,
  ) async {
    const under = Text('Under');
    await _open(tester, under);
    final navigator = Navigator.of(tester.element(find.byWidget(under)));
    final route = GlassPageRoute<void>(builder: (_) => const SheetPage());
    unawaited(navigator.push(route));
    await tester.settleMotion();
    await tester.tap(find.text('Open the sheet'));
    await tester.settleMotion();
    navigator.removeRoute(route);
    await tester.pumpMotionFrames(3);
    expect(find.byType(SheetPage), findsNothing);
    await tester.fling(find.text('Plants'), const Offset(0, -300), 1500);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('Plants'), findsOneWidget);
    Navigator.of(tester.element(find.text('Plants'))).pop();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });

  testWidgets("a bench's panel stays in place whatever its level's note says", (
    tester,
  ) async {
    await _open(tester, const SwitchPage());
    const GlassTestWindow('tall', size: Size(402, 1200)).apply(tester);
    await tester.settleMotion();
    double knobs() => tester.getTopLeft(find.text('Try it')).dy;
    final at = knobs();
    for (final level in ['Built as Style', 'Built as Parts', 'Built as iOS']) {
      await tester.tap(_label(level));
      await tester.settleMotion();
      expect(knobs(), at, reason: level);
      // A screen reader finds the note of that level alone.
      expect(
        find.bySemanticsLabel(RegExp('^Glass.*, over a sky')),
        level == 'Built as Parts' ? findsOneWidget : findsNothing,
      );
    }
  });
}
