import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('EdgeInsets, BorderRadius, and Alignment converters round-trip and '
      'interpolate', () {
    final insets = MotionValue<EdgeInsets>(EdgeInsets.zero);
    insets.animate(
      0,
      const EdgeInsets.fromLTRB(10, 20, 30, 40),
      animation: const TimingCurve.linear(duration: 1),
    );
    expect(insets.valueAt(0.5), const EdgeInsets.fromLTRB(5, 10, 15, 20));

    final radii = MotionValue<BorderRadius>(BorderRadius.zero);
    radii.animate(
      0,
      const BorderRadius.all(Radius.circular(20)),
      animation: const TimingCurve.linear(duration: 1),
    );
    expect(radii.valueAt(0.5), const BorderRadius.all(Radius.circular(10)));

    final align = MotionValue<Alignment>(Alignment.topLeft);
    align.animate(
      0,
      Alignment.bottomRight,
      animation: const TimingCurve.linear(duration: 1),
    );
    expect(align.valueAt(0.5), Alignment.center);
  });

  test('a pose moves field by field, rests by what shows, and keeps its '
      'opacity and blur in range where a spring overshoots', () {
    const away = MotionPose(
      offset: Offset(30, -7.5),
      offsetFraction: Offset(-0.5, 1),
      scale: 0.3,
      rotation: 0.4,
      opacity: 0,
      blur: 6,
    );
    final pose = MotionValue(away);
    expect(pose.valueAt(0), away);
    pose.animate(
      0,
      MotionPose.identity,
      animation: const TimingCurve.linear(duration: 1),
    );
    expect(pose.valueAt(0.5).offset, const Offset(15, -3.75));
    expect(pose.valueAt(0.5).offsetFraction, const Offset(-0.25, 0.5));
    expect(pose.valueAt(0.5).scale, closeTo(0.65, 1e-9));
    expect(pose.valueAt(1), MotionPose.identity);

    final bouncy = MotionValue(away)
      ..animate(
        0,
        MotionPose.identity,
        animation: const Spring.response(0.4, dampingRatio: 0.3),
      );
    for (var t = 0.0; t < 3; t += 0.01) {
      final MotionPose(:opacity, :blur) = bouncy.valueAt(t);
      expect(opacity, inInclusiveRange(0, 1));
      expect(blur, greaterThanOrEqualTo(0));
    }
    expect(bouncy.settledAt(3), isTrue);
  });

  test('a length and an opacity rest at their unit whatever they swing, a '
      'plain double by its swing', () {
    for (final swing in [0.01, 1.0, 300.0]) {
      expect(MotionConverter.length.restFor(swing), MotionRest.length);
      expect(MotionConverter.opacity.restFor(swing), MotionRest.opacity);
      expect(MotionConverter.single.restFor(swing), MotionRest.unitless(swing));
    }
    final opacity = MotionValue<double>(0, converter: MotionConverter.opacity)
      ..retarget(0, 300);
    expect(opacity.restDistance, MotionRest.opacity);
  });

  test('a radius overshooting below 0 on a bouncy spring stays at 0', () {
    const bouncy = Spring.response(0.4, dampingRatio: 0.3);
    final radius = MotionValue<Radius>(const Radius.circular(20))
      ..animate(0, Radius.zero, animation: bouncy);
    final radii = MotionValue<BorderRadius>(
      const BorderRadius.all(Radius.circular(20)),
    )..animate(0, BorderRadius.zero, animation: bouncy);
    final plain = MotionValue<double>(20)..animate(0, 0, animation: bouncy);
    final under = [
      for (var t = 0.0; t < 1; t += 0.01)
        if (plain.valueAt(t) < 0) t,
    ];
    expect(under, isNotEmpty);
    for (final t in under) {
      expect(radius.valueAt(t), Radius.zero);
      expect(radii.valueAt(t), BorderRadius.zero);
    }
  });

  test(
    'TextStyleMotionConverter interpolates metrics, color, and FontVariation '
    'axes while preserving base properties',
    () {
      const base = TextStyle(
        fontFamily: 'SFPro',
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: Color(0xFF000000),
        decoration: TextDecoration.underline,
        fontVariations: [FontVariation('wght', 400), FontVariation('GRAD', 0)],
      );
      const target = TextStyle(
        fontFamily: 'SFPro',
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: 2,
        color: Color(0xFFFFFFFF),
        decoration: TextDecoration.underline,
        fontVariations: [
          FontVariation('wght', 800),
          FontVariation('GRAD', 100),
        ],
      );
      final style = MotionValue<TextStyle>(
        base,
        converter: const TextStyleMotionConverter(
          base,
          variationAxes: ['wght', 'GRAD'],
        ),
      );
      style.animate(
        0,
        target,
        animation: const TimingCurve.linear(duration: 1),
      );
      final mid = style.valueAt(0.5);
      expect(mid.fontFamily, 'SFPro');
      expect(mid.decoration, TextDecoration.underline);
      expect(mid.fontSize, closeTo(24, 1e-6));
      expect(mid.fontWeight, FontWeight.w600);
      expect(mid.letterSpacing, closeTo(1, 1e-6));
      expect(mid.color!.r, closeTo(0.5, 1e-2));
      expect(
        mid.fontVariations,
        containsAll([
          const FontVariation('wght', 600),
          const FontVariation('GRAD', 50),
        ]),
      );
    },
  );

  test('every kind of value reads back what it wrote, each part of it '
      'moving alone', () {
    void holds<T>(T Function(List<double>) make, int parts) {
      final converter = MotionConverter.of<T>();
      final from = List<double>.filled(parts, 0.5);
      for (var i = 0; i < parts; i++) {
        final to = [...from]..[i] = 1;
        final value = MotionValue<T>(make(from))
          ..animate(
            0,
            make(to),
            animation: const TimingCurve.linear(duration: 1),
          );
        expect(value.valueAt(0.5), make([...from]..[i] = 0.75), reason: '$T');
        expect(value.valueAt(1), make(to), reason: '$T');
      }
      final slots = List<double>.filled(converter.dimensions, 0);
      final whole = make([for (var i = 0; i < parts; i++) (i + 1) / 16]);
      converter.write(whole, slots);
      expect(converter.read(slots), whole);
    }

    holds<double>((v) => v[0], 1);
    holds<Offset>((v) => Offset(v[0], v[1]), 2);
    holds<Size>((v) => Size(v[0], v[1]), 2);
    holds<Alignment>((v) => Alignment(v[0], v[1]), 2);
    holds<Radius>((v) => Radius.elliptical(v[0], v[1]), 2);
    holds<Rect>((v) => Rect.fromLTRB(v[0], v[1], v[2], v[3]), 4);
    holds<EdgeInsets>((v) => EdgeInsets.fromLTRB(v[0], v[1], v[2], v[3]), 4);
    holds<Color>(
      (v) => Color.from(alpha: v[0], red: v[1], green: v[2], blue: v[3]),
      4,
    );
    holds<BorderRadius>(
      (v) => BorderRadius.only(
        topLeft: Radius.elliptical(v[0], v[1]),
        topRight: Radius.elliptical(v[2], v[3]),
        bottomLeft: Radius.elliptical(v[4], v[5]),
        bottomRight: Radius.elliptical(v[6], v[7]),
      ),
      8,
    );
  });

  test('a TextStyle comes to the weight it was sent to, whatever it is', () {
    for (final weight in [1, 340, 450, 700, 1000]) {
      final style =
          MotionValue<TextStyle>(
            const TextStyle(fontWeight: FontWeight.w400),
          )..animate(
            0,
            TextStyle(fontWeight: FontWeight(weight)),
            animation: const TimingCurve.linear(duration: 1),
          );
      expect(style.valueAt(1).fontWeight, FontWeight(weight));
    }
  });

  test('a TextStyle reads back every metric it wrote in its own place', () {
    const style = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      wordSpacing: 3,
      height: 1.25,
      decorationThickness: 2,
      color: Color.from(alpha: 0.75, red: 0.2, green: 0.4, blue: 0.6),
    );
    const converter = TextStyleMotionConverter(
      TextStyle(
        fontVariations: [FontVariation('GRAD', 80), FontVariation('wght', 450)],
      ),
      variationAxes: ['wght'],
    );
    final slots = List<double>.filled(converter.dimensions, 0);
    converter.write(style, slots);
    expect(
      converter.read(slots),
      style.copyWith(
        fontVariations: const [
          FontVariation('GRAD', 80),
          FontVariation('wght', 450),
        ],
      ),
    );
  });

  test(
    'a TextStyle rests once its size is within a tenth of a pixel or so '
    'and its weight within a fraction of a step, not at a color threshold',
    () {
      const spring = Spring.response(0.5);
      final size = MotionValue<TextStyle>(const TextStyle(fontSize: 17))
        ..animate(0, const TextStyle(fontSize: 22), animation: spring);
      final sizeRest = size.restTime()!;
      expect(sizeRest, lessThan(0.6));
      final pixels = MotionValue<double>(17)..animate(0, 22, animation: spring);
      expect((pixels.valueAt(sizeRest) - 22).abs(), lessThan(0.13));

      final weight =
          MotionValue<TextStyle>(
            const TextStyle(fontWeight: FontWeight.w400),
          )..animate(
            0,
            const TextStyle(fontWeight: FontWeight.w700),
            animation: spring,
          );
      expect(weight.restTime(), lessThan(0.6));

      final color =
          MotionValue<TextStyle>(
            const TextStyle(color: Color(0xFF000000)),
          )..animate(
            0,
            const TextStyle(color: Color(0xFFFFFFFF)),
            animation: spring,
          );
      final plain = MotionValue<Color>(const Color(0xFF000000))
        ..animate(0, const Color(0xFFFFFFFF), animation: spring);
      expect(
        color.restTime(),
        moreOrLessEquals(plain.restTime()!, epsilon: 1e-9),
      );
    },
  );

  test('a TextStyle keeps the fields neither it nor the base sets unset', () {
    final style = MotionValue<TextStyle>(const TextStyle(fontSize: 14));
    final value = style.valueAt(0);
    expect(value.fontSize, 14);
    expect(value.color, isNull);
    expect(value.fontWeight, isNull);
    expect(value.letterSpacing, isNull);
    expect(value.height, isNull);
  });

  test('a TextStyle field set on one side takes its own value halfway', () {
    final style = MotionValue<TextStyle>(const TextStyle(fontSize: 14))
      ..animate(
        0,
        const TextStyle(fontSize: 18, height: 1.2),
        animation: const TimingCurve.linear(duration: 1),
      );
    expect(style.valueAt(0.25).height, isNull);
    expect(style.valueAt(0.25).fontSize, closeTo(15, 1e-9));
    expect(style.valueAt(0.75).height, closeTo(1.2, 1e-9));
    expect(style.valueAt(1).height, closeTo(1.2, 1e-9));
  });
}
