import 'dart:ui';

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter_test/flutter_test.dart';

// A page whose photo, in the middle of it, grows out of a square card that
// shows the middle of the photo.

const _page = Size(402, 874);
const _card = Rect.fromLTWH(136, 380, 130, 130);
const _photo = Rect.fromLTWH(0, 303, 402, 268);
const _middle = Rect.fromLTWH(67, 303, 268, 268);

const double _step = 1 / 120;

ZoomPageMotion _motion({
  Rect? Function()? target,
  Object Function()? of,
  bool commits = false,
}) =>
    ZoomPageMotion(
        page: Offset.zero & _page,
        commits: commits,
        clock: ManualMotionClock(),
      )
      ..target = _told(target, of: of)
      ..sourceMoved(0, const SourceGeometry(rect: _card))
      ..open(0);

// What the page tells of the photo it shows at [rect].
ZoomTarget? Function() _told(
  Rect? Function()? rect, {
  Object Function()? of,
}) =>
    () => switch (rect?.call()) {
      final rect? => (of: of?.call() ?? 'photo', rect: rect),
      null => null,
    };

// Where [rect] of what [placement] draws lands in the container.
Rect _drawn(ZoomPlacement placement, Rect rect) => Rect.fromLTWH(
  placement.shift.dx + rect.left * placement.scale,
  placement.shift.dy + rect.top * placement.scale,
  rect.width * placement.scale,
  rect.height * placement.scale,
);

Rect _lookIn(ZoomPageMotion motion) =>
    _drawn(motion.lookPlacement, Offset.zero & motion.lookSize);

// Runs [motion] from [from] until it rests, telling [each] of every frame.
double _run(
  ZoomPageMotion motion,
  double from,
  void Function(double t) each,
) {
  var t = from;
  do {
    t += _step;
    motion
      ..advance(t)
      ..followTarget(t);
    each(t);
  } while (!motion.isSettled);
  return t;
}

void main() {
  void coincide(ZoomPageMotion motion, Rect part, double t) => expect(
    _lookIn(motion),
    rectMoreOrLessEquals(
      _drawn(motion.contentPlacement, part),
      epsilon: 1e-6,
    ),
    reason: 't $t',
  );

  void fillsAt(ZoomPageMotion motion, Rect container) => expect(
    _lookIn(motion),
    rectMoreOrLessEquals(Offset.zero & container.size, epsilon: 0.5),
  );

  test('the look lies over the middle of the photo on the way in and back, and '
      'alone fills the container at the card', () {
    final motion = _motion(target: () => _photo)..start(0);
    fillsAt(motion, _card);
    var t = _run(motion, 0, (t) => coincide(motion, _middle, t));
    expect(motion.contentPlacement.scale, closeTo(1, 1e-3));
    expect(motion.contentPlacement.shift.distance, lessThan(0.5));

    motion.leave(t);
    expect(motion.contentPlacement.scale, closeTo(1, 1e-3));
    t = _run(motion, t, (t) => coincide(motion, _middle, t));
    fillsAt(motion, _card);
  });

  group('a page that a preview commits into', () {
    void centered(ZoomPageMotion motion, double t) {
      for (final (placement, size) in [
        (motion.contentPlacement, _page),
        (motion.lookPlacement, motion.lookSize),
      ]) {
        expect(
          _drawn(placement, Offset.zero & size).center,
          offsetMoreOrLessEquals(motion.rect.size.center(Offset.zero)),
          reason: 't $t',
        );
      }
    }

    test('fills the container with both on the way in, and goes back with the '
        'look over the middle of the photo', () {
      final motion = _motion(target: () => _photo, commits: true)..start(0);
      var t = _run(motion, 0, (t) => centered(motion, t));
      motion.leave(t);
      expect(motion.contentPlacement.scale, closeTo(1, 1e-3));
      expect(motion.contentPlacement.shift.distance, lessThan(0.5));
      t = _run(motion, t, (t) => coincide(motion, _middle, t));
      fillsAt(motion, _card);
    });

    test('goes back so where a finger threw it away', () {
      final motion = _motion(target: () => _photo, commits: true)..start(0);
      var t = _run(motion, 0, (_) {});
      motion.dragStart(t, const Offset(200, 300));
      for (var dragged = 0.0; dragged < 240; dragged += 12) {
        t += _step;
        motion
          ..dragUpdate(t, Offset(200, 300 + dragged))
          ..advance(t)
          ..followTarget(t);
        if (motion.reach < 1) coincide(motion, _middle, t);
      }
      motion.leave(t);
      _run(motion, t, (t) => coincide(motion, _middle, t));
      fillsAt(motion, _card);
    });

    test('goes back as it came where it leaves before it is in', () {
      final motion = _motion(target: () => _photo, commits: true)..start(0);
      var t = 0.0;
      while (t < 0.1) {
        t += _step;
        motion
          ..advance(t)
          ..followTarget(t);
      }
      motion.leave(t);
      _run(motion, t, (t) => centered(motion, t));
    });
  });

  test('the page comes in around the photo and never shows its edge', () {
    final motion = _motion(target: () => _photo)..start(0);
    void covered(double t) {
      final page = _drawn(motion.contentPlacement, Offset.zero & _page);
      final Size(:width, :height) = motion.rect.size;
      expect(page.left, lessThan(1e-6), reason: 't $t');
      expect(page.right, greaterThan(width - 1e-6), reason: 't $t');
      expect(page.top, lessThan(0.5), reason: 't $t');
      expect(page.bottom, greaterThan(height - 0.5), reason: 't $t');
    }

    final t = _run(motion, 0, covered);
    motion.leave(t);
    _run(motion, t, covered);
  });

  test(
    'a photo that is wider than the page has the look beneath the page until '
    'that reaches the sides of the container',
    () {
      const photo = Rect.fromLTWH(-454, 0, 1311, 874);
      final motion = _motion(target: () => photo)..start(0);
      final left = <double>[];
      for (var t = 0.0; left.isEmpty || left.last > 1e-6; t += _step / 100) {
        motion
          ..advance(t)
          ..followTarget(t);
        left.add(_drawn(motion.contentPlacement, Offset.zero & _page).left);
        if (left.last > 1e-6) {
          expect(motion.lookOpacity, 1, reason: 't $t, ${left.last}');
        }
      }
      expect(left, contains(inExclusiveRange(0, 0.1)));
    },
  );

  test('a page out of a source with no size opens and goes back', () {
    final motion = _motion(target: () => _photo)
      ..sourceMoved(0, SourceGeometry(rect: _card.center & Size.zero))
      ..start(0);
    void finite(double t) {
      for (final placement in [motion.contentPlacement, motion.lookPlacement]) {
        expect(placement.scale.isFinite, isTrue, reason: 't $t');
        expect(placement.shift.isFinite, isTrue, reason: 't $t');
      }
    }

    finite(0);
    final t = _run(motion, 0, finite);
    motion.leave(t);
    finite(t);
    _run(motion, t, finite);
  });

  test('without one the look lies from side to side at the top', () {
    final motion = _motion(target: () => null)..start(0);
    void atTop(double t) {
      final Size(:width) = motion.rect.size;
      expect(motion.contentPlacement.scale, width / _page.width);
      expect(motion.contentPlacement.shift, Offset.zero);
      expect(motion.lookPlacement.shift, Offset.zero);
      expect(motion.lookPlacement.scale, width / motion.lookSize.width);
    }

    final t = _run(motion, 0, atTop);
    motion.leave(t);
    _run(motion, t, atTop);
  });

  test('a page turned to another photo goes back by where that one is', () {
    var photo = _photo;
    final motion = _motion(target: () => photo)..start(0);
    var t = _run(motion, 0, (_) {});
    photo = const Rect.fromLTWH(0, 200, 402, 402);
    motion.leave(t);
    t = _run(motion, t, (t) => coincide(motion, photo, t));
    fillsAt(motion, _card);
  });

  test('a photo that goes past the edges of the page takes the look there', () {
    // Enlarged by two fingers, and moved.
    const photo = Rect.fromLTWH(-500, 80, 1005, 670);
    const middle = Rect.fromLTWH(-332.5, 80, 670, 670);
    final motion = _motion(target: () => photo)..start(0);
    final t = _run(motion, 0, (t) => coincide(motion, middle, t));
    expect(motion.contentPlacement.scale, closeTo(1, 1e-3));
    motion.leave(t);
    _run(motion, t, (t) => coincide(motion, middle, t));
    fillsAt(motion, _card);
  });

  // One that two fingers moved to its start shows beside the page what neither
  // the page nor the look has: of that the photo alone is asked for.
  for (final (what, photo, moved) in const [
    ('fills the page', Rect.fromLTWH(-126.75, 0, 655.5, 874), false),
    ('fills the page from its start', Rect.fromLTWH(0, 0, 655.5, 874), false),
    ('is a little wider', Rect.fromLTWH(-90.35, 0, 582.7, 874), false),
    ('lies on its side', Rect.fromLTWH(-454.5, 0, 1311, 874), false),
    ('is enlarged', Rect.fromLTWH(-201, 169, 804, 536), false),
    ('is enlarged and moved', Rect.fromLTWH(0, 169, 804, 536), true),
    ('leaves room on the page', _photo, false),
  ]) {
    for (final thrown in [false, true]) {
      test('a photo that $what goes back with no gap in the container'
          '${thrown ? ' as a finger throws it' : ''}', () {
        final motion = _motion(target: () => photo)..start(0);
        void filled(double t) {
          final Size(:width, :height) = motion.rect.size;
          // The page goes from beside the look as it lands.
          final lands = motion.reach < ZoomPageTuning.landingReach;
          final whole = [
            if (lands || motion.fade > 0.998)
              _drawn(motion.contentPlacement, Offset.zero & _page),
            if (motion.lookOpacity > 0.998) _lookIn(motion),
          ];
          final shown = _drawn(motion.contentPlacement, photo);
          for (var i = 0; i <= 20; i++) {
            for (var j = 0; j <= 20; j++) {
              final at = Offset(
                0.3 + (width - 0.6) * i / 20,
                0.3 + (height - 0.6) * j / 20,
              );
              if (moved && !shown.contains(at)) continue;
              expect(
                whole.any((rect) => rect.contains(at)),
                isTrue,
                reason: 't $t: $at of ${motion.rect.size} in none of $whole',
              );
            }
          }
        }

        var t = _run(motion, 0, (_) {});
        if (thrown) {
          motion.dragStart(t, const Offset(200, 300));
          for (var i = 0; i < 20; i++) {
            t += _step;
            motion.dragUpdate(t, Offset(200 + i * 2, 300 + i * 14));
            filled(t);
          }
          expect(motion.dragEnd(t), isTrue);
        }
        motion.leave(t);
        _run(motion, t, filled);
        fillsAt(motion, _card);
      });
    }
  }

  test('the look goes along with a photo that moves on the way, as one of a '
      'pager that still turns', () {
    var photo = _photo.shift(const Offset(180, 0));
    final motion = _motion(target: () => photo)..start(0);
    var t = _run(motion, 0, (_) {});
    motion.leave(t);
    for (var frame = 0; frame < 60; frame++) {
      t += _step;
      photo = photo.shift(const Offset(-3, 0));
      motion
        ..advance(t)
        ..followTarget(t);
      coincide(motion, _middle.shift(photo.topLeft - _photo.topLeft), t);
    }
  });

  // Measured on iOS: a card of 200 x 80 points whose look lies over a part of
  // 300 x 120 points of the page, in frames of the way in and of the way back.
  for (final (width, left, top) in const [
    (250.3, 7.85, 15.3),
    (274.3, 12.8, 24.7),
    (280.7, 14.35, 28.0),
    (296.0, 17.65, 35.3),
    (315.3, 22.85, 44.7),
  ]) {
    test('in a container $width wide the look and the photo of the page both '
        'start $left from its side and $top from its top', () {
      const card = Size(200, 80);
      const photo = Rect.fromLTWH(51, 100, 300, 120);
      final reach = (width - card.width) / (_page.width - card.width);
      final shown = ZoomFrame.shownAround(
        ZoomFrame.partUnder(card, page: _page, target: photo, lined: 1),
        page: _page,
        frame: Size(width, lerpDouble(card.height, _page.height, reach)!),
        reach: reach,
        look: 1,
      );
      final scale = width / shown.width;
      expect((photo.left - shown.left) * scale, closeTo(left, 0.8));
      expect((photo.top - shown.top) * scale, closeTo(top, 0.8));
      expect(
        photo.width * scale,
        closeTo(width * (1 - (1 - photo.width / _page.width) * reach), 1e-9),
      );

      final motion =
          ZoomPageMotion(page: Offset.zero & _page, clock: ManualMotionClock())
            ..target = _told(() => photo)
            ..sourceMoved(
              0,
              SourceGeometry(rect: const Offset(60, 300) & card),
            )
            ..open(0)
            ..start(0);
      for (var t = 0.0; motion.rect.width < width; t += 1 / 1200) {
        motion.advance(t);
      }
      expect(_lookIn(motion).left, closeTo(left, 1));
      expect(_lookIn(motion).top, closeTo(top, 1));
    });
  }

  for (final (what, from, to) in [
    ('comes in place of another', _photo, _photo.shift(const Offset(0, -203))),
    ('comes', null, _photo),
    ('goes', _photo, null),
  ]) {
    test('a photo that $what on a page a finger holds leaves the page where '
        'the finger has it, and the page goes on from there', () {
      for (final lets in [false, true]) {
        var photo = from;
        final motion = _motion(target: () => photo, of: () => photo ?? 0)
          ..start(0);
        var t = _run(motion, 0, (_) {});
        const finger = Offset(200, 300);
        motion.dragStart(t, finger);
        void hold(Offset travel) {
          t += _step;
          motion
            ..dragUpdate(t, finger + travel)
            ..advance(t)
            ..followTarget(t);
          expect(motion.contentPlacement.shift.distance, lessThan(0.05));
        }

        for (var i = 1; i <= 60; i++) {
          hold(Offset(0, 12.0 * i.clamp(0, 20)));
        }
        photo = to;
        if (!lets) {
          for (var i = 0; i < 90; i++) {
            hold(const Offset(0, 240));
          }
        }
        motion.leave(t);
        expect(motion.contentPlacement.shift.distance, lessThan(0.05));
        _run(motion, t, (_) {});
        fillsAt(motion, _card);
      }
    });
  }

  for (final (what, from, to) in [
    ('comes in place of another', _photo.shift(const Offset(-402, 0)), _photo),
    ('comes', null, _photo),
    ('goes', _photo, null),
  ]) {
    test('a photo that $what on the way takes the page along with no jump', () {
      var photo = from;
      final motion = _motion(target: () => photo, of: () => photo!)..start(0);
      final opened = _run(motion, 0, (_) {});
      motion.leave(opened);
      var last = _drawn(motion.contentPlacement, Offset.zero & _page);
      var moved = Offset.zero;
      _run(motion, opened, (t) {
        if (t > opened + 0.1) photo = to;
        final page = _drawn(motion.contentPlacement, Offset.zero & _page);
        final step = page.topLeft - last.topLeft;
        if (t > opened + 0.05) {
          expect((step - moved).distance, lessThan(8), reason: 't $t');
        }
        (last, moved) = (page, step);
      });
      fillsAt(motion, _card);
    });
  }

  test(
    'a page opened again while the last one goes back has its photo over the '
    'card from the start, and that one shows none',
    () {
      final first = _motion(target: () => _photo)..start(0);
      var t = _run(first, 0, (_) {});
      first.leave(t);
      for (var i = 0; i < 20; i++) {
        t += _step;
        first
          ..advance(t)
          ..followTarget(t);
      }
      final second =
          ZoomPageMotion(page: Offset.zero & _page, clock: first.clock)
            ..target = _told(() => _photo)
            ..landing = first
            ..sourceMoved(t, const SourceGeometry(rect: _card))
            ..open(t)
            ..start(t);
      fillsAt(second, _card);
      expect((first.fade, first.lookOpacity), (0, 0));
      _run(second, t, (t) => coincide(second, _middle, t));
      expect(second.contentPlacement.scale, closeTo(1, 1e-3));
    },
  );

  test('a photo that fills the page fades out with it, no wider than the page, '
      'where nothing shows its source, and grows to its size without a jump '
      'where the source comes back', () {
    const wide = Rect.fromLTWH(-455, 0, 1311, 874);
    for (final back in [null, 0.05, 0.15, 0.25]) {
      final motion = _motion(target: () => wide)..start(0);
      final open = _run(motion, 0, (_) {});
      motion
        ..sourceMoved(open, null)
        ..leave(open);
      var last = motion.contentPlacement;
      var met = false;
      _run(motion, open, (t) {
        if (!met && back != null && t >= open + back) {
          met = true;
          motion.sourceMoved(t, const SourceGeometry(rect: _card));
        }
        final content = motion.contentPlacement;
        if (back == null) {
          final page = _drawn(content, Offset.zero & _page);
          final frame = Offset.zero & motion.rect.size;
          expect(
            page.inflate(0.5).expandToInclude(frame),
            page.inflate(0.5),
            reason: '$t',
          );
        }
        expect(
          content.scale / last.scale,
          inInclusiveRange(0.8, 1.25),
          reason: '$back, $t',
        );
        last = content;
      });
      if (back != null) {
        final look = _lookIn(motion);
        expect(look.width, closeTo(_card.width, 0.5), reason: '$back');
        expect(look.left, closeTo(0, 0.5), reason: '$back');
      }
    }
  });
}
