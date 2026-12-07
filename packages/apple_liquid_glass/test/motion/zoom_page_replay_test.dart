import 'dart:convert';
import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/src/motions/navigation_motion.dart';
import 'package:apple_liquid_glass/src/motions/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

extension on ZoomPageMotion {
  ZoomPageMotion seenAt(double t) {
    advance(t);
    return this;
  }
}

ZoomPageMotion _opened(
  double t,
  Rect source,
  Rect page, {
  double sourceRadius = 0,
}) {
  final motion = ZoomPageMotion(page: page);
  motion.sourceMoved(
    t,
    SourceGeometry(
      rect: source,
      borderRadius: BorderRadius.all(Radius.circular(sourceRadius)),
    ),
  );
  motion.open(t);
  motion.start(t);
  return motion;
}

void _close(ZoomPageMotion motion, double t, Rect source) {
  motion.sourceMoved(t, SourceGeometry(rect: source));
  motion.leave(t);
}

Rect _rect(List<Object?> v) => Rect.fromLTRB(
  (v[0]! as num).toDouble(),
  (v[1]! as num).toDouble(),
  (v[2]! as num).toDouble(),
  (v[3]! as num).toDouble(),
);

Map<String, Object?> _fixture() => jsonDecode(
  Fixtures.read('test/fixtures/ios27-device/push_zoom/push_zoom.json'),
) as Map<String, Object?>;

List<Map<String, Object?>> _list(Object? v) =>
    (v! as List<Object?>).cast<Map<String, Object?>>();

double _edgeRms(Iterable<(Rect, Rect)> pairs) {
  var sum = 0.0;
  var n = 0;
  for (final (a, b) in pairs) {
    for (final d in [
      a.left - b.left,
      a.top - b.top,
      a.right - b.right,
      a.bottom - b.bottom,
    ]) {
      sum += d * d;
      n++;
    }
  }
  return n == 0 ? 0 : math.sqrt(sum / n);
}

const _page = Rect.fromLTWH(0, 0, 402, 874);

const _rowsTrail = 1 / 60;

// Points rms over the film's edges while the finger drags, after it lifts,
// and while it rests (from 0.1 s after its last move to 0.06 s before the
// lift; null for a flick). The rests carry no timing: the drag law holds them
// within 0.3 points, where the earlier fitted rates missed them by 1.3 to 16.
// The film runs ahead of the touches of pd-down-150, pd-down-125, pd-down-140
// and push-zoom-swipe-down, which the recording aligns by the push start: the
// page leaves its rest before the recorded lift (pd-down-125 by 42 ms,
// pd-down-150 by 7) or 15 ms after it (push-zoom-swipe-down), where the iOS
// 27.2 simulator turns it back 55 to 70 ms after the lift, and the tracking
// spring keeps the page 22 ms behind on top. There the law gives
// 3.07, 5.31, 3.05 and 4.56 (the fitted rates 2.14, 4.01, 2.28, 2.45), and
// 1.3, 3.6, 1.3 and 1.2 with those touches 20 ms earlier, a shift the flicks
// refuse (NEAR). The cancel's top edge runs under the back button's glass,
// where the film stalls at 62 and 70.67; its other edges rest within 0.5.
const _dragLimits = <String, (double, double, double?)>{
  'pd-down-150': (3.2, 2.5, 0.3),
  'pd-down-110': (3.0, 2.0, 0.3),
  'pd-down-125': (5.5, 7.5, 0.3),
  'pd-down-140': (3.2, 2.5, 0.3),
  'pd-flick-100': (3.5, 45.0, null),
  'pd-flick': (6.5, 10.0, null),
  'push-zoom-swipe-down': (4.7, 6.0, 0.3),
  'push-zoom-swipe-cancel': (3.5, 1.5, 3.7),
  'pd-right-mid': (6.0, 0.5, 0.3),
  'push-zoom-edge': (5.5, 9.0, 0.3),
};
const _card = Rect.fromLTWH(121.33, 250, 160, 100);

/// A slow drag down a zoomed page on the iOS 27.2 simulator (iPhone 18 Pro
/// Max, 440 x 956), held where it stops: the finger's touches as the app
/// received them, in seconds from the touch, and the page's frame (left,
/// top, width, height) at each display frame, on the same clock. The drag
/// began late, at the touch 13 points down, its translation from 0.
const _simPage = Rect.fromLTWH(0, 0, 440, 956);
const _simBegin = 6;
const List<(double, double, double)> _simTouches = [
  (0.0000, 220.00, 334.67),
  (0.0284, 220.00, 336.33),
  (0.0451, 220.00, 338.33),
  (0.0617, 220.00, 340.67),
  (0.0784, 220.00, 343.00),
  (0.0950, 220.00, 345.33),
  (0.1119, 220.00, 347.67),
  (0.1521, 220.00, 355.67),
  (0.1675, 220.00, 358.33),
  (0.1950, 220.00, 361.00),
  (0.2117, 220.00, 363.67),
  (0.2283, 220.00, 366.67),
  (0.2450, 220.00, 369.33),
  (0.2617, 220.00, 372.33),
  (0.2784, 220.00, 375.00),
  (0.2950, 220.00, 378.00),
  (0.3117, 220.00, 381.00),
  (0.3284, 220.00, 383.67),
  (0.3452, 220.00, 386.67),
  (0.3619, 220.00, 389.33),
  (0.3783, 220.00, 392.33),
  (0.3950, 220.00, 395.00),
  (0.4119, 220.00, 398.00),
  (0.4283, 220.00, 400.67),
  (0.4450, 220.00, 403.33),
  (0.4617, 220.00, 406.00),
  (0.4784, 220.00, 408.67),
  (0.4950, 220.00, 411.33),
  (0.5117, 220.00, 413.67),
  (0.5283, 220.00, 416.33),
  (0.5450, 220.00, 418.67),
  (0.5619, 220.00, 421.00),
  (0.5785, 220.00, 423.00),
  (0.5950, 220.00, 425.00),
  (0.6117, 220.00, 427.00),
  (0.6283, 220.00, 428.67),
  (0.6450, 220.00, 430.00),
  (0.6617, 220.00, 430.33),
];
const List<(double, double, double, double, double)> _simFrames = [
  (0.1695, 0.00, 0.00, 440.00, 956.00),
  (0.1944, 1.35, 10.90, 437.30, 945.07),
  (0.2110, 1.76, 14.20, 436.49, 941.77),
  (0.2277, 2.14, 17.30, 435.72, 938.65),
  (0.2444, 2.56, 20.67, 434.88, 935.27),
  (0.2610, 2.99, 24.10, 434.03, 931.82),
  (0.2777, 3.42, 27.62, 433.15, 928.28),
  (0.2944, 3.85, 31.09, 432.29, 924.78),
  (0.3110, 4.29, 34.61, 431.41, 921.23),
  (0.3277, 4.75, 38.23, 430.51, 917.57),
  (0.3444, 5.18, 41.74, 429.63, 914.02),
  (0.3610, 5.62, 45.26, 428.75, 910.46),
  (0.3777, 6.05, 48.71, 427.89, 906.97),
  (0.3944, 6.49, 52.21, 427.02, 903.42),
  (0.4277, 6.92, 55.65, 426.15, 899.93),
  (0.4444, 7.79, 62.57, 424.41, 892.89),
  (0.4610, 8.21, 65.89, 423.58, 889.51),
  (0.4777, 8.62, 69.16, 422.76, 886.18),
  (0.4944, 9.03, 72.40, 421.94, 882.87),
  (0.5110, 9.44, 75.65, 421.12, 879.56),
  (0.5277, 9.83, 78.72, 420.35, 876.42),
  (0.5444, 10.22, 81.80, 419.57, 873.27),
  (0.5610, 10.60, 84.80, 418.81, 870.19),
  (0.5777, 10.96, 87.69, 418.08, 867.23),
  (0.5944, 11.30, 90.37, 417.40, 864.48),
  (0.6110, 11.62, 92.86, 416.77, 861.92),
  (0.6277, 11.93, 95.29, 416.15, 859.42),
  (0.6444, 12.21, 97.54, 415.58, 857.11),
  (0.6610, 12.68, 99.93, 414.64, 854.20),
  (0.6777, 12.68, 100.82, 414.64, 853.59),
  (0.6944, 12.68, 101.18, 414.64, 853.34),
  (0.7110, 12.68, 101.26, 414.64, 853.29),
  (0.7277, 12.68, 101.27, 414.64, 853.28),
  (0.7444, 12.68, 101.26, 414.64, 853.29),
  (0.7610, 12.68, 101.25, 414.64, 853.29),
  (0.7777, 12.68, 101.25, 414.64, 853.29),
];

void main() {
  group('device replay', () {
    for (final segment in _list(_fixture()['segments'])) {
      final name = segment['name']! as String;
      final way = segment['way']! as String;
      test('$name follows the recording', () {
        final from = _rect(segment['from']! as List<Object?>);
        final to = _rect(segment['to']! as List<Object?>);
        final page = way == 'open' ? to : from;
        final ZoomPageMotion motion;
        if (way == 'open') {
          motion = _opened(0, from, to);
        } else {
          motion = _opened(-10, to, from);
          motion.advance(0);
          _close(motion, 0, to);
        }
        final pairs = <(Rect, Rect)>[];
        var fadeError = 0.0;
        for (final f in _list(segment['frames'])) {
          final t = (f['t']! as num).toDouble();
          if (t < 0) continue;
          motion.advance(t);
          pairs.add((
            motion.seenAt(t).rect.shift(page.topLeft),
            _rect(f['rect']! as List<Object?>),
          ));
          final fade = f['fade'] as num?;
          if (fade != null) {
            fadeError = math.max(
              fadeError,
              (motion.seenAt(t).fade - fade.toDouble()).abs(),
            );
          }
        }
        expect(_edgeRms(pairs), lessThan(way == 'open' ? 1.6 : 1.0));
        expect(fadeError, lessThan(0.12));
      });
    }
  });

  group('device drags', () {
    for (final drag in _list(_fixture()['drags'])) {
      final name = drag['name']! as String;
      test('$name follows the finger and ends as UIKit did', () {
        final touches = [
          for (final v in (drag['touches']! as List<Object?>))
            [for (final x in (v! as List<Object?>)) (x! as num).toDouble()],
        ];
        final lift = (drag['lift']! as num).toDouble() - _rowsTrail;
        final motion = _opened(-10, _card, _page);
        motion.advance(0);
        final first = Offset(touches.first[1], touches.first[2]);
        // A touch on the leading edge is the edge pan, measured from the
        // touch before the one 15 points in.
        final edge = first.dx <= NavigationPopMotion.edgeWidth(402, phone: true)
            ? touches[touches.indexWhere((p) => p[1] - first.dx > 15) - 1]
            : null;
        if (edge == null) {
          motion.dragStart(0, first);
        } else {
          motion.edgePanStart(
            0,
            first,
            from: Offset(edge[1], edge[2]),
            rtl: false,
          );
        }
        var stop = 0.0;
        for (var i = 1; i < touches.length; i++) {
          final [t, x, y] = touches[i];
          if (t < lift && (x != touches[i - 1][1] || y != touches[i - 1][2])) {
            stop = t;
          }
        }
        var next = 1;
        bool? dismissed;
        var dragSum = 0.0;
        var dragN = 0;
        var endSum = 0.0;
        var endN = 0;
        var restSum = 0.0;
        var restN = 0;
        for (final f in _list(drag['frames'])) {
          final t = (f['t']! as num).toDouble();
          while (next < touches.length && touches[next][0] <= t) {
            final p = touches[next];
            if (p[0] < lift) {
              motion.dragUpdate(p[0], Offset(p[1], p[2]));
            }
            next++;
          }
          if (dismissed == null && t >= lift) {
            final last = touches.last;
            motion.dragUpdate(lift, Offset(last[1], last[2]));
            dismissed = motion.dragEnd(lift);
            if (dismissed) _close(motion, lift, _card);
          }
          motion.advance(t);
          // The film shows only what is on the screen: a page larger than
          // the screen, as a drag back past its start holds it, is cut at
          // the screen's edges.
          final r = motion.seenAt(t).rect.intersect(_page);
          final want = f['rect']! as List<Object?>;
          final got = [r.left, r.top, r.right, r.bottom];
          for (var i = 0; i < 4; i++) {
            final w = want[i] as num?;
            if (w == null) continue;
            final d = got[i] - w.toDouble();
            if (t > stop + 0.1 && t < lift - 0.06) {
              restSum += d * d;
              restN++;
            }
            if (t < lift) {
              dragSum += d * d;
              dragN++;
            } else {
              endSum += d * d;
              endN++;
            }
          }
        }
        final dragRms = math.sqrt(dragSum / math.max(1, dragN));
        final endRms = math.sqrt(endSum / math.max(1, endN));
        final (dragLimit, endLimit, restLimit) = _dragLimits[name]!;
        expect(dismissed, drag['outcome'] == 'dismiss');
        expect(dragRms, lessThan(dragLimit));
        expect(endRms, lessThan(endLimit));
        if (restLimit != null) {
          expect(restN, greaterThan(0));
          expect(math.sqrt(restSum / restN), lessThan(restLimit));
        }
      });
    }
  });

  group('motion', () {
    test('a pop asked before the zoom starts waits for it: the page zooms '
        'out in full, then back into the source from rest', () {
      final motion = ZoomPageMotion(page: _page);
      double? deferred;
      motion
        ..onDeferredLeave = ((t) => deferred = t)
        ..sourceMoved(0, const SourceGeometry(rect: _card))
        ..open(0);
      expect(motion.leave(0), isTrue);
      expect(motion.presence, PresenceStatus.leaving);
      motion.advance(0.01);
      expect(motion.presence, PresenceStatus.leaving);
      motion.start(0.02);
      var t = 0.02;
      var reach = 0.0;
      while (deferred == null && t < 3) {
        t += 1 / 120;
        motion.advance(t);
        reach = math.max(reach, motion.reach);
        expect(motion.presence, PresenceStatus.leaving);
      }
      expect(deferred, isNotNull);
      expect(reach, moreOrLessEquals(1, epsilon: 1e-2));
      motion.advance(t + 3);
      expect(motion.reach, moreOrLessEquals(0, epsilon: 1e-2));
      expect(motion.presence, PresenceStatus.hidden);
    });

    test("a release pops the page when its travel less 10 plus 0.099 s of "
        'the pan velocity passes 150', () {
      bool releases(List<(double, double)> moves) {
        final motion = _opened(-10, _card, _page);
        motion.advance(0);
        motion.dragStart(0, const Offset(200, 300));
        for (final (t, y) in moves) {
          motion.advance(t);
          motion.dragUpdate(t, Offset(200, 300 + y));
        }
        final end = moves.last.$1 + 0.5;
        motion.advance(end);
        return motion.dragEnd(end);
      }

      List<(double, double)> steady(double to, double speed) => [
        for (var y = 10.0; y <= to; y += 10) (y / speed, y),
      ];
      expect(releases(steady(150, 260)), isTrue, reason: '140 + 25.7');
      expect(releases([...steady(148, 260), (1, 149), (1.25, 150)]), isFalse);
      expect(releases(steady(100, 800)), isTrue, reason: '90 + 79');
      expect(releases(steady(70, 670)), isFalse, reason: '60 + 66');
    });

    test('a drag holds the page as the iOS 27.2 simulator draws it: 82.66 '
        'points down from 347.67 on a 440 x 956 page shrinks it to 0.9424 '
        'about the touch and cuts it to 905.5 points, its bottom 1.5 above '
        "the screen's", () {
      final motion = ZoomPageMotion(page: _simPage);
      final held = motion.dragFrame(
        _simPage,
        const Offset(220, 347.67),
        const Offset(0, 82.66),
      );
      expect(held.left, closeTo(12.68, 0.01));
      expect(held.top, closeTo(101.25, 0.01));
      expect(held.width, closeTo(414.64, 0.01));
      expect(held.height, closeTo(853.29, 0.01));
    });

    test('a drag begins once the finger is over 10 points from its touch, '
        'takes 10 points out of each axis and counts along the axis it '
        'leans on most, the other from 0 on a rubber band; the move that '
        'begins it leaves the page, the next sends it on the critically '
        'damped 0.2 s spring', () {
      final motion = _opened(-10, _card, _page);
      motion.advance(0);
      motion.dragStart(0, const Offset(200, 300));
      motion.dragUpdate(0.01, const Offset(206, 308));
      motion.dragUpdate(0.02, const Offset(208, 320));
      motion.advance(0.1);
      expect(motion.seenAt(0.1).rect, rectMoreOrLessEquals(_page));
      motion.dragUpdate(0.1, const Offset(230, 360));
      final held = motion.dragFrame(
        _page,
        const Offset(208, 320),
        const Offset(22, 50),
      );
      final scale = held.width / _page.width;
      expect(scale, closeTo(1 - 0.4 * 50 / (0.6 * 874), 1e-9));
      const across = 22 * 402 * 0.55 / (402 + 0.55 * 22);
      expect(
        held.center.dx,
        closeTo(_page.center.dx + across + (1 - scale) * (208 - 201), 1e-9),
      );
      const w = 2 * math.pi / 0.2;
      const s = w * 0.05;
      final reached = 1 - (1 + s) * math.exp(-s);
      motion.advance(0.15);
      expect(
        motion.seenAt(0.15).rect.width,
        closeTo(402 + (held.width - 402) * reached, 1e-6),
      );
      motion.advance(2);
      expect(
        motion.seenAt(2).rect,
        rectMoreOrLessEquals(held, epsilon: 1e-3),
      );
    });

    test('a drag toward the left edge mirrors one toward the right, and a '
        'drag back past its start grows the page on the rubber band', () {
      final motion = ZoomPageMotion(page: _page);
      final right = motion.dragFrame(
        _page,
        const Offset(150, 400),
        const Offset(120, 30),
        direction: AxisDirection.right,
      );
      final left = motion.dragFrame(
        _page,
        const Offset(402 - 150, 400),
        const Offset(-120, 30),
        direction: AxisDirection.left,
      );
      expect(left.width, closeTo(right.width, 1e-9));
      expect(left.height, closeTo(right.height, 1e-9));
      expect(left.top, closeTo(right.top, 1e-9));
      expect(left.left, closeTo(402 - right.right, 1e-9));
      final back = motion.dragFrame(
        _page,
        const Offset(150, 400),
        const Offset(-30, 0),
        direction: AxisDirection.right,
      );
      expect(back.width, greaterThan(402));
    });

    test('a slow drag on the iOS 27.2 simulator: the page follows on the '
        'tracking spring, 0.85 / 0.08, from the touches as the app gets '
        'them, and settles where the finger stops', () {
      final motion = _opened(
        -10,
        const Rect.fromLTWH(40, 382, 120, 90),
        _simPage,
      );
      final (begun, x, y) = _simTouches[_simBegin];
      final (_, x0, y0) = _simTouches.first;
      motion.advance(begun);
      motion.dragStart(begun, Offset(x0, y0));
      motion.dragUpdate(begun, Offset(x, y), begin: true);
      var next = _simBegin + 1;
      var sum = 0.0;
      var n = 0;
      for (final (t, left, top, width, height) in _simFrames) {
        while (next < _simTouches.length && _simTouches[next].$1 <= t) {
          final (at, x, y) = _simTouches[next++];
          motion.dragUpdate(at, Offset(x, y));
        }
        motion.advance(t);
        final r = motion.seenAt(t).rect;
        for (final d in [
          r.left - left,
          r.top - top,
          r.width - width,
          r.height - height,
        ]) {
          sum += d * d;
          n++;
        }
      }
      expect(math.sqrt(sum / n), lessThan(0.5));
    });

    test("a committed preview grows as UIKit's commit runs: the size on "
        "UIKit's solved 0.5 / 0.7 spring with a kick, the center and the page "
        'on a critically '
        'damped 0.35, the preview out over 0.14 s, the backdrop covered from '
        '0.105 to 0.245 s, both filling the container', () {
      final motion = ZoomPageMotion(page: _page, commits: true);
      motion.sourceMoved(
        0,
        const SourceGeometry(rect: _card),
      );
      motion.open(0);
      motion.start(0);
      final center = Spring.settling(duration: 0.35, dampingRatio: 1);
      motion.advance(0.07);
      final mid = motion.seenAt(0.07);
      expect(mid.lookOpacity, closeTo(0.5, 0.02));
      expect(mid.dimming, 0);
      final travel =
          (mid.rect.center.dy - _card.center.dy) /
          (_page.center.dy - _card.center.dy);
      final w = 2 * math.pi / center.response;
      final left = (1 + w * 0.07) * math.exp(-w * 0.07);
      expect(travel, closeTo(1 - left, 0.03));
      final size = SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 387.2746, damping: 27.551),
        0,
        1,
        15,
      );
      expect(
        mid.rect.width,
        closeTo(_card.width + (_page.width - _card.width) * size.x(0.07), 1e-6),
      );
      motion.advance(0.175);
      expect(motion.seenAt(0.175).dimming, closeTo(0.5, 0.02));
      expect(motion.seenAt(0.175).lookOpacity, 0);
      final (scale, shift) = motion.seenAt(0.175).contentPlacement;
      final rect = motion.seenAt(0.175).rect;
      expect(
        scale,
        closeTo(math.max(rect.width / 402, rect.height / 874), 1e-9),
      );
      expect(shift.dx, closeTo((rect.width - 402 * scale) / 2, 1e-9));
      var widest = 0.0;
      for (var t = 0.0; t < 1.5; t += 1 / 120) {
        motion.advance(t);
        widest = math.max(widest, motion.seenAt(t).rect.width);
      }
      expect(widest, greaterThan(402), reason: 'the 0.7 spring overshoots');
      expect(
        motion.seenAt(1.5).rect,
        rectMoreOrLessEquals(_page, epsilon: 1e-3),
      );
      expect(motion.seenAt(1.5).fade, closeTo(1, 1e-3));
      expect(motion.seenAt(1.5).dimming, 1);
    });

    test('a drag moves the page within 22.5 degrees of down or of the '
        'trailing edge, and one outside gives up 15 points past the slop', () {
      final motion = ZoomPageMotion(page: _page);
      Offset at(double degreesOffDown, double distance) {
        final a = degreesOffDown * math.pi / 180;
        return Offset(math.sin(a), math.cos(a)) * distance;
      }

      expect(motion.allowsDrag(at(20, 20)), isTrue);
      expect(motion.allowsDrag(at(25, 20)), isNull);
      expect(motion.allowsDrag(at(25, 30)), isFalse);
      expect(motion.allowsDrag(at(80, 20)), isTrue, reason: 'sideways');
      expect(motion.allowsDrag(at(90, 20)), isTrue, reason: 'level');
      expect(
        motion.allowsDrag(at(100, 20)),
        isNull,
        reason: 'up and toward the trailing edge never moves the page',
      );
      expect(motion.allowsDrag(at(100, 30)), isFalse);
      expect(motion.allowsDrag(const Offset(0, -20)), isNull);
      expect(motion.allowsDrag(const Offset(0, -30)), isFalse);
    });

    test('the back swipe takes the leading 10 percent of the portrait '
        'width, 9 on phones 390 points wide or less', () {
      expect(
        NavigationPopMotion.edgeWidth(402, phone: true),
        moreOrLessEquals(40.2),
      );
      expect(
        NavigationPopMotion.edgeWidth(390, phone: true),
        moreOrLessEquals(35.1),
      );
      expect(NavigationPopMotion.edgeWidth(402, phone: false), 13);
    });

    test('a pop mid-open turns around with the velocity it had', () {
      final motion = _opened(0, _card, _page);
      final opening = _opened(0, _card, _page);
      final ahead = opening.seenAt(0.081).rect;
      final before = motion.seenAt(0.08).rect;
      _close(motion, 0.08, _card);
      expect(motion.rect, before);
      final after = motion.seenAt(0.081).rect;
      expect((after.width - ahead.width).abs(), lessThan(0.5));
    });

    test('the corner radius runs from the source to the display', () {
      final motion = _opened(0, _card, _page, sourceRadius: 16);
      motion.displayRadius = 62;
      expect(motion.seenAt(0).radius, closeTo(16, 1e-9));
      motion.advance(3);
      expect(motion.seenAt(3).radius, closeTo(62, 0.1));
      expect(motion.presence, PresenceStatus.shown);
    });

    test('a close rests on the source', () {
      final motion = _opened(0, _card, _page);
      motion.advance(2);
      _close(motion, 2, _card);
      motion.advance(4);
      expect(motion.presence, PresenceStatus.hidden);
      final r = motion.seenAt(4).rect;
      expect(r.left, closeTo(_card.left, 0.1));
      expect(r.height, closeTo(_card.height, 0.1));
    });
  });
}
