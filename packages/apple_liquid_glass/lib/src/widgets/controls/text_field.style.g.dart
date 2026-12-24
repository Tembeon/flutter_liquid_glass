// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'text_field.dart';

base mixin _$GlassTextFieldStyle on GlassStyle<GlassTextFieldStyle> {
  GlassTextFieldStyle get _self => this as GlassTextFieldStyle;

  @override
  GlassTextFieldStyle merge(GlassTextFieldStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassTextFieldStyle(
      backgroundColor: GlassStyle.mergeStates(
        self.backgroundColor,
        other.backgroundColor,
      ),
      borderColor: GlassStyle.mergeStates(self.borderColor, other.borderColor),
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
      labelTextStyle:
          other.labelTextStyle?.merge(self.labelTextStyle) ??
          self.labelTextStyle,
      helperTextStyle:
          other.helperTextStyle?.merge(self.helperTextStyle) ??
          self.helperTextStyle,
      errorColor: self.errorColor ?? other.errorColor,
      borderStyle: self.borderStyle ?? other.borderStyle,
      padding: self.padding ?? other.padding,
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassTextFieldStyle copyWith({
    WidgetStateProperty<Color?>? backgroundColor,
    WidgetStateProperty<Color?>? borderColor,
    WidgetStateProperty<Color?>? foregroundColor,
    WidgetStateProperty<Color?>? placeholderColor,
    WidgetStateProperty<Color?>? cursorColor,
    WidgetStateProperty<TextStyle?>? textStyle,
    TextStyle? labelTextStyle,
    TextStyle? helperTextStyle,
    Color? errorColor,
    GlassTextFieldBorderStyle? borderStyle,
    EdgeInsetsGeometry? padding,
    Color? focusColor,
    Color? hoverColor,
    GlassTextFieldBuilder? builder,
  }) {
    final self = _self;
    return GlassTextFieldStyle(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      borderColor: borderColor ?? self.borderColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      placeholderColor: placeholderColor ?? self.placeholderColor,
      cursorColor: cursorColor ?? self.cursorColor,
      textStyle: textStyle ?? self.textStyle,
      labelTextStyle: labelTextStyle ?? self.labelTextStyle,
      helperTextStyle: helperTextStyle ?? self.helperTextStyle,
      errorColor: errorColor ?? self.errorColor,
      borderStyle: borderStyle ?? self.borderStyle,
      padding: padding ?? self.padding,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassTextFieldStyle lerp(GlassTextFieldStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassTextFieldStyle(
      backgroundColor: WidgetStateProperty.lerp<Color?>(
        self.backgroundColor,
        other.backgroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      borderColor: WidgetStateProperty.lerp<Color?>(
        self.borderColor,
        other.borderColor,
        t,
        GlassDynamicColor.lerp,
      ),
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
      labelTextStyle: GlassStyle.lerpTextStyle(
        self.labelTextStyle,
        other.labelTextStyle,
        t,
      ),
      helperTextStyle: GlassStyle.lerpTextStyle(
        self.helperTextStyle,
        other.helperTextStyle,
        t,
      ),
      errorColor: GlassDynamicColor.lerp(self.errorColor, other.errorColor, t),
      borderStyle: t < 0.5 ? self.borderStyle : other.borderStyle,
      padding: GlassStyle.lerpNullable(EdgeInsetsGeometry.lerp)(
        self.padding,
        other.padding,
        t,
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
    return other is GlassTextFieldStyle &&
        other.backgroundColor == self.backgroundColor &&
        other.borderColor == self.borderColor &&
        other.foregroundColor == self.foregroundColor &&
        other.placeholderColor == self.placeholderColor &&
        other.cursorColor == self.cursorColor &&
        other.textStyle == self.textStyle &&
        other.labelTextStyle == self.labelTextStyle &&
        other.helperTextStyle == self.helperTextStyle &&
        other.errorColor == self.errorColor &&
        other.borderStyle == self.borderStyle &&
        other.padding == self.padding &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.borderColor,
      self.foregroundColor,
      self.placeholderColor,
      self.cursorColor,
      self.textStyle,
      self.labelTextStyle,
      self.helperTextStyle,
      self.errorColor,
      self.borderStyle,
      self.padding,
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
        'backgroundColor',
        self.backgroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'borderColor',
        self.borderColor,
        defaultValue: null,
      ),
    );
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
      DiagnosticsProperty<TextStyle>(
        'labelTextStyle',
        self.labelTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'helperTextStyle',
        self.helperTextStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'errorColor',
        self.errorColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<GlassTextFieldBorderStyle>(
        'borderStyle',
        self.borderStyle,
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
    properties.add(
      DiagnosticsProperty<Color>(
        'hoverColor',
        self.hoverColor,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassTextFieldBuilder>.has('builder', self.builder),
    );
  }
}
