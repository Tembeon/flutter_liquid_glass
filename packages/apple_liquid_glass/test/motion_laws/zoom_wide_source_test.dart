import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// A zoom back into a source about as wide as what zooms, or as large.

const _page = Rect.fromLTWH(0, 0, 402, 874);
const _sourceRadius = 16.0;
const _displayRadius = 62.0;
const _period = 1 / 120;

typedef _Frame = ({Offset off, double radius});

SourceGeometry _geometry(Rect rect, [double scale = 1]) => SourceGeometry(
  rect: rect,
  borderRadius: BorderRadius.circular(_sourceRadius * scale),
);

// The source at [rest] on a page that has come [recede] of the way back.
SourceGeometry _receded(Rect rest, double recede) {
  final scale = 1 - 0.0862 * recede;
  Offset at(Offset o) => _page.center + (o - _page.center) * scale;
  return _geometry(
    Rect.fromPoints(at(rest.topLeft), at(rest.bottomRight)),
    scale,
  );
}

// The frames of a page that zooms back into the source at [rest], from a rest
// or from under a finger that dragged it.
List<_Frame> _closePage(Rect rest, {required bool dragged}) {
  final motion = ZoomPageMotion(page: _page, clock: ManualMotionClock())
    ..displayRadius = _displayRadius
    ..sourceMoved(0, _geometry(rest))
    ..open(0)
    ..start(0)
    ..advance(3)
    ..sourceMoved(3, _receded(rest, 1));
  var t = 3.0;
  if (dragged) {
    motion.dragStart(t, const Offset(200, 300));
    for (var i = 1; i <= 40; i++) {
      t += _period;
      motion
        ..dragUpdate(t, Offset(200, 300 + 8.0 * i))
        ..advance(t);
    }
  }
  expect(motion.leave(t), isTrue);
  final frames = <_Frame>[];
  while (!motion.isSettled) {
    frames.add((
      off: motion.rect.center - rest.center,
      radius: motion.radius,
    ));
    t += _period;
    motion
      ..advance(t)
      ..sourceMoved(t, _receded(rest, motion.recede));
    expect(t, lessThan(8));
  }
  return frames..add((
    off: motion.rect.center - rest.center,
    radius: motion.radius,
  ));
}

// The frames of a sheet as wide as the screen that zooms back into the source
// at [rest], which comes there from 40 points below meanwhile.
List<_Frame> _closeSheet(Rect rest) {
  final motion = SheetMotion.presented(clock: ManualMotionClock())
    ..sourceMoved(0, _geometry(rest.translate(0, 40)))
    ..layout(
      0,
      const SheetLayout(
        size: Size(402, 874),
        detents: [GlassSheetDetent.large],
        selected: GlassSheetDetent.large,
      ),
    )
    ..open(0)
    ..advance(3)
    ..dismiss(3);
  final frames = <_Frame>[];
  var t = 3.0;
  while (!motion.isDismissed) {
    t += _period;
    motion
      ..sourceMoved(
        t,
        _geometry(rest.translate(0, 40 * (1 - (t - 3) / 0.3).clamp(0.0, 1.0))),
      )
      ..advance(t);
    final zoom = motion.zoom!;
    frames.add((
      off: zoom.rect.center - rest.center,
      radius:
          zoom.sourceRadius + (_displayRadius - zoom.sourceRadius) * zoom.reach,
    ));
    expect(t, lessThan(8));
  }
  return frames;
}

void _landsSmoothly(List<_Frame> frames, String reason) {
  expect(frames.last.off.distance, lessThan(0.5), reason: reason);
  expect(frames.last.radius, closeTo(_sourceRadius, 0.5), reason: reason);
  for (var i = 1; i < frames.length; i++) {
    expect(
      (frames[i].radius - frames[i - 1].radius).abs(),
      lessThan(8),
      reason: '$reason: its corners jump in frame $i',
    );
  }
}

void main() {
  Rect source(double width, double height) => Rect.fromCenter(
    center: Offset(_page.center.dx, _page.bottom - 60 - height / 2),
    width: width,
    height: height,
  );

  for (final width in [402.0, 401.9, 400.0, 394.0]) {
    for (final dragged in [false, true]) {
      test('a page ${dragged ? 'let go by a finger' : 'popped'} lands on a '
          'source $width points wide as on one 30 points narrower', () {
        final narrower = _closePage(source(372, 200), dragged: dragged);
        final frames = _closePage(source(width, 200), dragged: dragged);
        _landsSmoothly(frames, '$width');
        for (final (i, frame) in frames.indexed) {
          expect(
            frame.off.dy,
            closeTo((narrower.elementAtOrNull(i) ?? narrower.last).off.dy, 3),
            reason: 'frame $i',
          );
        }
      });
    }

    test('a sheet lands on a source $width points wide that moves as it '
        'closes, as on one 30 points narrower', () {
      final narrower = _closeSheet(source(372, 100));
      final frames = _closeSheet(source(width, 100));
      _landsSmoothly(frames, '$width');
      for (final (i, frame) in frames.indexed) {
        expect(
          frame.off.dy,
          closeTo((narrower.elementAtOrNull(i) ?? narrower.last).off.dy, 3),
          reason: 'frame $i',
        );
      }
    });
  }

  for (final size in const [Size(402, 874), Size(401, 872), Size(398, 866)]) {
    test('a page lands on a source about as large as it, ${size.width} x '
        '${size.height}, its corners going to the source on the way', () {
      final rest = Rect.fromCenter(
        center: _page.center,
        width: size.width,
        height: size.height,
      );
      for (final dragged in [false, true]) {
        _landsSmoothly(_closePage(rest, dragged: dragged), 'drag: $dragged');
      }
    });
  }
}
