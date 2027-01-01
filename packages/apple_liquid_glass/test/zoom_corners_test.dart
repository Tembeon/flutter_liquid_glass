import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page and a sheet that go back into a round picture, as a frame clips them.

const _picture = 44.0;
const _width = 402.0;

typedef _Clip = ({double width, double top, double bottom});

final _presentations =
    <
      (
        String,
        ({double top, double bottom}),
        Route<void> Function(BuildContext, MotionSource, WidgetBuilder),
      )
    >[
      (
        'a page',
        (top: 62, bottom: 62),
        (_, source, builder) =>
            GlassPageRoute<void>(source: source, builder: builder),
      ),
      (
        'a sheet',
        (top: 38, bottom: 62),
        (context, source, builder) => glassSheetRoute<void>(
          context: context,
          source: source,
          builder: builder,
        ),
      ),
    ];

// The largest clip of a frame that is still smaller than the page: what the
// zoom shows its page or its sheet in.
_Clip? _container(WidgetTester tester) {
  _Clip? largest;
  for (final layer in tester.layers) {
    final (rect, top, bottom) = switch (layer) {
      ClipRRectLayer(clipRRect: final clip?) => (
        clip.outerRect,
        clip.tlRadiusX,
        clip.blRadiusX,
      ),
      ClipRSuperellipseLayer(clipRSuperellipse: final clip?) => (
        clip.outerRect,
        clip.tlRadiusX,
        clip.blRadiusX,
      ),
      _ => (Rect.zero, 0.0, 0.0),
    };
    final to = Matrix4.identity();
    for (var child = layer; child.parent != null; child = child.parent!) {
      final step = Matrix4.identity();
      child.parent!.applyTransform(child, step);
      to.setFrom(step.multiplied(to));
    }
    final scale = to.entry(0, 0) / tester.view.devicePixelRatio;
    final width = rect.width * scale;
    if (width >= _width - 0.5 || width <= (largest?.width ?? 0)) continue;
    largest = (width: width, top: top * scale, bottom: bottom * scale);
  }
  return largest;
}

void main() {
  for (final (what, rest, open) in _presentations) {
    for (final direction in TextDirection.values) {
      testWidgets(
        '$what goes back into a round picture with corners that turn '
        'as its width does, ${direction.name}',
        variant: const TargetPlatformVariant(
          {TargetPlatform.iOS},
        ),
        (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final navigator = GlobalKey<NavigatorState>();
          final source = MotionSource();
          await tester.pumpWidget(
            GlassTestApp(
              navigatorKey: navigator,
              textDirection: direction,
              home: Align(
                alignment: const AlignmentDirectional(-0.8, -0.3),
                child: GlassZoomSource(
                  source: source,
                  borderRadius: BorderRadius.circular(_picture / 2),
                  child: const SizedBox.square(
                    dimension: _picture,
                    child: ColoredBox(color: Color(0xFF204060)),
                  ),
                ),
              ),
            ),
          );
          final state = navigator.currentState!;
          final context = tester.element(find.byType(GlassZoomSource));
          unawaited(
            state.push(
              open(
                context,
                source,
                (_) => const ColoredBox(
                  color: Color(0xFFFFFFFF),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          );
          await tester.settleMotion();

          state.pop();
          final frames = <_Clip>[];
          while (source.isHidden) {
            await tester.pump(glassPumpStep);
            if (_container(tester) case final clip?) frames.add(clip);
          }
          const radius = 22;
          for (final frame in frames.where((frame) => frame.width > 50)) {
            final share = (frame.width - _picture) / (_width - _picture);
            final reason = '$frame';
            expect(
              frame.top,
              closeTo(radius + (rest.top - radius) * share, 1),
              reason: reason,
            );
            expect(
              frame.bottom,
              closeTo(radius + (rest.bottom - radius) * share, 1),
              reason: reason,
            );
          }
          expect(frames.length, greaterThan(10));
          expect(
            frames.map((f) => math.max(f.top, f.bottom)).reduce(math.max),
            lessThan(63),
          );
          await tester.settleMotion();
        },
      );
    }
  }

  // The menu goes while the finger has the page, and the card shows the source
  // from then on.
  for (final (what, _, open) in _presentations) {
    testWidgets(
      "$what out of a menu's own preview that a finger throws away as "
      'the menu goes turns into the corners of the card with no step',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        const card = Key('card');
        const preview = Key('preview');
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: navigator,
            home: Align(
              alignment: const Alignment(-0.6, -0.3),
              child: GlassContextMenu(
                onPreviewPressed: (source) => navigator.currentState!.push(
                  open(
                    navigator.currentContext!,
                    source,
                    (_) => const ColoredBox(
                      color: Color(0xFFFFFFFF),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
                previewBuilder: (_) =>
                    const SizedBox(key: preview, width: 300, height: 200),
                menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
                child: const SizedBox(
                  key: card,
                  width: 120,
                  height: 80,
                  child: ColoredBox(color: Color(0xFF3478F6)),
                ),
              ),
            ),
          ),
        );
        await tester.openGlassContextMenu(find.byKey(card));
        await tester.tap(find.byKey(preview), warnIfMissed: false);
        await tester.pump();
        for (var i = 0; i < 3; i++) {
          await tester.pump(glassPumpStep);
        }
        final corners = <double>[];
        Future<void> pump() async {
          await tester.pump(glassPumpStep);
          if (_container(tester) case final clip?) corners.add(clip.top);
        }

        final finger = await tester.startGesture(const Offset(200, 400));
        for (var i = 0; i < 20; i++) {
          await finger.moveBy(const Offset(1, 14));
          await pump();
        }
        await finger.up();
        for (var i = 0; i < 60; i++) {
          await pump();
        }
        expect(find.byKey(preview), findsNothing);
        expect(corners, hasLength(greaterThan(25)));
        expect(corners.last, lessThan(5));
        for (var i = 2; i < corners.length; i++) {
          final step = corners[i] - corners[i - 1];
          final last = corners[i - 1] - corners[i - 2];
          expect((step - last).abs(), lessThan(4), reason: '$i: $corners');
        }
      },
    );
  }
}
