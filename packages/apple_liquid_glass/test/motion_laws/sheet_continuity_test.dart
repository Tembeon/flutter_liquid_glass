import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(402, 874);
const _medium = GlassSheetDetent.medium;
const _large = GlassSheetDetent.large;
const _low = GlassSheetDetent.height(72);
const _fixed = GlassSheetDetent.height(300);
const _frame = 1 / 120;

/// A sheet of [detents] that opens at [selected] at 0, out of a card where
/// [zooms].
SheetMotion _opening(
  List<GlassSheetDetent> detents, {
  GlassSheetDetent? selected,
  bool zooms = false,
  void Function(SheetEvent event)? onEvent,
}) {
  final motion = SheetMotion.presented(
    onEvent: onEvent,
    clock: ManualMotionClock(frameRate: 120),
  )..displayRadius = 62;
  if (zooms) {
    motion.sourceMoved(
      0,
      const SourceGeometry(rect: Rect.fromLTWH(20, 600, 100, 50)),
    );
  }
  return motion
    ..layout(
      0,
      SheetLayout(
        size: _screen,
        detents: detents,
        selected: selected ?? detents.first,
        padding: const EdgeInsets.only(top: 62, bottom: 34),
      ),
    )
    ..open(0);
}

void _keyboard(
  SheetMotion motion,
  double t,
  double height, {
  bool springs = false,
}) => motion.layout(
  t,
  motion.lastLayout!.copyWith(keyboard: height),
  keyboardSprings: springs,
);

/// The sheet's frame as far as the screen shows it.
Rect _shown(SheetMotion motion) => motion
    .visibleRect(_screen.height)
    .intersect(const Rect.fromLTRB(-100, -100, 502, 874));

/// Expects [change] at [t] to leave the sheet and what it dims where they were.
void _staysThrough(
  SheetMotion motion,
  double t,
  void Function() change, {
  double within = 0.5,
}) {
  motion.advance(t);
  final (rect, entry, dimming) = (_shown(motion), motion.entry, motion.dimming);
  final depth = motion.entry * motion.dock;
  change();
  final now = _shown(motion);
  final reason = '$t';
  expect(now.top, closeTo(rect.top, within), reason: reason);
  // One caught on its way in has what the screen cut off taken off its height.
  if (rect.bottom < _screen.height) {
    expect(
      now.bottom,
      closeTo(rect.bottom, within),
      reason: reason,
    );
  }
  expect(now.width, closeTo(rect.width, within), reason: reason);
  expect(motion.entry, closeTo(entry, 0.01), reason: reason);
  expect(motion.dimming, closeTo(dimming, 0.01), reason: reason);
  expect(motion.entry * motion.dock, closeTo(depth, 0.02), reason: reason);
}

void main() {
  test('a keyboard announced while a sheet of one height comes in leaves the '
      'dim where it is', () {
    final motion = _opening([_fixed]);
    _staysThrough(
      motion,
      0.1,
      () => _keyboard(motion, 0.1, 336, springs: true),
      within: 2,
    );
    motion.advance(2);
    expect(motion.dimming, closeTo(1, 1e-6));
  });

  test('a sheet still on its way as the keyboard goes down frame by frame '
      'stays on the screen', () {
    for (var wait = 0; wait < 20; wait++) {
      final motion = _opening([_low, _medium, _large])..advance(2);
      _keyboard(motion, 2, 336);
      motion
        ..advance(3)
        ..dragStart(3, 100)
        ..dragUpdate(3.05, 150)
        ..dragEnd(3.05, 0);
      expect(motion.index, 1);
      var t = 3.05 + wait * _frame;
      motion.advance(t);
      for (var i = 1; i <= 30; i++) {
        motion.advance(t += _frame);
        _keyboard(motion, t, 336 * (1 - i / 30));
        final rect = motion.visibleRect(_screen.height);
        expect(rect.bottom, inInclusiveRange(845, 895), reason: '$wait, $i');
        expect(rect.top, inInclusiveRange(60, 500), reason: '$wait, $i');
      }
    }
  });

  test('a sheet growing to its largest detent goes on from where it is as a '
      'keyboard begins to come up', () {
    final motion = _opening([_medium, _large])..advance(2);
    motion.animateTo(2, 1);
    motion.advance(2.05);
    final top = _shown(motion).top;
    motion.layout(
      2.05,
      motion.lastLayout!.copyWith(selected: _large, keyboard: 11),
    );
    expect(_shown(motion).top, closeTo(top, 12));
  });
}
