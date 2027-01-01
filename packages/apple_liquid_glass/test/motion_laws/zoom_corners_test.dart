import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// The corners of what zooms, on its way out of its source, under a finger and
// on its way back.

const _size = Size(402, 874);
const _display = 62.0;
const _period = 1 / 120;

const _circle = (rect: Rect.fromLTWH(40, 279, 44, 44), radius: 22.0);
const _card = (rect: Rect.fromLTWH(40, 279, 160, 100), radius: 16.0);

typedef _Source = ({Rect rect, double radius});

typedef _Frame = ({Rect rect, double reach, double top, double bottom});

SourceGeometry _geometry(_Source source, {double scale = 1}) {
  final rect = source.rect;
  return SourceGeometry(
    rect: Rect.fromCenter(
      center: rect.center,
      width: rect.width * scale,
      height: rect.height * scale,
    ),
    borderRadius: BorderRadius.circular(source.radius * scale),
    laidOutSize: rect.size,
  );
}

/// A page or a sheet that covers the page, out of [source].
abstract class _Zoom(final _Source source) {
  double t = 0;

  void to(double time);
  void moveSource(SourceGeometry geometry);
  void leave();
  void grab();
  void drag(double by);
  bool get isIn;
  _Frame get frame;

  /// What the corners of the page or the sheet are at rest.
  ({double top, double bottom}) get rest;

  List<_Frame> until(bool Function() done) {
    final frames = [frame];
    while (!done()) {
      to(t + _period);
      frames.add(frame);
      expect(t, lessThan(10));
    }
    return frames;
  }

  List<_Frame> goBack() {
    leave();
    return until(() => isIn);
  }

  void pullDown(double by) {
    grab();
    for (var i = 1; i <= 20; i++) {
      to(t + _period);
      drag(by * i / 20);
    }
    to(t + 0.5);
  }
}

class _Page(super.source) extends _Zoom {
  this {
    motion
      ..displayRadius = _display
      ..sourceMoved(0, _geometry(source))
      ..open(0)
      ..start(0);
  }

  final motion = ZoomPageMotion(
    page: Offset.zero & _size,
    clock: ManualMotionClock(),
  );

  @override
  void to(double time) => motion.advance(t = time);

  @override
  void moveSource(SourceGeometry geometry) => motion.sourceMoved(t, geometry);

  @override
  void leave() => motion.leave(t);

  @override
  void grab() => motion.dragStart(t, const Offset(200, 300));

  @override
  void drag(double by) => motion.dragUpdate(t, Offset(200, 300 + by));

  @override
  bool get isIn => motion.isSettled;

  @override
  _Frame get frame => (
    rect: motion.rect,
    reach: motion.reach,
    top: motion.radius,
    bottom: motion.radius,
  );

  @override
  ({double top, double bottom}) get rest => (top: _display, bottom: _display);
}

class _Sheet(super.source) extends _Zoom {
  this {
    motion
      ..displayRadius = _display
      ..sourceMoved(0, _geometry(source))
      ..layout(
        0,
        const SheetLayout(
          size: _size,
          detents: [GlassSheetDetent.large],
          selected: GlassSheetDetent.large,
          padding: EdgeInsets.only(top: 62, bottom: 34),
        ),
      )
      ..open(0);
  }

  final motion = SheetMotion.presented(clock: ManualMotionClock());

  @override
  void to(double time) => motion.advance(t = time);

  @override
  void moveSource(SourceGeometry geometry) => motion.sourceMoved(t, geometry);

  @override
  void leave() => motion.dismiss(t);

  @override
  void grab() => motion
    ..press(t)
    ..dragStart(t, 300);

  @override
  void drag(double by) => motion.dragUpdate(t, 300 + by);

  @override
  bool get isIn => motion.isDismissed;

  @override
  _Frame get frame {
    final zoom = motion.zoom!;
    return (
      rect: zoom.rect,
      reach: zoom.reach,
      top: zoom.borderRadius.topLeft.x,
      bottom: zoom.borderRadius.bottomLeft.x,
    );
  }

  @override
  ({double top, double bottom}) get rest => (
    top: motion.borderRadius.topLeft.x,
    bottom: motion.borderRadius.bottomLeft.x,
  );
}

void main() {
  void expectSmooth(List<_Frame> frames, {double within = 7}) {
    for (var i = 1; i < frames.length; i++) {
      final (last, next) = (frames[i - 1], frames[i]);
      expect((next.top - last.top).abs(), lessThan(within), reason: '$i');
      expect((next.bottom - last.bottom).abs(), lessThan(within), reason: '$i');
    }
  }

  for (final (what, zoomOf) in [('page', _Page.new), ('sheet', _Sheet.new)]) {
    for (final (shape, source) in [('circle', _circle), ('card', _card)]) {
      double share(_Frame frame) =>
          (frame.rect.width - source.rect.width) /
          (_size.width - source.rect.width);

      // The corners at [rest] shown at the scale [frame] is, and the source's
      // where that is as large as the source.
      double own(_Frame frame, double rest) {
        final start = source.radius * _size.width / source.rect.width;
        return (start + (rest - start) * frame.reach) *
            frame.rect.width /
            _size.width;
      }

      test('a $what turns the corners of a $shape into its own as large as '
          'it is itself on the way out', () {
        final zoom = zoomOf(source);
        final frames = zoom.until(() => zoom.t > 0.6);
        for (final frame in frames) {
          expect(frame.top, closeTo(own(frame, zoom.rest.top), 1e-6));
          expect(frame.bottom, closeTo(own(frame, zoom.rest.bottom), 1e-6));
        }
        expect(frames.first.top, source.radius);
        expect(frames.last.top, closeTo(zoom.rest.top, 0.5));
        expect(frames.last.bottom, closeTo(zoom.rest.bottom, 0.5));
        expectSmooth(frames, within: 14);
      });

      test("a $what that goes back turns its corners into a $shape's with its "
          'width', () {
        final zoom = zoomOf(source)..to(3);
        final rest = zoom.rest;
        final frames = zoom.goBack();
        for (final frame in frames) {
          for (final (corner, from) in [
            (frame.top, rest.top),
            (frame.bottom, rest.bottom),
          ]) {
            expect(
              corner,
              closeTo(
                source.radius + (from - source.radius) * share(frame),
                0.1,
              ),
            );
          }
        }
        expect(
          frames.map((f) => math.max(f.top, f.bottom)).reduce(math.max),
          lessThan(_display + 0.1),
        );
      });

      test('a $what let go by a finger turns its corners as large as it is '
          'on the way into a $shape', () {
        final zoom = zoomOf(source)
          ..to(3)
          ..pullDown(175);
        final rest = zoom.rest;
        final held = zoom.frame;
        expect(held.top, closeTo(rest.top * held.rect.width / 402, 0.5));
        final frames = zoom.goBack();
        expect(frames.first.top, closeTo(held.top, 1e-6));
        expect(frames.first.bottom, closeTo(held.bottom, 1e-6));
        expect(frames.last.top, closeTo(source.radius, 0.5));
        expect(frames.last.bottom, closeTo(source.radius, 0.5));
        for (final frame in frames) {
          expect(frame.top, closeTo(own(frame, rest.top), 1e-6));
          expect(frame.bottom, closeTo(own(frame, rest.bottom), 1e-6));
        }
        expectSmooth(frames);
      });

      test('a $what that turns back on its way out of a $shape keeps its '
          'corners and how fast they turn', () {
        final zoom = zoomOf(source);
        final out = zoom.until(() => zoom.t > 0.12);
        final [..., last, now] = out;
        final frames = zoom.goBack();
        expect(frames.first.top, closeTo(now.top, 1e-6));
        expect(frames.first.bottom, closeTo(now.bottom, 1e-6));
        final before = (
          top: now.top - last.top,
          bottom: now.bottom - last.bottom,
        );
        // A spring's first frame takes at most a third of the speed off.
        expect(
          frames[1].top - now.top,
          closeTo(before.top, before.top.abs() / 3 + 1),
        );
        expect(
          frames[1].bottom - now.bottom,
          closeTo(before.bottom, before.bottom.abs() / 3 + 1),
        );
        expect(frames.last.top, closeTo(source.radius, 0.5));
        expect(frames.last.bottom, closeTo(source.radius, 0.5));
      });

      test('a $what a finger takes on its way out of a $shape keeps its '
          'corners as it lets it go', () {
        final zoom = zoomOf(source);
        final now = zoom.until(() => zoom.t > 0.12).last;
        zoom.grab();
        expect(zoom.frame.top, closeTo(now.top, 1e-6));
        expect(zoom.frame.bottom, closeTo(now.bottom, 1e-6));
        for (var i = 1; i <= 20; i++) {
          zoom
            ..to(zoom.t + _period)
            ..drag(4.0 * i);
        }
        final held = zoom.frame;
        final frames = zoom.goBack();
        expect(frames.first.top, closeTo(held.top, 1e-6));
        expect(frames.first.bottom, closeTo(held.bottom, 1e-6));
        expect(frames.last.top, closeTo(source.radius, 0.5));
        expect(frames.last.bottom, closeTo(source.radius, 0.5));
      });

      for (final way in ['on its way out', 'let go by a finger']) {
        test('a $what $way of a $shape turns on into the corners of another '
            'thing that comes to show its source', () {
          const wide = (rect: Rect.fromLTWH(20, 260, 300, 200), radius: 50.0);
          final zoom = zoomOf(wide);
          if (way == 'on its way out') {
            zoom.to(0.08);
          } else {
            zoom
              ..to(3)
              ..pullDown(175)
              ..leave();
          }
          zoom.to(zoom.t + _period);
          final last = zoom.frame;
          zoom.to(zoom.t + _period);
          final now = zoom.frame;
          zoom.moveSource(_geometry(source));
          expect(zoom.frame.top, closeTo(now.top, 1e-6));
          expect(zoom.frame.bottom, closeTo(now.bottom, 1e-6));
          zoom.to(zoom.t + _period);
          final next = zoom.frame;
          expect(
            next.top - now.top,
            closeTo(now.top - last.top, (now.top - last.top).abs() / 3 + 1),
          );
          if (way == 'on its way out') zoom.leave();
          final frames = zoom.until(() => zoom.isIn);
          expect(frames.last.top, closeTo(source.radius, 0.5));
          expect(frames.last.bottom, closeTo(source.radius, 0.5));
          expectSmooth(frames);
        });
      }

      test('a $what goes back into the corners a $shape has by then', () {
        final zoom = zoomOf(source)
          ..to(3)
          ..moveSource(_geometry(source, scale: 0.9))
          ..leave();
        final frames = <_Frame>[zoom.frame];
        while (!zoom.isIn) {
          zoom.to(zoom.t + _period);
          final left = math.max(0, 1 - (zoom.t - 3) / 0.3);
          zoom.moveSource(_geometry(source, scale: 1 - 0.1 * left));
          frames.add(zoom.frame);
          expect(zoom.t, lessThan(10));
        }
        expect(frames.last.top, closeTo(source.radius, 0.5));
        expect(frames.last.bottom, closeTo(source.radius, 0.5));
        expectSmooth(frames);
      });
    }
  }
}
