// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'page_style.dart';

base mixin _$GlassPageStyle on GlassStyle<GlassPageStyle> {
  GlassPageStyle get _self => this as GlassPageStyle;

  @override
  GlassPageStyle merge(GlassPageStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassPageStyle(
      motion: self.motion?.merge(other.motion) ?? other.motion,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassPageStyle copyWith({GlassPresentationMotionStyle? motion}) {
    final self = _self;
    return GlassPageStyle(motion: motion ?? self.motion);
  }

  @override
  GlassPageStyle lerp(GlassPageStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassPageStyle(
      motion: GlassPresentationMotionStyle.lerp(self.motion, other.motion, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassPageStyle && other.motion == self.motion;
  }

  @override
  int get hashCode {
    final self = _self;
    return self.motion.hashCode;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<GlassPresentationMotionStyle>(
        'motion',
        self.motion,
        defaultValue: null,
      ),
    );
  }
}
