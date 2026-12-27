// What the bar draws of the items of a capsule whose menu goes with its page:
// the menu drew them until then.
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_motion.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_capsules.dart';

List<GlassBarCapsuleLayout> _bar(List<String> items) => [
  capsule(
    'group',
    trailing,
    386 - 22.0 * items.length,
    44.0 * items.length,
    84,
    items,
  ),
];

// How much of [item] the bar draws in each of [frames] frames from [t] on.
List<double> _shares(BarItemMotion motion, String item, double t, int frames) =>
    [
      for (var frame = 0; frame < frames; frame++)
        () {
          motion.advance(t + frame / 60);
          final drawn = {for (final f in motion.items) f.id: f}[item];
          return (drawn?.presence ?? 0) * (motion.handedOf(item) ?? 1);
        }(),
    ];

void main() {
  test('one that stands comes to the bar from nothing, evenly', () {
    final motion = BarItemMotion()
      ..setLayout(0, _bar(['more']))
      ..setLayout(1, _bar(['more', 'edit']))
      ..takeBack(1, 'more');
    final shares = _shares(motion, 'more', 1, 60);
    expect(shares.first, 0);
    expect(shares.last, 1);
    for (var frame = 1; frame < shares.length; frame++) {
      expect(shares[frame] - shares[frame - 1], inInclusiveRange(-0.01, 0.15));
    }
  });

  test('one on its way out does not show again', () {
    final motion = BarItemMotion()
      ..setLayout(0, _bar(['more', 'edit']))
      ..setLayout(1, _bar(['edit']))
      ..takeBack(1, 'more');
    expect(motion.items.map((item) => item.id), contains('more'));
    expect(_shares(motion, 'more', 1, 60), everyElement(0));
  });

  test('unless it turns back, and then comes as one that stands', () {
    final motion = BarItemMotion()
      ..setLayout(0, _bar(['more', 'edit']))
      ..setLayout(1, _bar(['edit']))
      ..takeBack(1, 'more');
    expect(_shares(motion, 'more', 1, 8), everyElement(0));
    motion.setLayout(1.13, _bar(['more', 'edit']));
    final shares = _shares(motion, 'more', 1.14, 60);
    expect(shares.first, lessThan(0.05));
    expect(shares.last, 1);
    for (var frame = 1; frame < shares.length; frame++) {
      expect(shares[frame] - shares[frame - 1], lessThan(0.15));
    }
  });

  test('and one that is back at once shows whole', () {
    final motion = BarItemMotion()
      ..setLayout(0, _bar(['more', 'edit']))
      ..setLayout(1, _bar(['edit']))
      ..takeBack(1, 'more')
      ..setLayout(1.1, _bar(['more', 'edit']), animated: false);
    expect(_shares(motion, 'more', 1.1, 3), everyElement(1));
  });
}
