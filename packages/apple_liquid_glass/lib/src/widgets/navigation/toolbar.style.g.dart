// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'toolbar.dart';

mixin _$GlassToolbarStyle on GlassStyle<GlassToolbarStyle> {
  GlassToolbarStyle get _self => this as GlassToolbarStyle;

  @override
  GlassToolbarStyle merge(GlassToolbarStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassToolbarStyle(
      itemStyle: self.itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
      metrics: self.metrics ?? other.metrics,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassToolbarStyle copyWith({
    GlassBarItemStyle? itemStyle,
    GlassBarMetrics? metrics,
  }) {
    final self = _self;
    return GlassToolbarStyle(
      itemStyle: itemStyle ?? self.itemStyle,
      metrics: metrics ?? self.metrics,
    );
  }

  @override
  GlassToolbarStyle lerp(GlassToolbarStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassToolbarStyle(
      itemStyle: GlassBarItemStyle.lerp(self.itemStyle, other.itemStyle, t),
      metrics: GlassStyle.lerpNullable(GlassBarMetrics.lerp)(
        self.metrics,
        other.metrics,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassToolbarStyle &&
        other.type == type &&
        other.itemStyle == self.itemStyle &&
        other.metrics == self.metrics;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(self.itemStyle, self.metrics);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<GlassBarItemStyle>(
        'itemStyle',
        self.itemStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassBarMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
  }
}
