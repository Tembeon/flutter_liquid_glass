import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/device_time.dart';

// What shows through the zoom while the source's look and the page crossfade: a
// white page out of a white card, over a red feed.

const _white = Color(0xFFFFFFFF);
const _boundary = Key('boundary');
const _page = Key('page');
const _card = Size(300, 120);
const _step = Duration(milliseconds: 8);

typedef _Feed = ({
  GlobalKey<NavigatorState> navigator,
  Finder source,
  // Builds the card anew, as a lazy list does whose row went and came back.
  VoidCallback renew,
});

Future<_Feed> _show(
  WidgetTester tester, {
  GlassRenderer renderer = const FlatGlassRenderer(),
  Color? background = _white,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  final turn = ValueNotifier(0);
  addTearDown(turn.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: GlassTestApp(
        navigatorKey: navigator,
        renderer: renderer,
        home: ColoredBox(
          color: const Color(0xFFD02020),
          child: Align(
            alignment: const Alignment(0, 0.6),
            child: ValueListenableBuilder(
              valueListenable: turn,
              builder: (context, turn, _) => GlassZoomSource(
                key: ValueKey(turn),
                source: source,
                backgroundColor: background,
                pullToOpen: AxisDirection.up,
                openRoute: () => GlassPageRoute<void>(
                  source: source,
                  builder: (_) => const ColoredBox(key: _page, color: _white),
                ),
                child: SizedBox.fromSize(
                  size: _card,
                  child: const ColoredBox(color: _white),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return (
    navigator: navigator,
    source: find.byType(GlassZoomSource),
    renew: () => turn.value++,
  );
}

// What the page and the look that comes over it let through together, a 40th at
// most, where nothing else is known of the source.
const _hardly = 248;

// The least green down the middle of the zoom's container, or null while the
// page is not drawn in one: as far as the look reaches in it, where nothing
// else is known of its source and the page is not [whole], as it is until it
// goes from beside the look.
Future<int?> _leastGreen(WidgetTester tester, {bool whole = false}) async {
  final container = tester.layers
      .whereType<ClipRRectLayer>()
      .map((layer) => layer.clipRRect!)
      .singleOrNull;
  if (container == null) return null;
  final source = tester.widget<GlassZoomSource>(
    find.byType(GlassZoomSource, skipOffstage: false),
  );
  final landed = container.height < _card.height + 0.75 * 874;
  final filled = source.backgroundColor == null && !(whole && !landed)
      ? math.min(
          container.height,
          container.width * _card.height / _card.width,
        )
      : container.height;
  final top = math.max(0, container.top).ceil() + 1;
  final bottom = math.min(874, container.top + filled);
  final strip =
      tester
              .renderObject<RenderRepaintBoundary>(find.byKey(_boundary))
              .debugLayer!
          as OffsetLayer;
  final image = await imageNextTask(
    tester,
    () => strip.toImage(
      Rect.fromLTWH(container.center.dx.floorToDouble(), 0, 2, 874),
    ),
  );
  try {
    final pixels = await readPixels(tester, image);
    return [
      for (var y = top; y < bottom.floor() - 1; y++) pixels.rgbaAt(0, y).g,
    ].reduce(math.min);
  } finally {
    image.dispose();
  }
}

Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final strip =
      tester
              .renderObject<RenderRepaintBoundary>(find.byKey(_boundary))
              .debugLayer!
          as OffsetLayer;
  final image = await imageNextTask(
    tester,
    () => strip.toImage(at & const Size(1, 1)),
  );
  try {
    final (:r, :g, :b, a: _) = (await readPixels(tester, image)).rgbaAt(0, 0);
    return Color.fromARGB(255, r, g, b);
  } finally {
    image.dispose();
  }
}

// The least green the container shows from now until the zoom is over.
Future<int> _watch(WidgetTester tester, {bool whole = false}) async {
  var least = 255;
  var frames = 0;
  for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(_step);
    if (await _leastGreen(tester, whole: whole) case final green?) {
      frames++;
      least = math.min(least, green);
    }
  }
  expect(frames, greaterThan(20), reason: 'a zoom draws its container');
  return least;
}

Future<void> _pull(
  WidgetTester tester,
  _Feed feed,
  Duration Function() now,
  Iterable<double> moves,
) async {
  final gesture = await tester.createGesture();
  await gesture.down(tester.getCenter(feed.source), timeStamp: now());
  for (final by in moves) {
    await gesture.moveBy(Offset(0, by), timeStamp: now());
    await tester.pump(_step);
  }
  for (var i = 0; i < 20; i++) {
    await tester.pump(_step);
  }
  await gesture.up(timeStamp: now());
}

void main() {
  for (final (name, renderer) in [
    ('flat glass', const FlatGlassRenderer()),
    ('liquid glass', const LiquidGlassRenderer()),
  ]) {
    testWidgets('a white page out of a white card shows nothing of the red '
        'feed under them, $name', (tester) async {
      final feed = await _show(tester, renderer: renderer);
      await tester.tap(feed.source);
      expect(await _watch(tester), greaterThan(250), reason: 'it opens');
      feed.navigator.currentState!.pop();
      expect(await _watch(tester), greaterThan(250), reason: 'it goes back');
      expect(find.byKey(_page), findsNothing);
    }, skip: name == 'liquid glass' && skipWithoutCopies);
  }

  testWidgets('hardly does one out of a card that says nothing of its '
      'background, where the card is drawn, and all over it as it sets off '
      'back', (tester) async {
    final feed = await _show(tester, background: null);
    await tester.tap(feed.source);
    expect(await _watch(tester), greaterThan(250), reason: 'it opens');
    feed.navigator.currentState!.pop();
    expect(await _watch(tester, whole: true), greaterThan(_hardly));
  });

  testWidgets('hardly does one that a finger drags away', (tester) async {
    final feed = await _show(tester, background: null);
    await tester.tap(feed.source);
    await tester.settleMotion();
    final now = pinDeviceTime(tester);
    final gesture = await tester.createGesture();
    await gesture.down(const Offset(200, 300), timeStamp: now());
    for (var i = 0; i < 40; i++) {
      await gesture.moveBy(const Offset(0, 8), timeStamp: now());
      await tester.pump(_step);
    }
    await gesture.up(timeStamp: now());
    expect(await _watch(tester, whole: true), greaterThan(_hardly));
    expect(find.byKey(_page), findsNothing);
  });

  for (final frames in [1, 6, 12, 20]) {
    testWidgets('hardly does one whose card is built anew $frames frames into '
        'the way back', (tester) async {
      final feed = await _show(tester, background: null);
      await tester.tap(feed.source);
      await tester.settleMotion();
      feed.navigator.currentState!.pop();
      for (var i = 0; i < frames; i++) {
        await tester.pump(_step);
      }
      feed.renew();
      expect(await _watch(tester), greaterThan(_hardly));
    });
  }

  testWidgets('hardly does one whose card is built anew again and again on the '
      'way back', (tester) async {
    final feed = await _show(tester, background: null);
    await tester.tap(feed.source);
    await tester.settleMotion();
    feed.navigator.currentState!.pop();
    for (var i = 0; i < 24; i++) {
      await tester.pump(_step);
      if (i % 4 == 0) feed.renew();
      expect(await _leastGreen(tester) ?? 255, greaterThan(_hardly));
    }
    expect(await _watch(tester), greaterThan(_hardly));
  });

  testWidgets('nor does one a finger pulled open, as it opens and as it is '
      'popped', (tester) async {
    final feed = await _show(tester);
    final now = pinDeviceTime(tester);
    await _pull(tester, feed, now, [for (var i = 0; i < 40; i++) -10]);
    expect(await _watch(tester), greaterThan(250), reason: 'it opens');
    expect(find.byKey(_page), findsOneWidget);
    feed.navigator.currentState!.pop();
    expect(await _watch(tester), greaterThan(250), reason: 'it goes back');
    expect(find.byKey(_page), findsNothing);
  });

  for (final travel in [40, 90, 140]) {
    testWidgets('nor does one a finger pulled $travel points and let go back', (
      tester,
    ) async {
      final feed = await _show(tester);
      final now = pinDeviceTime(tester);
      await _pull(tester, feed, now, [for (var i = 0; i < travel; i += 5) -5]);
      expect(await _watch(tester), greaterThan(248));
      expect(find.byKey(_page), findsNothing);
    });
  }

  testWidgets('the page grows on the background of the source that shows the '
      'look now: of the one below again once the one over it has gone', (
    tester,
  ) async {
    const below = Color(0xFF30B050);
    const over = Color(0xFF3050D0);
    GlassTestWindows.iPhone.apply(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    final navigator = GlobalKey<NavigatorState>();
    final source = MotionSource();
    final covered = ValueNotifier(true);
    addTearDown(covered.dispose);
    Widget card(Color background) => GlassZoomSource(
      source: source,
      backgroundColor: background,
      child: SizedBox.fromSize(size: _card),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: GlassTestApp(
          navigatorKey: navigator,
          home: Center(
            child: ValueListenableBuilder(
              valueListenable: covered,
              builder: (context, covered, _) => Stack(
                children: [card(below), if (covered) card(over)],
              ),
            ),
          ),
        ),
      ),
    );
    Future<Color> grownOn() async {
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            source: source,
            builder: (_) => const SizedBox.expand(),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(_step);
      }
      final container = tester.layers
          .whereType<ClipRRectLayer>()
          .map((layer) => layer.clipRRect!)
          .single;
      final color = await _pixel(tester, container.center);
      navigator.currentState!.pop();
      await tester.settleMotion();
      return color;
    }

    expect(await grownOn(), over);
    covered.value = false;
    await tester.settleMotion();
    expect(await grownOn(), below);
  });
}
