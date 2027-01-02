// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bar_metrics.dart';

mixin _$GlassBarMetrics on Diagnosticable {
  GlassBarMetrics get _self => this as GlassBarMetrics;

  /// A copy of this with the given fields replaced.
  GlassBarMetrics copyWith({
    double? capsuleHeight,
    double? buttonHeight,
    double? capsulePadding,
    double? buttonGap,
    double? labelPadding,
    double? iconPadding,
    double? iconSize,
    double? capsuleCornerRadius,
    double? groupGap,
    double? backChevronInset,
    double? backChevronWidth,
    double? backChevronGap,
    double? backTrailingPadding,
    bool? loneIconHugsGlyph,
    double? selectedIndicatorOutset,
    double? selectedIndicatorHeight,
    Offset? badgeOffset,
    double? titleItemMinWidth,
  }) {
    final self = _self;
    return GlassBarMetrics(
      capsuleHeight: capsuleHeight ?? self.capsuleHeight,
      buttonHeight: buttonHeight ?? self.buttonHeight,
      capsulePadding: capsulePadding ?? self.capsulePadding,
      buttonGap: buttonGap ?? self.buttonGap,
      labelPadding: labelPadding ?? self.labelPadding,
      iconPadding: iconPadding ?? self.iconPadding,
      iconSize: iconSize ?? self.iconSize,
      capsuleCornerRadius: capsuleCornerRadius ?? self.capsuleCornerRadius,
      groupGap: groupGap ?? self.groupGap,
      backChevronInset: backChevronInset ?? self.backChevronInset,
      backChevronWidth: backChevronWidth ?? self.backChevronWidth,
      backChevronGap: backChevronGap ?? self.backChevronGap,
      backTrailingPadding: backTrailingPadding ?? self.backTrailingPadding,
      loneIconHugsGlyph: loneIconHugsGlyph ?? self.loneIconHugsGlyph,
      selectedIndicatorOutset:
          selectedIndicatorOutset ?? self.selectedIndicatorOutset,
      selectedIndicatorHeight:
          selectedIndicatorHeight ?? self.selectedIndicatorHeight,
      badgeOffset: badgeOffset ?? self.badgeOffset,
      titleItemMinWidth: titleItemMinWidth ?? self.titleItemMinWidth,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassBarMetrics &&
        other.capsuleHeight == self.capsuleHeight &&
        other.buttonHeight == self.buttonHeight &&
        other.capsulePadding == self.capsulePadding &&
        other.buttonGap == self.buttonGap &&
        other.labelPadding == self.labelPadding &&
        other.iconPadding == self.iconPadding &&
        other.iconSize == self.iconSize &&
        other.capsuleCornerRadius == self.capsuleCornerRadius &&
        other.groupGap == self.groupGap &&
        other.backChevronInset == self.backChevronInset &&
        other.backChevronWidth == self.backChevronWidth &&
        other.backChevronGap == self.backChevronGap &&
        other.backTrailingPadding == self.backTrailingPadding &&
        other.loneIconHugsGlyph == self.loneIconHugsGlyph &&
        other.selectedIndicatorOutset == self.selectedIndicatorOutset &&
        other.selectedIndicatorHeight == self.selectedIndicatorHeight &&
        other.badgeOffset == self.badgeOffset &&
        other.titleItemMinWidth == self.titleItemMinWidth;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.capsuleHeight,
      self.buttonHeight,
      self.capsulePadding,
      self.buttonGap,
      self.labelPadding,
      self.iconPadding,
      self.iconSize,
      self.capsuleCornerRadius,
      self.groupGap,
      self.backChevronInset,
      self.backChevronWidth,
      self.backChevronGap,
      self.backTrailingPadding,
      self.loneIconHugsGlyph,
      self.selectedIndicatorOutset,
      self.selectedIndicatorHeight,
      self.badgeOffset,
      self.titleItemMinWidth,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(
      DoubleProperty('capsuleHeight', self.capsuleHeight, defaultValue: null),
    );
    properties.add(
      DoubleProperty('buttonHeight', self.buttonHeight, defaultValue: null),
    );
    properties.add(
      DoubleProperty('capsulePadding', self.capsulePadding, defaultValue: null),
    );
    properties.add(
      DoubleProperty('buttonGap', self.buttonGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty('labelPadding', self.labelPadding, defaultValue: null),
    );
    properties.add(
      DoubleProperty('iconPadding', self.iconPadding, defaultValue: null),
    );
    properties.add(
      DoubleProperty('iconSize', self.iconSize, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'capsuleCornerRadius',
        self.capsuleCornerRadius,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('groupGap', self.groupGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'backChevronInset',
        self.backChevronInset,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty(
        'backChevronWidth',
        self.backChevronWidth,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('backChevronGap', self.backChevronGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'backTrailingPadding',
        self.backTrailingPadding,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<bool>(
        'loneIconHugsGlyph',
        self.loneIconHugsGlyph,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty(
        'selectedIndicatorOutset',
        self.selectedIndicatorOutset,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty(
        'selectedIndicatorHeight',
        self.selectedIndicatorHeight,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<Offset>(
        'badgeOffset',
        self.badgeOffset,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty(
        'titleItemMinWidth',
        self.titleItemMinWidth,
        defaultValue: null,
      ),
    );
  }
}

GlassBarMetrics? _$lerpGlassBarMetrics(
  GlassBarMetrics? a,
  GlassBarMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassBarMetrics(
    capsuleHeight: lerpDouble(a.capsuleHeight, b.capsuleHeight, t)!,
    buttonHeight: lerpDouble(a.buttonHeight, b.buttonHeight, t)!,
    capsulePadding: lerpDouble(a.capsulePadding, b.capsulePadding, t)!,
    buttonGap: lerpDouble(a.buttonGap, b.buttonGap, t)!,
    labelPadding: lerpDouble(a.labelPadding, b.labelPadding, t)!,
    iconPadding: lerpDouble(a.iconPadding, b.iconPadding, t)!,
    iconSize: lerpDouble(a.iconSize, b.iconSize, t)!,
    capsuleCornerRadius: GlassStyle.lerpNullable(lerpDouble)(
      a.capsuleCornerRadius,
      b.capsuleCornerRadius,
      t,
    ),
    groupGap: lerpDouble(a.groupGap, b.groupGap, t)!,
    backChevronInset: lerpDouble(a.backChevronInset, b.backChevronInset, t)!,
    backChevronWidth: lerpDouble(a.backChevronWidth, b.backChevronWidth, t)!,
    backChevronGap: lerpDouble(a.backChevronGap, b.backChevronGap, t)!,
    backTrailingPadding: lerpDouble(
      a.backTrailingPadding,
      b.backTrailingPadding,
      t,
    )!,
    loneIconHugsGlyph: t < 0.5 ? a.loneIconHugsGlyph : b.loneIconHugsGlyph,
    selectedIndicatorOutset: lerpDouble(
      a.selectedIndicatorOutset,
      b.selectedIndicatorOutset,
      t,
    )!,
    selectedIndicatorHeight: lerpDouble(
      a.selectedIndicatorHeight,
      b.selectedIndicatorHeight,
      t,
    )!,
    badgeOffset: Offset.lerp(a.badgeOffset, b.badgeOffset, t)!,
    titleItemMinWidth: lerpDouble(a.titleItemMinWidth, b.titleItemMinWidth, t)!,
  );
}
