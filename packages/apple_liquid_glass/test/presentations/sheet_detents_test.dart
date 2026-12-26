import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<void> _present(
  WidgetTester tester, {
  required List<GlassSheetDetent> detents,
  WidgetBuilder builder = sheetContent,
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  GlassSheetController? controller,
  ValueChanged<GlassSheetDetent>? onDetentChanged,
}) => presentSheet(
  tester,
  (context) => showGlassSheet<void>(
    context: context,
    builder: builder,
    detents: detents,
    initialDetent: initialDetent,
    largestUndimmedDetent: largestUndimmedDetent,
    controller: controller,
    onDetentChanged: onDetentChanged,
  ),
);

Widget _list(String name) => ListView.builder(
  itemCount: 40,
  itemBuilder: (context, i) => SizedBox(height: 50, child: Text('$name $i')),
);

void main() {
  testWidgets(
    'a sheet given other detents than fitted and then fitted again in '
    'one frame stands as tall as its content',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = GlassSheetController();
      addTearDown(controller.dispose);
      await _present(
        tester,
        detents: const [GlassSheetDetent.fitted],
        controller: controller,
        builder: (_) => const SizedBox(key: sheetContentKey, height: 260),
      );
      final fitted = sheetRect(tester);
      expect(fitted.height, lessThan(400));
      controller
        ..setDetents(const [GlassSheetDetent.medium])
        ..setDetents(const [GlassSheetDetent.fitted]);
      await tester.settleMotion();
      expect(sheetRect(tester), fitted);
    },
  );

  testWidgets('setDetents keeps the detent the sheet rests at by equality, '
      "else moves to the one asked for on the sheet's spring, else to the "
      'nearest by height, and largestUndimmedDetent reads back', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    var heard = 0;
    controller.addListener(() => heard++);
    final picked = <GlassSheetDetent>[];
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      initialDetent: GlassSheetDetent.large,
      controller: controller,
      onDetentChanged: picked.add,
    );
    final large = sheetRect(tester);
    const quarter = GlassSheetDetent.fraction(0.25);
    controller.setDetents(
      const [quarter, GlassSheetDetent.medium, GlassSheetDetent.large],
      largestUndimmedDetent: GlassSheetDetent.medium,
    );
    await tester.settleMotion();
    expect(controller.detent, GlassSheetDetent.large);
    expect(sheetRect(tester).top, moreOrLessEquals(large.top, epsilon: 0.01));
    expect(heard, 0);
    expect(controller.detents, const [
      quarter,
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]);
    expect(sheetOf(tester).largestUndimmedDetent, GlassSheetDetent.medium);

    controller.setDetents(
      const [quarter, GlassSheetDetent.medium],
      selected: quarter,
      largestUndimmedDetent: controller.largestUndimmedDetent,
    );
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    final moving = sheetRect(tester).top;
    expect(moving, greaterThan(large.top + 1));
    await tester.settleMotion();
    final low = sheetRect(tester).top;
    expect(moving, lessThan(low - 1));
    expect(controller.detent, quarter);
    expect(heard, 1);
    expect(picked, isEmpty);
    expect(controller.largestUndimmedDetent, GlassSheetDetent.medium);

    sheetOf(tester).setDetents(const [
      GlassSheetDetent.height(150),
      GlassSheetDetent.height(500),
    ]);
    await tester.settleMotion();
    expect(controller.detent, const GlassSheetDetent.height(150));
    expect(controller.largestUndimmedDetent, isNull);
    expect(picked, isEmpty);
  });

  testWidgets('setDetents twice in one frame ends at the second ones', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium],
      controller: controller,
    );
    controller
      ..setDetents(const [
        GlassSheetDetent.height(200),
        GlassSheetDetent.fraction(0.7),
      ])
      ..setDetents(const [GlassSheetDetent.large]);
    await tester.settleMotion();
    expect(controller.detent, GlassSheetDetent.large);
    expect(sheetRect(tester).top, moreOrLessEquals(62, epsilon: 0.5));
  });

  testWidgets('setDetents under a finger that holds the sheet: it is let go at '
      'the detent it stands at, and says so where that is another', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    final picked = <GlassSheetDetent>[];
    const both = [GlassSheetDetent.medium, GlassSheetDetent.large];
    await _present(
      tester,
      detents: const [GlassSheetDetent.large],
      controller: controller,
      onDetentChanged: picked.add,
    );
    final full = sheetRect(tester).top;
    for (final (by, at) in const [
      (30.0, GlassSheetDetent.large),
      (420.0, GlassSheetDetent.medium),
    ]) {
      controller.setDetents(const [GlassSheetDetent.large]);
      await tester.settleMotion();
      picked.clear();
      final finger = await tester.startGesture(Offset(200, full + 12));
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
      controller.setDetents(both);
      for (var gone = 20.0; gone < by; gone += 10) {
        await finger.moveBy(const Offset(0, 10));
        await tester.pump(glassPumpStep);
      }
      // Slow at its end, so that nothing throws it further: a finger that only
      // stops keeps the speed of its last moves.
      for (var i = 0; i < 2; i++) {
        await finger.moveBy(const Offset(0, 0.2));
        await tester.pump(glassPumpStep);
      }
      await finger.up();
      await tester.settleMotion();
      expect(controller.detent, at);
      expect(
        sheetRect(tester).top,
        at == GlassSheetDetent.large
            ? moreOrLessEquals(full, epsilon: 0.01)
            : greaterThan(full + 300),
      );
      expect(picked, [if (at != GlassSheetDetent.large) at]);
    }
  });

  testWidgets('a sheet over another that leaves its largest detent or goes '
      'back to it closes the band above it and opens it again', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    late BuildContext lower;
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      initialDetent: GlassSheetDetent.large,
      controller: controller,
      builder: (context) {
        lower = context;
        return sheetContent(context);
      },
    );
    unawaited(
      showGlassSheet<void>(
        context: lower,
        builder: (_) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await tester.settleMotion();
    double top() => tester.getRect(find.byKey(const Key('upper'))).top;
    expect(top(), moreOrLessEquals(72, epsilon: 0.5));
    controller.animateTo(GlassSheetDetent.medium);
    await tester.settleMotion();
    expect(top(), moreOrLessEquals(62, epsilon: 0.5));
    controller.animateTo(GlassSheetDetent.large);
    await tester.settleMotion();
    expect(top(), moreOrLessEquals(72, epsilon: 0.5));
  });

  testWidgets('a sheet over a docked one keeps the band above it in a window '
      'turned to over the keyboard', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    late BuildContext lower;
    const both = [GlassSheetDetent.medium, GlassSheetDetent.large];
    await _present(
      tester,
      detents: both,
      controller: controller,
      builder: (context) {
        lower = context;
        return sheetContent(context);
      },
    );
    unawaited(
      showGlassSheet<void>(
        context: lower,
        detents: both,
        builder: (_) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await tester.settleMotion();
    Future<void> frames(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(glassPumpStep);
      }
    }

    // The window turns as the lower sheet has just docked.
    controller.animateTo(GlassSheetDetent.large);
    await frames(14);
    tester.setGlassKeyboardInset(216);
    await frames(5);
    GlassTestWindows.iPadWindowSmallest.apply(tester);
    tester.setGlassKeyboardInset(216);
    await tester.settleMotion();
    expect(controller.detent, GlassSheetDetent.large);
    final tops = [
      for (final sheet in tester.widgetList<RawGlassSheet>(
        find.byType(RawGlassSheet, skipOffstage: false),
      ))
        sheet.motion.height,
    ];
    expect(tops.first - tops.last, moreOrLessEquals(20, epsilon: 0.01));
  });

  testWidgets('setDetents to fewer detents tells a screen reader the detent '
      'the sheet moves to', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    const low = GlassSheetDetent.height(200);
    await _present(
      tester,
      detents: const [low, GlassSheetDetent.medium, GlassSheetDetent.large],
      initialDetent: GlassSheetDetent.large,
      controller: controller,
    );
    SemanticsNode dragHandle() =>
        tester.getSemantics(find.bySemanticsLabel('Sheet grabber'));
    expect(dragHandle().value, 'Large');
    expect(dragHandle().decreasedValue, 'Medium');

    final heard = <GlassSheetDetent>[];
    controller.addListener(() => heard.add(controller.detent));
    controller.setDetents(const [low, GlassSheetDetent.medium]);
    expect(heard, const [GlassSheetDetent.medium]);
    await tester.settleMotion();
    expect(dragHandle().value, 'Medium');
    expect(dragHandle().increasedValue, isEmpty);
    expect(dragHandle().decreasedValue, isNotEmpty);
  });

  testWidgets('animateTo under a finger brings a sheet pulled half way down '
      'back, also to the detent it stands at', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      controller: controller,
    );
    final rest = sheetRect(tester);
    final finger = await tester.startGesture(
      sheetRect(tester).topCenter + const Offset(0, 60),
    );
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
    }
    expect(sheetRect(tester).top, greaterThan(rest.top + 150));
    controller.animateTo(GlassSheetDetent.medium);
    await tester.settleMotion();
    expect(sheetRect(tester).top, moreOrLessEquals(rest.top, epsilon: 0.1));
    await finger.up();
    await tester.settleMotion();
    expect(sheetRect(tester).top, moreOrLessEquals(rest.top, epsilon: 0.1));
  });

  group('a list that pulls the sheet', () {
    // A finger that pulls a sheet of the medium detent down by its list in
    // [steps] moves of 20 points.
    Future<TestGesture> pull(
      WidgetTester tester,
      WidgetBuilder builder, {
      int steps = 8,
    }) async {
      GlassTestWindows.iPhone.apply(tester);
      await _present(
        tester,
        detents: const [GlassSheetDetent.medium],
        builder: builder,
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('row 3')),
      );
      for (var i = 0; i < steps; i++) {
        await finger.moveBy(const Offset(0, 20));
        await tester.pump(glassPumpStep);
      }
      expect(sheetMotion(tester).isDragging, isTrue);
      expect(sheetMotion(tester).offset, greaterThan(steps * 20 - 40));
      return finger;
    }

    Widget rows({ScrollPhysics? physics}) => ListView.builder(
      physics: physics,
      itemCount: 40,
      itemExtent: 50,
      itemBuilder: (_, i) => Text('row $i'),
    );

    testWidgets('moves it as far as the finger moves', (tester) async {
      final finger = await pull(tester, (_) => rows());
      final at = sheetMotion(tester).offset;
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 15));
        await tester.pump(glassPumpStep);
      }
      expect(
        sheetMotion(tester).offset - at,
        moreOrLessEquals(150, epsilon: 1),
      );
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('returns it when the touch is cancelled, wherever it '
        'stands', (tester) async {
      final finger = await pull(tester, (_) => rows(), steps: 17);
      await finger.cancel();
      await tester.pump(glassPumpStep);
      expect(sheetMotion(tester).isDragging, isFalse);
      expect(sheetMotion(tester).isDismissing, isFalse);
      await tester.settleMotion();
      expect(sheetMotion(tester).presence, PresenceStatus.shown);
      expect(sheetMotion(tester).offset, 0);
    });

    testWidgets('takes it back up under the finger, and scrolls once the '
        'sheet is back where it rests', (tester) async {
      final finger = await pull(tester, (_) => rows());
      final at = sheetMotion(tester).offset;
      await finger.moveBy(const Offset(0, -60));
      await tester.pump(glassPumpStep);
      expect(sheetMotion(tester).isDragging, isTrue);
      expect(
        sheetMotion(tester).offset,
        moreOrLessEquals(at - 60, epsilon: 0.5),
      );
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(glassPumpStep);
      }
      expect(sheetMotion(tester).isDragging, isFalse);
      await finger.up();
      await tester.settleMotion();
      expect(sheetMotion(tester).presence, PresenceStatus.shown);
      expect(find.text('row 0'), findsNothing);
    });

    testWidgets('goes on with the pull when its scroll position is made anew', (
      tester,
    ) async {
      final physics = ValueNotifier<ScrollPhysics>(
        const ClampingScrollPhysics(),
      );
      addTearDown(physics.dispose);
      final finger = await pull(
        tester,
        (context) => ValueListenableBuilder(
          valueListenable: physics,
          builder: (_, physics, _) => rows(physics: physics),
        ),
        steps: 17,
      );
      final at = sheetMotion(tester).offset;
      physics.value = const BouncingScrollPhysics();
      await tester.pump(glassPumpStep);
      await tester.pump(glassPumpStep);
      expect(sheetMotion(tester).isDismissing, isFalse);
      await finger.moveBy(const Offset(0, -200));
      await tester.pump(glassPumpStep);
      expect(
        sheetMotion(tester).offset,
        moreOrLessEquals(at - 200, epsilon: 1),
      );
      await finger.up();
      await tester.settleMotion();
      expect(sheetMotion(tester).presence, PresenceStatus.shown);
    });

    testWidgets('lets it go at once when the app scrolls the list under the '
        'finger', (tester) async {
      late ScrollController controller;
      final finger = await pull(tester, (context) {
        controller = GlassSheet.scrollControllerOf(context);
        return rows();
      });
      unawaited(
        controller.animateTo(
          400,
          duration: const Duration(seconds: 5),
          curve: Curves.linear,
        ),
      );
      await tester.pump(glassPumpStep);
      expect(sheetMotion(tester).isDragging, isFalse);
      await tester.pumpMotionFrames(120);
      expect(controller.position.isScrollingNotifier.value, isTrue);
      expect(sheetMotion(tester).offset, moreOrLessEquals(0, epsilon: 0.05));
      await finger.up();
      await tester.settleMotion();
      expect(sheetMotion(tester).presence, PresenceStatus.shown);
    });

    for (final (name, take) in <(String, void Function(ValueNotifier<int>))>[
      ('replaces the list', (list) => list.value = 1),
      ('takes the list away', (list) => list.value = 2),
      ('scrolls the list', (list) => list.value = 3),
    ]) {
      testWidgets('returns it, wherever it stands, when the app $name under '
          'the finger', (tester) async {
        final list = ValueNotifier(0);
        addTearDown(list.dispose);
        final finger = await pull(
          tester,
          (context) => ValueListenableBuilder(
            valueListenable: list,
            builder: (context, shown, _) {
              if (shown == 3) {
                GlassSheet.scrollControllerOf(context).jumpTo(100);
              }
              return shown == 2
                  ? const SizedBox.expand()
                  : KeyedSubtree(key: ValueKey(shown % 3), child: rows());
            },
          ),
          steps: 17,
        );
        take(list);
        await tester.pump(glassPumpStep);
        await tester.pump(glassPumpStep);
        expect(sheetMotion(tester).isDragging, isFalse);
        expect(sheetMotion(tester).isDismissing, isFalse);
        await finger.moveBy(const Offset(0, 40));
        await tester.settleMotion();
        expect(sheetMotion(tester).presence, PresenceStatus.shown);
        expect(sheetMotion(tester).offset, 0);
        await finger.up();
        await tester.settleMotion();
        expect(sheetMotion(tester).presence, PresenceStatus.shown);
      });
    }

    testWidgets('lets it go when the list goes under the finger, and says '
        'where it settles', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final empty = ValueNotifier(false);
      addTearDown(empty.dispose);
      final picked = <GlassSheetDetent>[];
      await _present(
        tester,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        onDetentChanged: picked.add,
        builder: (context) => ValueListenableBuilder(
          valueListenable: empty,
          builder: (context, empty, _) => Column(
            children: [
              if (GlassSheet.of(context).detent == GlassSheetDetent.large)
                const Text('at large'),
              Expanded(child: empty ? const Text('empty') : rows()),
            ],
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('row 5')),
      );
      for (var i = 0; i < 15; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(glassPumpStep);
      }
      expect(sheetMotion(tester).isDragging, isTrue);
      empty.value = true;
      await tester.pump(glassPumpStep);
      expect(sheetMotion(tester).isDragging, isFalse);
      expect(picked, const [GlassSheetDetent.large]);
      await finger.up();
      await tester.settleMotion();
      expect(find.text('at large'), findsOneWidget);
    });
  });

  testWidgets('a bare vertical list in a sheet moves the sheet at its top', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (context) =>
          SizedBox.expand(key: sheetContentKey, child: _list('row')),
    );
    final rest = sheetRect(tester).top;
    final gesture = await tester.startGesture(Offset(201, rest + 120));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump(glassPumpStep);
    }
    expect(sheetRect(tester).top, greaterThan(rest + 60));
    await gesture.up();
    await tester.settleMotion();
  }, variant: const TargetPlatformVariant({.android, .iOS}));

  testWidgets('on a desktop two lists in a sheet attach to no primary '
      'controller, so a scroll intent from outside them stays disabled', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    late BuildContext outside;
    await _present(
      tester,
      detents: const [GlassSheetDetent.large],
      builder: (context) => Column(
        key: sheetContentKey,
        children: [
          Focus(
            autofocus: true,
            child: Builder(
              builder: (context) {
                outside = context;
                return const Text('title');
              },
            ),
          ),
          Expanded(
            child: PageView(
              allowImplicitScrolling: true,
              children: [_list('first'), _list('second')],
            ),
          ),
        ],
      ),
    );
    expect(find.text('second 0', skipOffstage: false), findsOneWidget);
    expect(
      Actions.maybeInvoke(
        outside,
        const ScrollIntent(direction: AxisDirection.down),
      ),
      isNull,
    );
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a custom detent reads its container and size classes, and one '
      'that turns inactive leaves the sheet at the nearest active detent '
      'until it comes back', (tester) async {
    GlassTestWindows.iPadPro11.apply(tester);
    final read = <GlassSheetDetentContext>[];
    final tall = GlassSheetDetent.custom((context) {
      read.add(context);
      return context.container.width > context.container.height ? null : 300;
    }, identifier: 'tall only');
    final picked = <GlassSheetDetent>[];
    await _present(
      tester,
      detents: [tall, GlassSheetDetent.medium, GlassSheetDetent.large],
      onDetentChanged: picked.add,
    );
    expect(read.last.horizontalSizeClass, GlassSizeClass.regular);
    expect(read.last.verticalSizeClass, GlassSizeClass.regular);
    expect(read.last.container, const Size(834, 1210));
    expect(sheetOf(tester).detent, tall);
    final portrait = sheetRect(tester).height;

    iPadWindow(const Size(1210, 834)).apply(tester);
    await tester.settleMotion();
    expect(sheetOf(tester).detent, GlassSheetDetent.medium);
    expect(sheetRect(tester).height, greaterThan(portrait + 50));

    GlassTestWindows.iPadPro11.apply(tester);
    await tester.settleMotion();
    expect(sheetOf(tester).detent, tall);
    expect(sheetRect(tester).height, moreOrLessEquals(portrait, epsilon: 0.5));
    expect(picked, isEmpty);
  });

  testWidgets('a finger that lifts on another of the detents set under it '
      'picks that one', (tester) async {
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    final picked = <GlassSheetDetent>[];
    await _present(
      tester,
      detents: const [GlassSheetDetent.height(120), GlassSheetDetent.medium],
      initialDetent: GlassSheetDetent.medium,
      controller: controller,
      onDetentChanged: picked.add,
    );
    final finger = await tester.startGesture(
      tester.getTopLeft(find.byType(RawGlassSheet)) + const Offset(200, 480),
    );
    await finger.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 16));
    // The medium detent was the second and is the first.
    controller.setDetents(const [
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.detent, GlassSheetDetent.medium);
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await tester.settleMotion();
    final motion = sheetMotion(tester);
    expect(motion.height, motion.heights.last);
    expect(controller.detent, GlassSheetDetent.large);
    expect(picked, [GlassSheetDetent.large]);
  });

  testWidgets('a resolver that changes its answer moves the sheet at '
      'invalidateDetents, not at the next unrelated rebuild', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var small = true;
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    final low = GlassSheetDetent.custom(
      (context) => small ? 200 : null,
      identifier: 'low',
    );
    await _present(
      tester,
      controller: controller,
      detents: [low, GlassSheetDetent.medium],
    );
    final before = sheetRect(tester);
    small = false;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.settleMotion();
    expect(sheetRect(tester), before);
    expect(controller.detent, low);
    controller.invalidateDetents();
    await tester.settleMotion();
    expect(controller.detent, GlassSheetDetent.medium);
    expect(sheetRect(tester).height, greaterThan(before.height + 100));
  });

  testWidgets("a custom detent follows another detent's value", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium],
      builder: (context) => const SizedBox.expand(key: sheetContentKey),
    );
    final medium = sheetRect(tester).height;
    Navigator.of(tester.element(find.byKey(sheetContentKey))).pop();
    await tester.settleMotion();
    await _present(
      tester,
      detents: [
        GlassSheetDetent.custom(
          (context) => context.resolvedValueOf(GlassSheetDetent.medium)! / 2,
          identifier: 'half the medium',
        ),
      ],
    );
    const bottom = 34 * 386 / 402;
    expect(
      sheetRect(tester).height - bottom,
      moreOrLessEquals((medium - bottom) / 2, epsilon: 0.5),
    );
  });

  testWidgets('a sheet whose every detent turns inactive reports it and keeps '
      'the heights it last resolved', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var active = true;
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    await _present(
      tester,
      controller: controller,
      detents: [
        GlassSheetDetent.custom(
          (context) => active ? 300 : null,
          identifier: 'while active',
        ),
      ],
    );
    final before = sheetRect(tester);
    active = false;
    controller.invalidateDetents();
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isFlutterError);
    await tester.settleMotion();
    expect(sheetRect(tester), before);
  });
}
