import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show ZoomSourceLook;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/device_time.dart';

// A square card that shows the middle of a photo, and a black page with the
// whole of it in its middle. A white line goes through the middle of the photo:
// where the zoom shows two photos, it shows two lines.

const _boundary = Key('boundary');
const _step = Duration(milliseconds: 8);
const _black = Color(0xFF000000);
const _square = Size.square(130);

class const _Photo({final Size size = const Size(600, 400), super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: const ColoredBox(
      color: Color(0xFF002040),
      child: Center(
        child: FractionallySizedBox(
          heightFactor: 0.06,
          child: ColoredBox(
            color: Color(0xFFFFFFFF),
            child: SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
}

enum const _Kind() {
  page,
  cover,
  sheet,

  /// A page out of the preview of the card's context menu.
  preview,
}

Future<NavigatorState> _show(
  WidgetTester tester, {
  bool marked = true,
  _Kind kind = _Kind.page,
  TextDirection textDirection = TextDirection.ltr,
  Color ground = _black,
  WidgetBuilder? page,
  ValueListenable<Size>? card,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  const photo = Center(child: FittedBox(child: _Photo()));
  const thumbnail = FittedBox(
    fit: BoxFit.cover,
    clipBehavior: Clip.hardEdge,
    child: _Photo(),
  );
  final corners = BorderRadius.circular(20);
  Widget build(BuildContext context) => ColoredBox(
    color: _black,
    child:
        page?.call(context) ??
        Center(
          child: AspectRatio(
            aspectRatio: 1.5,
            child: marked ? const GlassZoomTarget(child: photo) : photo,
          ),
        ),
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: GlassTestApp(
        navigatorKey: navigator,
        textDirection: textDirection,
        home: ColoredBox(
          color: ground,
          child: Align(
            alignment: const AlignmentDirectional(-0.8, 0.5),
            child: kind == _Kind.preview
                ? GlassContextMenu(
                    borderRadius: corners,
                    onPreviewPressed: (preview) => navigator.currentState!.push(
                      GlassPageRoute<void>(source: preview, builder: build),
                    ),
                    menuChildren: [
                      GlassMenuItem(title: 'Share', onPressed: () {}),
                    ],
                    child: SizedBox.fromSize(size: _square, child: thumbnail),
                  )
                : ValueListenableBuilder(
                    valueListenable:
                        card ?? const AlwaysStoppedAnimation(_square),
                    builder: (_, size, child) => GlassZoomSource(
                      key: ValueKey(size),
                      source: source,
                      backgroundColor: ground == _black ? _black : null,
                      borderRadius: corners,
                      child: SizedBox.fromSize(size: size, child: child),
                    ),
                    child: thumbnail,
                  ),
          ),
        ),
      ),
    ),
  );
  final state = navigator.currentState!;
  if (kind == _Kind.preview) {
    await tester.openGlassContextMenu(find.byType(GlassContextMenu));
    await tester.tapAt(tester.getCenter(find.byType(_Photo).last));
    await tester.pump();
    return state;
  }
  unawaited(
    state.push<void>(switch (kind) {
      _Kind.page => GlassPageRoute<void>(source: source, builder: build),
      _Kind.cover => glassFullScreenRoute<void>(
        source: source,
        builder: build,
      ),
      _Kind.sheet => glassSheetRoute<void>(
        context: state.context,
        source: source,
        builder: build,
      ),
      _Kind.preview => throw StateError('pushed by its menu'),
    }),
  );
  return state;
}

RRect? _container(WidgetTester tester) => tester.layers
    .whereType<ClipRRectLayer>()
    .map((layer) => layer.clipRRect!)
    .singleOrNull;

// How many pixels of the zoom's container are green, as nothing in it is. Of a
// page that [lands] in its card those under the look alone count: beside it the
// page goes, and what lies below shows through that.
Future<int> _greenPixels(WidgetTester tester, {bool lands = false}) async {
  final container = _container(tester)?.deflate(1);
  if (container == null) return 0;
  final way = (container.width - _square.width) / (402 - _square.width);
  final look = lands && way < 0.75
      ? tester.getRect(find.byType(ZoomSourceLook)).deflate(1)
      : container.outerRect;
  final app =
      tester
              .renderObject<RenderRepaintBoundary>(find.byKey(_boundary))
              .debugLayer!
          as OffsetLayer;
  final image = await imageNextTask(
    tester,
    () => app.toImage(Offset.zero & const Size(402, 874)),
  );
  try {
    final pixels = await readPixels(tester, image);
    var green = 0;
    for (var y = 0; y < 874; y++) {
      for (var x = 0; x < 402; x++) {
        final at = Offset(x + 0.5, y + 0.5);
        if (!container.contains(at) || !look.contains(at)) continue;
        final color = pixels.rgbaAt(x, y);
        if (color.g > color.b + 8) green++;
      }
    }
    return green;
  } finally {
    image.dispose();
  }
}

// How many white lines the zoom's container shows down its middle, or null
// where the page is not drawn in one.
Future<int?> _lines(WidgetTester tester) async {
  final container = _container(tester);
  if (container == null) return null;
  final app =
      tester
              .renderObject<RenderRepaintBoundary>(find.byKey(_boundary))
              .debugLayer!
          as OffsetLayer;
  final image = await imageNextTask(
    tester,
    () => app.toImage(
      Rect.fromLTWH(container.center.dx.floorToDouble(), 0, 1, 874),
    ),
  );
  try {
    final pixels = await readPixels(tester, image);
    var lines = 0;
    var inLine = false;
    for (
      var y = container.top.ceil().clamp(0, 874);
      y < container.bottom.floor().clamp(0, 874);
      y++
    ) {
      final white = pixels.rgbaAt(0, y).r > 50;
      if (white && !inLine) lines++;
      inLine = white;
    }
    return lines;
  } finally {
    image.dispose();
  }
}

// The numbers of lines the frames show from now until the zoom is over.
Future<Set<int>> _watch(WidgetTester tester) async {
  final seen = <int>[];
  for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(_step);
    if (await _lines(tester) case final lines?) seen.add(lines);
  }
  expect(seen, hasLength(greaterThan(20)));
  return seen.toSet();
}

void main() {
  testWidgets('a photo in the middle of a page out of its card shows twice '
      'where nothing says that it is the photo of the card', (tester) async {
    final navigator = await _show(tester, marked: false);
    expect(await _watch(tester), contains(2));
    navigator.pop();
    expect(await _watch(tester), contains(2));
  });

  for (final kind in [_Kind.page, _Kind.cover, _Kind.preview]) {
    for (final textDirection in TextDirection.values) {
      testWidgets('one in a GlassZoomTarget shows once as a ${kind.name} opens '
          'and goes back, ${textDirection.name}', (tester) async {
        final navigator = await _show(
          tester,
          kind: kind,
          textDirection: textDirection,
        );
        expect(await _watch(tester), {1});
        expect(
          tester.getRect(find.byType(GlassZoomTarget)),
          rectMoreOrLessEquals(const Rect.fromLTWH(0, 303, 402, 268)),
        );
        navigator.pop();
        expect(await _watch(tester), {1});
        expect(find.byType(GlassZoomTarget), findsNothing);
      });
    }
  }

  for (final photo in const [Size(600, 400), Size(400, 600)]) {
    testWidgets('one that fills the page goes back to its card with nothing '
        'below the zoom showing through, $photo', (tester) async {
      final navigator = await _show(
        tester,
        ground: const Color(0xFF00FF00),
        page: (_) => SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.antiAlias,
            child: GlassZoomTarget(child: _Photo(size: photo)),
          ),
        ),
      );
      await tester.settleMotion();
      navigator.pop();
      var frames = 0;
      for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
        await tester.pump(_step);
        if (_container(tester) == null) continue;
        frames++;
        expect(
          await _greenPixels(tester, lands: true),
          0,
          reason: 'frame $i',
        );
      }
      expect(frames, greaterThan(20));
    });
  }

  // The card shows all of the photo, what lies beyond the page's edge too.
  const square = Size(402, 400);
  const tall = Size(402, 874);
  for (final (way, kind, photo) in [
    (
      'a little above',
      _Kind.page,
      const Offset(0, -60) & square,
    ),
    (
      'half above',
      _Kind.page,
      const Offset(0, -240) & square,
    ),
    (
      'half above',
      _Kind.cover,
      const Offset(0, -240) & square,
    ),
    (
      'below',
      _Kind.page,
      const Offset(0, 640) & square,
    ),
    ('left of', _Kind.page, const Offset(-200, 0) & tall),
    (
      'right of',
      _Kind.page,
      const Offset(200, 0) & tall,
    ),
  ]) {
    for (final early in [false, true]) {
      testWidgets('one that goes $way a ${kind.name} goes back to its card '
          'with nothing below the zoom showing through'
          '${early ? ', from before that is in' : ''}', (tester) async {
        final navigator = await _show(
          tester,
          kind: kind,
          ground: const Color(0xFF00FF00),
          card: AlwaysStoppedAnimation(
            applyBoxFit(BoxFit.contain, photo.size, _square).destination,
          ),
          page: (_) => ClipRect(
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: photo,
                  child: const GlassZoomTarget(
                    child: ColoredBox(color: Color(0xFF002040)),
                  ),
                ),
              ],
            ),
          ),
        );
        if (early) {
          for (var i = 0; i < 30; i++) {
            await tester.pump(_step);
          }
        } else {
          await tester.settleMotion();
        }
        navigator.pop();
        var frames = 0;
        for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
          await tester.pump(_step);
          if (_container(tester) == null) continue;
          frames++;
          expect(
            await _greenPixels(tester, lands: true),
            0,
            reason: 'frame $i',
          );
        }
        expect(frames, greaterThan(20));
      });
    }
  }

  for (final (kind, direction) in const [
    (_Kind.page, TextDirection.ltr),
    (_Kind.page, TextDirection.rtl),
    (_Kind.cover, TextDirection.ltr),
  ]) {
    testWidgets('one that is wider than its page keeps its sides as it opens, '
        'as a ${kind.name} ${direction.name}', (tester) async {
      await _show(
        tester,
        kind: kind,
        textDirection: direction,
        ground: const Color(0xFF00FF00),
        page: (_) => const SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.antiAlias,
            child: GlassZoomTarget(child: _Photo()),
          ),
        ),
      );
      final green = <int>[];
      for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
        await tester.pump(_step);
        if (_container(tester) == null) continue;
        green.add(await _greenPixels(tester));
      }
      expect(green, hasLength(greaterThan(20)));
      expect(green, everyElement(0));
    });
  }

  // A photo cut at whole pixels leaves a part of one to the ground, as one cut
  // softly does where the engine softens a fill by its distance to the edge
  // (Impeller on desktops, not in flutter_tester).
  for (final kind in [_Kind.page, _Kind.cover]) {
    testWidgets('one that is wider than its page shows no line of the ground '
        'of a ${kind.name} at its edges on the way', (tester) async {
      final navigator = await _show(
        tester,
        kind: kind,
        page: (_) => const ColoredBox(
          color: Color(0xFF00FF00),
          child: SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: GlassZoomTarget(child: _Photo()),
            ),
          ),
        ),
      );
      for (final back in [false, true]) {
        if (back) navigator.pop();
        final green = <int>[];
        for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
          await tester.pump(_step);
          if (_container(tester) == null) continue;
          green.add(await _greenPixels(tester));
        }
        expect(green, hasLength(greaterThan(20)));
        expect(green, everyElement(0), reason: back ? 'back' : 'in');
      }
    });
  }

  testWidgets('a page as wide as the look of its source shows to its sides', (
    tester,
  ) async {
    final card = ValueNotifier(const Size(137, 90));
    addTearDown(card.dispose);
    await _show(
      tester,
      card: card,
      page: (_) => const RepaintBoundary(child: ColoredBox(color: _black)),
    );
    var frames = 0;
    for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
      await tester.pump(_step);
      if (_container(tester) == null) continue;
      frames++;
      expect(
        tester.layers.whereType<ClipRectLayer>(),
        isEmpty,
        reason: 'frame $i',
      );
    }
    expect(frames, greaterThan(20));
  });

  for (final size in const [Size(260, 80), Size(80, 160)]) {
    testWidgets('it shows once as a card of $size takes the place of the one '
        'the page came out of', (tester) async {
      final card = ValueNotifier(_square);
      addTearDown(card.dispose);
      final navigator = await _show(tester, card: card);
      await tester.settleMotion();
      navigator.pop();
      for (var i = 0; i < 12; i++) {
        await tester.pump(_step);
        expect(await _lines(tester), 1, reason: 'frame $i');
      }
      card.value = size;
      expect(await _watch(tester), {1});
    });
  }

  testWidgets('it shows once as a finger throws the page away', (tester) async {
    await _show(tester);
    await tester.settleMotion();
    final now = pinDeviceTime(tester);
    final finger = await tester.createGesture();
    await finger.down(const Offset(200, 300), timeStamp: now());
    for (var i = 0; i < 24; i++) {
      await finger.moveBy(const Offset(1, 9), timeStamp: now());
      await tester.pump(_step);
      expect(await _lines(tester), anyOf(isNull, 1), reason: 'move $i');
    }
    await finger.up(timeStamp: now());
    expect(await _watch(tester), {1});
    expect(find.byType(GlassZoomTarget), findsNothing);
  });

  testWidgets('it shows once and still as Reduce Motion fades the page', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final navigator = await _show(tester);
    final photo = find.byType(GlassZoomTarget);
    await tester.pump(_step);
    await tester.pump(_step);
    final at = tester.getRect(photo);
    for (final pop in [false, true]) {
      if (pop) navigator.pop();
      for (var i = 0; i < 200 && tester.binding.hasScheduledFrame; i++) {
        await tester.pump(_step);
        if (photo.evaluate().isNotEmpty) expect(tester.getRect(photo), at);
      }
    }
    expect(photo, findsNothing);
  });

  for (final turning in [false, true]) {
    testWidgets('of the photos of a pager ${turning ? 'that still turns' : ''} '
        'the zoom goes by the one that shows most', (
      tester,
    ) async {
      final pages = PageController();
      addTearDown(pages.dispose);
      final navigator = await _show(
        tester,
        page: (_) => PageView(
          controller: pages,
          pageSnapping: turning,
          children: [
            for (final size in const [Size(600, 400), Size(400, 600)])
              Center(
                child: GlassZoomTarget(
                  child: FittedBox(
                    child: _Photo(key: ValueKey(size), size: size),
                  ),
                ),
              ),
          ],
        ),
      );
      await tester.settleMotion();
      pages.jumpTo(300);
      await tester.pump();
      navigator.pop();
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(_step);
        if (find.byType(GlassZoomTarget).evaluate().isEmpty) break;
        final photo = tester.getRect(
          find.byKey(const ValueKey(Size(400, 600))),
        );
        final look = tester.getRect(
          find.descendant(
            of: find.byType(ZoomSourceLook),
            matching: find.byType(FittedBox),
          ),
        );
        expect(look.width, closeTo(look.height, 0.01));
        expect(look.width, closeTo(photo.width, 0.01));
        expect(
          look.center,
          offsetMoreOrLessEquals(photo.center, epsilon: 0.01),
          reason: 'frame $frame',
        );
      }
      await tester.settleMotion();
      expect(find.byType(GlassZoomTarget), findsNothing);
    });
  }

  testWidgets('a photo that is laid out only as the page opens is met on the '
      'way with no jump', (tester) async {
    final loaded = ValueNotifier(false);
    addTearDown(loaded.dispose);
    await _show(
      tester,
      page: (_) => ValueListenableBuilder(
        valueListenable: loaded,
        builder: (_, loaded, _) => Center(
          child: GlassZoomTarget(
            child: loaded
                ? const FittedBox(child: _Photo())
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    await probe.pump(6);
    loaded.value = true;
    await probe.pump(80);
    expect(
      probe.takeJumps().where((jump) => !'$jump'.contains('appears')),
      isEmpty,
    );
  });

  testWidgets('it does nothing in a sheet', (tester) async {
    final navigator = await _show(tester, kind: _Kind.sheet);
    await tester.settleMotion();
    expect(find.byType(GlassZoomTarget), findsOneWidget);
    navigator.pop();
    await tester.settleMotion();
    expect(find.byType(GlassZoomTarget), findsNothing);
  });
}
