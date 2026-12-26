// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'swipe_actions.dart';

base mixin _$GlassSwipeActionsStyle on GlassStyle<GlassSwipeActionsStyle> {
  GlassSwipeActionsStyle get _self => this as GlassSwipeActionsStyle;

  @override
  GlassSwipeActionsStyle merge(GlassSwipeActionsStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassSwipeActionsStyle(
      swipedColor: self.swipedColor ?? other.swipedColor,
      revealColor: self.revealColor ?? other.revealColor,
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      destructiveBackgroundColor:
          self.destructiveBackgroundColor ?? other.destructiveBackgroundColor,
      foregroundColor: self.foregroundColor ?? other.foregroundColor,
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      builder: self.builder ?? other.builder,
      motion: self.motion?.merge(other.motion) ?? other.motion,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassSwipeActionsStyle copyWith({
    Color? swipedColor,
    Color? revealColor,
    Color? backgroundColor,
    Color? destructiveBackgroundColor,
    Color? foregroundColor,
    TextStyle? textStyle,
    Color? focusColor,
    Color? hoverColor,
    GlassSwipeActionBuilder? builder,
    GlassSwipeActionsMotionStyle? motion,
  }) {
    final self = _self;
    return GlassSwipeActionsStyle(
      swipedColor: swipedColor ?? self.swipedColor,
      revealColor: revealColor ?? self.revealColor,
      backgroundColor: backgroundColor ?? self.backgroundColor,
      destructiveBackgroundColor:
          destructiveBackgroundColor ?? self.destructiveBackgroundColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      textStyle: textStyle ?? self.textStyle,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      builder: builder ?? self.builder,
      motion: motion ?? self.motion,
    );
  }

  @override
  GlassSwipeActionsStyle lerp(GlassSwipeActionsStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassSwipeActionsStyle(
      swipedColor: GlassDynamicColor.lerp(
        self.swipedColor,
        other.swipedColor,
        t,
      ),
      revealColor: GlassDynamicColor.lerp(
        self.revealColor,
        other.revealColor,
        t,
      ),
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      destructiveBackgroundColor: GlassDynamicColor.lerp(
        self.destructiveBackgroundColor,
        other.destructiveBackgroundColor,
        t,
      ),
      foregroundColor: GlassDynamicColor.lerp(
        self.foregroundColor,
        other.foregroundColor,
        t,
      ),
      textStyle: GlassStyle.lerpTextStyle(self.textStyle, other.textStyle, t),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
      hoverColor: GlassDynamicColor.lerp(self.hoverColor, other.hoverColor, t),
      builder: t < 0.5 ? self.builder : other.builder,
      motion: GlassSwipeActionsMotionStyle.lerp(self.motion, other.motion, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSwipeActionsStyle &&
        other.swipedColor == self.swipedColor &&
        other.revealColor == self.revealColor &&
        other.backgroundColor == self.backgroundColor &&
        other.destructiveBackgroundColor == self.destructiveBackgroundColor &&
        other.foregroundColor == self.foregroundColor &&
        other.textStyle == self.textStyle &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.builder == self.builder &&
        other.motion == self.motion;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.swipedColor,
      self.revealColor,
      self.backgroundColor,
      self.destructiveBackgroundColor,
      self.foregroundColor,
      self.textStyle,
      self.focusColor,
      self.hoverColor,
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
        'swipedColor',
        self.swipedColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'revealColor',
        self.revealColor,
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
        'destructiveBackgroundColor',
        self.destructiveBackgroundColor,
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
      ObjectFlagProperty<GlassSwipeActionBuilder>.has('builder', self.builder),
    );
    properties.add(
      DiagnosticsProperty<GlassSwipeActionsMotionStyle>(
        'motion',
        self.motion,
        defaultValue: null,
      ),
    );
  }
}

mixin _$GlassSwipeActionsMotionStyle on Diagnosticable {
  GlassSwipeActionsMotionStyle get _self =>
      this as GlassSwipeActionsMotionStyle;

  /// This style over [other]: a field this style leaves null comes from
  /// [other].
  GlassSwipeActionsMotionStyle merge(GlassSwipeActionsMotionStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassSwipeActionsMotionStyle(
      spring: self.spring ?? other.spring,
      actionSpring: self.actionSpring ?? other.actionSpring,
      stagger: self.stagger ?? other.stagger,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassSwipeActionsMotionStyle copyWith({
    Spring? spring,
    Spring? actionSpring,
    Duration? stagger,
  }) {
    final self = _self;
    return GlassSwipeActionsMotionStyle(
      spring: spring ?? self.spring,
      actionSpring: actionSpring ?? self.actionSpring,
      stagger: stagger ?? self.stagger,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSwipeActionsMotionStyle &&
        other.spring == self.spring &&
        other.actionSpring == self.actionSpring &&
        other.stagger == self.stagger;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.spring, self.actionSpring, self.stagger);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Spring>('spring', self.spring, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Spring>(
        'actionSpring',
        self.actionSpring,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Duration>(
        'stagger',
        self.stagger,
        defaultValue: null,
      ),
    );
  }
}

GlassSwipeActionsMotionStyle? _$lerpGlassSwipeActionsMotionStyle(
  GlassSwipeActionsMotionStyle? a,
  GlassSwipeActionsMotionStyle? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassSwipeActionsMotionStyle(
    spring: GlassStyle.lerpNullable(Spring.lerp)(a.spring, b.spring, t),
    actionSpring: GlassStyle.lerpNullable(Spring.lerp)(
      a.actionSpring,
      b.actionSpring,
      t,
    ),
    stagger: t < 0.5 ? a.stagger : b.stagger,
  );
}
