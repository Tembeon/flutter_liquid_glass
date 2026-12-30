import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/composer/frame_clock.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';

void main() {
  const frame = Duration(microseconds: 8333);
  const texture = PlanPolicy.textureFrame;

  late FrameClock clock;
  late Duration now;
  setUp(() {
    clock = FrameClock();
    now = const Duration(hours: 3);
    clock.begin(now, showedTexture: false);
  });

  void rest(Duration time, {required bool showedTexture}) =>
      clock.begin(now += time, showedTexture: showedTexture);

  test('a rest is one frame of the app', () {
    final last = clock.frame;
    rest(const Duration(minutes: 1), showedTexture: false);
    expect(clock.frame, last + 1);
    expect(clock.since(last), const Duration(minutes: 1));
  });

  test('beside a texture it is as many as the texture took', () {
    final last = clock.frame;
    rest(texture * 12, showedTexture: true);
    expect(clock.frame, last + 12);
    expect(clock.since(last), texture * 12);
    expect(clock.since(last + 9), texture * 3);
    expect(clock.until(clock.frame + 5), texture * 5);
  });

  test('frames of the app faster than the texture count each', () {
    final last = clock.frame;
    for (var i = 0; i < 40; i++) {
      rest(frame, showedTexture: true);
    }
    expect(clock.frame, last + 40);
    expect(clock.since(clock.frame - 10), frame * 10);
  });

  test('it knows of a long rest how long it was at least', () {
    final last = clock.frame;
    rest(const Duration(hours: 1), showedTexture: true);
    expect(clock.frame - last, 3600 * 1000000 ~/ texture.inMicroseconds);
    expect(clock.since(last), greaterThan(const PlanPolicy().finishAfter));
    rest(frame, showedTexture: true);
    expect(clock.since(clock.frame - 1), frame);
  });
}
