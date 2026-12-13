// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sheet.dart';

mixin _$GlassSheetStyle on GlassStyle<GlassSheetStyle> {
  GlassSheetStyle get _self => this as GlassSheetStyle;

  @override
  GlassSheetStyle merge(GlassSheetStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassSheetStyle(
      backgroundColor: self.backgroundColor ?? other.backgroundColor,
      dragHandleColor: self.dragHandleColor ?? other.dragHandleColor,
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      cornerRadius: self.cornerRadius ?? other.cornerRadius,
      formSize: self.formSize ?? other.formSize,
      backgroundBuilder: self.backgroundBuilder ?? other.backgroundBuilder,
      grabberBuilder: self.grabberBuilder ?? other.grabberBuilder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassSheetStyle copyWith({
    Color? backgroundColor,
    Color? dragHandleColor,
    TextStyle? textStyle,
    double? cornerRadius,
    Size? formSize,
    GlassSheetBackgroundBuilder? backgroundBuilder,
    GlassSheetGrabberBuilder? grabberBuilder,
  }) {
    final self = _self;
    return GlassSheetStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      dragHandleColor: dragHandleColor ?? self.dragHandleColor,
      textStyle: textStyle ?? self.textStyle,
      cornerRadius: cornerRadius ?? self.cornerRadius,
      formSize: formSize ?? self.formSize,
      backgroundBuilder: backgroundBuilder ?? self.backgroundBuilder,
      grabberBuilder: grabberBuilder ?? self.grabberBuilder,
    );
  }

  @override
  GlassSheetStyle lerp(GlassSheetStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassSheetStyle(
      backgroundColor: GlassDynamicColor.lerp(
        self.backgroundColor,
        other.backgroundColor,
        t,
      ),
      dragHandleColor: GlassDynamicColor.lerp(
        self.dragHandleColor,
        other.dragHandleColor,
        t,
      ),
      textStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.textStyle,
        other.textStyle,
        t,
      ),
      cornerRadius: GlassStyle.lerpNullable(lerpDouble)(
        self.cornerRadius,
        other.cornerRadius,
        t,
      ),
      formSize: GlassStyle.lerpNullable(Size.lerp)(
        self.formSize,
        other.formSize,
        t,
      ),
      backgroundBuilder: t < 0.5
          ? self.backgroundBuilder
          : other.backgroundBuilder,
      grabberBuilder: t < 0.5 ? self.grabberBuilder : other.grabberBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSheetStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.dragHandleColor == self.dragHandleColor &&
        other.textStyle == self.textStyle &&
        other.cornerRadius == self.cornerRadius &&
        other.formSize == self.formSize &&
        other.backgroundBuilder == self.backgroundBuilder &&
        other.grabberBuilder == self.grabberBuilder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.dragHandleColor,
      self.textStyle,
      self.cornerRadius,
      self.formSize,
      self.backgroundBuilder,
      self.grabberBuilder,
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
        'dragHandleColor',
        self.dragHandleColor,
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
      DoubleProperty('cornerRadius', self.cornerRadius, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<Size>('formSize', self.formSize, defaultValue: null),
    );
    properties.add(
      ObjectFlagProperty<GlassSheetBackgroundBuilder>.has(
        'backgroundBuilder',
        self.backgroundBuilder,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassSheetGrabberBuilder>.has(
        'grabberBuilder',
        self.grabberBuilder,
      ),
    );
  }
}
