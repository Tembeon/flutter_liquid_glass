// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'segmented_metrics.dart';

mixin _$GlassSegmentedControlMetrics on Diagnosticable {
  GlassSegmentedControlMetrics get _self =>
      this as GlassSegmentedControlMetrics;

  /// A copy of this with the given fields replaced.
  GlassSegmentedControlMetrics copyWith({
    double? height,
    double? inset,
    double? padding,
  }) {
    final self = _self;
    return GlassSegmentedControlMetrics(
      height: height ?? self.height,
      inset: inset ?? self.inset,
      padding: padding ?? self.padding,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSegmentedControlMetrics &&
        other.height == self.height &&
        other.inset == self.inset &&
        other.padding == self.padding;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.height, self.inset, self.padding);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(DoubleProperty('height', self.height, defaultValue: null));
    properties.add(DoubleProperty('inset', self.inset, defaultValue: null));
    properties.add(DoubleProperty('padding', self.padding, defaultValue: null));
  }
}

GlassSegmentedControlMetrics? _$lerpGlassSegmentedControlMetrics(
  GlassSegmentedControlMetrics? a,
  GlassSegmentedControlMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassSegmentedControlMetrics(
    height: lerpDouble(a.height, b.height, t)!,
    inset: lerpDouble(a.inset, b.inset, t)!,
    padding: lerpDouble(a.padding, b.padding, t)!,
  );
}
