import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(402, 874);

const _layout = SheetLayout(
  size: _size,
  padding: EdgeInsets.only(top: 62, bottom: 34),
  detents: [GlassSheetDetent.medium, GlassSheetDetent.large],
  selected: GlassSheetDetent.medium,
);

SheetMotion _shown([SheetLayout layout = _layout]) =>
    SheetMotion.presented(clock: ManualMotionClock())
      ..open(0)
      ..layout(0, layout)
      ..advance(3);

void _fling(SheetMotion sheet) => sheet
  ..dismissible = false
  ..dragStart(3, 500)
  ..dragUpdate(3.02, 480)
  ..dragEnd(3.03, 2 * SheetTuning.flingVelocity);

/// What a sheet at rest since 3 seconds went through before 10.
final Map<String, void Function(SheetMotion sheet, SheetLayout layout)> _pasts =
    {
      'a keyboard that UIKit announced came and went': (sheet, layout) => sheet
        ..layout(3, layout.copyWith(keyboard: 336), keyboardSprings: true)
        ..advance(6)
        ..layout(6, layout, keyboardSprings: true),
      'a fling settled it': (sheet, layout) => _fling(sheet),
    };

void main() {
  for (final MapEntry(key: past, value: goThrough) in _pasts.entries) {
    group('after $past a sheet moves on its own spring', () {
      final changes = <String, void Function(SheetMotion sheet)>{
        'to a detent the app selects': (sheet) => sheet.animateTo(10, 1),
        'to a detent the user picks': (sheet) => sheet.pick(10, 1),
      };
      for (final MapEntry(key: name, value: change) in changes.entries) {
        test(name, () {
          final fresh = _shown();
          final sheet = _shown();
          goThrough(sheet, _layout);
          for (final each in [fresh, sheet]) {
            each.advance(10);
            change(each);
          }
          _expectAlike(sheet, fresh);
        });
      }

      test('to the height of its content', () {
        SheetLayout fits(double height) => SheetLayout(
          size: _size,
          padding: _layout.padding,
          detents: const [GlassSheetDetent.fitted],
          selected: GlassSheetDetent.fitted,
          fittedHeight: height,
        );
        final fitted = fits(300);
        final fresh = _shown(fitted);
        final sheet = _shown(fitted);
        goThrough(sheet, fitted);
        for (final each in [fresh, sheet]) {
          each
            ..advance(10)
            ..layout(10, fits(500));
        }
        _expectAlike(sheet, fresh);
      });
    });
  }

  test('after a card rose over a keyboard that UIKit announced, and came back, '
      'it moves up and down on its own spring', () {
    SheetLayout card(double bottom, {double keyboard = 0}) => SheetLayout(
      size: _size,
      padding: EdgeInsets.only(top: 62, bottom: bottom),
      detents: const [GlassSheetDetent.large],
      selected: GlassSheetDetent.large,
      keyboard: keyboard,
      stance: FormSheetStance(Rect.fromLTRB(20, 200, 382, 874 - bottom)),
    );
    final fresh = _shown(card(200));
    final sheet = _shown(card(200))
      ..layout(3, card(400, keyboard: 336), keyboardSprings: true)
      ..advance(6)
      ..layout(6, card(200), keyboardSprings: true);
    for (final each in [fresh, sheet]) {
      each
        ..advance(10)
        ..layout(10, card(120));
    }
    _expectAlike(sheet, fresh);
  });

  test('a layout that leaves a sheet its detent leaves it on the spring it is '
      'on', () {
    SheetMotion flung() {
      final sheet = _shown();
      _fling(sheet);
      return sheet..advance(3.1);
    }

    final alone = flung();
    final sheet = flung()..layout(3.1, _layout, resolve: true);
    for (var i = 0; i < 60; i++) {
      final t = 3.1 + i / 60;
      alone.advance(t);
      sheet.advance(t);
      expect(sheet.height, closeTo(alone.height, 1e-6), reason: 'frame $i');
    }
  });

  test('a lens takes the width of its slot on its own spring, whatever its '
      'slots changed on before', () {
    const slots = [
      LensSlot(center: 50, width: 60),
      LensSlot(center: 180, width: 140),
      LensSlot(center: 310, width: 60),
    ];
    for (final tuning in [LensTuning.segmented, LensTuning.tabBar]) {
      LensMotion lens() => LensMotionInternal.create(
        tuning: tuning,
        clock: ManualMotionClock(),
        slots: slots,
        selected: 0,
        height: 28,
      );
      final fresh = lens();
      final changed = lens()
        ..reslot(1, slots, 2, animation: const Spring.response(2))
        ..advance(20)
        ..reslot(20, slots, 0, animation: const Spring.response(2));
      for (final each in [fresh, changed]) {
        each
          ..advance(40)
          ..select(40, 1);
      }
      for (var i = 0; i < 120; i++) {
        final t = 40 + i / 60;
        fresh.advance(t);
        changed.advance(t);
        expect(
          changed.size.width,
          closeTo(fresh.size.width, 0.01),
          reason: 'frame $i',
        );
      }
    }
  });
}

void _expectAlike(SheetMotion sheet, SheetMotion fresh) {
  for (var i = 0; i < 60; i++) {
    final t = 10 + i / 60;
    sheet.advance(t);
    fresh.advance(t);
    final reason = 'frame $i';
    expect(sheet.height, closeTo(fresh.height, 0.01), reason: reason);
    expect(
      sheet.visibleRect(_size.height),
      rectMoreOrLessEquals(fresh.visibleRect(_size.height), epsilon: 0.01),
      reason: reason,
    );
  }
}
