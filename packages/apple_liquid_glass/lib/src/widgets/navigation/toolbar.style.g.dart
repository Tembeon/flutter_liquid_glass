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
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassToolbarStyle copyWith({GlassBarItemStyle? itemStyle}) {
    final self = _self;
    return GlassToolbarStyle(itemStyle: itemStyle ?? self.itemStyle);
  }

  @override
  GlassToolbarStyle lerp(GlassToolbarStyle other, double t) {
    final self = _self;
    if (identical(self, other)) return self;
    return GlassToolbarStyle(
      itemStyle: GlassBarItemStyle.lerp(self.itemStyle, other.itemStyle, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassToolbarStyle &&
        other.type == type &&
        other.itemStyle == self.itemStyle;
  }

  @override
  int get hashCode {
    final self = _self;
    return self.itemStyle.hashCode;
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
  }
}
