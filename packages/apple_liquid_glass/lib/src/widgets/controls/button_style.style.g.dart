// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'button_style.dart';

mixin _$GlassButtonStyle on GlassStyle<GlassButtonStyle> {
  GlassButtonStyle get _self => this as GlassButtonStyle;
  GlassButtonStyle _$copy({
    required WidgetStateProperty<Color?>? backgroundColor,
    required WidgetStateProperty<Color?>? foregroundColor,
    required WidgetStateProperty<Color?>? iconColor,
    required WidgetStateProperty<TextStyle?>? textStyle,
    required WidgetStateProperty<EdgeInsetsGeometry?>? padding,
    required WidgetStateProperty<Size?>? minimumSize,
    required WidgetStateProperty<double?>? iconSize,
    required LiquidShape? shape,
    required Color? focusColor,
    required Color? hoverColor,
    required GlassButtonBuilder? builder,
  }) => GlassButtonStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    iconColor: iconColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    iconSize: iconSize,
    shape: shape,
    focusColor: focusColor,
    hoverColor: hoverColor,
    builder: builder,
  );

  @override
  GlassButtonStyle merge(GlassButtonStyle? other) {
    final self = _self;
    if (other == null) return self;
    return _$copy(
      backgroundColor: GlassStyle.mergeStates(
        self.backgroundColor,
        other.backgroundColor,
      ),
      foregroundColor: GlassStyle.mergeStates(
        self.foregroundColor,
        other.foregroundColor,
      ),
      iconColor: GlassStyle.mergeStates(self.iconColor, other.iconColor),
      textStyle: GlassStyle.mergeStates(self.textStyle, other.textStyle),
      padding: GlassStyle.mergeStates(self.padding, other.padding),
      minimumSize: GlassStyle.mergeStates(self.minimumSize, other.minimumSize),
      iconSize: GlassStyle.mergeStates(self.iconSize, other.iconSize),
      shape: self.shape ?? other.shape,
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      builder: self.builder ?? other.builder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassButtonStyle copyWith({
    WidgetStateProperty<Color?>? backgroundColor,
    WidgetStateProperty<Color?>? foregroundColor,
    WidgetStateProperty<Color?>? iconColor,
    WidgetStateProperty<TextStyle?>? textStyle,
    WidgetStateProperty<EdgeInsetsGeometry?>? padding,
    WidgetStateProperty<Size?>? minimumSize,
    WidgetStateProperty<double?>? iconSize,
    LiquidShape? shape,
    Color? focusColor,
    Color? hoverColor,
    GlassButtonBuilder? builder,
  }) {
    final self = _self;
    return _$copy(
      backgroundColor: backgroundColor ?? self.backgroundColor,
      foregroundColor: foregroundColor ?? self.foregroundColor,
      iconColor: iconColor ?? self.iconColor,
      textStyle: textStyle ?? self.textStyle,
      padding: padding ?? self.padding,
      minimumSize: minimumSize ?? self.minimumSize,
      iconSize: iconSize ?? self.iconSize,
      shape: shape ?? self.shape,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      builder: builder ?? self.builder,
    );
  }

  @override
  GlassButtonStyle lerp(GlassButtonStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return _$copy(
      backgroundColor: WidgetStateProperty.lerp<Color?>(
        self.backgroundColor,
        other.backgroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      foregroundColor: WidgetStateProperty.lerp<Color?>(
        self.foregroundColor,
        other.foregroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      iconColor: WidgetStateProperty.lerp<Color?>(
        self.iconColor,
        other.iconColor,
        t,
        GlassDynamicColor.lerp,
      ),
      textStyle: WidgetStateProperty.lerp<TextStyle?>(
        self.textStyle,
        other.textStyle,
        t,
        GlassStyle.lerpNullable(TextStyle.lerp),
      ),
      padding: WidgetStateProperty.lerp<EdgeInsetsGeometry?>(
        self.padding,
        other.padding,
        t,
        GlassStyle.lerpNullable(EdgeInsetsGeometry.lerp),
      ),
      minimumSize: WidgetStateProperty.lerp<Size?>(
        self.minimumSize,
        other.minimumSize,
        t,
        GlassStyle.lerpNullable(Size.lerp),
      ),
      iconSize: WidgetStateProperty.lerp<double?>(
        self.iconSize,
        other.iconSize,
        t,
        GlassStyle.lerpNullable(lerpDouble),
      ),
      shape: GlassStyle.lerpShape(self.shape, other.shape, t),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
      hoverColor: GlassDynamicColor.lerp(self.hoverColor, other.hoverColor, t),
      builder: t < 0.5 ? self.builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassButtonStyle &&
        other.type == type &&
        other.backgroundColor == self.backgroundColor &&
        other.foregroundColor == self.foregroundColor &&
        other.iconColor == self.iconColor &&
        other.textStyle == self.textStyle &&
        other.padding == self.padding &&
        other.minimumSize == self.minimumSize &&
        other.iconSize == self.iconSize &&
        other.shape == self.shape &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.builder == self.builder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.backgroundColor,
      self.foregroundColor,
      self.iconColor,
      self.textStyle,
      self.padding,
      self.minimumSize,
      self.iconSize,
      self.shape,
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
        'foregroundColor',
        self.foregroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'iconColor',
        self.iconColor,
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
      DiagnosticsProperty<WidgetStateProperty<EdgeInsetsGeometry?>>(
        'padding',
        self.padding,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Size?>>(
        'minimumSize',
        self.minimumSize,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<double?>>(
        'iconSize',
        self.iconSize,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<LiquidShape>('shape', self.shape, defaultValue: null),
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
      ObjectFlagProperty<GlassButtonBuilder>.has('builder', self.builder),
    );
  }
}

mixin _$GlassProminentButtonStyle on GlassButtonStyle {
  @override
  GlassButtonStyle _$copy({
    required WidgetStateProperty<Color?>? backgroundColor,
    required WidgetStateProperty<Color?>? foregroundColor,
    required WidgetStateProperty<Color?>? iconColor,
    required WidgetStateProperty<TextStyle?>? textStyle,
    required WidgetStateProperty<EdgeInsetsGeometry?>? padding,
    required WidgetStateProperty<Size?>? minimumSize,
    required WidgetStateProperty<double?>? iconSize,
    required LiquidShape? shape,
    required Color? focusColor,
    required Color? hoverColor,
    required GlassButtonBuilder? builder,
  }) => GlassProminentButtonStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    iconColor: iconColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    iconSize: iconSize,
    shape: shape,
    focusColor: focusColor,
    hoverColor: hoverColor,
    builder: builder,
  );
}

mixin _$GlassPlainButtonStyle on GlassButtonStyle {
  @override
  GlassButtonStyle _$copy({
    required WidgetStateProperty<Color?>? backgroundColor,
    required WidgetStateProperty<Color?>? foregroundColor,
    required WidgetStateProperty<Color?>? iconColor,
    required WidgetStateProperty<TextStyle?>? textStyle,
    required WidgetStateProperty<EdgeInsetsGeometry?>? padding,
    required WidgetStateProperty<Size?>? minimumSize,
    required WidgetStateProperty<double?>? iconSize,
    required LiquidShape? shape,
    required Color? focusColor,
    required Color? hoverColor,
    required GlassButtonBuilder? builder,
  }) => GlassPlainButtonStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    iconColor: iconColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    iconSize: iconSize,
    shape: shape,
    focusColor: focusColor,
    hoverColor: hoverColor,
    builder: builder,
  );
}
