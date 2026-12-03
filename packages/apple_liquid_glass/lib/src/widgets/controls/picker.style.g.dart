// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'picker.dart';

mixin _$GlassPickerStyle on GlassStyle<GlassPickerStyle> {
  GlassPickerStyle get _self => this as GlassPickerStyle;

  @override
  GlassPickerStyle merge(GlassPickerStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPickerStyle(
      bandColor: self.bandColor ?? other.bandColor,
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPickerStyle copyWith({Color? bandColor, TextStyle? textStyle}) {
    final self = _self;
    return GlassPickerStyle(
      bandColor: bandColor ?? self.bandColor,
      textStyle: textStyle ?? self.textStyle,
    );
  }

  @override
  GlassPickerStyle lerp(GlassPickerStyle other, double t) {
    final self = _self;
    if (identical(self, other)) return self;
    return GlassPickerStyle(
      bandColor: GlassDynamicColor.lerp(self.bandColor, other.bandColor, t),
      textStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.textStyle,
        other.textStyle,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPickerStyle &&
        other.type == type &&
        other.bandColor == self.bandColor &&
        other.textStyle == self.textStyle;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.bandColor, self.textStyle);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Color>(
        'bandColor',
        self.bandColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
  }
}
