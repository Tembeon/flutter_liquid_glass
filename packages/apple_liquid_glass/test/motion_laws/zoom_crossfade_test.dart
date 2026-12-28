import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// What a zoom goes to is whole 0.65 of the way there, over what it leaves.

const _size = Size(402, 874);
const _period = 1 / 120;
const _all = 0.65;

const _source = SourceGeometry(
  rect: Rect.fromLTWH(40, 279, 160, 100),
  borderRadius: BorderRadius.all(Radius.circular(16)),
);

/// How far a zoom has come out of its source, and how much of what it draws is
/// the source's look, the rest being its own content.
typedef _Frame = ({double reach, double look});

/// A page or a sheet out of a card.
abstract class _Zoom() {
  double t = 0;

  void to(double time);
  void leave();
  void grab();
  void drag(double by);
  bool get isIn;
  _Frame get frame;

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
}

class _Page() extends _Zoom {
  this {
    motion
      ..sourceMoved(0, _source)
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
  void leave() => motion.leave(t);

  @override
  void grab() => motion.dragStart(t, const Offset(200, 300));

  @override
  void drag(double by) => motion.dragUpdate(t, Offset(200, 300 + by));

  @override
  bool get isIn => motion.isSettled;

  @override
  _Frame get frame {
    if (motion.isLookOnTop) {
      if (motion.reach > ZoomPageTuning.landingReach) {
        expect(motion.fade, 1);
      }
      return (reach: motion.reach, look: motion.lookOpacity);
    }
    expect(motion.lookOpacity, motion.fade < 1 ? 1 : 0);
    return (reach: motion.reach, look: 1 - motion.fade);
  }
}

class _Sheet() extends _Zoom {
  this {
    motion
      ..sourceMoved(0, _source)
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
  _Frame get frame => switch (motion.zoom) {
    final zoom? => (reach: zoom.reach, look: zoom.look),
    null => (reach: 1, look: 0),
  };
}

void main() {
  double come(double way) => math.min(1, way / _all);

  for (final (what, zoomOf) in [('page', _Page.new), ('sheet', _Sheet.new)]) {
    test('a $what fades in over its source on the first 0.65 of its way', () {
      final zoom = zoomOf();
      final frames = zoom.until(() => zoom.t > 0.6);
      for (final (:reach, :look) in frames) {
        expect(look, closeTo(1 - come(reach), 1e-6));
      }
      expect(frames.first.look, 1);
      expect(frames.last.look, 0);
    });

    test("a $what that goes back has its source's look fade in over it on the "
        'first 0.65 of its way', () {
      final zoom = zoomOf()..to(3);
      expect(zoom.frame.look, 0);
      final frames = zoom.goBack();
      for (final (:reach, :look) in frames) {
        expect(look, closeTo(come(1 - reach), 1e-6));
      }
      expect(frames[(0.12 / _period).round()].look, 1);
    });

    test("a $what let go by a finger has its source's look fade in over it as "
        'its corners turn', () {
      final zoom = zoomOf()
        ..to(3)
        ..grab();
      for (var i = 1; i <= 20; i++) {
        zoom
          ..to(zoom.t + _period)
          ..drag(175 * i / 20);
      }
      zoom.to(zoom.t + 0.5);
      expect(zoom.frame.look, 0);
      final frames = zoom.goBack();
      for (final (:reach, :look) in frames) {
        expect(look, closeTo(come(1 - reach), 1e-6));
      }
    });

    for (final after in [0.03, 0.06, 0.1, 0.2]) {
      test('a $what that turns back $after s after it set out fades on from '
          'what it shows', () {
        final zoom = zoomOf();
        final now = zoom.until(() => zoom.t >= after).last;
        final frames = zoom.goBack();
        expect(frames.first.look, closeTo(now.look, 1e-6));
        expect(frames.last.look, 1);
        for (var i = 1; i < frames.length; i++) {
          expect(
            (frames[i].look - frames[i - 1].look).abs(),
            lessThan(0.15),
            reason: '$i',
          );
        }
      });
    }
  }

  test(
    'a page that zoomed in fades from the first frame as Reduce Motion takes '
    'it away in place',
    () {
      final motion = ZoomPageMotion(
        page: Offset.zero & _size,
        clock: ManualMotionClock(),
      );
      motion
        ..sourceMoved(0, _source)
        ..open(0)
        ..start(0)
        ..advance(3)
        ..traits = const MotionTraits(reduceMotion: true);
      expect(motion.fade, 1);
      motion.leave(3);
      var last = motion.fade;
      expect(last, 1);
      for (var t = 3 + _period; !motion.isSettled; t += _period) {
        motion.advance(t);
        if (last > 0.01) expect(motion.fade, lessThan(last));
        last = motion.fade;
        expect(t, lessThan(10));
      }
    },
  );
}
