// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'popover.dart';

base mixin _$GlassPopoverStyle on GlassStyle<GlassPopoverStyle> {
  GlassPopoverStyle get _self => this as GlassPopoverStyle;

  @override
  GlassPopoverStyle merge(GlassPopoverStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPopoverStyle(
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      dimmingColor: self.dimmingColor ?? other.dimmingColor,
      motion: self.motion?.merge(other.motion) ?? other.motion,
      margin: self.margin ?? other.margin,
      backgroundBuilder: self.backgroundBuilder ?? other.backgroundBuilder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPopoverStyle copyWith({
    TextStyle? textStyle,
    Color? backgroundColor,
    Color? dimmingColor,
    GlassPresentationMotionStyle? motion,
    EdgeInsetsGeometry? margin,
    GlassPopoverBackgroundBuilder? backgroundBuilder,
  }) {
    final self = _self;
    return GlassPopoverStyle(
      textStyle: textStyle ?? self.textStyle,
      backgroundColor: backgroundColor ?? self.backgroundColor,
      dimmingColor: dimmingColor ?? self.dimmingColor,
      motion: motion ?? self.motion,
      margin: margin ?? self.margin,
      backgroundBuilder: backgroundBuilder ?? self.backgroundBuilder,
    );
  }

  @override
  GlassPopoverStyle lerp(GlassPopoverStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassPopoverStyle(
      textStyle: GlassStyle.lerpTextStyle(self.textStyle, other.textStyle, t),
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      dimmingColor: GlassDynamicColor.lerp(
        self.dimmingColor,
        other.dimmingColor,
        t,
      ),
      motion: GlassPresentationMotionStyle.lerp(self.motion, other.motion, t),
      margin: GlassStyle.lerpNullable(EdgeInsetsGeometry.lerp)(
        self.margin,
        other.margin,
        t,
      ),
      backgroundBuilder: t < 0.5
          ? self.backgroundBuilder
          : other.backgroundBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPopoverStyle &&
        other.textStyle == self.textStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.dimmingColor == self.dimmingColor &&
        other.motion == self.motion &&
        other.margin == self.margin &&
        other.backgroundBuilder == self.backgroundBuilder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.textStyle,
      self.backgroundColor,
      self.dimmingColor,
      self.motion,
      self.margin,
      self.backgroundBuilder,
    );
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
    properties.add(
      DiagnosticsProperty<Color>(
        'dimmingColor',
        self.dimmingColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassPresentationMotionStyle>(
        'motion',
        self.motion,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<EdgeInsetsGeometry>(
        'margin',
        self.margin,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassPopoverBackgroundBuilder>.has(
        'backgroundBuilder',
        self.backgroundBuilder,
      ),
    );
  }
}
