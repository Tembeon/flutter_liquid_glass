// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tab_bar.dart';

base mixin _$GlassTabBarStyle on GlassStyle<GlassTabBarStyle> {
  GlassTabBarStyle get _self => this as GlassTabBarStyle;

  @override
  GlassTabBarStyle merge(GlassTabBarStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassTabBarStyle(
      brightness: self.brightness ?? other.brightness,
      backgroundColor: GlassStyle.mergeStates(
        self.backgroundColor,
        other.backgroundColor,
      ),
      thumbColor: GlassStyle.mergeStates(self.thumbColor, other.thumbColor),
      foregroundColor: GlassStyle.mergeStates(
        self.foregroundColor,
        other.foregroundColor,
      ),
      textStyle: GlassStyle.mergeStates(
        self.textStyle,
        other.textStyle,
        merge: GlassStyle.mergeTextStyles,
      ),
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      metrics: self.metrics ?? other.metrics,
      builder: self.builder ?? other.builder,
      itemBuilder: self.itemBuilder ?? other.itemBuilder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassTabBarStyle copyWith({
    Brightness? brightness,
    WidgetStateProperty<Color?>? backgroundColor,
    WidgetStateProperty<Color?>? thumbColor,
    WidgetStateProperty<Color?>? foregroundColor,
    WidgetStateProperty<TextStyle?>? textStyle,
    Color? focusColor,
    Color? hoverColor,
    GlassTabBarMetrics? metrics,
    GlassSelectorBuilder? builder,
    GlassTabBarItemBuilder? itemBuilder,
  }) {
    final self = _self;
    return GlassTabBarStyle(
      brightness: brightness ?? self.brightness,
      backgroundColor: backgroundColor ?? self.backgroundColor,
      thumbColor: thumbColor ?? self.thumbColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      textStyle: textStyle ?? self.textStyle,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      metrics: metrics ?? self.metrics,
      builder: builder ?? self.builder,
      itemBuilder: itemBuilder ?? self.itemBuilder,
    );
  }

  @override
  GlassTabBarStyle lerp(GlassTabBarStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassTabBarStyle(
      brightness: t < 0.5 ? self.brightness : other.brightness,
      backgroundColor: WidgetStateProperty.lerp<Color?>(
        self.backgroundColor,
        other.backgroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      thumbColor: WidgetStateProperty.lerp<Color?>(
        self.thumbColor,
        other.thumbColor,
        t,
        GlassDynamicColor.lerp,
      ),
      foregroundColor: WidgetStateProperty.lerp<Color?>(
        self.foregroundColor,
        other.foregroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      textStyle: WidgetStateProperty.lerp<TextStyle?>(
        self.textStyle,
        other.textStyle,
        t,
        GlassStyle.lerpTextStyle,
      ),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
      hoverColor: GlassDynamicColor.lerp(self.hoverColor, other.hoverColor, t),
      metrics: GlassStyle.lerpNullable(GlassTabBarMetrics.lerp)(
        self.metrics,
        other.metrics,
        t,
      ),
      builder: t < 0.5 ? self.builder : other.builder,
      itemBuilder: t < 0.5 ? self.itemBuilder : other.itemBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassTabBarStyle &&
        other.brightness == self.brightness &&
        other.backgroundColor == self.backgroundColor &&
        other.thumbColor == self.thumbColor &&
        other.foregroundColor == self.foregroundColor &&
        other.textStyle == self.textStyle &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.metrics == self.metrics &&
        other.builder == self.builder &&
        other.itemBuilder == self.itemBuilder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.brightness,
      self.backgroundColor,
      self.thumbColor,
      self.foregroundColor,
      self.textStyle,
      self.focusColor,
      self.hoverColor,
      self.metrics,
      self.builder,
      self.itemBuilder,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Brightness>(
        'brightness',
        self.brightness,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'backgroundColor',
        self.backgroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'thumbColor',
        self.thumbColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'foregroundColor',
        self.foregroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<TextStyle?>>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'focusColor',
        self.focusColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'hoverColor',
        self.hoverColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassTabBarMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassSelectorBuilder>.has('builder', self.builder),
    );
    properties.add(
      ObjectFlagProperty<GlassTabBarItemBuilder>.has(
        'itemBuilder',
        self.itemBuilder,
      ),
    );
  }
}
