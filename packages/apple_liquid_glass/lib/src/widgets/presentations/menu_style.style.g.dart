// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'menu_style.dart';

mixin _$GlassMenuStyle on GlassStyle<GlassMenuStyle> {
  GlassMenuStyle get _self => this as GlassMenuStyle;

  @override
  GlassMenuStyle merge(GlassMenuStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassMenuStyle(
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      destructiveColor: self.destructiveColor ?? other.destructiveColor,
      highlightColor: self.highlightColor ?? other.highlightColor,
      secondaryColor: self.secondaryColor ?? other.secondaryColor,
      disabledColor: self.disabledColor ?? other.disabledColor,
      separatorColor: self.separatorColor ?? other.separatorColor,
      paletteSelectionColor:
          self.paletteSelectionColor ?? other.paletteSelectionColor,
      metrics: self.metrics ?? other.metrics,
      rowBuilder: self.rowBuilder ?? other.rowBuilder,
      headerBuilder: self.headerBuilder ?? other.headerBuilder,
      highlightBuilder: self.highlightBuilder ?? other.highlightBuilder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassMenuStyle copyWith({
    TextStyle? textStyle,
    Color? destructiveColor,
    Color? highlightColor,
    Color? secondaryColor,
    Color? disabledColor,
    Color? separatorColor,
    Color? paletteSelectionColor,
    MenuMetrics? metrics,
    GlassMenuRowBuilder? rowBuilder,
    GlassMenuHeaderBuilder? headerBuilder,
    GlassMenuHighlightBuilder? highlightBuilder,
  }) {
    final self = _self;
    return GlassMenuStyle(
      textStyle: textStyle ?? self.textStyle,
      destructiveColor: destructiveColor ?? self.destructiveColor,
      highlightColor: highlightColor ?? self.highlightColor,
      secondaryColor: secondaryColor ?? self.secondaryColor,
      disabledColor: disabledColor ?? self.disabledColor,
      separatorColor: separatorColor ?? self.separatorColor,
      paletteSelectionColor:
          paletteSelectionColor ?? self.paletteSelectionColor,
      metrics: metrics ?? self.metrics,
      rowBuilder: rowBuilder ?? self.rowBuilder,
      headerBuilder: headerBuilder ?? self.headerBuilder,
      highlightBuilder: highlightBuilder ?? self.highlightBuilder,
    );
  }

  @override
  GlassMenuStyle lerp(GlassMenuStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassMenuStyle(
      textStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        self.textStyle,
        other.textStyle,
        t,
      ),
      destructiveColor: GlassDynamicColor.lerp(
        self.destructiveColor,
        other.destructiveColor,
        t,
      ),
      highlightColor: GlassDynamicColor.lerp(
        self.highlightColor,
        other.highlightColor,
        t,
      ),
      secondaryColor: GlassDynamicColor.lerp(
        self.secondaryColor,
        other.secondaryColor,
        t,
      ),
      disabledColor: GlassDynamicColor.lerp(
        self.disabledColor,
        other.disabledColor,
        t,
      ),
      separatorColor: GlassDynamicColor.lerp(
        self.separatorColor,
        other.separatorColor,
        t,
      ),
      paletteSelectionColor: GlassDynamicColor.lerp(
        self.paletteSelectionColor,
        other.paletteSelectionColor,
        t,
      ),
      metrics: t < 0.5 ? self.metrics : other.metrics,
      rowBuilder: t < 0.5 ? self.rowBuilder : other.rowBuilder,
      headerBuilder: t < 0.5 ? self.headerBuilder : other.headerBuilder,
      highlightBuilder: t < 0.5
          ? self.highlightBuilder
          : other.highlightBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassMenuStyle &&
        other.textStyle == self.textStyle &&
        other.destructiveColor == self.destructiveColor &&
        other.highlightColor == self.highlightColor &&
        other.secondaryColor == self.secondaryColor &&
        other.disabledColor == self.disabledColor &&
        other.separatorColor == self.separatorColor &&
        other.paletteSelectionColor == self.paletteSelectionColor &&
        other.metrics == self.metrics &&
        other.rowBuilder == self.rowBuilder &&
        other.headerBuilder == self.headerBuilder &&
        other.highlightBuilder == self.highlightBuilder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.textStyle,
      self.destructiveColor,
      self.highlightColor,
      self.secondaryColor,
      self.disabledColor,
      self.separatorColor,
      self.paletteSelectionColor,
      self.metrics,
      self.rowBuilder,
      self.headerBuilder,
      self.highlightBuilder,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<TextStyle>(
        'textStyle',
        self.textStyle,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'destructiveColor',
        self.destructiveColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'highlightColor',
        self.highlightColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'secondaryColor',
        self.secondaryColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'disabledColor',
        self.disabledColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'separatorColor',
        self.separatorColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Color>(
        'paletteSelectionColor',
        self.paletteSelectionColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<MenuMetrics>(
        'metrics',
        self.metrics,
        defaultValue: null,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassMenuRowBuilder>.has(
        'rowBuilder',
        self.rowBuilder,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassMenuHeaderBuilder>.has(
        'headerBuilder',
        self.headerBuilder,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassMenuHighlightBuilder>.has(
        'highlightBuilder',
        self.highlightBuilder,
      ),
    );
  }
}
