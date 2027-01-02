// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'toast.dart';

mixin _$GlassToastMetrics on Diagnosticable {
  GlassToastMetrics get _self => this as GlassToastMetrics;

  /// A copy of this with the given fields replaced.
  GlassToastMetrics copyWith({
    double? cornerRadius,
    double? iconSize,
    double? iconGap,
    double? actionGap,
    double? leadingInset,
    double? leadingInsetWithIcon,
    double? verticalInset,
    double? actionInset,
    double? trailingInset,
    double? margin,
    double? gap,
    double? maxWidth,
  }) {
    final self = _self;
    return GlassToastMetrics(
      cornerRadius: cornerRadius ?? self.cornerRadius,
      iconSize: iconSize ?? self.iconSize,
      iconGap: iconGap ?? self.iconGap,
      actionGap: actionGap ?? self.actionGap,
      leadingInset: leadingInset ?? self.leadingInset,
      leadingInsetWithIcon: leadingInsetWithIcon ?? self.leadingInsetWithIcon,
      verticalInset: verticalInset ?? self.verticalInset,
      actionInset: actionInset ?? self.actionInset,
      trailingInset: trailingInset ?? self.trailingInset,
      margin: margin ?? self.margin,
      gap: gap ?? self.gap,
      maxWidth: maxWidth ?? self.maxWidth,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassToastMetrics &&
        other.cornerRadius == self.cornerRadius &&
        other.iconSize == self.iconSize &&
        other.iconGap == self.iconGap &&
        other.actionGap == self.actionGap &&
        other.leadingInset == self.leadingInset &&
        other.leadingInsetWithIcon == self.leadingInsetWithIcon &&
        other.verticalInset == self.verticalInset &&
        other.actionInset == self.actionInset &&
        other.trailingInset == self.trailingInset &&
        other.margin == self.margin &&
        other.gap == self.gap &&
        other.maxWidth == self.maxWidth;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.cornerRadius,
      self.iconSize,
      self.iconGap,
      self.actionGap,
      self.leadingInset,
      self.leadingInsetWithIcon,
      self.verticalInset,
      self.actionInset,
      self.trailingInset,
      self.margin,
      self.gap,
      self.maxWidth,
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
      DoubleProperty('iconSize', self.iconSize, defaultValue: null),
    );
    properties.add(DoubleProperty('iconGap', self.iconGap, defaultValue: null));
    properties.add(
      DoubleProperty('actionGap', self.actionGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty('leadingInset', self.leadingInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'leadingInsetWithIcon',
        self.leadingInsetWithIcon,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('verticalInset', self.verticalInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('actionInset', self.actionInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('trailingInset', self.trailingInset, defaultValue: null),
    );
    properties.add(DoubleProperty('margin', self.margin, defaultValue: null));
    properties.add(DoubleProperty('gap', self.gap, defaultValue: null));
    properties.add(
      DoubleProperty('maxWidth', self.maxWidth, defaultValue: null),
    );
  }
}

GlassToastMetrics? _$lerpGlassToastMetrics(
  GlassToastMetrics? a,
  GlassToastMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassToastMetrics(
    cornerRadius: lerpDouble(a.cornerRadius, b.cornerRadius, t)!,
    iconSize: lerpDouble(a.iconSize, b.iconSize, t)!,
    iconGap: lerpDouble(a.iconGap, b.iconGap, t)!,
    actionGap: lerpDouble(a.actionGap, b.actionGap, t)!,
    leadingInset: lerpDouble(a.leadingInset, b.leadingInset, t)!,
    leadingInsetWithIcon: lerpDouble(
      a.leadingInsetWithIcon,
      b.leadingInsetWithIcon,
      t,
    )!,
    verticalInset: lerpDouble(a.verticalInset, b.verticalInset, t)!,
    actionInset: lerpDouble(a.actionInset, b.actionInset, t)!,
    trailingInset: lerpDouble(a.trailingInset, b.trailingInset, t)!,
    margin: lerpDouble(a.margin, b.margin, t)!,
    gap: lerpDouble(a.gap, b.gap, t)!,
    maxWidth: lerpDouble(a.maxWidth, b.maxWidth, t)!,
  );
}

base mixin _$GlassToastStyle on GlassStyle<GlassToastStyle> {
  GlassToastStyle get _self => this as GlassToastStyle;

  @override
  GlassToastStyle merge(GlassToastStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassToastStyle(
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      foregroundColor: self.foregroundColor ?? other.foregroundColor,
      subtitleColor: self.subtitleColor ?? other.subtitleColor,
      titleTextStyle:
          other.titleTextStyle?.merge(self.titleTextStyle) ??
          self.titleTextStyle,
      subtitleTextStyle:
          other.subtitleTextStyle?.merge(self.subtitleTextStyle) ??
          self.subtitleTextStyle,
      metrics: self.metrics ?? other.metrics,
      builder: self.builder ?? other.builder,
      motion: self.motion?.merge(other.motion) ?? other.motion,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassToastStyle copyWith({
    Color? backgroundColor,
    Color? foregroundColor,
    Color? subtitleColor,
    TextStyle? titleTextStyle,
    TextStyle? subtitleTextStyle,
    GlassToastMetrics? metrics,
    GlassToastBuilder? builder,
    GlassPresentationMotionStyle? motion,
  }) {
    final self = _self;
    return GlassToastStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      subtitleColor: subtitleColor ?? self.subtitleColor,
      titleTextStyle: titleTextStyle ?? self.titleTextStyle,
      subtitleTextStyle: subtitleTextStyle ?? self.subtitleTextStyle,
      metrics: metrics ?? self.metrics,
      builder: builder ?? self.builder,
      motion: motion ?? self.motion,
    );
  }

  @override
  GlassToastStyle lerp(GlassToastStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassToastStyle(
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
      subtitleColor: GlassDynamicColor.lerp(
        self.subtitleColor,
        other.subtitleColor,
        t,
      ),
      titleTextStyle: GlassStyle.lerpTextStyle(
        self.titleTextStyle,
        other.titleTextStyle,
        t,
      ),
      subtitleTextStyle: GlassStyle.lerpTextStyle(
        self.subtitleTextStyle,
        other.subtitleTextStyle,
        t,
      ),
      metrics: GlassStyle.lerpNullable(GlassToastMetrics.lerp)(
        self.metrics,
        other.metrics,
        t,
      ),
      builder: t < 0.5 ? self.builder : other.builder,
      motion: GlassPresentationMotionStyle.lerp(self.motion, other.motion, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassToastStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.foregroundColor == self.foregroundColor &&
        other.subtitleColor == self.subtitleColor &&
        other.titleTextStyle == self.titleTextStyle &&
        other.subtitleTextStyle == self.subtitleTextStyle &&
        other.metrics == self.metrics &&
        other.builder == self.builder &&
        other.motion == self.motion;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.foregroundColor,
      self.subtitleColor,
      self.titleTextStyle,
      self.subtitleTextStyle,
      self.metrics,
      self.builder,
      self.motion,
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
      DiagnosticsProperty<Color>(
        'subtitleColor',
        self.subtitleColor,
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
        'subtitleTextStyle',
        self.subtitleTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassToastMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassToastBuilder>.has('builder', self.builder),
    );
    properties.add(
      DiagnosticsProperty<GlassPresentationMotionStyle>(
        'motion',
        self.motion,
        defaultValue: null,
      ),
    );
  }
}
