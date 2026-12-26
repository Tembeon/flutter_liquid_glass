// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'refresh_control.dart';

base mixin _$GlassRefreshControlStyle on GlassStyle<GlassRefreshControlStyle> {
  GlassRefreshControlStyle get _self => this as GlassRefreshControlStyle;

  @override
  GlassRefreshControlStyle merge(GlassRefreshControlStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassRefreshControlStyle(
      color: self.color ?? other.color,
      titleTextStyle:
          other.titleTextStyle?.merge(self.titleTextStyle) ??
          self.titleTextStyle,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassRefreshControlStyle copyWith({
    Color? color,
    TextStyle? titleTextStyle,
    GlassRefreshBuilder? builder,
  }) {
    final self = _self;
    return GlassRefreshControlStyle(
      color: color ?? self.color,
      titleTextStyle: titleTextStyle ?? self.titleTextStyle,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassRefreshControlStyle lerp(GlassRefreshControlStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassRefreshControlStyle(
      color: GlassDynamicColor.lerp(self.color, other.color, t),
      titleTextStyle: GlassStyle.lerpTextStyle(
        self.titleTextStyle,
        other.titleTextStyle,
        t,
      ),
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassRefreshControlStyle &&
        other.color == self.color &&
        other.titleTextStyle == self.titleTextStyle &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.color, self.titleTextStyle, self.builder);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Color>('color', self.color, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'titleTextStyle',
        self.titleTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassRefreshBuilder>.has('builder', self.builder),
    );
  }
}
