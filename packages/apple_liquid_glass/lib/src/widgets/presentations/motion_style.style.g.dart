// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'motion_style.dart';

mixin _$GlassPresentationMotionStyle on Diagnosticable {
  GlassPresentationMotionStyle get _self =>
      this as GlassPresentationMotionStyle;

  /// This style over [other]: a field this style leaves null comes from
  /// [other].
  GlassPresentationMotionStyle merge(GlassPresentationMotionStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPresentationMotionStyle(
      open: self.open ?? other.open,
      close: self.close ?? other.close,
      transition: self.transition ?? other.transition,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPresentationMotionStyle copyWith({
    MotionAnimation? open,
    MotionAnimation? close,
    ContentTransition? transition,
  }) {
    final self = _self;
    return GlassPresentationMotionStyle(
      open: open ?? self.open,
      close: close ?? self.close,
      transition: transition ?? self.transition,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPresentationMotionStyle &&
        other.open == self.open &&
        other.close == self.close &&
        other.transition == self.transition;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.open, self.close, self.transition);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<MotionAnimation>(
        'open',
        self.open,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<MotionAnimation>(
        'close',
        self.close,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<ContentTransition>(
        'transition',
        self.transition,
        defaultValue: null,
      ),
    );
  }
}

GlassPresentationMotionStyle? _$lerpGlassPresentationMotionStyle(
  GlassPresentationMotionStyle? a,
  GlassPresentationMotionStyle? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassPresentationMotionStyle(
    open: t < 0.5 ? a.open : b.open,
    close: t < 0.5 ? a.close : b.close,
    transition: t < 0.5 ? a.transition : b.transition,
  );
}
