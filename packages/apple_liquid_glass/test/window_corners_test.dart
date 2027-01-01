import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

// The corners of a page that leaves its window and comes back, frame by frame:
// at rest the window alone cuts it, so the corners it is cut to as it moves set
// out from the window's and come back to them, with no jump on the way.

const _desktop = Size(900, 600);
const _phone = Size(412, 915);
const _display = 62.0;

const _below = Color(0xFF30A050);
const _above = Color(0xFFE04040);
const _behind = Color(0xFF0000FF);

enum const _Way({
  final TextDirection direction = TextDirection.ltr,
  final MotionPose? pose,
  final bool zooms = false,
}) {
  slide,
  slideRightToLeft(direction: TextDirection.rtl),
  ownMove(pose: MotionPose(offsetFraction: Offset(0, 1))),
  ownScale(pose: MotionPose(scale: 0.8, opacity: 0)),
  zoom(zooms: true),
  zoomFullScreen(zooms: true),
  zoomSheet(zooms: true),
}

final _navigator = GlobalKey<NavigatorState>();
final _page = GlobalKey();
final _shot = GlobalKey();

Widget _app({
  required Size size,
  TextDirection direction = TextDirection.ltr,
  BorderRadius? told,
  double? given,
  MotionSource? source,
  Widget Function(Widget child)? around,
}) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQueryData(size: size).applyDisplayCornerRadii(told),
    child: GlassEnvironmentOverride(
      windowCornerRadius: given,
      child: RepaintBoundary(
        key: _shot,
        child: ColoredBox(
          color: _behind,
          child: (around ?? (child) => child)(
            GlassTestApp(
              navigatorKey: _navigator,
              textDirection: direction,
              home: ColoredBox(
                color: _below,
                child: Align(
                  alignment: const Alignment(-0.3, -0.3),
                  child: GlassZoomSource(
                    source: source ?? MotionSource(),
                    borderRadius: BorderRadius.circular(16),
                    child: const SizedBox(width: 120, height: 90),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

Widget _duo(MotionSource source) => GlassTestApp(
  navigatorKey: _navigator,
  home: Align(
    child: GlassZoomSource(
      source: source,
      borderRadius: BorderRadius.circular(16),
      child: const SizedBox(width: 120, height: 90),
    ),
  ),
);

Widget _content(BuildContext _) => RepaintBoundary(
  key: _page,
  child: const ColoredBox(color: _above, child: SizedBox.expand()),
);

void _push(WidgetTester tester, _Way way, MotionSource source) {
  final context = tester.element(find.byType(GlassZoomSource));
  unawaited(switch (way) {
    _Way.zoomFullScreen => showGlassFullScreen<void>(
      context: context,
      source: source,
      builder: _content,
    ),
    _Way.zoomSheet => showGlassSheet<void>(
      context: context,
      source: source,
      builder: _content,
    ),
    _ => _navigator.currentState!.push(
      GlassPageRoute<void>(
        source: way.zooms ? source : null,
        style: switch (way.pose) {
          null => null,
          final pose => GlassPageStyle(
            motion: GlassPresentationMotionStyle(
              transition: ContentTransition.pose(insert: pose),
            ),
          ),
        },
        builder: _content,
      ),
    ),
  });
}

/// The page as a frame draws it: where its four corners are, and the radii it
/// is cut to there, in the order of [_corners].
typedef _Frame = ({
  List<Offset> at,
  List<double> radii,
  bool continuous,
  double scale,
});

const _corners = [
  Alignment.topLeft,
  Alignment.topRight,
  Alignment.bottomLeft,
  Alignment.bottomRight,
];

_Frame? _frame() {
  final box = _page.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary || box.debugLayer?.attached != true) {
    return null;
  }
  for (Layer? layer = box.debugLayer; layer != null; layer = layer.parent) {
    final (rect, radii) = switch (layer) {
      ClipRRectLayer(clipRRect: final clip?) => (
        clip.outerRect,
        [clip.tlRadiusX, clip.trRadiusX, clip.blRadiusX, clip.brRadiusX],
      ),
      ClipRSuperellipseLayer(clipRSuperellipse: final clip?) => (
        clip.outerRect,
        [clip.tlRadiusX, clip.trRadiusX, clip.blRadiusX, clip.brRadiusX],
      ),
      _ => (null, const <double>[]),
    };
    if (rect == null) continue;
    final to = Matrix4.identity();
    for (var child = layer; child.parent != null; child = child.parent!) {
      final step = Matrix4.identity();
      child.parent!.applyTransform(child, step);
      to.setFrom(step.multiplied(to));
    }
    final scale = to.entry(0, 0);
    return (
      at: [
        for (final corner in _corners)
          MatrixUtils.transformPoint(to, corner.withinRect(rect)),
      ],
      radii: [for (final radius in radii) radius * scale],
      continuous: layer is ClipRSuperellipseLayer,
      scale: scale,
    );
  }
  final rect = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  return (
    at: [for (final corner in _corners) corner.withinRect(rect)],
    radii: const [0, 0, 0, 0],
    continuous: false,
    scale: 1,
  );
}

/// The frames of a push of [way], a finger that takes the page and is called
/// off, one that throws it, or a pop without one.
Future<Map<String, List<_Frame>>> _walk(
  WidgetTester tester,
  _Way way,
  MotionSource source,
) async {
  final walks = <String, List<_Frame>>{};
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  Future<void> watch(String what, {int frames = 90}) async {
    final seen = walks.putIfAbsent(what, () => []);
    for (var i = 0; i < frames; i++) {
      await tester.pump(glassPumpStep);
      if (_frame() case final frame?) seen.add(frame);
    }
  }

  Future<TestGesture> drag(String what, double by) async {
    walks[what] = [_frame()!];
    final finger = await tester.startGesture(switch (way) {
      _ when way.zooms => Offset(size.width / 2, 200),
      _Way.slideRightToLeft => Offset(size.width - 3, 200),
      _ => const Offset(3, 200),
    });
    final step = switch (way) {
      _ when way.zooms => const Offset(0, 4),
      _Way.slideRightToLeft => const Offset(-4, 0),
      _ => const Offset(4, 0),
    };
    for (var gone = 0.0; gone < by; gone += 4) {
      await finger.moveBy(step);
      await watch(what, frames: 1);
    }
    return finger;
  }

  _push(tester, way, source);
  await tester.pump();
  await watch('pushed');
  await tester.settleMotion();
  final held = await drag('held and called off', 160);
  await held.cancel();
  await watch('held and called off');
  await tester.settleMotion();
  final thrown = await drag(
    'thrown',
    way.zooms ? size.height * 0.4 : 560,
  );
  await thrown.up();
  await watch('thrown');
  await tester.settleMotion();
  expect(_frame(), isNull, reason: 'the throw takes the page away');

  _push(tester, way, source);
  await tester.pump();
  await tester.settleMotion();
  walks['popped'] = [_frame()!];
  _navigator.currentState!.pop();
  await watch('popped');
  await tester.settleMotion();
  return walks;
}

void _desktopWindow(WidgetTester tester, [Size size = _desktop]) =>
    GlassTestWindow('$size', size: size, devicePixelRatio: 1).apply(tester);

void main() {
  for (final way in _Way.values) {
    testWidgets(
      'the corners of a page turn no further in a frame than it moves: '
      '${way.name}',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        _desktopWindow(tester);
        final source = MotionSource();
        await tester.pumpWidget(
          _app(size: _desktop, direction: way.direction, source: source),
        );
        final walks = await _walk(tester, way, source);
        for (final MapEntry(key: what, value: frames) in walks.entries) {
          // A sheet has the top corners of its own.
          final corners = way == _Way.zoomSheet ? [2, 3] : [0, 1, 2, 3];
          for (var i = 1; i < frames.length; i++) {
            final (was, frame) = (frames[i - 1], frames[i]);
            final moved = [
              for (var c = 0; c < 4; c++) (frame.at[c] - was.at[c]).distance,
            ].reduce(math.max);
            for (final corner in corners) {
              expect(
                (frame.radii[corner] - was.radii[corner]).abs(),
                lessThan(moved + 1),
                reason:
                    '$what, frame $i, ${_corners[corner]}: '
                    '${was.radii[corner]} at ${was.at}, then '
                    '${frame.radii[corner]} at ${frame.at}',
              );
            }
          }
          final roundest = [
            for (final frame in frames) ...[
              for (final c in corners) frame.radii[c],
            ],
          ].reduce(math.max);
          expect(roundest, lessThan(_display * 1.05), reason: what);
          if (what == 'held and called off' && way != _Way.zoomSheet) {
            expect(roundest, greaterThan(15), reason: 'a card far away');
          }
        }
      },
    );
  }

  testWidgets(
    'a page has the corners its window is told to have all the way',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      _desktopWindow(tester);
      await tester.pumpWidget(_app(size: _desktop, given: 26));
      final walks = await _walk(tester, _Way.slide, MotionSource());
      for (final frames in walks.values) {
        for (final frame in frames) {
          if (frame.at.first.dx == 0) continue;
          expect(frame.radii, everyElement(26));
        }
      }
    },
  );

  testWidgets(
    'a page has the corners Android tells, each its own, as plain arcs',
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    (tester) async {
      _desktopWindow(tester, _phone);
      const told = BorderRadius.only(
        topLeft: Radius.circular(40),
        topRight: Radius.circular(38),
        bottomLeft: Radius.circular(20),
      );
      await tester.pumpWidget(_app(size: _phone, told: told));
      final walks = await _walk(tester, _Way.slide, MotionSource());
      for (final frames in walks.values) {
        for (final frame in frames) {
          if (frame.at.first.dx == 0) continue;
          expect(frame.radii, [40, 38, 20, 0]);
          expect(frame.continuous, isFalse);
        }
      }
    },
  );

  for (final way in [_Way.slide, _Way.ownMove, _Way.zoom]) {
    testWidgets(
      'an iPhone cuts a page to the corners of its display all along: '
      '${way.name}',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final source = MotionSource();
        await tester.pumpWidget(
          _app(size: GlassTestWindows.iPhone.size, source: source),
        );
        final walks = await _walk(tester, way, source);
        final held = walks['held and called off']!;
        final ratio = tester.view.devicePixelRatio;
        var moving = 0;
        for (final frame in held) {
          final width = (frame.at[1].dx - frame.at[0].dx) / ratio;
          final share = way.zooms
              ? width / GlassTestWindows.iPhone.size.width
              : 1;
          if (frame.radii.first == 0) continue;
          moving++;
          expect(
            frame.radii.map((radius) => radius / ratio),
            everyElement(closeTo(_display * share, 0.01)),
          );
          if (!way.zooms) expect(frame.continuous, isTrue);
        }
        expect(moving, greaterThan(40));
      },
    );
  }

  testWidgets(
    "a sheet that zooms in beside the corners of an iPhone Duo's display is "
    'square there all along',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      GlassTestWindows.duoInnerClassic.apply(tester);
      final source = MotionSource();
      await tester.pumpWidget(_duo(source));
      _push(tester, _Way.zoomSheet, source);
      await tester.pump();
      final frames = <_Frame>[];
      for (var i = 0; i < 90; i++) {
        await tester.pump(glassPumpStep);
        frames.add(_frame()!);
      }
      await tester.settleMotion();
      double width(_Frame frame) => frame.at[1].dx - frame.at[0].dx;
      final landing = frames.where(
        (frame) => width(frame) > 0.99 * width(frames.last),
      );
      expect(landing.length, greaterThan(20));
      for (final frame in landing) {
        expect(frame.radii[2], lessThan(6), reason: '$frame');
      }
    },
  );

  for (final (what, part) in <(String, Widget Function(Widget))>[
    ('a box', (child) => child),
    (
      'a pane',
      (child) => Directionality(
        textDirection: TextDirection.ltr,
        child: GlassPane.frame(
          const Rect.fromLTWH(300, 0, 600, 600),
          within: _desktop,
          child: child,
        ),
      ),
    ),
    (
      'a pane given its sides',
      (child) => Directionality(
        textDirection: TextDirection.ltr,
        child: GlassPane(left: false, child: child),
      ),
    ),
  ]) {
    testWidgets(
      'a page that fills $what in the window alone sets out square, as it '
      'rests',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        _desktopWindow(tester);
        await tester.pumpWidget(
          _app(
            size: _desktop,
            told: BorderRadius.circular(40),
            around: (child) => Align(
              alignment: Alignment.centerRight,
              child: SizedBox(width: 600, child: part(child)),
            ),
          ),
        );
        _push(tester, _Way.slide, MotionSource());
        await tester.pump();
        await tester.settleMotion();
        final finger = await tester.startGesture(const Offset(303, 200));
        final radii = <double>[];
        for (var i = 0; i < 40; i++) {
          await finger.moveBy(const Offset(4, 0));
          await tester.pump(glassPumpStep);
          final frame = _frame()!;
          final away = frame.at.first.dx - 300;
          radii.add(frame.radii.first);
          expect(radii.last, lessThanOrEqualTo(away), reason: '$away away');
        }
        expect(radii.last, 40);
        await finger.cancel();
        await tester.settleMotion();
      },
    );
  }

  for (final direction in TextDirection.values) {
    testWidgets(
      'nothing behind the two pages of a slide shows: ${direction.name}',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        _desktopWindow(tester);
        await tester.pumpWidget(_app(size: _desktop, direction: direction));
        _push(tester, _Way.slide, MotionSource());
        await tester.pump();
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          final image = await imageNextTask(
            tester,
            () =>
                (_shot.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage(),
          );
          final pixels = await readPixels(tester, image);
          for (var y = 0; y < image.height; y += 2) {
            for (var x = 0; x < image.width; x += 2) {
              final pixel = pixels.rgbaAt(x, y);
              if (pixel.b > math.max(pixel.r, pixel.g)) {
                fail('frame $i shows ${pixel.b} of what is behind at $x, $y');
              }
            }
          }
          image.dispose();
        }
        await tester.settleMotion();
      },
    );
  }
}
