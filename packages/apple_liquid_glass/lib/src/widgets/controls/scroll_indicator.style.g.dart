// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scroll_indicator.dart';

base mixin _$GlassScrollIndicatorStyle
    on GlassStyle<GlassScrollIndicatorStyle> {
  GlassScrollIndicatorStyle get _self => this as GlassScrollIndicatorStyle;

  @override
  GlassScrollIndicatorStyle merge(GlassScrollIndicatorStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassScrollIndicatorStyle(
      color: self.color ?? other.color,
      thickness: self.thickness ?? other.thickness,
      heldThickness: self.heldThickness ?? other.heldThickness,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassScrollIndicatorStyle copyWith({
    Color? color,
    double? thickness,
    double? heldThickness,
  }) {
    final self = _self;
    return GlassScrollIndicatorStyle(
      color: color ?? self.color,
      thickness: thickness ?? self.thickness,
      heldThickness: heldThickness ?? self.heldThickness,
    );
  }

  @override
  GlassScrollIndicatorStyle lerp(GlassScrollIndicatorStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassScrollIndicatorStyle(
      color: GlassDynamicColor.lerp(self.color, other.color, t),
      thickness: GlassStyle.lerpNullable(lerpDouble)(
        self.thickness,
        other.thickness,
        t,
      ),
      heldThickness: GlassStyle.lerpNullable(lerpDouble)(
        self.heldThickness,
        other.heldThickness,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassScrollIndicatorStyle &&
        other.color == self.color &&
        other.thickness == self.thickness &&
        other.heldThickness == self.heldThickness;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.color, self.thickness, self.heldThickness);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Color>('color', self.color, defaultValue: null),
    );
    properties.add(
      DoubleProperty('thickness', self.thickness, defaultValue: null),
    );
    properties.add(
      DoubleProperty('heldThickness', self.heldThickness, defaultValue: null),
    );
  }
}
