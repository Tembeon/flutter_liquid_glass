import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/raw/tooltip.dart' show tooltipWait;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart'
    show GlassTooltipConfiguration, RawGlassTooltipDetails;

part 'package:apple_liquid_glass/src/widgets/presentations/tooltip.style.g.dart';

/// Builds the panel of a [GlassTooltip] from [GlassTooltipDetails].
typedef GlassTooltipBuilder = Widget Function(
  BuildContext context,
  GlassTooltipDetails details,
);

/// What a [GlassTooltip] gives the builder of its panel: what the tooltip's
/// core gives ([RawGlassTooltipDetails]) and its look.
///
/// See also:
///
///  * [GlassTooltipStyle.builder], which takes them.
///  * [GlassTooltipPanel], the default panel, a part a builder may keep.
@immutable
final class const GlassTooltipDetails({
  required super.message,
  required super.anchor,
  super.shortcut,

  /// The tooltip's geometry: the tooltip places the panel by its
  /// [GlassTooltipMetrics.gap], [GlassTooltipMetrics.margin] and
  /// [GlassTooltipMetrics.maxWidth], and the panel draws by the rest.
  required final GlassTooltipMetrics metrics,

  /// The look the tooltip draws with: its own style over the theme's and the
  /// defaults.
  ///
  /// [GlassTooltipPanel] draws with it unless it is given a style of its own,
  /// so a builder set on the theme that keeps the part keeps each tooltip's
  /// colors.
  required final GlassTooltipStyle style,
}) extends RawGlassTooltipDetails {
  /// Details of a panel that says [message].
  this;
}

/// The geometry of a [GlassTooltip]: its panel and where the panel stands.
///
/// The tooltip places the panel by [gap], [margin] and [maxWidth]; the
/// default panel draws with [cornerRadius], [padding] and [shortcutGap], and a
/// panel of the app's own ([GlassTooltipStyle.builder]) reads them from its
/// [GlassTooltipDetails].
///
/// Fidelity. Not measured on iOS: the defaults are stand-ins.
///
/// See also:
///
///  * [GlassTooltipStyle.metrics], which holds them.
@immutable
final class const GlassTooltipMetrics({
  /// The radius of the panel's corners, 10 by default.
  final double cornerRadius = 10,

  /// The space around the panel's text, 10 across and 6 down by default.
  final EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  ),

  /// The space between the message and the shortcut, 12 by default.
  final double shortcutGap = 12,

  /// The widest the panel grows, 320 by default.
  final double maxWidth = 320,

  /// The space between the child and the panel, 6 by default.
  final double gap = 6,

  /// The least space between the panel and the edges of the safe area, 8
  /// by default.
  final double margin = 8,
}) with Diagnosticable, _$GlassTooltipMetrics {
  /// Describes a tooltip's geometry; a field left out takes its default.
  this;

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassTooltipMetrics? lerp(
    GlassTooltipMetrics? a,
    GlassTooltipMetrics? b,
    double t,
  ) => _$lerpGlassTooltipMetrics(a, b, t);
}

/// The look of a [GlassTooltip]; a null field leaves it to the theme's
/// style, then the default.
///
/// Flutter: `TooltipThemeData`.
///
/// See also:
///
///  * [GlassTooltip], the tooltip it styles.
///  * [GlassTooltipMetrics], its geometry.
@immutable
final class const GlassTooltipStyle({
  /// The tint of the panel's glass, or null for untinted glass, the
  /// default.
  final Color? backgroundColor,

  /// The panel's text, the message and the shortcut, over the theme's
  /// footnote style, 13 points regular; its color is the message's.
  ///
  /// It merges before the text size setting resolves the role, so a weight
  /// given here draws on the system font's weight axis.
  final TextStyle? textStyle,

  /// The shortcut; the secondary label of [GlassTheme.colorsOf] by default.
  final Color? shortcutColor,

  /// How long a mouse is over the child, moving or still, before the hint
  /// shows, half a second by default.
  final Duration? waitDuration,

  /// The geometry of the panel and of its place; null leaves it to the
  /// theme, then the defaults of [GlassTooltipMetrics].
  final GlassTooltipMetrics? metrics,

  /// Builds the panel in place of the default glass panel
  /// ([GlassTooltipPanel]), or null for the default.
  ///
  /// The tooltip calls it inside its `GlassPresentationBoundary`, so the
  /// panel starts afresh as the default panel does, and places what it
  /// gives as it places its own: by [metrics], taking no pointer and no
  /// focus, and not read by screen readers. [backgroundColor], [textStyle]
  /// and [shortcutColor] are the default panel's, which a builder may keep and
  /// put something around.
  final GlassTooltipBuilder? builder,
}) extends GlassStyle<GlassTooltipStyle> with _$GlassTooltipStyle {
  /// Creates a style.
  this;
}

/// A hint that names [child] while a mouse is over it.
///
/// UIKit: `UIToolTipInteraction`. SwiftUI: `help(_:)`. Flutter: `Tooltip`.
///
/// ```dart
/// GlassTooltip(
///   message: 'New letter',
///   child: GlassButton(
///     onPressed: compose,
///     child: const Icon(CupertinoIcons.square_pencil),
///   ),
/// )
/// ```
///
/// Once a mouse has been over [child], moving or still, for the style's
/// [GlassTooltipStyle.waitDuration], half a second by default, the hint
/// shows [message] in footnote text, and [shortcut] after it, on a small
/// glass panel below [child] and centered on it, or above it where the room
/// below runs out, inside the screen's safe area (a window's buttons are
/// not in it, `GlassWindowControls`); the style's
/// [GlassTooltipStyle.metrics] give the gap, 6 points by default, the
/// margin, 8, and the widest the panel grows, 320. It follows
/// [child] while it shows and leaves at once when the mouse leaves [child]
/// or presses a button, a scroll that carries [child] away from the mouse
/// included, and on Escape; after a press or Escape it waits for the mouse to
/// come back. It is not
/// modal: it dims nothing, takes no focus and no pointer, so every click
/// reaches what lies under it, and it hears the mouse over [child] without
/// joining the gesture arena, so [child] gets every touch it would get
/// without it. A touch shows nothing.
///
/// A child that draws several things in one box, such as a chart or a
/// keyboard, names each of them through [configurationAt]: the hint says
/// the message of the region the mouse is over and stands by its rect,
/// and moving into another region hides it and starts the wait again.
///
/// [style] changes the panel's colors, its text, its geometry and the wait,
/// and its [GlassTooltipStyle.builder] draws a panel of the app's own in
/// place of the glass one, or around it ([GlassTooltipPanel]).
///
/// Screen readers read [message] as the tooltip of [child], which names a
/// glyph button that has no label of its own: a glass button under it takes
/// the message into its own node, any other child has it on the node it
/// stands in; the hint itself is not read, nor are the regions'
/// messages.
///
/// The hint is laid out in the nearest `Overlay` from where [child] stands,
/// with no layer around [child] while it is closed or open, so glass beside
/// [child] keeps reading what lies under it the way it would without the
/// tooltip.
///
/// Fidelity. Not measured on iOS: the wait, the place, the type and the
/// panel are stand-ins, and so is a new wait between two regions; the hint
/// shows and leaves without a fade. A rebuild of the tooltip asks
/// [configurationAt] again where the mouse rests, and the hint shown or
/// waiting takes the region's new message and rect, or leaves; a region
/// that comes under a resting mouse as [child] moves without a rebuild
/// shows nothing until the mouse moves.
///
/// See also:
///
///  * `GlassButton`, whose glyph it can name.
///  * [GlassTooltipStyle], its look.
///  * `RawGlassTooltip`, its core, for a hint without this look.
///  * `Tooltip`, Flutter's hint.
class const GlassTooltip({
  /// What the hint says, and what screen readers read as the tooltip of
  /// [child].
  required final String message,

  /// What the hint names.
  required final Widget child,

  /// What follows the message in the hint, such as the keys of the command,
  /// in the style's [GlassTooltipStyle.shortcutColor], the secondary label
  /// by default; null for none. It follows the message of every region
  /// [configurationAt] gives without a shortcut of its own.
  final Widget? shortcut,

  /// Whether a resting mouse shows the hint; screen readers read [message]
  /// either way.
  final bool enabled = true,

  /// The look, over the theme's and the tooltip's defaults.
  final GlassTooltipStyle? style,

  /// The hint for the region of [child] at a mouse's position, in [child]'s
  /// own box, or null for no hint there; with no function the hint says
  /// [message] for the whole of [child].
  ///
  /// The position and the region's rect run left to right whatever the
  /// text direction: a [child] laid out right to left finds its first
  /// region at the right end.
  ///
  /// UIKit: `UIToolTipInteractionDelegate`'s `configurationAtPoint:`.
  final GlassTooltipConfiguration? Function(Offset position)? configurationAt,
  super.key,
}) extends StatelessWidget {
  /// Names [child] with [message].
  this;

  /// How long a mouse is over the child by default before the hint shows
  /// ([GlassTooltipStyle.waitDuration]).
  static const Duration waitDuration = tooltipWait;

  static GlassTooltipStyle _defaults(BuildContext context) => GlassTooltipStyle(
    shortcutColor: GlassTheme.colorsOf(context).secondaryLabel,
    waitDuration: waitDuration,
    metrics: const GlassTooltipMetrics(),
  );

  @override
  Widget build(BuildContext context) => GlassTooltipArea(
    message: message,
    shortcut: shortcut,
    enabled: enabled,
    style: style,
    configurationAt: configurationAt,
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('message', message))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<GlassTooltipStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<
          GlassTooltipConfiguration? Function(Offset position)
        >.has('configurationAt', configurationAt),
      );
  }
}

/// [RawGlassTooltip] in the look of a [GlassTooltip], for one without a
/// [message] too: the hints of a control that says itself what its parts are.
@internal
class const GlassTooltipArea({
  /// What the hint is over.
  required final Widget child,

  /// What the hint says, or null for a child that names nothing.
  final String? message,

  /// What follows the message of a region without a shortcut of its own.
  final Widget? shortcut,

  /// Whether a resting mouse shows a hint.
  final bool enabled = true,

  /// The look, over the theme's and the tooltip's defaults.
  final GlassTooltipStyle? style,

  /// The hint at a position in [child]'s box, or null for none.
  final GlassTooltipConfiguration? Function(Offset position)? configurationAt,
  super.key,
}) extends StatelessWidget {
  /// Shows hints over [child].
  this;

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      style,
      GlassTooltip._defaults(context),
    );
    final metrics = look.metrics!;
    return RawGlassTooltip(
      message: message,
      shortcut: shortcut,
      enabled: enabled,
      waitDuration: look.waitDuration!,
      gap: metrics.gap,
      margin: metrics.margin,
      maxWidth: metrics.maxWidth,
      configurationAt: configurationAt,
      builder: (context, raw) {
        final details = GlassTooltipDetails(
          message: raw.message,
          anchor: raw.anchor,
          shortcut: raw.shortcut,
          metrics: metrics,
          style: look,
        );
        return GlassPresentationBoundary(
          level: null,
          child: switch (look.builder) {
            final builder? => Builder(
              builder: (context) => builder(context, details),
            ),
            null => GlassTooltipPanel(details: details),
          },
        );
      },
      child: child,
    );
  }
}

/// A glass tooltip's panel, the default look and a part a
/// [GlassTooltipStyle.builder] may keep: the message and the shortcut in a row
/// on a small panel of glass.
///
/// A builder that keeps it puts what it likes around it:
///
/// ```dart
/// GlassTooltipStyle(
///   builder: (context, details) => Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       Preview(of: details.message),
///       GlassTooltipPanel(details: details),
///     ],
///   ),
/// )
/// ```
///
/// See also:
///
///  * [GlassTooltipDetails], what it draws.
class const GlassTooltipPanel({
  /// What the hint says, and the look it draws with.
  required final GlassTooltipDetails details,

  /// The panel's look in place of the tooltip's ([GlassTooltipDetails.style]),
  /// over the theme's tooltip style and the defaults; null draws the
  /// tooltip's.
  final GlassTooltipStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default panel for [details].
  this;

  @override
  Widget build(BuildContext context) {
    final GlassTooltipDetails(:message, :shortcut) = details;
    final look = GlassTheme.resolveStyle(
      context,
      style ?? details.style,
      GlassTooltip._defaults(context),
    );
    final metrics = look.metrics!;
    return GlassSurface(
      shape: LiquidRoundedSuperellipse(radius: metrics.cornerRadius),
      glass: Glass.regular(tint: look.backgroundColor),
      child: Padding(
        padding: metrics.padding,
        child: GlassDefaultTextStyle(
          role: GlassTextRole.footnote,
          style: look.textStyle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(message)),
              if (shortcut != null) ...[
                SizedBox(width: metrics.shortcutGap),
                DefaultTextStyle.merge(
                  style: TextStyle(
                    color: GlassDynamicColor.maybeResolve(
                      look.shortcutColor,
                      context,
                    ),
                  ),
                  child: shortcut,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassTooltipStyle>(
        'style',
        style,
        defaultValue: null,
      ),
    );
  }
}
