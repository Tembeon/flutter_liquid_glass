// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stepper.dart';

mixin _$GlassStepperMetrics on Diagnosticable {
  GlassStepperMetrics get _self => this as GlassStepperMetrics;

  /// A copy of this with the given fields replaced.
  GlassStepperMetrics copyWith({
    Size? size,
    double? dividerHeight,
    double? signLength,
    double? signThickness,
    double? iconSize,
  }) {
    final self = _self;
    return GlassStepperMetrics(
      size: size ?? self.size,
      dividerHeight: dividerHeight ?? self.dividerHeight,
      signLength: signLength ?? self.signLength,
      signThickness: signThickness ?? self.signThickness,
      iconSize: iconSize ?? self.iconSize,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassStepperMetrics &&
        other.size == self.size &&
        other.dividerHeight == self.dividerHeight &&
        other.signLength == self.signLength &&
        other.signThickness == self.signThickness &&
        other.iconSize == self.iconSize;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.size,
      self.dividerHeight,
      self.signLength,
      self.signThickness,
      self.iconSize,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Size>('size', self.size, defaultValue: null),
    );
    properties.add(
      DoubleProperty('dividerHeight', self.dividerHeight, defaultValue: null),
    );
    properties.add(
      DoubleProperty('signLength', self.signLength, defaultValue: null),
    );
    properties.add(
      DoubleProperty('signThickness', self.signThickness, defaultValue: null),
    );
    properties.add(
      DoubleProperty('iconSize', self.iconSize, defaultValue: null),
    );
  }
}

GlassStepperMetrics? _$lerpGlassStepperMetrics(
  GlassStepperMetrics? a,
  GlassStepperMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassStepperMetrics(
    size: Size.lerp(a.size, b.size, t)!,
    dividerHeight: lerpDouble(a.dividerHeight, b.dividerHeight, t)!,
    signLength: lerpDouble(a.signLength, b.signLength, t)!,
    signThickness: lerpDouble(a.signThickness, b.signThickness, t)!,
    iconSize: lerpDouble(a.iconSize, b.iconSize, t)!,
  );
}
