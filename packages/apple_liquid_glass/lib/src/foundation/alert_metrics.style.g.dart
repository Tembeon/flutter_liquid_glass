// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'alert_metrics.dart';

mixin _$GlassAlertMetrics on Diagnosticable {
  GlassAlertMetrics get _self => this as GlassAlertMetrics;

  /// A copy of this with the given fields replaced.
  GlassAlertMetrics copyWith({
    double? width,
    double? popoverWidth,
    double? cornerRadius,
    double? screenMargin,
    double? safeAreaInset,
    double? headerTop,
    double? textInset,
    double? titleGap,
    double? headerBottom,
    double? singleHeaderBottom,
    double? buttonInset,
    double? buttonHeight,
    double? buttonGap,
    double? buttonTextInset,
    double? fieldInset,
    double? fieldsTop,
    double? buttonsBelowFields,
  }) {
    final self = _self;
    return GlassAlertMetrics(
      width: width ?? self.width,
      popoverWidth: popoverWidth ?? self.popoverWidth,
      cornerRadius: cornerRadius ?? self.cornerRadius,
      screenMargin: screenMargin ?? self.screenMargin,
      safeAreaInset: safeAreaInset ?? self.safeAreaInset,
      headerTop: headerTop ?? self.headerTop,
      textInset: textInset ?? self.textInset,
      titleGap: titleGap ?? self.titleGap,
      headerBottom: headerBottom ?? self.headerBottom,
      singleHeaderBottom: singleHeaderBottom ?? self.singleHeaderBottom,
      buttonInset: buttonInset ?? self.buttonInset,
      buttonHeight: buttonHeight ?? self.buttonHeight,
      buttonGap: buttonGap ?? self.buttonGap,
      buttonTextInset: buttonTextInset ?? self.buttonTextInset,
      fieldInset: fieldInset ?? self.fieldInset,
      fieldsTop: fieldsTop ?? self.fieldsTop,
      buttonsBelowFields: buttonsBelowFields ?? self.buttonsBelowFields,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final self = _self;
    return other is GlassAlertMetrics &&
        other.width == self.width &&
        other.popoverWidth == self.popoverWidth &&
        other.cornerRadius == self.cornerRadius &&
        other.screenMargin == self.screenMargin &&
        other.safeAreaInset == self.safeAreaInset &&
        other.headerTop == self.headerTop &&
        other.textInset == self.textInset &&
        other.titleGap == self.titleGap &&
        other.headerBottom == self.headerBottom &&
        other.singleHeaderBottom == self.singleHeaderBottom &&
        other.buttonInset == self.buttonInset &&
        other.buttonHeight == self.buttonHeight &&
        other.buttonGap == self.buttonGap &&
        other.buttonTextInset == self.buttonTextInset &&
        other.fieldInset == self.fieldInset &&
        other.fieldsTop == self.fieldsTop &&
        other.buttonsBelowFields == self.buttonsBelowFields;
  }

  @override
  int get hashCode {
    final self = _self;
    return Object.hash(
      self.width,
      self.popoverWidth,
      self.cornerRadius,
      self.screenMargin,
      self.safeAreaInset,
      self.headerTop,
      self.textInset,
      self.titleGap,
      self.headerBottom,
      self.singleHeaderBottom,
      self.buttonInset,
      self.buttonHeight,
      self.buttonGap,
      self.buttonTextInset,
      self.fieldInset,
      self.fieldsTop,
      self.buttonsBelowFields,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final self = _self;
    properties.add(DoubleProperty('width', self.width, defaultValue: null));
    properties.add(
      DoubleProperty('popoverWidth', self.popoverWidth, defaultValue: null),
    );
    properties.add(
      DoubleProperty('cornerRadius', self.cornerRadius, defaultValue: null),
    );
    properties.add(
      DoubleProperty('screenMargin', self.screenMargin, defaultValue: null),
    );
    properties.add(
      DoubleProperty('safeAreaInset', self.safeAreaInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('headerTop', self.headerTop, defaultValue: null),
    );
    properties.add(
      DoubleProperty('textInset', self.textInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('titleGap', self.titleGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty('headerBottom', self.headerBottom, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'singleHeaderBottom',
        self.singleHeaderBottom,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('buttonInset', self.buttonInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('buttonHeight', self.buttonHeight, defaultValue: null),
    );
    properties.add(
      DoubleProperty('buttonGap', self.buttonGap, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'buttonTextInset',
        self.buttonTextInset,
        defaultValue: null,
      ),
    );
    properties.add(
      DoubleProperty('fieldInset', self.fieldInset, defaultValue: null),
    );
    properties.add(
      DoubleProperty('fieldsTop', self.fieldsTop, defaultValue: null),
    );
    properties.add(
      DoubleProperty(
        'buttonsBelowFields',
        self.buttonsBelowFields,
        defaultValue: null,
      ),
    );
  }
}

GlassAlertMetrics? _$lerpGlassAlertMetrics(
  GlassAlertMetrics? a,
  GlassAlertMetrics? b,
  double t,
) {
  if (a == b) return a;
  if (a == null || b == null) return t < 0.5 ? a : b;
  return GlassAlertMetrics(
    width: lerpDouble(a.width, b.width, t)!,
    popoverWidth: lerpDouble(a.popoverWidth, b.popoverWidth, t)!,
    cornerRadius: lerpDouble(a.cornerRadius, b.cornerRadius, t)!,
    screenMargin: lerpDouble(a.screenMargin, b.screenMargin, t)!,
    safeAreaInset: lerpDouble(a.safeAreaInset, b.safeAreaInset, t)!,
    headerTop: lerpDouble(a.headerTop, b.headerTop, t)!,
    textInset: lerpDouble(a.textInset, b.textInset, t)!,
    titleGap: lerpDouble(a.titleGap, b.titleGap, t)!,
    headerBottom: lerpDouble(a.headerBottom, b.headerBottom, t)!,
    singleHeaderBottom: lerpDouble(
      a.singleHeaderBottom,
      b.singleHeaderBottom,
      t,
    )!,
    buttonInset: lerpDouble(a.buttonInset, b.buttonInset, t)!,
    buttonHeight: lerpDouble(a.buttonHeight, b.buttonHeight, t)!,
    buttonGap: lerpDouble(a.buttonGap, b.buttonGap, t)!,
    buttonTextInset: lerpDouble(a.buttonTextInset, b.buttonTextInset, t)!,
    fieldInset: lerpDouble(a.fieldInset, b.fieldInset, t)!,
    fieldsTop: lerpDouble(a.fieldsTop, b.fieldsTop, t)!,
    buttonsBelowFields: lerpDouble(
      a.buttonsBelowFields,
      b.buttonsBelowFields,
      t,
    )!,
  );
}
