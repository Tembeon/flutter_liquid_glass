// The bar's layout and overflow laws on random bars: what holds for every
// set of items, widths and priorities, beside the cases bar_layout_test
// reads from iOS.
import 'dart:math' as math;

import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

const _cases = 400;
const _inset = 16.0;

GlassBarCapsuleSpec _capsule(math.Random random, String side, int n) =>
    GlassBarCapsuleSpec([
      for (var i = 0; i < 1 + random.nextInt(3); i++)
        GlassBarButtonSpec(
          '$side$n.$i',
          18 + random.nextDouble() * 40,
          random.nextBool()
              ? GlassBarButtonKind.icon
              : GlassBarButtonKind.label,
        ),
    ]);

({
  List<GlassBarCapsuleSpec> leading,
  List<GlassBarCapsuleSpec> trailing,
  List<int> leadingPriorities,
  List<int> trailingPriorities,
})
_bar(math.Random random) {
  final leading = [
    for (var i = 0; i < random.nextInt(3); i++) _capsule(random, 'l', i),
  ];
  final trailing = [
    for (var i = 0; i < 1 + random.nextInt(5); i++) _capsule(random, 't', i),
  ];
  int priority() => const [-250, 0, 0, 250][random.nextInt(4)];
  return (
    leading: leading,
    trailing: trailing,
    leadingPriorities: [
      for (final c in leading)
        for (final _ in c.buttons) priority(),
    ],
    trailingPriorities: [
      for (final c in trailing)
        for (final _ in c.buttons) priority(),
    ],
  );
}

Set<Object> _overflowed(
  ({
    List<GlassBarCapsuleSpec> leading,
    List<GlassBarCapsuleSpec> trailing,
    List<int> leadingPriorities,
    List<int> trailingPriorities,
  })
  bar,
  double width,
) => overflowGlassNavigationBar(
  fixed: const [],
  leading: bar.leading,
  trailing: bar.trailing,
  leadingPriorities: bar.leadingPriorities,
  trailingPriorities: bar.trailingPriorities,
  more: const GlassBarButtonSpec('more', 22, GlassBarButtonKind.icon),
  width: width,
  leadingInset: _inset,
  trailingInset: _inset,
  metrics: GlassBarMetrics.navigation,
  title: glassBarTitleMinWidth,
).overflowed.toSet();

void main() {
  test('the capsules a bar shows after its overflow never overlap, and are '
      'mirrored exactly in right to left', () {
    final random = math.Random(7);
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      final width = 320 + random.nextDouble() * 700;
      final shown = overflowGlassNavigationBar(
        fixed: const [],
        leading: bar.leading,
        trailing: bar.trailing,
        leadingPriorities: bar.leadingPriorities,
        trailingPriorities: bar.trailingPriorities,
        more: const GlassBarButtonSpec('more', 22, GlassBarButtonKind.icon),
        width: width,
        leadingInset: _inset,
        trailingInset: _inset,
        metrics: GlassBarMetrics.navigation,
        title: glassBarTitleMinWidth,
      );
      List<GlassBarCapsuleLayout> lay({required bool rtl}) => layoutGlassBar(
        leading: shown.leading,
        trailing: shown.trailing,
        width: width,
        top: 0,
        leadingInset: _inset,
        trailingInset: _inset,
        metrics: GlassBarMetrics.navigation,
        rtl: rtl,
      );
      final ltr = lay(rtl: false);
      final rtl = lay(rtl: true);
      final rects = [for (final c in ltr) c.rect]
        ..sort((a, b) => a.left.compareTo(b.left));
      for (var i = 0; i + 1 < rects.length; i++) {
        expect(rects[i].right, lessThanOrEqualTo(rects[i + 1].left + 1e-6));
      }
      for (final capsule in ltr) {
        final mirrored = rtl.firstWhere((c) => c.id == capsule.id);
        expect(
          mirrored.rect.left,
          closeTo(width - capsule.rect.right, 1e-6),
          reason: 'case $n',
        );
      }
    }
  });

  test('a narrower bar overflows at least what a wider one does', () {
    final random = math.Random(11);
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      var wider = _overflowed(bar, 1200);
      for (var width = 1180.0; width >= 300; width -= 40) {
        final narrower = _overflowed(bar, width);
        expect(
          narrower.containsAll(wider),
          isTrue,
          reason: 'case $n at $width: $wider then $narrower',
        );
        wider = narrower;
      }
    }
  });

  test('a trailing item of higher priority never overflows while one of '
      'lower priority stays', () {
    final random = math.Random(13);
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      final width = 300 + random.nextDouble() * 400;
      final gone = _overflowed(bar, width);
      final ids = [
        for (final c in bar.trailing)
          for (final b in c.buttons) b.id,
      ];
      for (var i = 0; i < ids.length; i++) {
        for (var j = 0; j < ids.length; j++) {
          if (bar.trailingPriorities[i] > bar.trailingPriorities[j] &&
              gone.contains(ids[i])) {
            expect(gone.contains(ids[j]), isTrue, reason: 'case $n');
          }
        }
      }
    }
  });
}
