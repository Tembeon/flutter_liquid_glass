import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// What prominent glass that is disabled takes in place of its tint, in a
/// button, a bar's item and a tab bar's action alike (glass button
/// passport).
@internal
const Color disabledProminentTint = GlassColors.systemGray4;

/// The colors of a widget in [states]: a style's [WidgetStateProperty]
/// resolved in the states, then, when it gives a [GlassDynamicColor], at
/// [context].
@internal
final class const StateColors(
  /// Where dynamic colors resolve.
  final BuildContext context,

  /// The widget's states.
  final Set<WidgetState> states,
) {
  /// The colors of the widget at [context] in [states].
  this;

  /// [property] in [states], or [fallback] where it gives no color.
  Color call(WidgetStateProperty<Color?>? property, [Color? fallback]) =>
      GlassDynamicColor.resolve(
        (property?.resolve(states) ?? fallback)!,
        context,
      );

  /// [property] in [states], or null where it gives no color.
  Color? maybe(WidgetStateProperty<Color?>? property) =>
      GlassDynamicColor.resolveStates(property, states, context);
}

/// [child] at half opacity while [states] hold [WidgetState.disabled], as a
/// disabled switch, slider or segmented control draws.
///
/// Measured on an iPhone 16 Pro (switch passport, "Disabled").
@internal
Widget dimmedWhenDisabled(Set<WidgetState> states, Widget child) => Opacity(
  opacity: states.contains(WidgetState.disabled) ? 0.5 : 1,
  child: child,
);
