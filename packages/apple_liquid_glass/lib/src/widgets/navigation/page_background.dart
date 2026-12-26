import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The background a `GlassPageScaffold` without a background color of its
/// own takes, given by the container it stands in, such as the tinted
/// sidebar of a split view's primary column or a sheet of a color of its own.
@internal
class const GlassPageBackground({
  /// The pages' background, or null for none but their own.
  required final Color? color,
  required super.child,

  /// The cells of the grouped lists on it, or null for the lists' own.
  final Color? cellColor,
  super.key,
}) extends InheritedWidget {
  /// Gives the pages of [child] [color] and their grouped lists [cellColor].
  this;

  /// The background around [context], or null for none.
  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassPageBackground>()?.color;

  /// The cells of a grouped list at [context], or null for the list's own.
  static Color? maybeCellColorOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<GlassPageBackground>()
      ?.cellColor;

  @override
  bool updateShouldNotify(GlassPageBackground oldWidget) =>
      color != oldWidget.color || cellColor != oldWidget.cellColor;
}
