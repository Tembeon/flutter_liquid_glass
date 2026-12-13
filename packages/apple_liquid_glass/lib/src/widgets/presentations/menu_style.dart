import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_parts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/menu_style.style.g.dart';

/// The look of a glass menu's rows; a null field leaves it to the theme's
/// style, then the default, which follows the brightness.
///
/// The builders draw a menu's rows, headers and highlight in place of the
/// default parts ([GlassMenuRow], [GlassMenuSectionHeader],
/// [GlassMenuHighlight]). The menu keeps what each part stands for around
/// whatever a builder draws: its place, its semantics, its touch and key
/// target. A builder runs when the menu builds its rows, not as the menu
/// moves: what moves reaches it as a listenable in its details.
///
/// Fidelity. Measured on an iPhone 16 Pro, iOS 27: the defaults (menu API
/// passport, "Measured").
///
/// See also:
///
///  * `GlassMenuAnchor` and `GlassContextMenu`, which wear it.
///  * [MenuMetrics], the layout of the inside of a menu.
@immutable
class const GlassMenuStyle({
  /// The row titles, whose color also draws row glyphs, over the default 17
  /// points in label at 96 percent.
  ///
  /// The menu measures its titles in it to lay out the rows.
  final TextStyle? textStyle,

  /// The titles and glyphs of destructive rows; systemRed by default.
  final Color? destructiveColor,

  /// The pill under the highlighted row.
  final Color? highlightColor,

  /// Subtitles and section headers; secondaryLabel by default.
  final Color? secondaryColor,

  /// Disabled rows and the loading row; tertiaryLabel by default.
  final Color? disabledColor,

  /// The hairline between groups of rows.
  final Color? separatorColor,

  /// The platter under the selected palette cell.
  final Color? paletteSelectionColor,

  /// The layout of the menu's inside: its width, its rows, its header, its
  /// separators and its cells; [MenuMetrics.standard], the measured iOS 27
  /// menu, by default.
  ///
  /// The menu grows it with the text size as it grows the standard one
  /// ([MenuMetrics.scaled]). UIKit gives an app no say over these, so a menu
  /// laid out by other metrics no longer matches iOS's.
  final MenuMetrics? metrics,

  /// Builds a row or a cell of an item or a submenu in place of
  /// [GlassMenuRow].
  ///
  /// Null leaves it to the theme's builder, then [GlassMenuRow].
  final GlassMenuRowBuilder? rowBuilder,

  /// Builds a section's header or a submenu card's header in place of the
  /// default one ([GlassMenuSectionHeader] for a section).
  ///
  /// Null leaves it to the theme's builder, then the default header.
  final GlassMenuHeaderBuilder? headerBuilder,

  /// Builds the highlight under the highlighted row in place of
  /// [GlassMenuHighlight].
  ///
  /// Null leaves it to the theme's builder, then [GlassMenuHighlight].
  final GlassMenuHighlightBuilder? highlightBuilder,
}) extends GlassStyle<GlassMenuStyle> with _$GlassMenuStyle {
  /// Creates a style.
  this;
}

/// Package-internal members of [GlassMenuStyle].
@internal
extension GlassMenuStyleInternal on GlassMenuStyle {
  /// [style] over the theme's style over the measured defaults at
  /// [context] ([MenuLook]), with every field set and every color resolved.
  ///
  /// The destructive, secondary and disabled colors are the system's
  /// ([GlassColors.systemRed], [GlassColors.secondaryLabel],
  /// [GlassColors.tertiaryLabel]), so they follow Increase Contrast as iOS
  /// 27's menu does. A [GlassColorScheme] replaces the title color with its
  /// label and the disabled color with its tertiary label. The menu shows
  /// in an overlay, outside the text style of the screen its button sits
  /// on, so [textStyle] is the whole style of its titles: it replaces the
  /// overlay's ambient text style instead of merging into it.
  static GlassMenuStyle resolve(BuildContext context, GlassMenuStyle? style) {
    if (style != null && (_resolved[style] ?? false)) return style;
    Color resolved(Color color) =>
        GlassDynamicColor.plain(GlassDynamicColor.resolve(color, context));
    final colors = GlassTheme.colorsOf(context);
    final look = GlassTheme.resolveStyle(
      context,
      style,
      GlassMenuStyle(
        textStyle: GlassTheme.textStyleOf(context, MenuLook.titleRole).merge(
          TextStyle(
            color:
                GlassTheme.colorSchemeOf(context)?.label ?? MenuLook.titleColor,
          ),
        ),
        destructiveColor: GlassColors.systemRed,
        highlightColor: MenuLook.highlightColor,
        secondaryColor: colors.secondaryLabel,
        disabledColor: colors.tertiaryLabel,
        separatorColor: MenuLook.separatorColor,
        paletteSelectionColor: MenuLook.paletteSelectionColor,
        metrics: MenuMetrics.standard,
      ),
    );
    final text = look.textStyle!;
    final result = GlassMenuStyle(
      textStyle: text.copyWith(color: resolved(text.color!)),
      destructiveColor: resolved(look.destructiveColor!),
      highlightColor: resolved(look.highlightColor!),
      secondaryColor: resolved(look.secondaryColor!),
      disabledColor: resolved(look.disabledColor!),
      separatorColor: resolved(look.separatorColor!),
      paletteSelectionColor: resolved(look.paletteSelectionColor!),
      metrics: look.metrics,
      rowBuilder: look.rowBuilder,
      headerBuilder: look.headerBuilder,
      highlightBuilder: look.highlightBuilder,
    );
    _resolved[result] = true;
    return result;
  }

  static final _resolved = Expando<bool>('resolved menu style');
}

/// The measured look of a glass menu's rows.
///
/// Fidelity. Measured on an iPhone 16 Pro, iOS 27, unless a value says
/// otherwise (menu API passport, "Measured").
@internal
abstract final class MenuLook() {
  /// The text role of a row's title: body, 17 points at the default text
  /// size.
  static const titleRole = GlassTextRole.body;

  /// The text role of a row's subtitle and of a section header: footnote,
  /// 13 points at the default text size.
  static const subtitleRole = GlassTextRole.footnote;

  /// The color of row titles: the label at 96 percent.
  static const titleColor = GlassDynamicColor.withBrightness(
    color: Color(0xF5000000),
    darkColor: Color(0xF5FFFFFF),
  );

  /// The fill of the pill under the highlighted row.
  ///
  /// Source not recorded.
  static const highlightColor = GlassDynamicColor.withBrightness(
    color: Color(0x1F000000),
    darkColor: Color(0x29FFFFFF),
  );

  /// The hairline between groups of rows, which renders 229 on the 249 light
  /// platter and 50 on the 32 dark one.
  ///
  /// Measured on iOS 27.0 (menu API passport, "Recheck").
  static const separatorColor = GlassDynamicColor.withBrightness(
    color: Color(0x14000000),
    darkColor: Color(0x14FFFFFF),
  );

  /// The platter under the selected palette cell, which renders 233 on the 249
  /// light platter and 53 on the 32 dark one.
  ///
  /// Measured off iOS 27 stills.
  static const paletteSelectionColor = GlassDynamicColor.withBrightness(
    color: Color(0x10000000),
    darkColor: Color(0x18FFFFFF),
  );

  /// The row glyph size, in points.
  ///
  /// Measured on the view tree of an iOS 27 menu.
  static const double rowIconSize = 20;

  /// The gap below a row title.
  ///
  /// Measured on the view tree of an iOS 27 menu, in its 60 point subtitle row.
  static const double subtitleGap = 2.67;

  /// The checkmark bounds.
  static const Size checkSize = Size(13.33, 12.33);

  /// The mixed-state dash bounds.
  static const Size mixedSize = Size(12.67, 3.67);

  /// The submenu chevron bounds.
  ///
  /// Measured on the iOS 27.2 simulator (menu API passport, "Recheck").
  static const Size chevronSize = Size(9.33, 12.67);

  /// The selection glyph slot; a layout default, not measured.
  static const double markSlot = 16;

  /// The row image slot; a layout default, not measured.
  static const double imageSlot = 30;

  /// The width of the 17 point title a small cell shows in place of its hidden
  /// glyph.
  ///
  /// Measured on the iOS 27.2 simulator (menu API passport, "Element size,
  /// title lines, image visibility, order, highlight handler").
  static const double smallTitleWidth = 38;

  /// The horizontal inset of the highlight pill from the menu's sides.
  ///
  /// Measured on the iOS simulator (menu button passport, "How UIKit renders
  /// it").
  static const double highlightInset = 10;

  /// The cell highlight radius; a rendering default, not measured.
  static const double cellHighlightRadius = 12;

  /// The menu scroll indicator width; a rendering default, not measured.
  static const double scrollThickness = 3;

  /// The menu scroll indicator edge inset; a rendering default, not measured.
  static const double scrollInset = 4;
}
