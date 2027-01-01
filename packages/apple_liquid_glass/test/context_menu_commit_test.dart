import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _held = Key('held');
const _page = Key('page');

Widget _app({
  required ValueChanged<MotionSource> onPreviewPressed,
  WidgetBuilder? previewBuilder,
  BorderRadius corners = BorderRadius.zero,
}) => GlassTestApp(
  home: ColoredBox(
    color: const Color(0xFFF2F2F7),
    child: Align(
      alignment: const Alignment(0, -0.5),
      child: GlassContextMenu(
        onPreviewPressed: onPreviewPressed,
        previewBuilder: previewBuilder,
        borderRadius: corners,
        menuChildren: [
          GlassMenuItem(title: 'Copy', onPressed: () {}),
          GlassMenuItem(title: 'Share', onPressed: () {}),
        ],
        child: ClipRSuperellipse(
          borderRadius: corners,
          child: const SizedBox(
            key: _held,
            width: 120,
            height: 80,
            child: ColoredBox(color: Color(0xFF3478F6)),
          ),
        ),
      ),
    ),
  ),
);

Future<Rect> _open(WidgetTester tester) async {
  await tester.openGlassContextMenu(find.byKey(_held));
  expect(find.text('Copy').hitTestable(), findsOneWidget);
  return tester.getRect(find.byKey(_held).last);
}

// The corners of what a page zooms in, or null once it stands.
double? _zoomCorners(WidgetTester tester) => tester.layers
    .whereType<ClipRRectLayer>()
    .map((layer) => layer.clipRRect!.tlRadiusX)
    .singleOrNull;

void main() {
  testWidgets('a tap on the preview of a menu whose app pushes a page with '
      'it commits: the menu goes at once and the page grows out of the '
      'preview to the screen, and popped it zooms back into the held view', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    late NavigatorState navigator;
    var presses = 0;
    await tester.pumpWidget(
      _app(
        onPreviewPressed: (preview) {
          presses++;
          navigator.push(
            GlassPageRoute<void>(
              source: preview,
              builder: (_) => const ColoredBox(
                key: _page,
                color: Color(0xFFFFFFFF),
                child: SizedBox.expand(),
              ),
            ),
          );
        },
      ),
    );
    navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final rest = tester.getRect(find.byKey(_held));
    final preview = await _open(tester);

    await tester.tapAt(preview.center);
    await tester.pump();
    expect(presses, 1);
    expect(find.text('Copy').hitTestable(), findsNothing);
    await tester.pump();
    final first = tester.getRect(find.byKey(_page));
    expect(first.center.dx, closeTo(preview.center.dx, 6));
    expect(first.center.dy, closeTo(preview.center.dy, 6));
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );

    navigator.pop();
    await tester.pump();
    await tester.pumpMotionFrames(12);
    final leaving = tester.getRect(find.byKey(_page)).center;
    expect(
      (leaving - rest.center).distance,
      lessThan((const Offset(201, 437) - rest.center).distance),
      reason: 'it heads back into the held view',
    );
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets("a page grows out of an app's own preview, at the size that "
      'preview stands at', (tester) async {
    const own = Key('own');
    GlassTestWindows.iPhone.apply(tester);
    late NavigatorState navigator;
    await tester.pumpWidget(
      _app(
        previewBuilder: (_) =>
            const SizedBox(key: own, width: 300, height: 200),
        onPreviewPressed: (preview) => navigator.push(
          GlassPageRoute<void>(
            source: preview,
            builder: (_) => const ColoredBox(
              key: _page,
              color: Color(0xFFFFFFFF),
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await _open(tester);
    final preview = tester.getRect(find.byKey(own));
    expect(preview.width, closeTo(300, 0.01));

    await tester.tapAt(preview.bottomRight - const Offset(20, 20));
    await tester.pump();
    await tester.pump();
    final first = tester.getRect(find.byKey(_page));
    expect(first.center.dx, closeTo(preview.center.dx, 6));
    expect(first.center.dy, closeTo(preview.center.dy, 12));
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
  });

  testWidgets("an app's own preview source grows its page as a context "
      "menu's preview commits, filling the container from the preview's "
      'centre, and a source that is no preview zooms the page from its top', (
    tester,
  ) async {
    for (final preview in [true, false]) {
      GlassTestWindows.iPhone.apply(tester);
      final source = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(
          home: Align(
            alignment: const Alignment(0, -0.5),
            child: GlassZoomSource(
              source: source,
              isPreview: preview,
              child: const SizedBox(
                key: _held,
                width: 120,
                height: 80,
                child: ColoredBox(color: Color(0xFF3478F6)),
              ),
            ),
          ),
        ),
      );
      final rest = tester.getRect(find.byKey(_held));
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              GlassPageRoute<void>(
                source: source,
                builder: (_) => const ColoredBox(
                  key: _page,
                  color: Color(0xFFFFFFFF),
                  child: SizedBox.expand(),
                ),
              ),
            ),
      );
      await tester.pump();
      await tester.pump();
      final first = tester.getRect(find.byKey(_page));
      final off = (first.center.dy - rest.center.dy).abs();
      if (preview) {
        expect(first.center.dx, closeTo(rest.center.dx, 6));
        expect(off, lessThan(6), reason: 'the page fills from the centre');
      } else {
        expect(first.top, closeTo(rest.top, 6));
        expect(off, greaterThan(40), reason: 'the page hangs from the top');
      }
      await tester.settleMotion();
      expect(
        tester.getRect(find.byKey(_page)),
        const Rect.fromLTWH(0, 0, 402, 874),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final own in [false, true]) {
    testWidgets('a page out of ${own ? "an app's own preview" : 'the preview'} '
        'has the corners of that, and those of the held view where it goes '
        'back', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      late NavigatorState navigator;
      await tester.pumpWidget(
        _app(
          corners: BorderRadius.circular(22),
          previewBuilder: own
              ? (_) => const SizedBox(width: 300, height: 200)
              : null,
          onPreviewPressed: (preview) => navigator.push(
            GlassPageRoute<void>(
              source: preview,
              builder: (_) => const ColoredBox(
                key: _page,
                color: Color(0xFFFFFFFF),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final rest = tester.getRect(find.byKey(_held));
      final preview = await _open(tester);
      final lifted = preview.width / rest.width;
      if (!own) expect(lifted, greaterThan(1.1));

      await tester.tapAt(preview.center);
      await tester.pump();
      await tester.pump();
      expect(_zoomCorners(tester), closeTo(own ? 32 : 22 * lifted, 0.5));
      await tester.settleMotion();

      navigator.pop();
      await tester.pump();
      final back = <double>[];
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(glassPumpStep);
        if (_zoomCorners(tester) case final corners?) back.add(corners);
      }
      expect(back, hasLength(greaterThan(20)));
      expect(back, everyElement(greaterThan(21)));
      expect(back.last, closeTo(22, 0.5));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets("an app's own preview comes out of the corners of the held "
      'view, and goes back into them', (tester) async {
    const own = Key('own');
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        corners: BorderRadius.circular(22),
        previewBuilder: (_) =>
            const SizedBox(key: own, width: 300, height: 200),
        onPreviewPressed: (_) {},
      ),
    );
    final corners = <double>[];
    Future<void> watch() async {
      do {
        await tester.pump(glassPumpStep);
        for (final element in find.byKey(own).evaluate()) {
          var at = element.renderObject!.parent;
          while (at != null && at is! RenderClipRSuperellipse) {
            at = at.parent;
          }
          if (at is! RenderClipRSuperellipse) continue;
          corners.add(at.borderRadius.resolve(TextDirection.ltr).topLeft.x);
        }
      } while (tester.binding.hasScheduledFrame);
    }

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pump(const Duration(milliseconds: 780));
    await watch();
    await finger.up();
    expect(corners.first, inInclusiveRange(22, 27));
    expect(corners.last, closeTo(32, 0.1));
    expect(corners, everyElement(greaterThan(21)));

    corners.clear();
    await tester.tapAt(const Offset(20, 860));
    await watch();
    expect(corners, hasLength(greaterThan(10)));
    expect(corners, everyElement(greaterThan(21)));
    expect(corners.last, closeTo(22, 3));
  });

  testWidgets('the keyboard focus and the hover of the held view have its '
      'corners', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(corners: BorderRadius.circular(22), onPreviewPressed: (_) {}),
    );
    final paint = tester.widget<GlassHighlightPaint>(
      find.ancestor(
        of: find.byKey(_held),
        matching: find.byType(GlassHighlightPaint),
      ),
    );
    expect(paint.shape, const LiquidShape.roundedSuperellipse(radius: 22));
  });

  testWidgets('a tap on the preview of a menu whose app pushes nothing '
      'closes the menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var presses = 0;
    await tester.pumpWidget(_app(onPreviewPressed: (_) => presses++));
    final preview = await _open(tester);
    await tester.tapAt(preview.center);
    await tester.settleMotion();
    expect(presses, 1);
    expect(find.text('Copy'), findsNothing);
  });
}
