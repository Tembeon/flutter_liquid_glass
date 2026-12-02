// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'navigation_bar.dart';

mixin _$GlassNavigationBarStyle on GlassStyle<GlassNavigationBarStyle> {
  GlassNavigationBarStyle get _self => this as GlassNavigationBarStyle;

  @override
  GlassNavigationBarStyle merge(GlassNavigationBarStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassNavigationBarStyle(
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      foregroundColor: self.foregroundColor ?? other.foregroundColor,
      titleTextStyle:
          other.titleTextStyle?.merge(self.titleTextStyle) ??
          self.titleTextStyle,
      largeTitleTextStyle:
          other.largeTitleTextStyle?.merge(self.largeTitleTextStyle) ??
          self.largeTitleTextStyle,
      itemStyle: self.itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassNavigationBarStyle copyWith({
    Color? backgroundColor,
    Color? foregroundColor,
    TextStyle? titleTextStyle,
    TextStyle? largeTitleTextStyle,
    GlassBarItemStyle? itemStyle,
  }) {
    final self = _self;
    return GlassNavigationBarStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      titleTextStyle: titleTextStyle ?? self.titleTextStyle,
      largeTitleTextStyle: largeTitleTextStyle ?? self.largeTitleTextStyle,
      itemStyle: itemStyle ?? self.itemStyle,
    );
  }

  @override
  GlassNavigationBarStyle lerp(GlassNavigationBarStyle other, double t) {
    final self = _self;
    if (identical(self, other)) return self;
    return GlassNavigationBarStyle(
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      foregroundColor: GlassDynamicColor.lerp(
        self.foregroundColor,
        other.foregroundColor,
        t,
      ),
      titleTextStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.titleTextStyle,
        other.titleTextStyle,
        t,
      ),
      largeTitleTextStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.largeTitleTextStyle,
        other.largeTitleTextStyle,
        t,
      ),
      itemStyle: GlassBarItemStyle.lerp(self.itemStyle, other.itemStyle, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassNavigationBarStyle &&
        other.type == type &&
        other.backgroundColor == self.backgroundColor &&
        other.foregroundColor == self.foregroundColor &&
        other.titleTextStyle == self.titleTextStyle &&
        other.largeTitleTextStyle == self.largeTitleTextStyle &&
        other.itemStyle == self.itemStyle;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.foregroundColor,
      self.titleTextStyle,
      self.largeTitleTextStyle,
      self.itemStyle,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Color>(
        'backgroundColor',
        self.backgroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'foregroundColor',
        self.foregroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'titleTextStyle',
        self.titleTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'largeTitleTextStyle',
        self.largeTitleTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassBarItemStyle>(
        'itemStyle',
        self.itemStyle,
        defaultValue: null,
      ),
    );
  }
}
