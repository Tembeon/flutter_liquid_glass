// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'switch_metrics.dart';

mixin _$GlassSwitchMetrics on Diagnosticable {
  GlassSwitchMetrics get _self => this as GlassSwitchMetrics;

  /// A copy of this with the given fields replaced.
  GlassSwitchMetrics copyWith({
    Size? trackSize,
    double? inset,
    Size? thumbSize,
    Size? liftedThumbSize,
  }) {
    final self = _self;
    return GlassSwitchMetrics(
      trackSize: trackSize ?? self.trackSize,
      inset: inset ?? self.inset,
      thumbSize: thumbSize ?? self.thumbSize,
      liftedThumbSize: liftedThumbSize ?? self.liftedThumbSize,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSwitchMetrics &&
        other.trackSize == self.trackSize &&
        other.inset == self.inset &&
        other.thumbSize == self.thumbSize &&
        other.liftedThumbSize == self.liftedThumbSize;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.trackSize,
      self.inset,
      self.thumbSize,
      self.liftedThumbSize,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Size>(
        'trackSize',
        self.trackSize,
        defaultValue: null,
      ),
    );
    properties.add(DoubleProperty('inset', self.inset, defaultValue: null));
    properties.add(
      DiagnosticsProperty<Size>(
        'thumbSize',
        self.thumbSize,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Size>(
        'liftedThumbSize',
        self.liftedThumbSize,
        defaultValue: null,
      ),
    );
  }
}

GlassSwitchMetrics? _$lerpGlassSwitchMetrics(
  GlassSwitchMetrics? a,
  GlassSwitchMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassSwitchMetrics(
    trackSize: Size.lerp(a.trackSize, b.trackSize, t)!,
    inset: lerpDouble(a.inset, b.inset, t)!,
    thumbSize: Size.lerp(a.thumbSize, b.thumbSize, t)!,
    liftedThumbSize: Size.lerp(a.liftedThumbSize, b.liftedThumbSize, t)!,
  );
}
