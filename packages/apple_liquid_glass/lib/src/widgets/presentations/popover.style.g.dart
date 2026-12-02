// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'popover.dart';

mixin _$GlassPopoverStyle on GlassStyle<GlassPopoverStyle> {
  GlassPopoverStyle get _self => this as GlassPopoverStyle;

  @override
  GlassPopoverStyle merge(GlassPopoverStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPopoverStyle(
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPopoverStyle copyWith({TextStyle? textStyle, Color? backgroundColor}) {
    final self = _self;
    return GlassPopoverStyle(
      textStyle: textStyle ?? self.textStyle,
      backgroundColor: backgroundColor ?? self.backgroundColor,
    );
  }

  @override
  GlassPopoverStyle lerp(GlassPopoverStyle other, double t) {
    final self = _self;
    if (identical(self, other)) return self;
    return GlassPopoverStyle(
      textStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.textStyle,
        other.textStyle,
        t,
      ),
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPopoverStyle &&
        other.type == type &&
        other.textStyle == self.textStyle &&
        other.backgroundColor == self.backgroundColor;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.textStyle, self.backgroundColor);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'backgroundColor',
        self.backgroundColor,
        defaultValue: null,
      ),
    );
  }
}
