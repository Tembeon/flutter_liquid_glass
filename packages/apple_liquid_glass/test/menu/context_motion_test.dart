import 'dart:convert';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_morph_spec.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/raw/menu.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

const Offset _held = Offset(201, 300);
const Size _screen = Size(402, 874);
const double _frame = 1 / 120;

List<List<double>> _frames(Object? raw) => <List<double>>[
  for (final sample in (raw! as List).cast<List<Object?>>())
    <double>[for (final value in sample) (value! as num).toDouble()],
];

Map<String, Object?> _json(String name) => (jsonDecode(
  Fixtures.read('test/fixtures/ios27-device/context_menu/$name.json'),
) as Map).cast<String, Object?>();

Size _card(Map<String, Object?> c) {
  final size = (c['card']! as List).cast<num>();
  return Size(size[0].toDouble(), size[1].toDouble());
}

/// A context menu motion for a [size] view held at [at], with a menu of
/// four rows [height] points tall in all.
MenuMotion _motion(Size size, {double height = 208, Offset at = _held}) {
  final held = Rect.fromCenter(
    center: at,
    width: size.width,
    height: size.height,
  );
  final preview = MenuAttachment.fitPreview(
    preferred: size * ContextPreview.scaleOf(size),
    bounds: _screen,
  );
  return MenuMotionInternal.create(
    source: MenuSource(held),
    bounds: _screen,
    tuning: MenuTuning.context,
    layout: ({required bool reversed}) => MenuLayout.uniform(
      4,
      rowHeight: (height - 20) / 4,
      reversed: reversed,
    ),
    attachment: MenuAttachment(
      held: held,
      preview: Rect.fromCenter(
        center: at,
        width: preview.width,
        height: preview.height,
      ),
    ),
  );
}

/// Takes the finger on [motion] along [way] from time [t] on, and returns when
/// it is there.
double _go(MenuMotion motion, double t, List<Offset> way) {
  var now = t;
  for (var leg = 1; leg < way.length; leg++) {
    for (var i = 1; i <= 40; i++) {
      now += _frame;
      motion.pointerMove(now, Offset.lerp(way[leg - 1], way[leg], i / 40)!);
    }
  }
  return now;
}

/// The rms error of [device] samples (`(t, value)`) against [ours] at the
/// best placement of our zero within 0.25 s before the first device
/// sample.
double _replayError(
  List<(double, double)> device,
  List<(double, double)> ours,
) {
  double at(double t) {
    if (t <= ours.first.$1) return ours.first.$2;
    for (var i = 1; i < ours.length; i++) {
      final (t1, v1) = ours[i];
      if (t <= t1) {
        final (t0, v0) = ours[i - 1];
        return v0 + (v1 - v0) * (t - t0) / (t1 - t0);
      }
    }
    return ours.last.$2;
  }

  var best = double.infinity;
  for (var i = 0; i < 500; i++) {
    final zero = device.first.$1 - i / 2000;
    var squares = 0.0;
    for (final (t, value) in device) {
      final error = at(t - zero) - value;
      squares += error * error;
    }
    best = math.min(best, math.sqrt(squares / device.length));
  }
  return best;
}

Map<String, Object?> _simulator(String name) => (jsonDecode(
  Fixtures.read('test/fixtures/ios27/context_menu/$name.json'),
) as Map).cast<String, Object?>();

List<Map<String, Object?>> _cases(Map<String, Object?> json) =>
    (json['cases']! as List).cast<Map<String, Object?>>();

List<double> _numbers(Object? raw) => [
  for (final value in raw! as List) (value! as num).toDouble(),
];

void main() {
  test('the context morph runs on the preview spring both ways, without '
      'kicks or fusion', () {
    const spec = MenuMorphSpec.context;
    expect(spec.absorb, spec.eject);
    expect(spec.speed, 1);
    expect(spec.kicks, isFalse);
    expect(spec.fuses, isFalse);
    expect(MenuTuning.context.openSpring, spec.eject);
    expect(MenuTuning.context.closeSpring, spec.eject);
  });

  test('the menu starts at 0.4 of the held view, no wider than its own '
      'shorter side, on every recorded size', () {
    final growth = _json('growth');
    var count = 0;
    for (final c in (growth['cases']! as List).cast<Map<String, Object?>>()) {
      final blob = (c['blob'] as List?)?.cast<num>();
      if (blob == null) continue;
      final menu = (c['menu']! as List).cast<num>();
      final size =
          MenuAttachment.originSize(
            _card(c),
            Size(menu[2].toDouble(), menu[3].toDouble()),
          ) *
          MenuAttachment.originScale;
      expect(
        size.width,
        closeTo(blob[0].toDouble(), 0.4),
        reason: '${c['name']}',
      );
      expect(
        size.height,
        closeTo(blob[1].toDouble(), 0.4),
        reason: '${c['name']}',
      );
      count++;
    }
    expect(count, 17);
  });

  test('the menu stands 16 points below the lifted preview, centered on it, '
      'and starts out of the held view', () {
    final growth = _json('growth');
    for (final c in (growth['cases']! as List).cast<Map<String, Object?>>()) {
      final blob = (c['blob'] as List?)?.cast<num>();
      if (blob == null) continue;
      final menu = (c['menu']! as List).cast<num>();
      final motion = _motion(_card(c), height: menu[3].toDouble());
      motion.open(0);
      motion.advance(0);
      final start = motion.menuBlob.rect;
      expect(start.center.dx, closeTo(201, 1e-9), reason: '${c['name']}');
      expect(start.center.dy, closeTo(300, 1e-9), reason: '${c['name']}');
      expect(
        start.width,
        closeTo(blob[0].toDouble(), 0.4),
        reason: '${c['name']}',
      );
      expect(start.height, closeTo(blob[1].toDouble(), 0.4));
      expect(motion.drawsSource, isFalse);
      final bounds = motion.silhouette!.path.getBounds();
      expect((bounds.topLeft - start.topLeft).distance, lessThan(1e-3));
      expect(bounds.size.width, closeTo(start.width, 1e-3));
      motion.advance(2);
      final rect = motion.menuBlob.rect;
      expect(rect.center.dx, closeTo(menu[0].toDouble(), 0.01));
      expect(rect.center.dy, closeTo(menu[1].toDouble(), 0.01));
      expect(rect.width, closeTo(menu[2].toDouble(), 0.01));
      expect(rect.height, closeTo(menu[3].toDouble(), 0.01));
      expect(motion.previewShift, Offset.zero);
      expect(motion.opensDown, isTrue);
    }
  });

  final morph = _json('morph');
  final cases = (morph['cases']! as List).cast<Map<String, Object?>>();
  for (final name in <String>['ctxd-m-1', 'ctxd-l-1']) {
    test('$name: the menu replays the device morph, open and close', () {
      final c = cases.firstWhere((Map<String, Object?> c) => c['name'] == name);
      final size = _card(c);
      final rect = (c['menuRect']! as List).cast<num>();
      final menuY = rect[1].toDouble();
      final parts = (c['menu']! as Map).cast<String, Object?>();
      final motion = _motion(size, height: rect[3].toDouble());
      // A few frames at rest before each change: the device's first frames
      // may still be at rest, and the alignment only moves our zero
      // earlier.
      const preRoll = 6;
      final open = <(double, Rect)>[
        for (var i = -preRoll; i < 0; i++) (i * _frame, motion.menuBlob.rect),
      ];
      motion.open(0);
      for (var i = 0; i <= 240; i++) {
        motion.advance(i * _frame);
        open.add((i * _frame, motion.menuBlob.rect));
      }
      expect(motion.isSettled, isTrue);
      const closeAt = 3.0;
      final close = <(double, Rect)>[
        for (var i = -preRoll; i < 0; i++) (i * _frame, motion.menuBlob.rect),
      ];
      motion.close(closeAt);
      for (var i = 0; i <= 120; i++) {
        motion.advance(closeAt + i * _frame);
        close.add((i * _frame, motion.menuBlob.rect));
      }
      final deviceOpen = <(double, double)>[
        for (final f in _frames(parts['open']))
          (f[0], (f[2] - 300) / (menuY - 300)),
      ];
      final deviceClose = <(double, double)>[
        for (final f in _frames(parts['close']))
          if (f[2] > 300 + 0.05 * (menuY - 300))
            (f[0], (menuY - f[2]) / (menuY - 300)),
      ];
      final ourOpen = <(double, double)>[
        for (final (t, r) in open) (t, (r.center.dy - 300) / (menuY - 300)),
      ];
      final ourClose = <(double, double)>[
        for (final (t, r) in close) (t, (menuY - r.center.dy) / (menuY - 300)),
      ];
      final openError = _replayError(deviceOpen, ourOpen);
      final closeError = _replayError(deviceClose, ourClose);
      final sizes = <double>[];
      final peaks = <double>[];
      for (final axis in <int>[3, 4]) {
        final extent = rect[axis - 1].toDouble();
        final blob = _frames(parts['open']).first[axis];
        final device = <(double, double)>[
          for (final f in _frames(parts['open']))
            (f[0], (f[axis] - blob) / (extent - blob)),
        ];
        final ours = <(double, double)>[
          for (final (t, r) in open)
            (t, ((axis == 3 ? r.width : r.height) - blob) / (extent - blob)),
        ];
        sizes.add(_replayError(device, ours));
        peaks.add(ours.map(((double, double) f) => f.$2).reduce(math.max));
      }
      printOnFailure(
        '$name menu replay: open $openError, close $closeError, '
        'width ${sizes[0]}, height ${sizes[1]}, peaks $peaks',
      );
      // Fractions of the travel. The close sits on the measured spring's
      // own floor for these frames (0.75 / 0.76 percent for l / m with the
      // spring released from rest at its best start).
      expect(openError, lessThan(0.005), reason: 'open');
      expect(closeError, lessThan(0.008), reason: 'close');
      expect(sizes[0], lessThan(0.008), reason: 'width');
      expect(sizes[1], lessThan(0.008), reason: 'height');
      for (final peak in peaks) {
        expect(peak, inInclusiveRange(1.01, 1.02));
      }
      expect((close.last.$2.center - _held).distance, lessThan(1e-3));
    });
  }

  test('a menu that does not fit below the preview stands above it, '
      'reversed; one that fits nowhere shifts the preview with it', () {
    final held = Rect.fromCenter(
      center: const Offset(201, 700),
      width: 120,
      height: 80,
    );
    final preview = held.inflate(9);
    final above = MenuMotion.placeAttached(
      attachment: MenuAttachment(held: held, preview: preview),
      size: const Size(250, 208),
      bounds: _screen,
    );
    expect(above.down, isFalse);
    expect(above.shift, Offset.zero);
    expect(above.rect.bottom, preview.top - 16);
    final tall = MenuMotion.placeAttached(
      attachment: MenuAttachment(held: held, preview: preview),
      size: const Size(250, 700),
      bounds: _screen,
    );
    expect(tall.down, isTrue);
    expect(tall.rect.bottom, 874 - MenuTuning.contextMargin);
    expect(tall.rect.top, preview.bottom + tall.shift.dy + 16);
    expect(tall.shift.dx, 0);
    expect(tall.shift.dy, lessThan(0));
  });

  // As on the iOS 27.3 simulator, a card of 200 by 100 near the foot and one
  // that hangs over it.
  for (final top in [735.0, 800.0]) {
    test('a preview that hangs over the foot from $top comes up just into the '
        'room, the menu above it', () {
      final held = Rect.fromLTWH(101, top, 200, 100);
      final placed = MenuMotion.placeAttached(
        attachment: MenuAttachment(
          held: held,
          preview: Rect.fromCenter(
            center: held.center,
            width: 226,
            height: 113,
          ),
        ),
        size: const Size(250, 188),
        bounds: _screen,
        padding: const EdgeInsets.only(top: 62, bottom: 34),
      );
      expect(placed.down, isFalse);
      expect(held.center.dy + 113 / 2 + placed.shift.dy, 824);
      expect(placed.rect.bottom, 824 - 113 - 16);
    });
  }

  test('a menu whose preview has an accessory stands below it, the column '
      'shifted as far as the safe area asks', () {
    const size = Size(250, 208);
    const accessory = 60.0;
    for (final y in [120.0, 400.0, 700.0, 780.0]) {
      final preview = Rect.fromLTWH(100, y, 200, 80);
      final placed = MenuMotion.placeAttached(
        attachment: MenuAttachment(
          held: preview.deflate(9),
          preview: preview,
          accessory: accessory,
        ),
        size: size,
        bounds: _screen,
      );
      final shifted = preview.shift(placed.shift);
      expect(placed.down, isTrue);
      expect(placed.rect.top, shifted.bottom + 16);
      expect(
        placed.rect.bottom,
        lessThanOrEqualTo(_screen.height - MenuTuning.contextMargin),
      );
      expect(
        shifted.top - accessory,
        greaterThanOrEqualTo(MenuTuning.contextMargin),
      );
      expect(placed.shift.dy, y < 500 ? 0 : lessThan(0));
    }
  });

  for (final c in _cases(_simulator('morph'))) {
    test('${c['name']}: the shape and its content follow the simulator at '
        'every progress', () {
      final [x, y, width, height] = _numbers(c['held']);
      final menu = _numbers(c['menu']);
      final frames = _frames(c['frames']);
      final motion = _motion(
        Size(width, height),
        height: menu[3],
        at: Offset(x, y),
      );
      motion.open(0);
      motion.advance(3);
      expect(motion.menuRect.center.dx, closeTo(menu[0], 0.4));
      expect(motion.menuRect.center.dy, closeTo(menu[1], 0.4));
      final drift = motion.menuRect.center - Offset(menu[0], menu[1]);
      motion.close(3);
      var next = frames.length - 1;
      var last = motion.progress;
      var before = motion.menuBlob.rect;
      for (var t = 3.0; next >= 0 && t < 4; t += 0.0005) {
        motion.advance(t);
        final p = motion.progress;
        final rect = motion.menuBlob.rect;
        for (; next >= 0 && frames[next][0] >= p; next--) {
          final [at, x, y, w, h] = frames[next];
          final ours = p == last
              ? rect
              : Rect.lerp(before, rect, (last - at) / (last - p))!;
          expect(ours.width, closeTo(w, 0.05), reason: 'width at $at');
          expect(ours.height, closeTo(h, 0.05), reason: 'height at $at');
          expect(ours.center.dx, closeTo(x + drift.dx * at, 0.05));
          expect(ours.center.dy, closeTo(y + drift.dy * at, 0.05));
          final content = motion.contentRect;
          final fill = math.max(rect.width / 250, rect.height / menu[3]);
          expect(content.topLeft, rect.topLeft, reason: 'content at $at');
          expect(content.width, closeTo(250 * fill, 1e-6));
          expect(content.height, closeTo(menu[3] * fill, 1e-6));
          expect(motion.contentScale, closeTo(fill, 1e-9));
        }
        last = p;
        before = rect;
      }
      expect(next, -1, reason: 'every frame is met');
    });
  }

  test('the glass and the rows leave before the shape is back in the held '
      'view, and come the same way', () {
    final motion = _motion(const Size(120, 80));
    motion.open(0);
    void expectPresence(double t) {
      final p = motion.progress.clamp(0.0, 1.0);
      expect(motion.glassOpacity, closeTo(p * p * p, 1e-9), reason: '$t');
      expect(motion.contentOpacity, closeTo(p * p, 1e-9), reason: '$t');
      expect(
        motion.contentBlur / motion.contentScale,
        closeTo(4 * math.max(0, 1 - motion.progress), 1e-9),
        reason: '$t',
      );
    }

    for (var t = 0.0; t < 2; t += _frame) {
      motion.advance(t);
      expectPresence(t);
    }
    expect(motion.glassOpacity, closeTo(1, 1e-3));
    motion.close(2);
    expect(motion.isClosing, isTrue);
    final held = motion.source.shape;
    var inside = 0;
    for (var t = 2.0; t < 3 && motion.isPresented; t += _frame) {
      motion.advance(t);
      expectPresence(t);
      if (!held.contains(motion.menuBlob.rect.bottomCenter)) continue;
      inside++;
      expect(motion.glassOpacity, lessThan(0.03), reason: '$t');
    }
    expect(inside, greaterThan(5));
  });

  test('the finger that holds the menu open leaves it still and unlit until '
      'it moves on it', () {
    final motion = _motion(const Size(120, 80));
    motion.holdOpen(0, _held);
    motion.advance(2);
    final still = motion.menuBlob.rect;
    void expectStill() {
      final rect = motion.menuBlob.rect;
      expect((rect.topLeft - still.topLeft).distance, lessThan(1e-9));
      expect((rect.bottomRight - still.bottomRight).distance, lessThan(1e-9));
      expect(motion.contentStretch, const Offset(1, 1));
      expect(motion.touchGlow, isNull);
    }

    for (var i = 0; i < 240; i++) {
      final t = 2 + i * _frame;
      final angle = i * math.pi / 30;
      motion.pointerMove(
        t,
        _held + Offset(40 * math.cos(angle), 60 * math.sin(angle)),
      );
      expectStill();
    }
    motion.pointerMove(4, motion.menuRect.center);
    motion.advance(4.3);
    expectStill();
    expect(motion.isOpen, isTrue);
  });

  for (final c in _cases(_simulator('preview_drag'))) {
    test('${c['name']}: the preview follows the finger as the simulator '
        'shows', () {
      final [homeX, homeY] = _numbers(c['home']);
      final finger = _frames(c['finger']);
      final device = _frames(c['preview']);
      final motion = _motion(const Size(120, 80), height: 146);
      final ours = <(double, Offset)>[];
      var next = 1;
      if (finger.last[0] > 2) {
        motion.holdOpen(0.8, _held);
      } else {
        motion.open(-2);
        motion.advance(-0.1);
        motion.pointerDown(0, _held);
      }
      for (var i = 0; i < 6.5 / _frame; i++) {
        final t = i * _frame;
        for (; next < finger.length && finger[next][0] <= t; next++) {
          final [at, x, y, phase] = finger[next];
          if (at < motion.now) continue;
          if (phase == 3) {
            motion.pointerUp(at);
          } else {
            motion.pointerMove(at, Offset(x, y));
          }
        }
        if (t >= motion.now) motion.advance(t);
        ours.add((t, motion.previewPull));
      }
      // The recorder sees a touch about two frames before the screen shows
      // what it did.
      var best = double.infinity;
      for (var lag = 0; lag <= 5; lag++) {
        var squares = 0.0;
        for (final [t, x, y] in device) {
          final i = ((t / _frame).round() - lag).clamp(0, ours.length - 1);
          squares +=
              (ours[i].$2 - Offset(x - homeX, y - homeY)).distanceSquared;
        }
        best = math.min(best, math.sqrt(squares / device.length));
      }
      expect(best, lessThan(0.4));
      expect(ours.last.$2.distance, lessThan(0.01));
    });
  }

  // Measured on the iOS 27.3 simulator: where the preview stands once the
  // finger rests beside the menu and under it. The finger went over the menu
  // there, where ours lets go of the preview for good; here it goes around.
  for (final (finger, pulled) in [
    (const Offset(380, 480), 8.4),
    (const Offset(385, 385), 10.1),
    (const Offset(260, 640), 2.16),
  ]) {
    test('a finger that went around the menu to $finger pulls the preview as '
        'far as on the simulator', () {
      final motion = _motion(const Size(120, 80), height: 146);
      motion.holdOpen(0, _held);
      motion.advance(1);
      const beside = Offset(390, 312);
      final t = _go(motion, 1, [
        _held,
        _held + const Offset(0, 12),
        beside,
        Offset(beside.dx, finger.dy),
        finger,
      ]);
      motion.advance(t + 1);
      expect(motion.previewPull.dx, closeTo(pulled, 0.1));
      expect(motion.previewPull.dy, 0);
      expect(motion.contentStretch, const Offset(1, 1));
    });
  }

  for (final (where, at) in [
    ('below', _held),
    ('above', const Offset(201, 700)),
  ]) {
    for (final byHold in [true, false]) {
      final finger = byHold
          ? 'the finger that holds the menu open'
          : 'a new finger on the preview';
      test('once $finger has come onto the menu $where, it leaves the preview '
          'where that is and stretches the menu as one that landed there', () {
        final motion = _motion(const Size(120, 80), at: at);
        final button = _motion(const Size(120, 80), at: at);
        button.open(0);
        if (byHold) {
          motion.holdOpen(0, at);
        } else {
          motion.open(0);
          motion.advance(1);
          motion.pointerDown(1, at);
        }
        motion.advance(2);
        button.advance(2);
        final rest = motion.menuRect;
        var t = _go(motion, 2, [at, at + const Offset(70, 0)]);
        motion.advance(t += 1);
        final pulled = motion.previewPull;
        expect(pulled.dx, greaterThan(4));

        final onto = rest.center;
        motion.pointerMove(t, onto);
        button.pointerDown(t, onto);
        final far = motion.opensDown ? 1.0 : -1.0;
        for (final to in [
          rest.centerRight + const Offset(50, 0),
          rest.center + Offset(0, far * (rest.height / 2 + 120)),
          rest.centerLeft - const Offset(60, 0),
          at,
          rest.center + const Offset(30, 20),
        ]) {
          for (var i = 1; i <= 30; i++) {
            final next = Offset.lerp(onto, to, i / 30)!;
            motion.pointerMove(t += _frame, next);
            button.pointerMove(t, next);
            expect(motion.menuBlob.rect, button.menuBlob.rect, reason: '$to');
            expect(motion.contentStretch, button.contentStretch);
            expect((motion.previewPull - pulled).distance, lessThan(0.01));
            expect(motion.touchGlow, isNull);
          }
          for (var i = 0; i < 60; i++) {
            motion.advance(t += _frame);
          }
          button.advance(t);
          final stretched = motion.menuBlob.rect;
          if (rest.contains(to)) {
            expect(stretched, rectMoreOrLessEquals(rest, epsilon: 1));
          } else {
            final way = to - rest.center;
            final across = way.dx.abs() > rest.width / 2;
            final side = across
                ? Alignment(way.dx.sign, 0)
                : Alignment(0, way.dy.sign);
            final moved = side.withinRect(stretched) - side.withinRect(rest);
            expect(
              across ? moved.dx * way.dx.sign : moved.dy * way.dy.sign,
              greaterThan(1),
              reason: '$to',
            );
          }
        }
        motion.pointerUp(t);
        for (var i = 0; i < 240; i++) {
          motion.advance(t += _frame);
        }
        expect(motion.menuBlob.rect, rectMoreOrLessEquals(rest, epsilon: 0.01));
        expect(motion.previewPull.distance, lessThan(0.01));
        expect(motion.isOpen, isTrue);
      });
    }
  }

  test('under Reduce Motion a finger that has been on the menu moves neither '
      'it nor the preview', () {
    final motion = _motion(const Size(120, 80))
      ..traits = const MotionTraits(reduceMotion: true);
    motion.holdOpen(0, _held);
    motion.advance(2);
    final rest = motion.menuRect;
    final t = _go(motion, 2, [
      _held,
      rest.center,
      rest.centerRight + const Offset(70, 0),
    ]);
    motion.advance(t + 1);
    expect(motion.menuBlob.rect, rectMoreOrLessEquals(rest, epsilon: 0.01));
    expect(motion.previewPull.distance, lessThan(0.01));
  });

  // Measured on the iOS 27.3 simulator, a card 120 x 80 and its menu of
  // 250 x 146, 62 points below the finger unless said: how far the finger had
  // gone, 2 points at a time, without a drag and with one, which takes along
  // what the menu holds.
  const menu = Rect.fromLTRB(76, 362, 326, 508);
  const below = Rect.fromLTRB(76, 425, 326, 571);
  const near = Rect.fromLTRB(76, 272, 326, 418);
  for (final (name, landed, degrees, still, drags, menu) in [
    ('up', _held, -90, 36, 38, menu),
    ('up aslant', _held, -45, 38, 40, menu),
    ('right', _held, 0, 42, 44, menu),
    ('left', _held, 180, 40, 42, menu),
    ('10 degrees down', _held, 10, 44, 46, menu),
    ('20 degrees down', _held, 20, 50, 52, menu),
    ('25 degrees down', _held, 25, 56, 58, menu),
    ('30 degrees down', _held, 30, 62, 64, menu),
    ('35 degrees down', _held, 35, 74, null, menu),
    ('40 degrees down', _held, 40, 74, null, menu),
    ('right from the right', const Offset(252, 300), 0, 38, 40, menu),
    ('right from the left', const Offset(150, 300), 0, 44, 46, menu),
    ('right near the menu', const Offset(201, 332), 0, 48, 50, menu),
    ('right far from the menu', _held, 0, 38, 40, below),
    ('up from a wide row', const Offset(120, 240), -90, 36, 38, near),
    ('right along a wide row', const Offset(120, 240), 0, 60, 62, near),
    ('15 degrees down a row', const Offset(120, 240), 15, 90, null, near),
  ]) {
    for (final (mirror, flip) in [('', 1), (', the menu above', -1)]) {
      test('a finger takes what the menu holds along where it does on the '
          'simulator, $name$mirror', () {
        Offset flipped(Offset at) =>
            Offset(at.dx, _held.dy + flip * (at.dy - _held.dy));
        final stands = Rect.fromPoints(
          flipped(menu.topLeft),
          flipped(menu.bottomRight),
        );
        final way = Offset.fromDirection(degrees * math.pi / 180, 2);
        Offset? from;
        double? taken;
        for (var i = 1; i <= 60 && taken == null; i++) {
          final travel = way * i.toDouble();
          if (from == null && !MenuTuning.pullsPreview(travel)) continue;
          from ??= landed + travel;
          final off = MenuTuning.offMenuWay(
            flipped(landed + travel),
            landed: flipped(landed),
            from: flipped(from),
            menu: stands,
            side: flip.toDouble(),
          );
          if (off > MenuTuning.tearOffDistance) taken = travel.distance;
        }
        if (drags == null) {
          expect(taken ?? double.infinity, greaterThan(still));
        } else {
          expect(taken, inInclusiveRange(still, drags + 2.1));
        }
      });
    }
  }

  // Measured on the iOS 27.3 simulator, a finger that went down onto the menu
  // first: how far it came out of it, or back above where it had landed.
  for (final (name, out, by, still, drags) in [
    ('the right side', const Offset(326, 385), const Offset(1, 0), 14, 16),
    ('the left side', const Offset(76, 385), const Offset(-1, 0), 14, 16),
    ('the bottom', const Offset(201, 508), const Offset(0, 1), 63, 66),
    ('the top', _held, const Offset(0, -1), 27, 31),
  ]) {
    test('a finger that was on the menu takes along what that holds once it is '
        'out by $name', () {
      double off(double way) => MenuTuning.offMenuWay(
        out + by * way,
        landed: _held,
        from: _held + const Offset(0, 12),
        menu: menu,
        side: 1,
      );
      expect(off(still - 2.1), lessThan(MenuTuning.tearOffDistance));
      expect(off(drags.toDouble()), greaterThan(MenuTuning.tearOffDistance));
    });
  }

  test('a finger pulls the preview away from the menu, never toward it, and '
      'a closing menu takes the pull down with it', () {
    for (final (at, away) in [
      (_held, const Offset(0, -1)),
      (const Offset(201, 700), const Offset(0, 1)),
    ]) {
      final motion = _motion(const Size(120, 80), at: at);
      motion.holdOpen(0, at);
      motion.advance(1);
      expect(motion.opensDown, away.dy < 0);
      motion.pointerMove(1, at - away * 20);
      motion.pointerMove(1.1, at - away * 50);
      motion.advance(2);
      expect(motion.previewPull, Offset.zero);
      motion.pointerMove(2, at + away * 90);
      motion.advance(3);
      expect(motion.previewPull.dx, 0);
      expect(motion.previewPull.dy * away.dy, inInclusiveRange(4, 12));
      expect(motion.onPreview(at), isTrue);
      motion.close(3);
      expect(motion.onPreview(at), isFalse);
      var pull = motion.previewPull.distance;
      for (var t = 3.0; t < 4; t += _frame) {
        motion.advance(t);
        expect(motion.previewPull.distance, lessThanOrEqualTo(pull + 0.01));
        pull = motion.previewPull.distance;
      }
      expect(pull, lessThan(1e-9));
      expect(motion.isPresented, isFalse);
    }
  });

  test('a menu that goes with its page takes the preview along with the held '
      'view and fades it, and one brought back does not jump', () {
    const held = Rect.fromLTWH(141, 260, 120, 80);
    final motion = _motion(held.size)
      ..open(0)
      ..advance(1);
    expect((motion.previewOpacity, motion.previewCarry), (1, Offset.zero));
    motion.leaveWithPage(1);
    expect(motion.hidesSource, isFalse);
    motion
      ..sourceMoved(1, const SourceGeometry(rect: held))
      ..sourceMoved(
        1.1,
        SourceGeometry(rect: held.shift(const Offset(-100, 0))),
      )
      ..advance(1.1);
    final opacity = motion.previewOpacity;
    expect(opacity, inExclusiveRange(0, 1));
    expect(motion.previewCarry, const Offset(-100, 0));
    motion.open(1.1);
    expect(motion.previewOpacity, moreOrLessEquals(opacity, epsilon: 1e-6));
    motion
      ..leaveWithPage(1.2)
      ..advance(3);
    expect(motion.previewOpacity, moreOrLessEquals(0, epsilon: 1e-6));
    expect(motion.presence, PresenceStatus.hidden);
    motion.open(3);
    expect(motion.previewOpacity, 1);
  });

  test(
    'the preview is as faint as the held view is where it is back there, and '
    'whole over the open menu',
    () {
      const held = Rect.fromLTWH(141, 260, 120, 80);
      final motion = _motion(held.size)
        ..sourceMoved(0, const SourceGeometry(rect: held, opacity: 0.4))
        ..open(0);
      expect(motion.previewOpacity, 0.4);
      motion.advance(1);
      expect(motion.previewOpacity, moreOrLessEquals(1, epsilon: 1e-3));
      var before = 1.0;
      motion.close(1);
      for (var t = 1.0; t < 3; t += 1 / 60) {
        motion.advance(t);
        expect(motion.previewOpacity, lessThanOrEqualTo(before + 1e-3));
        before = motion.previewOpacity;
      }
      expect(motion.previewOpacity, moreOrLessEquals(0.4, epsilon: 1e-3));
      motion.sourceMoved(3, const SourceGeometry(rect: held));
      expect(motion.sourceOpacity, 1);
    },
  );

  test('the view that a preview was moved away from comes back in its place as '
      'the preview fades with its page', () {
    final motion = _motion(const Size(120, 80), at: const Offset(201, 820))
      ..open(0)
      ..advance(1)
      ..leaveWithPage(1);
    expect(motion.fadesInPlace, isTrue);
    for (var t = 1.0; motion.isPresented; t += 1 / 60) {
      motion.advance(t);
      expect(motion.hidesSource, isTrue);
      expect(
        motion.sourceShown,
        moreOrLessEquals(1 - motion.previewOpacity, epsilon: 1e-6),
      );
    }
    expect(motion.sourceShown, moreOrLessEquals(1, epsilon: 0.01));
  });
}
