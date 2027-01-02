// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'alert.dart';

base mixin _$GlassAlertStyle on GlassStyle<GlassAlertStyle> {
  GlassAlertStyle get _self => this as GlassAlertStyle;

  @override
  GlassAlertStyle merge(GlassAlertStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassAlertStyle(
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      backgroundBuilder: self.backgroundBuilder ?? other.backgroundBuilder,
      dimmingColor: self.dimmingColor ?? other.dimmingColor,
      motion: self.motion?.merge(other.motion) ?? other.motion,
      titleTextStyle:
          other.titleTextStyle?.merge(self.titleTextStyle) ??
          self.titleTextStyle,
      messageTextStyle:
          other.messageTextStyle?.merge(self.messageTextStyle) ??
          self.messageTextStyle,
      actionTextStyle:
          other.actionTextStyle?.merge(self.actionTextStyle) ??
          self.actionTextStyle,
      actionColor: self.actionColor ?? other.actionColor,
      destructiveActionColor:
          self.destructiveActionColor ?? other.destructiveActionColor,
      defaultActionColor: self.defaultActionColor ?? other.defaultActionColor,
      actionFillColor: self.actionFillColor ?? other.actionFillColor,
      defaultActionFillColor:
          self.defaultActionFillColor ?? other.defaultActionFillColor,
      metrics: self.metrics ?? other.metrics,
      actionBuilder: self.actionBuilder ?? other.actionBuilder,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassAlertStyle copyWith({
    Color? backgroundColor,
    GlassAlertBackgroundBuilder? backgroundBuilder,
    Color? dimmingColor,
    GlassPresentationMotionStyle? motion,
    TextStyle? titleTextStyle,
    TextStyle? messageTextStyle,
    TextStyle? actionTextStyle,
    Color? actionColor,
    Color? destructiveActionColor,
    Color? defaultActionColor,
    Color? actionFillColor,
    Color? defaultActionFillColor,
    GlassAlertMetrics? metrics,
    GlassAlertActionBuilder? actionBuilder,
    GlassAlertBuilder? builder,
  }) {
    final self = _self;
    return GlassAlertStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      backgroundBuilder: backgroundBuilder ?? self.backgroundBuilder,
      dimmingColor: dimmingColor ?? self.dimmingColor,
      motion: motion ?? self.motion,
      titleTextStyle: titleTextStyle ?? self.titleTextStyle,
      messageTextStyle: messageTextStyle ?? self.messageTextStyle,
      actionTextStyle: actionTextStyle ?? self.actionTextStyle,
      actionColor: actionColor ?? self.actionColor,
      destructiveActionColor:
          destructiveActionColor ?? self.destructiveActionColor,
      defaultActionColor: defaultActionColor ?? self.defaultActionColor,
      actionFillColor: actionFillColor ?? self.actionFillColor,
      defaultActionFillColor:
          defaultActionFillColor ?? self.defaultActionFillColor,
      metrics: metrics ?? self.metrics,
      actionBuilder: actionBuilder ?? self.actionBuilder,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassAlertStyle lerp(GlassAlertStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassAlertStyle(
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      backgroundBuilder: t < 0.5
          ? self.backgroundBuilder
          : other.backgroundBuilder,
      dimmingColor: GlassDynamicColor.lerp(
        self.dimmingColor,
        other.dimmingColor,
        t,
      ),
      motion: GlassPresentationMotionStyle.lerp(self.motion, other.motion, t),
      titleTextStyle: GlassStyle.lerpTextStyle(
        self.titleTextStyle,
        other.titleTextStyle,
        t,
      ),
      messageTextStyle: GlassStyle.lerpTextStyle(
        self.messageTextStyle,
        other.messageTextStyle,
        t,
      ),
      actionTextStyle: GlassStyle.lerpTextStyle(
        self.actionTextStyle,
        other.actionTextStyle,
        t,
      ),
      actionColor: GlassDynamicColor.lerp(
        self.actionColor,
        other.actionColor,
        t,
      ),
      destructiveActionColor: GlassDynamicColor.lerp(
        self.destructiveActionColor,
        other.destructiveActionColor,
        t,
      ),
      defaultActionColor: GlassDynamicColor.lerp(
        self.defaultActionColor,
        other.defaultActionColor,
        t,
      ),
      actionFillColor: GlassDynamicColor.lerp(
        self.actionFillColor,
        other.actionFillColor,
        t,
      ),
      defaultActionFillColor: GlassDynamicColor.lerp(
        self.defaultActionFillColor,
        other.defaultActionFillColor,
        t,
      ),
      metrics: GlassStyle.lerpNullable(GlassAlertMetrics.lerp)(
        self.metrics,
        other.metrics,
        t,
      ),
      actionBuilder: t < 0.5 ? self.actionBuilder : other.actionBuilder,
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassAlertStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.backgroundBuilder == self.backgroundBuilder &&
        other.dimmingColor == self.dimmingColor &&
        other.motion == self.motion &&
        other.titleTextStyle == self.titleTextStyle &&
        other.messageTextStyle == self.messageTextStyle &&
        other.actionTextStyle == self.actionTextStyle &&
        other.actionColor == self.actionColor &&
        other.destructiveActionColor == self.destructiveActionColor &&
        other.defaultActionColor == self.defaultActionColor &&
        other.actionFillColor == self.actionFillColor &&
        other.defaultActionFillColor == self.defaultActionFillColor &&
        other.metrics == self.metrics &&
        other.actionBuilder == self.actionBuilder &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.backgroundBuilder,
      self.dimmingColor,
      self.motion,
      self.titleTextStyle,
      self.messageTextStyle,
      self.actionTextStyle,
      self.actionColor,
      self.destructiveActionColor,
      self.defaultActionColor,
      self.actionFillColor,
      self.defaultActionFillColor,
      self.metrics,
      self.actionBuilder,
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
      ObjectFlagProperty<GlassAlertBackgroundBuilder>.has(
        'backgroundBuilder',
        self.backgroundBuilder,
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
      DiagnosticsProperty<TextStyle>(
        'titleTextStyle',
        self.titleTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'messageTextStyle',
        self.messageTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'actionTextStyle',
        self.actionTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'actionColor',
        self.actionColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'destructiveActionColor',
        self.destructiveActionColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'defaultActionColor',
        self.defaultActionColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'actionFillColor',
        self.actionFillColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'defaultActionFillColor',
        self.defaultActionFillColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassAlertMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassAlertActionBuilder>.has(
        'actionBuilder',
        self.actionBuilder,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassAlertBuilder>.has('builder', self.builder),
    );
  }
}
