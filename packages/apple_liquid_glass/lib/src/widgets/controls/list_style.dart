import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/list_style.style.g.dart';

/// The look of an inset grouped list, like Flutter's `ButtonStyle`.
///
/// Each color property but [focusColor] and [hoverColor] resolves against the
/// row's states (pressed, focused, hovered, disabled) and falls through, state
/// by state, from the row's style to its section's to the theme's to the
/// defaults: a null for a state leaves that state to the next one. The defaults
/// are the iOS 27 system colors the table resolves.
///
/// Each text style merges over the one below it the same way, and the
/// result over the default text of its part; its color is not used, the
/// color properties color the text.
///
/// Fidelity. Measured on the iOS 27 simulator, light and dark: the default
/// colors and text sizes (lists passport, "Spec - geometry" and "Spec -
/// colors").
///
/// See also:
///
///  * `GlassListRow` and `GlassListSection`, which it styles.
///  * `GlassSliverListSection`, its lazy form.
@immutable
class GlassListStyle extends GlassStyle<GlassListStyle> with _$GlassListStyle {
  /// Creates a style.
  const GlassListStyle({
    this.backgroundColor,
    this.overlayColor,
    this.separatorColor,
    this.foregroundColor,
    this.secondaryColor,
    this.iconColor,
    this.disclosureColor,
    this.focusColor,
    this.hoverColor,
    this.titleTextStyle,
    this.subtitleTextStyle,
    this.detailTextStyle,
    this.headerTextStyle,
    this.footerTextStyle,
    this.minRowHeight,
    this.contentPadding,
    this.separatorIndent,
    this.separatorEndIndent,
    this.sectionMargin,
    this.sectionSpacing,
  });

  /// The theme's [GlassListStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassListStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassListStyle>(context);

  /// The fill of a section's card;
  /// [GlassColors.secondarySystemGroupedBackground] by default.
  final WidgetStateProperty<Color?>? backgroundColor;

  /// The fill of a pressed row; [GlassColors.systemGray4], the
  /// grouped cell's highlighted color, by default.
  final WidgetStateProperty<Color?>? overlayColor;

  /// The separators between rows; [GlassColors.separator] by default.
  final WidgetStateProperty<Color?>? separatorColor;

  /// A row's title; [GlassColors.label] by default, and
  /// [GlassColors.tertiaryLabel] on a disabled row.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// A row's subtitle and detail, and a section's header and footer;
  /// [GlassColors.secondaryLabel] by default, and
  /// [GlassColors.quaternaryLabel] on a disabled row.
  final WidgetStateProperty<Color?>? secondaryColor;

  /// A row's leading symbol, checkmark and info button; the theme's primary
  /// color, else [GlassColors.systemBlue], by default.
  ///
  /// A disabled row's symbol takes [GlassColors.tertiaryLabel]; its checkmark
  /// and info button keep the enabled color.
  final WidgetStateProperty<Color?>? iconColor;

  /// The disclosure chevron; [GlassColors.tertiaryLabel] by default.
  final WidgetStateProperty<Color?>? disclosureColor;

  /// The ring inside a row, and around an info button, focused from the
  /// keyboard; null derives it from systemBlue as Flutter's Cupertino
  /// controls do, and a transparent color draws none.
  final Color? focusColor;

  /// What a mouse over a row or an info button fills under it; null for
  /// [overlayColor] at half strength, and a transparent color shows none.
  final Color? hoverColor;

  /// A row's title, over 17 point regular text.
  final TextStyle? titleTextStyle;

  /// The line under a row's title, over 15 point regular text.
  final TextStyle? subtitleTextStyle;

  /// A row's detail value, over 17 point regular text.
  final TextStyle? detailTextStyle;

  /// A section's header label, over 17 point semibold text.
  final TextStyle? headerTextStyle;

  /// A section's footer label, over 13 point regular text.
  final TextStyle? footerTextStyle;

  /// The least height of a row, in points; 53 by default, the least height
  /// UIKit gives an inset grouped table's row, with its text centered in it.
  ///
  /// A row whose text and its 15.5 point margins above and below need more
  /// grows.
  ///
  /// From UIKit's code (lists passport, "Table constants from UIKit's code").
  final double? minRowHeight;

  /// The space around a row's content, as UIKit's `directionalLayoutMargins`
  /// and SwiftUI's `listRowInsets` set it, like `ListTile.contentPadding`: its
  /// start moves the leading symbol or the text in, its top and bottom stand
  /// above and below the text, and its end ends the text of a row without an
  /// accessory, which keeps its own end.
  ///
  /// By default 15.5 points above and below, and the text's inset of the
  /// section's layout at the sides.
  ///
  /// Measured on the iOS 27 simulator (lists passport, "Spec - geometry").
  final EdgeInsetsGeometry? contentPadding;

  /// How far a row's separator starts from the card's leading edge, as UIKit's
  /// `separatorInset` and `Divider.indent` set it; by default where the row's
  /// text starts, and at least 20 points in.
  ///
  /// Measured on the iOS 27 simulator (lists passport, "Spec - geometry").
  final double? separatorIndent;

  /// How far a row's separator ends from the card's trailing edge, as
  /// `Divider.endIndent`; by default the text's inset of the section's
  /// layout.
  final double? separatorEndIndent;

  /// How far an inset grouped section's card stands in from the list's sides,
  /// past the safe area, as SwiftUI's `listSectionMargins(.horizontal, _:)`
  /// sets it; by default 16 (`GlassListSection.margin`).
  ///
  /// Measured on the iOS 27.2 simulator (lists passport, "Recheck").
  final double? sectionMargin;

  /// The space between the cards of two grouped sections where no header or
  /// footer stands between them, as SwiftUI's `listSectionSpacing(_:)` sets it;
  /// by default 35, of which 17.67 stands above a card without a header and
  /// 17.33 below one without a footer, the split this keeps.
  ///
  /// Measured on the iOS 27 simulator (lists passport, "Spec - geometry").
  final double? sectionSpacing;
}
