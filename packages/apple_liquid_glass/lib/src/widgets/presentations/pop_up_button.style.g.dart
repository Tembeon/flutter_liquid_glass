// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pop_up_button.dart';

base mixin _$GlassPopUpButtonStyle on GlassStyle<GlassPopUpButtonStyle> {
  GlassPopUpButtonStyle get _self => this as GlassPopUpButtonStyle;

  @override
  GlassPopUpButtonStyle merge(GlassPopUpButtonStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPopUpButtonStyle(
      buttonStyle:
          self.buttonStyle?.merge(other.buttonStyle) ?? other.buttonStyle,
      menuStyle: self.menuStyle?.merge(other.menuStyle) ?? other.menuStyle,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPopUpButtonStyle copyWith({
    GlassButtonStyle? buttonStyle,
    GlassMenuStyle? menuStyle,
    GlassPopUpButtonBuilder? builder,
  }) {
    final self = _self;
    return GlassPopUpButtonStyle(
      buttonStyle: buttonStyle ?? self.buttonStyle,
      menuStyle: menuStyle ?? self.menuStyle,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassPopUpButtonStyle lerp(GlassPopUpButtonStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassPopUpButtonStyle(
      buttonStyle: GlassStyle.lerpStyle(self.buttonStyle, other.buttonStyle, t),
      menuStyle: GlassStyle.lerpStyle(self.menuStyle, other.menuStyle, t),
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPopUpButtonStyle &&
        other.buttonStyle == self.buttonStyle &&
        other.menuStyle == self.menuStyle &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.buttonStyle, self.menuStyle, self.builder);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<GlassButtonStyle>(
        'buttonStyle',
        self.buttonStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassMenuStyle>(
        'menuStyle',
        self.menuStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassPopUpButtonBuilder>.has('builder', self.builder),
    );
  }
}
