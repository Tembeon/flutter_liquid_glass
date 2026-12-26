// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'text_view.dart';

base mixin _$GlassTextViewStyle on GlassStyle<GlassTextViewStyle> {
  GlassTextViewStyle get _self => this as GlassTextViewStyle;

  @override
  GlassTextViewStyle merge(GlassTextViewStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassTextViewStyle(
      textStyle: GlassStyle.mergeStates(
        self.textStyle,
        other.textStyle,
        merge: GlassStyle.mergeTextStyles,
      ),
      placeholderColor: GlassStyle.mergeStates(
        self.placeholderColor,
        other.placeholderColor,
      ),
      cursorColor: GlassStyle.mergeStates(self.cursorColor, other.cursorColor),
      padding: self.padding ?? other.padding,
      focusColor: self.focusColor ?? other.focusColor,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassTextViewStyle copyWith({
    WidgetStateProperty<TextStyle?>? textStyle,
    WidgetStateProperty<Color?>? placeholderColor,
    WidgetStateProperty<Color?>? cursorColor,
    EdgeInsetsGeometry? padding,
    Color? focusColor,
  }) {
    final self = _self;
    return GlassTextViewStyle(
      textStyle: textStyle ?? self.textStyle,
      placeholderColor: placeholderColor ?? self.placeholderColor,
      cursorColor: cursorColor ?? self.cursorColor,
      padding: padding ?? self.padding,
      focusColor: focusColor ?? self.focusColor,
    );
  }

  @override
  GlassTextViewStyle lerp(GlassTextViewStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassTextViewStyle(
      textStyle: WidgetStateProperty.lerp<TextStyle?>(
        self.textStyle,
        other.textStyle,
        t,
        GlassStyle.lerpTextStyle,
      ),
      placeholderColor: WidgetStateProperty.lerp<Color?>(
        self.placeholderColor,
        other.placeholderColor,
        t,
        GlassDynamicColor.lerp,
      ),
      cursorColor: WidgetStateProperty.lerp<Color?>(
        self.cursorColor,
        other.cursorColor,
        t,
        GlassDynamicColor.lerp,
      ),
      padding: GlassStyle.lerpNullable(EdgeInsetsGeometry.lerp)(
        self.padding,
        other.padding,
        t,
      ),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassTextViewStyle &&
        other.textStyle == self.textStyle &&
        other.placeholderColor == self.placeholderColor &&
        other.cursorColor == self.cursorColor &&
        other.padding == self.padding &&
        other.focusColor == self.focusColor;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.textStyle,
      self.placeholderColor,
      self.cursorColor,
      self.padding,
      self.focusColor,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<TextStyle?>>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'placeholderColor',
        self.placeholderColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'cursorColor',
        self.cursorColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<EdgeInsetsGeometry>(
        'padding',
        self.padding,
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
  }
}
