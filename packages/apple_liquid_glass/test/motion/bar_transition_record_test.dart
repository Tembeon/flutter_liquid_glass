// The bar's item transitions as they draw, under standard traits, sampled
// every frame against the trajectories in test/fixtures/bar_transitions.json:
// each capsule's box, opacity and whether it is drawn apart from the fused
// ones (1) or among them (0), then each item's center, size, scale, presence
// and blur. The fixture is written again with UPDATE_BAR_TRANSITIONS=1 when
// a change in motion is meant. Every run ends at rest.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/motions/bar_frames.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/motion_record.dart';

final _update = Platform.environment['UPDATE_BAR_TRANSITIONS'] == '1';
const _path = 'test/fixtures/bar_transitions.json';

/// A capsule as the device drew it, its items sharing its width, keyed by
/// its [place] from the trailing or leading edge.
GlassBarCapsuleLayout _device(
  int place,
  double cx,
  double width,
  List<String> items, {
  String segment = 'trailing',
  double cy = 84,
  double height = 44,
}) {
  final rect = Rect.fromCenter(
    center: Offset(cx, cy),
    width: width,
    height: height,
  );
  final step = width / items.length;
  return GlassBarCapsuleLayoutInternal.withItems(
    (segment, place),
    rect,
    [
      for (var k = 0; k < items.length; k++)
        GlassBarItemLayout(
          items[k],
          Rect.fromLTWH(rect.left + k * step, rect.top, step, rect.height),
        ),
    ],
    segment: segment,
    anonymous: true,
  );
}

/// The navigation bar of each page of the probe's navseg scene, set b, at
/// rest (iPhone 16 Pro, 402 pt): [1x]; back, [plus more] [1x]; back,
/// [Show Preferences]; back, [heart] [Show Preferences].
List<GlassBarCapsuleLayout> _navPage(int page) {
  final back = _device(0, 38, 44, ['back'], segment: 'leading');
  return switch (page) {
    0 => [
      _device(0, 355, 62, ['x0']),
    ],
    1 => [
      back,
      _device(1, 262.33, 99.33, ['plus', 'more']),
      _device(0, 355, 62, ['x1']),
    ],
    2 => [
      back,
      _device(0, 299.17, 173.67, ['prefs2']),
    ],
    _ => [
      back,
      _device(1, 178.33, 44, ['heart3']),
      _device(0, 299.17, 173.67, ['prefs3']),
    ],
  };
}

/// The toolbar sets D `[compose]` and E `[reply share folder] [compose]` of
/// the same scene.
List<GlassBarCapsuleLayout> _toolbarSet(String set) => [
  if (set == 'E')
    _device(
      1,
      230.17,
      167.67,
      ['reply', 'share', 'folder'],
      cy: 822,
      height: 48,
    ),
  _device(0, 350, 48, ['compose'], cy: 822, height: 48),
];

GlassBarCapsuleSpec _icons(List<String> ids, {double spaceBefore = 0}) =>
    GlassBarCapsuleSpec([
      for (final id in ids) GlassBarButtonSpec(id, 22, GlassBarButtonKind.icon),
    ], spaceBefore: spaceBefore);

/// A toolbar of icons on a 402 pt screen.
List<GlassBarCapsuleLayout> _toolbar({
  List<GlassBarCapsuleSpec> leading = const [],
  List<GlassBarCapsuleSpec> trailing = const [],
}) => layoutGlassBar(
  leading: leading,
  trailing: trailing,
  width: 402,
  top: 798,
  leadingInset: 28,
  trailingInset: 28,
  metrics: GlassBarMetrics.toolbar,
);

/// A navigation bar whose trailing capsule holds the icons [ids].
List<GlassBarCapsuleLayout> _trailingNav(List<String> ids) => layoutGlassBar(
  leading: const [],
  trailing: [_icons(ids)],
  width: 402,
  top: 62,
  leadingInset: 16,
  trailingInset: 16,
  metrics: GlassBarMetrics.navigation,
);

typedef _Change = (List<GlassBarCapsuleLayout>, GlassBarTransitionSpec);

/// Shows [from], makes each of [changes] at its time, and samples until
/// 1.5 s after the last, when the bar rests.
List<List<double>> _run(
  List<GlassBarCapsuleLayout> from,
  Map<double, _Change> changes,
) {
  final motion = GlassBarMotion(clock: ManualMotionClock());
  motion.setLayout(0, from);
  final frames = sampleMotion(
    motion,
    () => [
      for (final c in motion.capsules) ...[
        ...rectSample(c.rect),
        c.opacity,
        if (c.apart) 1 else 0,
      ],
      for (final i in motion.items) ...[
        i.center.dx,
        i.center.dy,
        i.size.width,
        i.size.height,
        i.scale,
        i.presence,
        i.blur,
      ],
    ],
    to: changes.keys.reduce(math.max) + 1.5,
    events: {
      for (final MapEntry(key: at, value: (layout, spec)) in changes.entries)
        at: (t) => motion.setLayout(t, layout, transition: spec),
    },
  );
  expect(motion.isSettled, isTrue, reason: 'the run ends at rest');
  return frames;
}

/// Shows [first], changes to [second] and back under [spec].
List<List<double>> _thereAndBack(
  List<GlassBarCapsuleLayout> first,
  List<GlassBarCapsuleLayout> second, {
  GlassBarTransitionSpec spec = GlassBarTransitionSpec.standard,
}) => _run(first, {0.1: (second, spec), 1.6: (first, spec)});

/// Walks the pages [1x], [plus more] [1x], [Show Preferences],
/// [heart] [Show Preferences] and the first again under [spec]: groups come
/// on an empty side, too large for their survivor and out of one, and go.
List<List<double>> _walk(GlassBarTransitionSpec spec) => _run(_navPage(0), {
  0.1: (_navPage(1), spec),
  1.6: (_navPage(2), spec),
  3.1: (_navPage(3), spec),
  4.6: (_navPage(0), spec),
});

final Map<String, List<List<double>> Function()> _cases = {
  'navigation birth out of a survivor': () => _run(_navPage(2), {
    0.1: (_navPage(3), GlassBarTransitionSpec.navigation),
  }),
  'navigation death into a survivor': () => _run(_navPage(1), {
    0.1: (_navPage(0), GlassBarTransitionSpec.navigation),
  }),
  'toolbar group too large for its survivor': () =>
      _thereAndBack(_toolbarSet('D'), _toolbarSet('E')),
  'toolbar side fills and empties': () => _thereAndBack(
    _toolbar(
      trailing: [
        _icons(['compose']),
      ],
    ),
    _toolbar(
      leading: [
        _icons(['trash']),
      ],
      trailing: [
        _icons(['compose']),
      ],
    ),
  ),
  'item joins a capsule and leaves it': () => _thereAndBack(
    _trailingNav(['share']),
    _trailingNav(['share', 'plus']),
    spec: GlassBarTransitionSpec.navigation,
  ),
  'two-icon toolbar group beside a one-icon survivor': () => _thereAndBack(
    _toolbar(
      trailing: [
        _icons(['compose']),
      ],
    ),
    _toolbar(
      trailing: [
        _icons(['reply', 'share']),
        _icons(['compose']),
      ],
    ),
  ),
  'birth past a fixed spacer': () => _thereAndBack(
    _toolbar(
      trailing: [
        _icons(['compose']),
      ],
    ),
    _toolbar(
      trailing: [
        _icons(['heart']),
        _icons(['compose'], spaceBefore: 20),
      ],
    ),
  ),
  'zooming pages': () => _walk(GlassBarTransitionSpec.zoom),
  'cross-fading pages': () => _walk(GlassBarTransitionSpec.crossFade),
  'toolbar a pop brings back': () {
    final pushed = _toolbar(
      trailing: [
        _icons(['compose']),
      ],
    );
    final page = _toolbar(
      leading: [
        _icons(['trash']),
      ],
      trailing: [
        _icons(['heart']),
        _icons(['compose']),
      ],
    );
    return _run(pushed, {
      0.1: (page, GlassBarTransitionSpec.toolbarPop),
      1.6: (pushed, GlassBarTransitionSpec.standard),
      3.1: (const [], GlassBarTransitionSpec.standard),
      4.6: (pushed, GlassBarTransitionSpec.toolbarPop),
    });
  },
  'group drawn apart revived while it leaves': () {
    final both = _toolbar(
      leading: [
        _icons(['trash']),
      ],
      trailing: [
        _icons(['compose']),
      ],
    );
    final one = _toolbar(
      trailing: [
        _icons(['compose']),
      ],
    );
    return _run(both, {
      0.1: (one, GlassBarTransitionSpec.standard),
      0.25: (both, GlassBarTransitionSpec.standard),
    });
  },
};

void main() => holdToRecording(_path, _cases, update: _update);
