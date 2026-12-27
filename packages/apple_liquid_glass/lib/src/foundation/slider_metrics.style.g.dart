// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'slider_metrics.dart';

mixin _$GlassSliderMetrics on Diagnosticable {
  GlassSliderMetrics get _self => this as GlassSliderMetrics;

  /// A copy of this with the given fields replaced.
  GlassSliderMetrics copyWith({
    double? height,
    double? trackHeight,
    double? thumblessTrackHeight,
    double? pressedThumblessTrackHeight,
    Size? thumbSize,
    Size? liftedThumbSize,
    double? tickSize,
    double? tickOffset,
  }) {
    final self = _self;
    return GlassSliderMetrics(
      height: height ?? self.height,
      trackHeight: trackHeight ?? self.trackHeight,
      thumblessTrackHeight: thumblessTrackHeight ?? self.thumblessTrackHeight,
      pressedThumblessTrackHeight:
          pressedThumblessTrackHeight ?? self.pressedThumblessTrackHeight,
      thumbSize: thumbSize ?? self.thumbSize,
      liftedThumbSize: liftedThumbSize ?? self.liftedThumbSize,
      tickSize: tickSize ?? self.tickSize,
      tickOffset: tickOffset ?? self.tickOffset,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSliderMetrics &&
        other.height == self.height &&
        other.trackHeight == self.trackHeight &&
        other.thumblessTrackHeight == self.thumblessTrackHeight &&
        other.pressedThumblessTrackHeight == self.pressedThumblessTrackHeight &&
        other.thumbSize == self.thumbSize &&
        other.liftedThumbSize == self.liftedThumbSize &&
        other.tickSize == self.tickSize &&
        other.tickOffset == self.tickOffset;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.height,
      self.trackHeight,
      self.thumblessTrackHeight,
      self.pressedThumblessTrackHeight,
      self.thumbSize,
      self.liftedThumbSize,
      self.tickSize,
      self.tickOffset,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(DoubleProperty('height', self.height, defaultValue: null));
    properties.add(
      DoubleProperty('trackHeight', self.trackHeight, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'thumblessTrackHeight',
        self.thumblessTrackHeight,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty(
        'pressedThumblessTrackHeight',
        self.pressedThumblessTrackHeight,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Size>(
        'thumbSize',
        self.thumbSize,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Size>(
        'liftedThumbSize',
        self.liftedThumbSize,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('tickSize', self.tickSize, defaultValue: null),
    );
    properties.add(
      DoubleProperty('tickOffset', self.tickOffset, defaultValue: null),
    );
  }
}

GlassSliderMetrics? _$lerpGlassSliderMetrics(
  GlassSliderMetrics? a,
  GlassSliderMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassSliderMetrics(
    height: lerpDouble(a.height, b.height, t)!,
    trackHeight: lerpDouble(a.trackHeight, b.trackHeight, t)!,
    thumblessTrackHeight: lerpDouble(
      a.thumblessTrackHeight,
      b.thumblessTrackHeight,
      t,
    )!,
    pressedThumblessTrackHeight: lerpDouble(
      a.pressedThumblessTrackHeight,
      b.pressedThumblessTrackHeight,
      t,
    )!,
    thumbSize: Size.lerp(a.thumbSize, b.thumbSize, t)!,
    liftedThumbSize: Size.lerp(a.liftedThumbSize, b.liftedThumbSize, t)!,
    tickSize: lerpDouble(a.tickSize, b.tickSize, t)!,
    tickOffset: lerpDouble(a.tickOffset, b.tickOffset, t)!,
  );
}
