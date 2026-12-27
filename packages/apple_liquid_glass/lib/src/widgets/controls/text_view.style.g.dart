// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'text_view.dart';

base mixin _$GlassTextViewStyle on GlassStyle<GlassTextViewStyle> {
  GlassTextViewStyle get _self => this as GlassTextViewStyle;

  @override
  GlassTextViewStyle merge(GlassTextViewStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassTextViewStyle(
      foregroundColor: GlassStyle.mergeStates(
        self.foregroundColor,
        other.foregroundColor,
      ),
      placeholderColor: GlassStyle.mergeStates(
        self.placeholderColor,
        other.placeholderColor,
      ),
      cursorColor: GlassStyle.mergeStates(self.cursorColor, other.cursorColor),
      textStyle: GlassStyle.mergeStates(
        self.textStyle,
        other.textStyle,
        merge: GlassStyle.mergeTextStyles,
      ),
      padding: self.padding ?? other.padding,
      focusColor: self.focusColor ?? other.focusColor,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassTextViewStyle copyWith({
    WidgetStateProperty<Color?>? foregroundColor,
    WidgetStateProperty<Color?>? placeholderColor,
    WidgetStateProperty<Color?>? cursorColor,
    WidgetStateProperty<TextStyle?>? textStyle,
    EdgeInsetsGeometry? padding,
    Color? focusColor,
  }) {
    final self = _self;
    return GlassTextViewStyle(
      foregroundColor: foregroundColor ?? self.foregroundColor,
      placeholderColor: placeholderColor ?? self.placeholderColor,
      cursorColor: cursorColor ?? self.cursorColor,
      textStyle: textStyle ?? self.textStyle,
      padding: padding ?? self.padding,
      focusColor: focusColor ?? self.focusColor,
    );
  }

  @override
  GlassTextViewStyle lerp(GlassTextViewStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassTextViewStyle(
      foregroundColor: WidgetStateProperty.lerp<Color?>(
        self.foregroundColor,
        other.foregroundColor,
        t,
        GlassDynamicColor.lerp,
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
      textStyle: WidgetStateProperty.lerp<TextStyle?>(
        self.textStyle,
        other.textStyle,
        t,
        GlassStyle.lerpTextStyle,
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
        other.foregroundColor == self.foregroundColor &&
        other.placeholderColor == self.placeholderColor &&
        other.cursorColor == self.cursorColor &&
        other.textStyle == self.textStyle &&
        other.padding == self.padding &&
        other.focusColor == self.focusColor;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.foregroundColor,
      self.placeholderColor,
      self.cursorColor,
      self.textStyle,
      self.padding,
      self.focusColor,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'foregroundColor',
        self.foregroundColor,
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
      DiagnosticsProperty<WidgetStateProperty<TextStyle?>>(
        'textStyle',
        self.textStyle,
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
