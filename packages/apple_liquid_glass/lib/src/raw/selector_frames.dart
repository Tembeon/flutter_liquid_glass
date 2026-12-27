part of 'selector.dart';

/// What a selector shows of its motion, laid out left to right or
/// mirrored.
final class _SelectorFrames(
  final SelectorMotion _motion, {
  required final bool mirrored,

  /// What collapses the bar, when something does.
  final GlassSelectorCollapse? collapse,
}) {
  late final MotionSelection<GlassFrame> lens = collapse == null
      ? _lens
      : MotionSelection(clock: _lens.clock, () {
          final frame = _lens.value;
          final morph = collapse!.morph.value;
          if (morph <= 0) return frame;
          return frame.copyWith(
            opacity: frame.opacity * _lensOpacity(morph, frame.lift),
          );
        });

  /// How much of the lens shows at [morph]: a lens a finger carries stays.
  static double _lensOpacity(double morph, double lift) => math
      .max(
        1 - morph / TabBarMinimizeMotion.lensGoneAt,
        lift,
      )
      .clamp(0.0, 1.0);

  late final MotionSelection<GlassFrame> _lens = _motion.select((motion) {
    final lens = motion.lens;
    if (lens == null) return const GlassFrame();
    final size = lens.size;
    final width = motion.size.width;
    return GlassFrame(
      rect: Rect.fromCenter(
        center: Offset(
          mirrored ? width - lens.center : lens.center,
          motion.size.height / 2,
        ),
        width: size.width * lens.scaleX * motion.lensScale,
        height: size.height * lens.scaleY * motion.lensScale,
      ),
      lift: lens.lift.clamp(0.0, 1.0),
      opacity: motion.lensShown,
    );
  });

  /// The bar's glass, on its way into a circle under [collapse].
  late final MotionSelection<GlassFrame> body = collapse == null
      ? bar
      : MotionSelection(clock: bar.clock, () {
          final frame = bar.value;
          final morph = collapse!.morph.value;
          if (morph == 0) return frame;
          final lifted = collapse!.press?.value ?? 0;
          final circle = collapse!
              .circleIn(_motion.size)
              .inflate(TabBarMinimizeMotion.pressGrowth * lifted);
          final rect = Rect.lerp(frame.rect, circle, morph)!;
          return frame.copyWith(
            rect: rect,
            glow: frame.glow?.shift(
              (frame.rect ?? Offset.zero & _motion.size).topLeft - rect.topLeft,
            ),
          );
        });

  /// The bar's glass as nothing collapses it.
  ///
  /// A bar narrower than its box (one that spans, or one given a wider box)
  /// draws where it stands in it, on its way there as its items change.
  late final MotionSelection<GlassFrame> bar = _motion.select((motion) {
    final bar = motion.bar;
    final fills = collapse == null && bar == Offset.zero & motion.size;
    final rect = motion.movingBounds ?? (fills ? null : bar);
    return GlassFrame(
      rect: rect,
      restingSize: _resting(motion),
      glow: motion.tabBar
          ? motion.glow.glow?.shift(-(rect?.topLeft ?? Offset.zero))
          : null,
    );
  });

  // The press scales the whole bar from outside its glass, whose lens and
  // blur stay those of the bar at rest, as a press scales no other glass of
  // the container.
  static Size? _resting(SelectorMotion motion) {
    if (!motion.tabBar) return null;
    final SelectorMotion(:size, :chrome) = motion;
    if (chrome.scaleX == 1 && chrome.scaleY == 1) return null;
    return Size(size.width / chrome.scaleX, size.height / chrome.scaleY);
  }

  /// How many items the motion places, ghosts included.
  late final MotionSelection<int> placed = _motion.select(
    (motion) => motion.items.ids.length,
  );

  /// Where every item is drawn, ghosts included.
  late final MotionSelection<List<(Rect, double)?>> items = _motion.select(
    (motion) => [for (final id in motion.items.ids) motion.drawn(id)],
    equals: listEquals,
  );

  final Map<Object, MotionSelection<double>> _lensShares = {};

  /// How much of the lens lies over the item of [key] along the row: the two
  /// items its middle lies between share it, so the shares of a row come to 1.
  ///
  /// The same selection while [key] is an item.
  MotionSelection<double> lensShareOf(Object key) => _lensShares[key] ??= () {
    // How far from the middle of the item, in the way to the next one.
    double awayAt(SelectorMotion motion, double x) {
      final own = motion.drawn(key)?.$1.center.dx;
      if (own == null) return 1;
      final away = x - own;
      var next = double.infinity;
      for (final id in motion.items.ids) {
        final other = motion.drawn(id);
        if (id == key || other == null || !motion.isItem(id)) continue;
        final apart = (other.$1.center.dx - own) * away.sign;
        if (apart > 0) next = math.min(next, apart);
      }
      return away.abs() / next;
    }

    final share = _motion.select((motion) {
      final lens = motion.lens;
      if (lens == null) return 0.0;
      final x = mirrored ? motion.size.width - lens.center : lens.center;
      return (1 - awayAt(motion, x)).clamp(0.0, 1.0);
    });
    return MotionSelection(
      clock: share.clock,
      () => share.value * lens.value.drawnOpacity,
    );
  }();

  /// Lets go of what it kept for the item of [key], which is gone.
  void forget(Object key) => _lensShares.remove(key);

  late final MotionSelection<List<double>> dim = _motion.select(
    (motion) => [
      for (var i = 0; i < motion.items.ids.length; i++)
        motion.highlight.opacity(i),
    ],
    equals: listEquals,
  );

  late final MotionSelection<Offset> drift = _motion.select((motion) {
    final lean = motion.chrome.lean;
    return Offset(mirrored ? -lean.dx : lean.dx, lean.dy);
  });

  late final MotionSelection<double> scaleX = _motion.select(
    (motion) => motion.chrome.scaleX,
  );

  late final MotionSelection<double> scaleY = _motion.select(
    (motion) => motion.chrome.scaleY,
  );
}
