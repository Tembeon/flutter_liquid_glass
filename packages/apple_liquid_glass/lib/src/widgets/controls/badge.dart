import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/badge.style.g.dart';

/// The look of a [GlassBadge]; a null field leaves it to the theme's
/// style, then the default.
///
/// See also:
///
///  * [GlassBadge], the widget it styles.
///  * [GlassThemeData.styles], where a theme keeps one.
@immutable
final class const GlassBadgeStyle({
  /// The fill of the badge; [GlassColors.systemRed] by default.
  final Color? backgroundColor,

  /// The color of the text; by default white, or black on a
  /// [backgroundColor] too light for white, and the theme's
  /// [GlassThemeData.primaryContrastingColor] on its accent.
  final Color? foregroundColor,

  /// The text: 12 points, medium, by default.
  ///
  /// The badge sizes its capsule to it.
  ///
  /// Its color does nothing: [foregroundColor] colors the text.
  ///
  /// Measured (bars passport, "API gaps").
  final TextStyle? textStyle,

  /// The dot's diameter: 18 points by default, as UIKit's
  /// `Badge.indicator()`.
  final double? indicatorSize,

  /// Whether a count or a text badge draws as the dot, as a tab sidebar's
  /// rail draws its badges; false by default. Screen readers still read
  /// the count or the text.
  final bool? indicatorOnly,
}) extends GlassStyle<GlassBadgeStyle> with _$GlassBadgeStyle {
  /// Creates a style.
  this;
}

/// A badge on a tab: a count, a short text or a dot.
///
/// UIKit: `UITabBarItem.badgeValue`, `UIBarButtonItem.Badge`. SwiftUI:
/// `badge(_:)`. Flutter: `Badge`.
///
/// It draws in [GlassColors.systemRed] with white text unless its [style] or
/// the theme's says otherwise, its text black on a fill too light for white
/// (the prominent glass button's rule, not measured on a badge): a capsule of
/// 12 point medium text with 2 points above and below and 4 before and after,
/// at least as wide as it is tall and at most 64 points; the dot is 18 points
/// across. Its text does not follow the text size setting, as the tabs it sits
/// on do not: a finger that holds one brings it up large instead
/// (`GlassLargeContentViewer`), without its badge. Its text runs in the ambient
/// direction.
/// How a badge appears, changes and leaves (UIKit fades it with the bar's
/// update animation) is not reproduced. A style's
/// [GlassBadgeStyle.indicatorOnly] draws a count or a text as the dot, which
/// screen readers still read as the count or the text. On a tab sidebar's
/// rail it is a dot 10 points across, so it does not cover the glyph (this
/// package's own): the rail sets both through a nested [GlassTheme].
///
/// Fidelity. Measured: the fill, the text and the metrics (bars passport, "API
/// gaps").
///
/// See also:
///
///  * [GlassBadgeStyle], its look.
///  * `GlassTab.badge` and `GlassBarButton.badge`, where bars show one.
///  * `Badge`, Flutter's Material badge.
class GlassBadge extends StatelessWidget {
  /// A badge showing [count] in the locale's digits and grouping
  /// ([GlassLocalizations.formatDecimal]), as UIKit localizes
  /// `Badge.count`; a count of zero or less shows no badge.
  const GlassBadge.count(int this.count, {this.style, super.key}) : text = null;

  /// A badge showing [text]; an empty text shows no badge.
  const GlassBadge.text(String this.text, {this.style, super.key})
    : count = null;

  /// A dot without text (UIKit `Badge.indicator()`).
  const GlassBadge.indicator({this.style, super.key})
    : count = null,
      text = null;

  /// The number a [GlassBadge.count] shows; null in the other badges.
  final int? count;

  /// The text a [GlassBadge.text] shows; null in the other badges.
  final String? text;

  /// The look, over the theme's and the badge's defaults.
  final GlassBadgeStyle? style;

  static const double _verticalPadding = 2;
  static const double _horizontalPadding = 4;
  static const double _maxWidth = 64;

  static const _defaults = GlassBadgeStyle(
    backgroundColor: GlassColors.systemRed,
    // UIKit's badge font, SF medium 12, its own at every text size, not a
    // text style (tab bar passport, "Badge view").
    textStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    indicatorSize: 18,
    indicatorOnly: false,
  );

  bool get _visible => switch ((count, text)) {
    (final int n, _) => n > 0,
    (_, final String t) => t.isNotEmpty,
    _ => true,
  };

  /// What a screen reader reads for the badge at [context]: the count in the
  /// locale's digits, or the text; null for a dot and for a badge that shows
  /// nothing.
  ///
  /// A control that draws the badge inside a node of its own, such as a tab
  /// sidebar's row, reads it as that node's value.
  String? semanticsValue(BuildContext context) => !_visible
      ? null
      : switch (count) {
          final count? => GlassLocalizations.of(context).formatDecimal(count),
          null => text,
        };

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final label = semanticsValue(context);
    final look = GlassTheme.resolveStyle(context, style, _defaults);
    final fill = GlassDynamicColor.resolve(look.backgroundColor!, context);
    if (label == null || look.indicatorOnly!) {
      final size = look.indicatorSize!;
      final dot = Container(
        width: size,
        height: size,
        decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      );
      return label == null ? dot : Semantics(label: label, child: dot);
    }
    final scale = GlassTextScale.fixed(context).inRow;
    final drawn = scale.resolve(
      look.textStyle!.copyWith(
        color: GlassDynamicColor.resolve(
          look.foregroundColor ?? GlassTheme.contentColorOf(context)(fill),
          context,
        ),
      ),
    );
    final line = scale
        .measure(
          label,
          DefaultTextStyle.of(context).style.merge(drawn),
          textDirection: Directionality.of(context),
          maxLines: 1,
        )
        .size;
    final height = line.height + 2 * _verticalPadding;
    final width = math.max(
      height,
      math.min(line.width + 2 * _horizontalPadding, _maxWidth),
    );
    return Semantics(
      label: label,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
        decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
        child: ExcludeSemantics(
          child: scale.apply(
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: drawn,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('count', count, defaultValue: null))
      ..add(StringProperty('text', text, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassBadgeStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}

/// What a control that draws [badge] in a node of its own reads for it as
/// that node's value: what a [GlassBadge] counts, also one that a motion widget
/// moves, nothing for another mark.
@internal
String? badgeValueOf(Widget? badge, BuildContext context) => switch (badge) {
  GlassBadge() => badge.semanticsValue(context),
  MotionReaction<Object?>(:final child) ||
  MotionPosed(:final child) ||
  MotionTransition(:final child) => badgeValueOf(child, context),
  _ => null,
};
