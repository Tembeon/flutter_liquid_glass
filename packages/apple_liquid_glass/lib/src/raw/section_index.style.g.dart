// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'section_index.dart';

mixin _$GlassSectionIndexMetrics on Diagnosticable {
  GlassSectionIndexMetrics get _self => this as GlassSectionIndexMetrics;

  /// A copy of this with the given fields replaced.
  GlassSectionIndexMetrics copyWith({
    double? width,
    double? titlePitch,
    double? touchPitch,
  }) {
    final self = _self;
    return GlassSectionIndexMetrics(
      width: width ?? self.width,
      titlePitch: titlePitch ?? self.titlePitch,
      touchPitch: touchPitch ?? self.touchPitch,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSectionIndexMetrics &&
        other.width == self.width &&
        other.titlePitch == self.titlePitch &&
        other.touchPitch == self.touchPitch;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.width, self.titlePitch, self.touchPitch);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(DoubleProperty('width', self.width, defaultValue: null));
    properties.add(
      DoubleProperty('titlePitch', self.titlePitch, defaultValue: null),
    );
    properties.add(
      DoubleProperty('touchPitch', self.touchPitch, defaultValue: null),
    );
  }
}

GlassSectionIndexMetrics? _$lerpGlassSectionIndexMetrics(
  GlassSectionIndexMetrics? a,
  GlassSectionIndexMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassSectionIndexMetrics(
    width: lerpDouble(a.width, b.width, t)!,
    titlePitch: lerpDouble(a.titlePitch, b.titlePitch, t)!,
    touchPitch: lerpDouble(a.touchPitch, b.touchPitch, t)!,
  );
}
