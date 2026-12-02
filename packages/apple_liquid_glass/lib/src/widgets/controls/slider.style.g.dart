// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'slider.dart';

mixin _$GlassSliderStyle on GlassStyle<GlassSliderStyle> {
  GlassSliderStyle get _self => this as GlassSliderStyle;

  @override
  GlassSliderStyle merge(GlassSliderStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassSliderStyle(
      thumbColor: GlassStyle.mergeStates(self.thumbColor, other.thumbColor),
      activeTrackColor: GlassStyle.mergeStates(
        self.activeTrackColor,
        other.activeTrackColor,
      ),
      inactiveTrackColor: GlassStyle.mergeStates(
        self.inactiveTrackColor,
        other.inactiveTrackColor,
      ),
      tickColor: GlassStyle.mergeStates(self.tickColor, other.tickColor),
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassSliderStyle copyWith({
    WidgetStateProperty<Color?>? thumbColor,
    WidgetStateProperty<Color?>? activeTrackColor,
    WidgetStateProperty<Color?>? inactiveTrackColor,
    WidgetStateProperty<Color?>? tickColor,
    Color? focusColor,
    Color? hoverColor,
    GlassSliderBuilder? builder,
  }) {
    final self = _self;
    return GlassSliderStyle(
      thumbColor: thumbColor ?? self.thumbColor,
      activeTrackColor: activeTrackColor ?? self.activeTrackColor,
      inactiveTrackColor: inactiveTrackColor ?? self.inactiveTrackColor,
      tickColor: tickColor ?? self.tickColor,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassSliderStyle lerp(GlassSliderStyle other, double t) {
    final self = _self;
    if (identical(self, other)) return self;
    return GlassSliderStyle(
      thumbColor: WidgetStateProperty.lerp<Color?>(
        self.thumbColor,
        other.thumbColor,
        t,
        GlassDynamicColor.lerp,
      ),
      activeTrackColor: WidgetStateProperty.lerp<Color?>(
        self.activeTrackColor,
        other.activeTrackColor,
        t,
        GlassDynamicColor.lerp,
      ),
      inactiveTrackColor: WidgetStateProperty.lerp<Color?>(
        self.inactiveTrackColor,
        other.inactiveTrackColor,
        t,
        GlassDynamicColor.lerp,
      ),
      tickColor: WidgetStateProperty.lerp<Color?>(
        self.tickColor,
        other.tickColor,
        t,
        GlassDynamicColor.lerp,
      ),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
      hoverColor: GlassDynamicColor.lerp(self.hoverColor, other.hoverColor, t),
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSliderStyle &&
        other.type == type &&
        other.thumbColor == self.thumbColor &&
        other.activeTrackColor == self.activeTrackColor &&
        other.inactiveTrackColor == self.inactiveTrackColor &&
        other.tickColor == self.tickColor &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.thumbColor,
      self.activeTrackColor,
      self.inactiveTrackColor,
      self.tickColor,
      self.focusColor,
      self.hoverColor,
      self.builder,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'thumbColor',
        self.thumbColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'activeTrackColor',
        self.activeTrackColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'inactiveTrackColor',
        self.inactiveTrackColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'tickColor',
        self.tickColor,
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
      ObjectFlagProperty<GlassSliderBuilder>.has('builder', self.builder),
    );
  }
}
