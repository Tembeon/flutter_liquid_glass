// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tooltip.dart';

mixin _$GlassTooltipMetrics on Diagnosticable {
  GlassTooltipMetrics get _self => this as GlassTooltipMetrics;

  /// A copy of this with the given fields replaced.
  GlassTooltipMetrics copyWith({
    double? cornerRadius,
    EdgeInsetsGeometry? padding,
    double? shortcutGap,
    double? maxWidth,
    double? gap,
    double? margin,
  }) {
    final self = _self;
    return GlassTooltipMetrics(
      cornerRadius: cornerRadius ?? self.cornerRadius,
      padding: padding ?? self.padding,
      shortcutGap: shortcutGap ?? self.shortcutGap,
      maxWidth: maxWidth ?? self.maxWidth,
      gap: gap ?? self.gap,
      margin: margin ?? self.margin,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassTooltipMetrics &&
        other.cornerRadius == self.cornerRadius &&
        other.padding == self.padding &&
        other.shortcutGap == self.shortcutGap &&
        other.maxWidth == self.maxWidth &&
        other.gap == self.gap &&
        other.margin == self.margin;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.cornerRadius,
      self.padding,
      self.shortcutGap,
      self.maxWidth,
      self.gap,
      self.margin,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DoubleProperty('cornerRadius', self.cornerRadius, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<EdgeInsetsGeometry>(
        'padding',
        self.padding,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('shortcutGap', self.shortcutGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty('maxWidth', self.maxWidth, defaultValue: null),
    );
    properties.add(DoubleProperty('gap', self.gap, defaultValue: null));
    properties.add(DoubleProperty('margin', self.margin, defaultValue: null));
  }
}

GlassTooltipMetrics? _$lerpGlassTooltipMetrics(
  GlassTooltipMetrics? a,
  GlassTooltipMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassTooltipMetrics(
    cornerRadius: lerpDouble(a.cornerRadius, b.cornerRadius, t)!,
    padding: EdgeInsetsGeometry.lerp(a.padding, b.padding, t)!,
    shortcutGap: lerpDouble(a.shortcutGap, b.shortcutGap, t)!,
    maxWidth: lerpDouble(a.maxWidth, b.maxWidth, t)!,
    gap: lerpDouble(a.gap, b.gap, t)!,
    margin: lerpDouble(a.margin, b.margin, t)!,
  );
}

base mixin _$GlassTooltipStyle on GlassStyle<GlassTooltipStyle> {
  GlassTooltipStyle get _self => this as GlassTooltipStyle;

  @override
  GlassTooltipStyle merge(GlassTooltipStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassTooltipStyle(
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      shortcutColor: self.shortcutColor ?? other.shortcutColor,
      waitDuration: self.waitDuration ?? other.waitDuration,
      metrics: self.metrics ?? other.metrics,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassTooltipStyle copyWith({
    Color? backgroundColor,
    TextStyle? textStyle,
    Color? shortcutColor,
    Duration? waitDuration,
    GlassTooltipMetrics? metrics,
    GlassTooltipBuilder? builder,
  }) {
    final self = _self;
    return GlassTooltipStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      textStyle: textStyle ?? self.textStyle,
      shortcutColor: shortcutColor ?? self.shortcutColor,
      waitDuration: waitDuration ?? self.waitDuration,
      metrics: metrics ?? self.metrics,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassTooltipStyle lerp(GlassTooltipStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassTooltipStyle(
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      textStyle: GlassStyle.lerpTextStyle(self.textStyle, other.textStyle, t),
      shortcutColor: GlassDynamicColor.lerp(
        self.shortcutColor,
        other.shortcutColor,
        t,
      ),
      waitDuration: t < 0.5 ? self.waitDuration : other.waitDuration,
      metrics: GlassStyle.lerpNullable(GlassTooltipMetrics.lerp)(
        self.metrics,
        other.metrics,
        t,
      ),
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassTooltipStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.textStyle == self.textStyle &&
        other.shortcutColor == self.shortcutColor &&
        other.waitDuration == self.waitDuration &&
        other.metrics == self.metrics &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.textStyle,
      self.shortcutColor,
      self.waitDuration,
      self.metrics,
      self.builder,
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
      DiagnosticsProperty<TextStyle>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'shortcutColor',
        self.shortcutColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Duration>(
        'waitDuration',
        self.waitDuration,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassTooltipMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassTooltipBuilder>.has('builder', self.builder),
    );
  }
}
