// The bar's layout and overflow laws on random bars: what holds for every
// set of items, widths and priorities, beside the cases bar_layout_test
// reads from iOS.
import 'dart:math' as math;
import 'dart:ui' show TextDirection;

import 'package:apple_liquid_glass/motion_laws.dart';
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
  double width, {
  GlassBarTitleKind titleKind = GlassBarTitleKind.text,
}) => overflowGlassNavigationBar(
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
  titleKind: titleKind,
).overflowed.toSet();

GlassBarCapsuleSpec _flexible(
  math.Random random,
  String id, {
  double maxWidth = double.infinity,
}) => GlassBarCapsuleSpec(
  [
    GlassBarButtonSpec(
      id,
      random.nextDouble() * 160,
      const [
        GlassBarButtonKind.icon,
        GlassBarButtonKind.label,
        GlassBarButtonKind.custom,
      ][random.nextInt(3)],
    ),
  ],
  flexible: true,
  maxWidth: maxWidth,
);

double _natural(GlassBarCapsuleSpec spec) => layoutGlassBar(
  leading: [GlassBarCapsuleSpec(spec.buttons)],
  trailing: const [],
  width: 2000,
  top: 0,
  leadingInset: 0,
  trailingInset: 0,
  metrics: GlassBarMetrics.navigation,
).single.rect.width;

void main() {
  test('a bar has its More button exactly while its menu has a row, and what '
      'has gone with no row does not come back beside it', () {
    final random = math.Random(19);
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      final ids = [
        for (final c in [...bar.leading, ...bar.trailing])
          for (final b in c.buttons) b.id,
      ];
      final unlisted = {
        for (final id in ids)
          if (random.nextInt(3) > 0) id,
      };
      final kind = random.nextBool()
          ? GlassBarTitleKind.text
          : GlassBarTitleKind.menu;
      GlassNavigationBarOverflow overflow(Set<Object> unlisted) =>
          overflowGlassNavigationBar(
            fixed: const [],
            leading: bar.leading,
            trailing: bar.trailing,
            leadingPriorities: bar.leadingPriorities,
            trailingPriorities: bar.trailingPriorities,
            more: const GlassBarButtonSpec('more', 22, GlassBarButtonKind.icon),
            width: 200 + n % 300,
            leadingInset: _inset,
            trailingInset: _inset,
            metrics: GlassBarMetrics.navigation,
            title: glassBarTitleMinWidth,
            titleKind: kind,
            unlisted: unlisted,
          );
      final shown = overflow(unlisted);
      final listed = overflow(const {});
      final titleFolds = kind == GlassBarTitleKind.menu && shown.title <= 0;
      final rows = shown.overflowed.toSet().difference(unlisted);
      expect(shown.more, rows.isNotEmpty || titleFolds, reason: 'case $n');
      expect(
        [
          for (final c in [...shown.leading, ...shown.trailing])
            for (final b in c.buttons) b.id,
        ],
        shown.more ? contains('more') : isNot(contains('more')),
      );
      if (shown.more) {
        expect(shown, listed);
      } else {
        expect(listed.overflowed, containsAll(shown.overflowed));
      }
    }
  });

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
      List<GlassBarCapsuleLayout> lay({required TextDirection textDirection}) =>
          layoutGlassBar(
            leading: shown.leading,
            trailing: shown.trailing,
            width: width,
            top: 0,
            leadingInset: _inset,
            trailingInset: _inset,
            metrics: GlassBarMetrics.navigation,
            textDirection: textDirection,
          );
      final ltr = lay(textDirection: TextDirection.ltr);
      final rtl = lay(textDirection: TextDirection.rtl);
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

  test('a narrower bar overflows at least what a wider one does, beside '
      'a title of any kind', () {
    for (final kind in GlassBarTitleKind.values) {
      final random = math.Random(11);
      for (var n = 0; n < _cases; n++) {
        final bar = _bar(random);
        var wider = _overflowed(bar, 1200, titleKind: kind);
        for (var width = 1180.0; width >= 300; width -= 40) {
          final narrower = _overflowed(bar, width, titleKind: kind);
          expect(
            narrower.containsAll(wider),
            isTrue,
            reason: '$kind case $n at $width: $wider then $narrower',
          );
          wider = narrower;
        }
      }
    }
  });

  test('flexible capsules fill the bar from inset to inset with every '
      'capsule 12 from the next where the runs fit, are never narrower '
      'than their buttons make them, and mirror exactly in right to left', () {
    final random = math.Random(17);
    const metrics = GlassBarMetrics.navigation;
    var filled = 0;
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      final flexibles = [
        for (var i = 0; i < 1 + random.nextInt(2); i++)
          _flexible(random, 'f$i'),
      ];
      final runs = [
        [...bar.leading],
        <GlassBarCapsuleSpec>[],
        [...bar.trailing],
      ];
      for (final capsule in flexibles) {
        final run = runs[random.nextInt(3)];
        run.insert(random.nextInt(run.length + 1), capsule);
      }
      final width = 200 + random.nextDouble() * 800;
      List<GlassBarCapsuleLayout> lay({required TextDirection textDirection}) =>
          layoutGlassBar(
            leading: runs[0],
            center: [runs[1]],
            trailing: runs[2],
            width: width,
            top: 0,
            leadingInset: _inset,
            trailingInset: _inset,
            metrics: metrics,
            textDirection: textDirection,
          );
      final ltr = lay(textDirection: TextDirection.ltr);
      final rects = [for (final c in ltr) c.rect]
        ..sort((a, b) => a.left.compareTo(b.left));
      GlassBarCapsuleLayout laidOf(GlassBarCapsuleSpec capsule) =>
          ltr.firstWhere(
            (c) => c.items.any((i) => i.id == capsule.buttons.single.id),
          );
      for (final capsule in flexibles) {
        final laid = laidOf(capsule);
        expect(
          laid.rect.width,
          greaterThanOrEqualTo(_natural(capsule) - 1e-9),
          reason: 'case $n',
        );
        expect(
          laid.items.single.rect.width,
          closeTo(laid.rect.width - 2 * metrics.capsulePadding, 1e-9),
          reason: 'case $n',
        );
      }
      final grew = [
        for (final capsule in flexibles)
          laidOf(capsule).rect.width - _natural(capsule),
      ];
      if (grew.first > 1e-9) {
        filled++;
        expect(grew.last, closeTo(grew.first, 1e-9), reason: 'case $n');
        expect(rects.first.left, closeTo(_inset, 1e-9), reason: 'case $n');
        expect(
          rects.last.right,
          closeTo(width - _inset, 1e-9),
          reason: 'case $n',
        );
        for (var i = 0; i + 1 < rects.length; i++) {
          expect(
            rects[i + 1].left - rects[i].right,
            closeTo(metrics.groupGap, 1e-9),
            reason: 'case $n',
          );
        }
      }
      final rtl = lay(textDirection: TextDirection.rtl);
      for (final capsule in ltr) {
        final mirrored = rtl.firstWhere((c) => c.id == capsule.id);
        expect(
          mirrored.rect.left,
          closeTo(width - capsule.rect.right, 1e-9),
          reason: 'case $n',
        );
        expect(mirrored.rect.width, closeTo(capsule.rect.width, 1e-9));
      }
    }
    expect(filled, greaterThan(_cases ~/ 4));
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

  test('flexible capsules with a widest share the room alike up to it, never '
      'overlap the sides where the runs fit, and stand as near the middle as '
      'those let them', () {
    final random = math.Random(23);
    const metrics = GlassBarMetrics.navigation;
    var middle = 0;
    var filled = 0;
    for (var n = 0; n < _cases; n++) {
      final bar = _bar(random);
      final center = [
        for (var i = 0; i < 1 + random.nextInt(3); i++)
          _flexible(random, 'f$i', maxWidth: random.nextDouble() * 500),
      ];
      final width = 200 + random.nextDouble() * 1200;
      final laid = layoutGlassBar(
        leading: bar.leading,
        center: [
          for (final capsule in center) [capsule],
        ],
        trailing: bar.trailing,
        width: width,
        top: 0,
        leadingInset: _inset,
        trailingInset: _inset,
        metrics: metrics,
      );
      Iterable<GlassBarCapsuleLayout> inSegment(GlassBarSegment segment) =>
          laid.where((c) => c.segment == segment);
      final rects = [
        for (final capsule in center)
          laid
              .firstWhere(
                (c) => c.items.any((i) => i.id == capsule.buttons.single.id),
              )
              .rect,
      ];
      final grew = [
        for (final (i, capsule) in center.indexed)
          rects[i].width - _natural(capsule),
      ];
      final level = grew.reduce(math.max);
      for (final (i, capsule) in center.indexed) {
        final widest = math.max(capsule.maxWidth, _natural(capsule));
        expect(grew[i], greaterThanOrEqualTo(-1e-9), reason: 'case $n');
        expect(rects[i].width, lessThanOrEqualTo(widest + 1e-9));
        expect(
          grew[i],
          closeTo(math.min(level, widest - _natural(capsule)), 1e-9),
          reason: 'case $n',
        );
      }
      if (level <= 1e-9) continue;
      final from = inSegment(
        GlassBarSegment.leading,
      ).fold(_inset, (x, c) => math.max(x, c.rect.right + metrics.groupGap));
      final to = inSegment(GlassBarSegment.trailing).fold(
        width - _inset,
        (x, c) => math.min(x, c.rect.left - metrics.groupGap),
      );
      expect(rects.first.left, greaterThanOrEqualTo(from - 1e-6));
      expect(rects.last.right, lessThanOrEqualTo(to + 1e-6));
      for (var i = 0; i + 1 < rects.length; i++) {
        expect(
          rects[i + 1].left - rects[i].right,
          closeTo(metrics.groupGap, 1e-6),
          reason: 'case $n',
        );
      }
      final all = rects.last.right - rects.first.left;
      if (all < to - from - 1e-6) {
        middle++;
        for (final (i, capsule) in center.indexed) {
          expect(
            rects[i].width,
            closeTo(math.max(capsule.maxWidth, _natural(capsule)), 1e-6),
            reason: 'case $n',
          );
        }
        expect(
          (rects.first.left + rects.last.right) / 2,
          closeTo((width / 2).clamp(from + all / 2, to - all / 2), 1e-6),
          reason: 'case $n',
        );
      } else {
        filled++;
      }
    }
    expect(middle, greaterThan(_cases ~/ 10));
    expect(filled, greaterThan(_cases ~/ 10));
  });
}
