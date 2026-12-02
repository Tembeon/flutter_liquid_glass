import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lands the velocity times the rate ahead', () {
    const sheet = Projection(rate: 0.143);
    expect(sheet.landing(100, 1000), 100 + 1000 * 0.143);
    expect(
      Projection.normal.landing(0, -10),
      -10 * ScrollDeceleration.normal.projectionTime,
    );
  });

  test("fast is UIKit's fast deceleration, 0.99 / (1 - 0.99) / 1000, kept as "
      'the literal the quotient in doubles falls short of', () {
    expect(Projection.fast.rate, 0.099);
    expect(0.99 / (1000 * (1 - 0.99)), lessThan(0.099));
    expect(
      Projection.fast.rate,
      moreOrLessEquals(0.99 / (1000 * (1 - 0.99)), epsilon: 1e-15),
    );
  });

  test('a release slower than minSpeed lands where it is', () {
    final p = Projection.fast.copyWith(minSpeed: 250);
    expect(p.landing(100, 249.999), 100);
    expect(p.landing(100, -249.999), 100);
    expect(p.landing(100, 250), 100 + 250 * 0.099);
    expect(p.landing(100, -250), 100 - 250 * 0.099);
  });

  test('from stepVelocity a release that would settle on the stop nearest '
      'it goes one stop on, from that stop or past it that way', () {
    const p = Projection(rate: 0.01);
    const stops = <double>[0, 100, 200];
    int pick(double at, double velocity) => (p.choose(
      at,
      velocity,
      stops: stops,
      stepVelocity: 1000,
    ) as ProjectionStop).index;
    expect(pick(100, 999.999), 1, reason: 'under the step speed');
    expect(pick(100, 1000), 2, reason: 'on a stop, up');
    expect(pick(100, -1000), 0, reason: 'on a stop, down');
    expect(pick(105, 1000), 2, reason: 'past the stop, moving on');
    expect(pick(95, 1000), 1, reason: 'short of the stop, moving to it');
    expect(pick(200, 5000), 2, reason: 'no stop beyond the last');
    expect(pick(50, 1000), 1, reason: 'a tie takes the lower stop first');
    expect(pick(50, -1000), 0, reason: 'from the lower stop of a tie');
  });

  test('a projected travel shorter than minDistance is dropped', () {
    const p = Projection(rate: 0.1, minDistance: 10);
    expect(p.landing(5, 50), 5);
    expect(p.landing(5, 100), 15);
  });

  test('chooses the stop nearest the landing, the lower one on a tie', () {
    const p = Projection(rate: 0.1);
    final near = p.choose(0, 400, stops: [0, 30, 60]);
    expect(near, isA<ProjectionStop>());
    expect((near as ProjectionStop).index, 1);
    expect(near.value, 30);
    final tie = p.choose(0, 150, stops: [0, 30]) as ProjectionStop;
    expect(tie.index, 0);
  });

  test('an exit the landing passes, or a flick toward it, wins over the '
      'stops', () {
    const p = Projection(rate: 0.1);
    const dismiss = ProjectionExit(threshold: 200, flickVelocity: 1000);
    const back = ProjectionExit(
      threshold: -50,
      direction: ProjectionDirection.backward,
    );
    final stops = <double>[0, 100];
    expect(
      p.choose(150, 600, stops: stops, exits: [dismiss]),
      isA<ProjectionExited>(),
    );
    expect(
      (p.choose(
        10,
        1001,
        stops: stops,
        exits: [dismiss],
      ) as ProjectionExited).exit,
      dismiss,
    );
    expect(
      p.choose(10, 900, stops: stops, exits: [dismiss]),
      isA<ProjectionStop>(),
    );
    expect(
      (p.choose(
        0,
        -600,
        stops: stops,
        exits: [dismiss, back],
      ) as ProjectionExited).exit,
      back,
    );
  });
}
