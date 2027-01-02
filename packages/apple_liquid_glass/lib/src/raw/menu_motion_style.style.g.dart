// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'menu_motion_style.dart';

mixin _$GlassMenuMotionStyle on Diagnosticable {
  GlassMenuMotionStyle get _self => this as GlassMenuMotionStyle;

  /// This style over [other]: a field this style leaves null comes from
  /// [other].
  GlassMenuMotionStyle merge(GlassMenuMotionStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassMenuMotionStyle(
      open: self.open ?? other.open,
      close: self.close ?? other.close,
      holdDelay: self.holdDelay ?? other.holdDelay,
      submenu: self.submenu ?? other.submenu,
      highlight: self.highlight ?? other.highlight,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassMenuMotionStyle copyWith({
    Spring? open,
    Spring? close,
    Duration? holdDelay,
    Spring? submenu,
    Spring? highlight,
  }) {
    final self = _self;
    return GlassMenuMotionStyle(
      open: open ?? self.open,
      close: close ?? self.close,
      holdDelay: holdDelay ?? self.holdDelay,
      submenu: submenu ?? self.submenu,
      highlight: highlight ?? self.highlight,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassMenuMotionStyle &&
        other.open == self.open &&
        other.close == self.close &&
        other.holdDelay == self.holdDelay &&
        other.submenu == self.submenu &&
        other.highlight == self.highlight;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.open,
      self.close,
      self.holdDelay,
      self.submenu,
      self.highlight,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Spring>('open', self.open, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Spring>('close', self.close, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Duration>(
        'holdDelay',
        self.holdDelay,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Spring>('submenu', self.submenu, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Spring>(
        'highlight',
        self.highlight,
        defaultValue: null,
      ),
    );
  }
}

GlassMenuMotionStyle? _$lerpGlassMenuMotionStyle(
  GlassMenuMotionStyle? a,
  GlassMenuMotionStyle? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassMenuMotionStyle(
    open: GlassStyle.lerpNullable(Spring.lerp)(a.open, b.open, t),
    close: GlassStyle.lerpNullable(Spring.lerp)(a.close, b.close, t),
    holdDelay: t < 0.5 ? a.holdDelay : b.holdDelay,
    submenu: GlassStyle.lerpNullable(Spring.lerp)(a.submenu, b.submenu, t),
    highlight: GlassStyle.lerpNullable(Spring.lerp)(
      a.highlight,
      b.highlight,
      t,
    ),
  );
}
