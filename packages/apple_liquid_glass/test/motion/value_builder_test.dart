import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

late MotionValue<double> _shown;
int _builds = 0;

Widget _level(
  double value, {
  double? from,
  MotionAnimation animation = Spring.smooth,
  double delay = 0,
  bool reduceMotion = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: reduceMotion,
    child: MotionValueBuilder<double>(
      value: value,
      from: from,
      animation: animation,
      delay: delay,
      builder: (context, value, child) {
        _builds++;
        _shown = value;
        return MotionTransition(translateX: value, child: child);
      },
      child: const SizedBox.square(dimension: 10),
    ),
  ),
);

void main() {
  setUp(() => _builds = 0);

  testWidgets('it hands on one value that heads for what each build says, '
      'without building in between', (tester) async {
    await tester.pumpWidget(_level(0));
    final value = _shown;
    expect(value.value, 0);
    await tester.pumpWidget(_level(100));
    expect(_shown, same(value));
    expect(value.target, 100);
    _builds = 0;
    await pumpFrames(tester, 8);
    expect(value.value, inExclusiveRange(10, 95));
    final speed = value.velocity;
    await tester.pumpWidget(_level(0));
    expect(value.velocity, closeTo(speed, 1));
    await untilRest(tester);
    expect(value.value, closeTo(0, 0.2));
    expect(_builds, 1);
  });

  testWidgets('with a from it heads for the first value too', (tester) async {
    await tester.pumpWidget(_level(100, from: 0));
    expect(_shown.value, 0);
    expect(_shown.target, 100);
    await untilRest(tester);
    expect(_shown.value, closeTo(100, 0.2));
  });

  testWidgets('a change waits for its delay', (tester) async {
    await tester.pumpWidget(_level(100, from: 0, delay: 0.2));
    await pumpFrames(tester, 10);
    expect(_shown.value, 0);
    await pumpFrames(tester, 10);
    expect(_shown.value, greaterThan(5));
    await untilRest(tester);
  });

  testWidgets('it moves on the reduced animation under the Reduce Motion of '
      'its place, which a value of its own would not hear', (tester) async {
    const animation = Spring(duration: 5, reduced: Spring.immediate);
    await tester.pumpWidget(
      _level(0, animation: animation, reduceMotion: true),
    );
    await tester.pumpWidget(
      _level(100, animation: animation, reduceMotion: true),
    );
    expect(_shown.value, 100);
  });

  testWidgets('it moves on the animation the change was made in', (
    tester,
  ) async {
    late StateSetter set;
    var level = 0.0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return _level(level);
        },
      ),
    );
    withoutAnimation(() => set(() => level = 60));
    await tester.pump();
    expect(_shown.value, 60);
  });

  test('describes itself', () {
    expect(
      described(
        MotionValueBuilder<double>(
          value: 3,
          builder: (context, value, child) => const SizedBox(),
        ),
      ).join('\n'),
      contains('value: 3.0'),
    );
  });
}
