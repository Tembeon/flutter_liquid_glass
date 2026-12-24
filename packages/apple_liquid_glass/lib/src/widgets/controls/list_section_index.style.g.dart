// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'list_section_index.dart';

base mixin _$GlassSectionIndexStyle on GlassStyle<GlassSectionIndexStyle> {
  GlassSectionIndexStyle get _self => this as GlassSectionIndexStyle;

  @override
  GlassSectionIndexStyle merge(GlassSectionIndexStyle? other) {
    final self = _self;
    if (other == null) return self;
    return GlassSectionIndexStyle(
      foregroundColor: self.foregroundColor ?? other.foregroundColor,
      backgroundColor: GlassStyle.mergeStates(
        self.backgroundColor,
        other.backgroundColor,
      ),
      textStyle: other.textStyle?.merge(self.textStyle) ?? self.textStyle,
      focusColor: self.focusColor ?? other.focusColor,
      hoverColor: self.hoverColor ?? other.hoverColor,
      titleBuilder: self.titleBuilder ?? other.titleBuilder,
      backgroundBuilder: self.backgroundBuilder ?? other.backgroundBuilder,
    );
  }

  /// A copy of this style with the given fields replaced.
  GlassSectionIndexStyle copyWith({
    Color? foregroundColor,
    WidgetStateProperty<Color?>? backgroundColor,
    TextStyle? textStyle,
    Color? focusColor,
    Color? hoverColor,
    GlassSectionIndexTitleBuilder? titleBuilder,
    GlassSectionIndexBuilder? backgroundBuilder,
  }) {
    final self = _self;
    return GlassSectionIndexStyle(
      foregroundColor: foregroundColor ?? self.foregroundColor,
      backgroundColor: backgroundColor ?? self.backgroundColor,
      textStyle: textStyle ?? self.textStyle,
      focusColor: focusColor ?? self.focusColor,
      hoverColor: hoverColor ?? self.hoverColor,
      titleBuilder: titleBuilder ?? self.titleBuilder,
      backgroundBuilder: backgroundBuilder ?? self.backgroundBuilder,
    );
  }

  @override
  GlassSectionIndexStyle lerp(GlassSectionIndexStyle? other, double t) {
    final self = _self;
    if (other == null || self == other) return self;
    return GlassSectionIndexStyle(
      foregroundColor: GlassDynamicColor.lerp(
        self.foregroundColor,
        other.foregroundColor,
        t,
      ),
      backgroundColor: WidgetStateProperty.lerp<Color?>(
        self.backgroundColor,
        other.backgroundColor,
        t,
        GlassDynamicColor.lerp,
      ),
      textStyle: GlassStyle.lerpTextStyle(self.textStyle, other.textStyle, t),
      focusColor: GlassDynamicColor.lerp(self.focusColor, other.focusColor, t),
      hoverColor: GlassDynamicColor.lerp(self.hoverColor, other.hoverColor, t),
      titleBuilder: t < 0.5 ? self.titleBuilder : other.titleBuilder,
      backgroundBuilder: t < 0.5
          ? self.backgroundBuilder
          : other.backgroundBuilder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassSectionIndexStyle &&
        other.foregroundColor == self.foregroundColor &&
        other.backgroundColor == self.backgroundColor &&
        other.textStyle == self.textStyle &&
        other.focusColor == self.focusColor &&
        other.hoverColor == self.hoverColor &&
        other.titleBuilder == self.titleBuilder &&
        other.backgroundBuilder == self.backgroundBuilder;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.foregroundColor,
      self.backgroundColor,
      self.textStyle,
      self.focusColor,
      self.hoverColor,
      self.titleBuilder,
      self.backgroundBuilder,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DiagnosticsProperty<Color>(
        'foregroundColor',
        self.foregroundColor,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<WidgetStateProperty<Color?>>(
        'backgroundColor',
        self.backgroundColor,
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
      ObjectFlagProperty<GlassSectionIndexTitleBuilder>.has(
        'titleBuilder',
        self.titleBuilder,
      ),
    );
    properties.add(
      ObjectFlagProperty<GlassSectionIndexBuilder>.has(
        'backgroundBuilder',
        self.backgroundBuilder,
      ),
    );
  }
}
