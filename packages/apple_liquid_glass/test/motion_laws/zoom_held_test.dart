import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// A zoom that a finger holds small: its corners are those of what it zooms
// into, as much smaller as that is drawn, whatever the source, and the bar goes
// by the finger.

const _page = Rect.fromLTWH(0, 0, 402, 874);
const _sourceRadius = 16.0;
const _displayRadius = 62.0;
const _period = 1 / 120;

final Map<String, Rect> _sources = {
  for (final width in [120.0, 250.0, 382.0, 402.0])
    '$width points wide': Rect.fromCenter(
      center: const Offset(201, 700),
      width: width,
      height: 90,
    ),
  'as large as the page': _page,
};

SourceGeometry _geometry(Rect rect) => SourceGeometry(
  rect: rect,
  borderRadius: BorderRadius.circular(_sourceRadius),
);

ZoomPageMotion _open(Rect source, {double until = 3}) =>
    ZoomPageMotion(page: _page, clock: ManualMotionClock())
      ..displayRadius = _displayRadius
      ..sourceMoved(0, _geometry(source))
      ..open(0)
      ..start(0)
      ..advance(until);

// Drags [motion] down by [travel] from [t] and rests there; returns when.
double _drag(ZoomPageMotion motion, double t, double travel) {
  const from = Offset(200, 300);
  motion.dragStart(t, from);
  var now = t;
  for (var i = 1; i <= 90; i++) {
    now += _period;
    motion
      ..dragUpdate(now, from + Offset(0, travel * (i / 30).clamp(0.0, 1.0)))
      ..advance(now);
  }
  return now;
}

double _held(ZoomPageMotion motion) =>
    _displayRadius * motion.rect.width / _page.width;

SheetMotion _sheet(Rect source) =>
    SheetMotion.presented(clock: ManualMotionClock())
      ..sourceMoved(0, _geometry(source))
      ..layout(
        0,
        const SheetLayout(
          size: Size(402, 874),
          detents: [GlassSheetDetent.large],
          selected: GlassSheetDetent.large,
        ),
      )
      ..open(0)
      ..advance(3);

void main() {
  test("a page's progress, which its bar goes by, is what a finger leaves of "
      'the way, and never jumps as that lets go', () {
    for (final (travel, share) in [(97.0, 0.166), (253.0, 0.463)]) {
      for (final dismisses in [true, false]) {
        final motion = _open(_sources.values.first);
        var t = _drag(motion, 3, travel);
        expect(motion.progress, closeTo(1 - share, 1e-3));
        expect((motion.reach, motion.dimming, motion.recede), (1, 1, 1));
        var last = motion.progress;
        dismisses ? motion.leave(t) : motion.stay(t);
        expect(motion.progress, last);
        while (!motion.isSettled) {
          t += _period;
          motion.advance(t);
          expect((motion.progress - last).abs(), lessThan(0.09));
          last = motion.progress;
          expect(t, lessThan(9));
        }
        expect(last, closeTo(dismisses ? 0 : 1, 1e-3));
      }
    }
  });

  for (final MapEntry(key: name, value: source) in _sources.entries) {
    test('a page out of a source $name keeps its corners under a finger', () {
      final motion = _open(source);
      motion.dragStart(3, const Offset(200, 300));
      var t = 3.0;
      for (var i = 1; i <= 60; i++) {
        t += _period;
        motion
          ..dragUpdate(t, Offset(200, 300 + 6.0 * i))
          ..advance(t);
        expect(motion.radius, closeTo(_held(motion), 0.01), reason: '$i');
      }
      expect(motion.rect.width, lessThan(330));
    });

    for (final dismisses in [true, false]) {
      test('a page out of a source $name that a finger lets go '
          '${dismisses ? 'zooms back with' : 'returns with'} corners that '
          'never jump', () {
        final motion = _open(source);
        var t = _drag(motion, 3, 300);
        var last = motion.radius;
        dismisses ? motion.leave(t) : motion.stay(t);
        while (!motion.isSettled) {
          t += _period;
          motion.advance(t);
          expect((motion.radius - last).abs(), lessThan(5));
          if (!dismisses) expect(motion.radius, closeTo(_held(motion), 0.01));
          last = motion.radius;
          expect(t, lessThan(9));
        }
        expect(
          last,
          closeTo(dismisses ? _sourceRadius : _displayRadius, 0.5),
        );
      });
    }

    test('a page out of a source $name that a finger catches on its way in '
        'comes to its own corners there', () {
      final motion = _open(source, until: 0.08);
      final caught = motion.radius;
      motion.dragStart(0.08, const Offset(200, 300));
      expect(motion.radius, caught);
      var last = caught;
      for (var i = 1; i <= 90; i++) {
        final t = 0.08 + i * _period;
        motion
          ..dragUpdate(t, Offset(200, 300 + 8.0 * i.clamp(0, 30)))
          ..advance(t);
        expect((motion.radius - last).abs(), lessThan(5), reason: '$i');
        last = motion.radius;
      }
      expect(last, closeTo(_held(motion), 0.1));
    });

    test('a sheet out of a source $name is all there under a finger, and goes '
        'back from there', () {
      final motion = _sheet(source);
      motion.press(3);
      motion.dragStart(3, 100, at: const Offset(200, 100));
      var t = 3.0;
      for (var i = 1; i <= 60; i++) {
        t += _period;
        motion
          ..dragUpdate(t, 100 + 6.0 * i)
          ..advance(t);
        if (motion.zoom case final zoom?) {
          expect(zoom.reach, 1, reason: '$i');
        }
      }
      expect(motion.zoom!.rect.width, lessThan(340));
      motion.dismiss(t);
      var last = 1.0;
      while (!motion.isDismissed) {
        t += _period;
        motion.advance(t);
        final reach = motion.zoom!.reach;
        expect((reach - last).abs(), lessThan(0.12));
        last = reach;
        expect(t, lessThan(9));
      }
      expect(last, closeTo(0, 0.02));
    });
  }
}
