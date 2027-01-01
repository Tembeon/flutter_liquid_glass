import 'dart:ui' show Brightness;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// The iPhone 16 Pro screen, its display corners and 6000 points of content
// under the root view's automatic insets (scroll API passport, "Vertical
// track"): UIKit's offset 2000 is 2062 past the start of the range.
const _screen = Size(402, 874);
const _corners = BorderRadius.all(Radius.circular(62));
const _range = 6000 + 62 + 34 - 874.0;

Rect _thumb({
  double offset = 0,
  EdgeInsets insets = const EdgeInsets.only(top: 62, bottom: 34),
  BorderRadius corners = _corners,
  bool reversed = false,
  TextDirection textDirection = TextDirection.ltr,
  bool crossShown = false,
}) => ScrollIndicatorMotion.thumbRect(
  box: _screen,
  axis: Axis.vertical,
  offset: offset,
  range: _range,
  thickness: ScrollIndicatorMotion.restingThickness,
  insets: insets,
  corners: corners,
  reversed: reversed,
  textDirection: textDirection,
  crossShown: crossShown,
)!;

void main() {
  test('scroll indicator geometry, flash schedule and expand/collapse', () {
    final clock = ManualMotionClock();
    final motion = ScrollIndicatorMotion(clock: clock);
    expect(motion.opacity, 0);
    expect(motion.thickness, 3);
    expect(motion.cornerRadius, 1.5);

    motion.flash(0);
    clock.advanceTo(0.25);
    motion.advance(0.25);
    expect(motion.opacity, greaterThan(0.1));
    clock.advanceTo(0.5);
    motion.advance(0.5);
    expect(motion.opacity, closeTo(1.0, 0.01));

    // Still visible at t = 1.0 (flashHold), fades out by t = 1.5.
    clock.advanceTo(1.5);
    motion.advance(1.5);
    expect(motion.opacity, closeTo(0.0, 0.01));

    motion.setExpanded(2, expanded: true);
    clock.advanceTo(2.4);
    motion.advance(2.4);
    expect(motion.thickness, closeTo(8.0, 0.1));
    expect(motion.cornerRadius, closeTo(4.0, 0.05));

    motion.setExpanded(2.5, expanded: false);
    clock.advanceTo(3.2);
    motion.advance(3.2);
    expect(motion.thickness, closeTo(3.0, 0.1));
  });

  test('a mouse that points at the indicator shows it wide and keeps it, '
      'whatever hides it meanwhile', () {
    final clock = ManualMotionClock();
    final motion = ScrollIndicatorMotion(clock: clock);
    void at(double t) {
      clock.advanceTo(t);
      motion.advance(t);
    }

    motion.setPointed(0, pointed: true);
    at(0.5);
    expect(motion.opacity, 1);
    expect(motion.thickness, closeTo(8, 0.01));
    motion
      ..flash(0.5)
      ..hide(0.6);
    at(3);
    expect(motion.opacity, 1);
    expect(motion.thickness, closeTo(8, 0.01));
    motion.setPointed(3, pointed: false);
    at(3.5);
    expect(motion.opacity, 1);
    expect(motion.thickness, closeTo(3, 0.01));
    motion.hide(3.5);
    at(4);
    expect(motion.opacity, 0);
  });

  test('scroll indicator shade colors and the luma-reactive color law', () {
    expect(
      ScrollIndicatorMotion.colorForShade(
        GlassScrollIndicatorShade.automatic,
        Brightness.light,
      ),
      const Color.fromRGBO(0, 0, 0, 0.35),
    );
    expect(
      ScrollIndicatorMotion.colorForShade(
        GlassScrollIndicatorShade.automatic,
        Brightness.dark,
      ),
      const Color.fromRGBO(255, 255, 255, 0.5),
    );

    final onBlack = ScrollIndicatorMotion.lumaColor(0);
    expect(onBlack.r, closeTo(0.8, 1e-4));
    expect(onBlack.a, closeTo(0.4, 1e-4));

    final onWhite = ScrollIndicatorMotion.lumaColor(1);
    expect(onWhite.r, closeTo(0.0764, 1e-3));
    expect(onWhite.a, closeTo(0.4, 1e-4));

    final onQuarter = ScrollIndicatorMotion.lumaColor(0.25);
    expect(onQuarter.a, closeTo(0.3, 1e-4));

    final onThreeQuarters = ScrollIndicatorMotion.lumaColor(0.75);
    expect(onThreeQuarters.a, closeTo(0.5, 1e-4));
  });

  test('the track runs from the larger of the inset and the display corner, '
      '3 points in, and the thumb lies on it as UIKit lays it out (scroll API '
      'passport, "Vertical track")', () {
    final top = _thumb();
    expect(top.left, 396);
    expect(top.width, 3);
    expect(top.top, 65);
    expect(top.height, closeTo(744 * 874 / 6096, 0.01));
    expect(_thumb(offset: 2062).top, closeTo(316.67, 0.01));
    final end = _thumb(offset: _range);
    expect(end.bottom, closeTo(809, 1e-9));
    expect(_thumb(insets: EdgeInsets.zero).top, 65);
    expect(_thumb(insets: EdgeInsets.zero).bottom, closeTo(65 + 106.67, 0.01));
    expect(
      _thumb(insets: const EdgeInsets.only(top: 116, bottom: 34)).top,
      119,
    );
    expect(
      _thumb(
        insets: const EdgeInsets.only(top: 116),
        corners: BorderRadius.zero,
      ).top,
      119,
    );
    expect(
      _thumb(insets: EdgeInsets.zero, corners: BorderRadius.zero).top,
      3,
    );
    expect(_thumb(textDirection: TextDirection.rtl).left, 3);
    expect(_thumb(reversed: true).bottom, closeTo(809, 1e-9));
  });

  test('past either end the thumb shrinks by the overscroll, pinned to that '
      'end, down to 7 points', () {
    final pulled = _thumb(offset: -60);
    expect(pulled.top, 65);
    expect(pulled.height, closeTo(106.67 - 60, 0.01));
    expect(_thumb(offset: -500).height, 7);
    final pushed = _thumb(offset: _range + 40);
    expect(pushed.bottom, closeTo(809, 1e-9));
    expect(pushed.height, closeTo(106.67 - 40, 0.01));
  });

  test('with both indicators showing each stops 3.67 points before the '
      'corner they share (scroll API passport, "Horizontal indicator")', () {
    expect(
      _thumb(offset: _range, crossShown: true).bottom,
      closeTo(805.33, 1e-9),
    );
    expect(_thumb(crossShown: true).top, 65);
    final horizontal = ScrollIndicatorMotion.thumbRect(
      box: _screen,
      axis: Axis.horizontal,
      offset: 3000 - 402,
      range: 3000 - 402,
      thickness: 3,
      insets: const EdgeInsets.only(top: 62, bottom: 34),
      corners: _corners,
      crossShown: true,
    )!;
    expect(horizontal.top, 868);
    expect(horizontal.width, closeTo(272 * 402 / 3000, 1e-9));
    expect(horizontal.right, closeTo(333.33, 1e-9));
  });

  test('a grabbed thumb moves the content (C + a + b - H) / (T - L) points '
      'per point, so it follows the finger 1:1 (scroll API passport, '
      '"Dragging the indicator (scrubbing)")', () {
    final ratio = ScrollIndicatorMotion.scrubRatio(
      box: _screen,
      axis: Axis.vertical,
      range: _range,
      insets: const EdgeInsets.only(top: 62, bottom: 34),
      corners: _corners,
    );
    expect(ratio, closeTo(8.1935, 1e-4));
    final from = _thumb(offset: 1000).top;
    expect(_thumb(offset: 1000 + 50 * ratio).top - from, closeTo(50, 1e-9));
  });

  test('a grab shows only on a whole, resting indicator; it widens on '
      'response 0.135 and narrows on omega 31.75', () {
    final clock = ManualMotionClock();
    final motion = ScrollIndicatorMotion(clock: clock);
    expect(motion.grabbableAt(0), isFalse);
    motion.show(0);
    expect(motion.grabbableAt(0.25), isFalse);
    expect(motion.grabbableAt(0.5), isTrue);
    motion.setExpanded(1, expanded: true);
    clock.advanceTo(1.135);
    motion.advance(1.135);
    expect(motion.thickness, closeTo(8, 0.5));
    motion.setExpanded(1.2, expanded: false);
    clock.advanceTo(1.6);
    motion.advance(1.6);
    expect(motion.thickness, closeTo(3, 0.05));
  });

  test('right to left mirrors the indicators, whatever lies at their ends, '
      'and a grabbed thumb goes with the finger', () {
    const box = Size(402, 700);
    const insets = EdgeInsets.fromLTRB(5, 60, 30, 34);
    const corners = BorderRadius.only(
      topLeft: Radius.circular(70),
      topRight: Radius.circular(62),
      bottomLeft: Radius.circular(40),
      bottomRight: Radius.circular(20),
    );
    final mirroredInsets = insets.flipped.copyWith(
      top: insets.top,
      bottom: insets.bottom,
    );
    final mirroredCorners = BorderRadius.only(
      topLeft: corners.topRight,
      topRight: corners.topLeft,
      bottomLeft: corners.bottomRight,
      bottomRight: corners.bottomLeft,
    );
    for (final axis in Axis.values) {
      for (final crossShown in [false, true]) {
        for (final offset in [-40.0, 0.0, 300.0, 1000.0, 2000.0, 2050.0]) {
          Rect? thumb(double offset, {required bool rtl}) =>
              ScrollIndicatorMotion.thumbRect(
                box: box,
                axis: axis,
                offset: offset,
                range: 2000,
                thickness: 3,
                insets: rtl ? mirroredInsets : insets,
                corners: rtl ? mirroredCorners : corners,
                reversed: rtl && axis == Axis.horizontal,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                crossShown: crossShown,
              );
          final ltr = thumb(offset, rtl: false)!;
          final reason = '$axis at $offset, both shown: $crossShown';
          expect(
            thumb(offset, rtl: true),
            rectMoreOrLessEquals(
              Rect.fromLTRB(
                box.width - ltr.right,
                ltr.top,
                box.width - ltr.left,
                ltr.bottom,
              ),
              epsilon: 1e-9,
            ),
            reason: reason,
          );

          if (offset < 0 || offset > 1000) continue;
          for (final rtl in [false, true]) {
            final ratio = ScrollIndicatorMotion.scrubRatio(
              box: box,
              axis: axis,
              range: 2000,
              insets: rtl ? mirroredInsets : insets,
              corners: rtl ? mirroredCorners : corners,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            );
            final moved =
                thumb(offset + 10 * ratio, rtl: rtl)!.center -
                thumb(offset, rtl: rtl)!.center;
            expect(moved.distance, closeTo(10, 1e-9), reason: reason);
          }
        }
      }
    }
  });

  test('a thumb with no room to travel takes no scrub, content that fits '
      'none at all', () {
    double ratio({required double range, required double height}) =>
        ScrollIndicatorMotion.scrubRatio(
          box: Size(100, height),
          axis: Axis.vertical,
          range: range,
        );
    expect(ratio(range: 0, height: 700), 0);
    expect(ratio(range: 5000, height: 40), 0);
    expect(ratio(range: 5000, height: 700), greaterThan(1));
  });

  test('told without animation, the indicator is there and gone at once', () {
    final motion = ScrollIndicatorMotion()
      ..show(0, animated: false)
      ..setExpanded(0, expanded: true, animated: false);
    expect((motion.opacity, motion.expansion), (1.0, 1.0));
    expect(motion.isSettled, isTrue);
    motion
      ..setExpanded(1, expanded: false, animated: false)
      ..hide(1, animated: false);
    expect((motion.opacity, motion.expansion), (0.0, 0.0));
    expect(motion.isSettled, isTrue);
  });
}
