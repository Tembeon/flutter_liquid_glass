import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart' show RenderListening;
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/raw/menu_entries.dart';
import 'package:apple_liquid_glass/src/raw/menu_layout_delegate.dart'
    show MenuRowText;
import 'package:apple_liquid_glass/src/raw/menu_values.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassMenuMetrics;
export 'package:apple_liquid_glass/motion_laws.dart' show MenuPlaced;
export 'package:apple_liquid_glass/raw.dart'
    show
        GlassMenuSubmenuHeaderFrame,
        RawGlassMenuBackgroundDetails,
        RawGlassMenuElementDetails,
        RawGlassMenuHeaderDetails,
        RawGlassMenuHighlightDetails,
        RawGlassMenuRowDetails,
        RawGlassMenuSubmenuHeaderDetails;

/// Builds a row or a cell of a glass menu from [details]; it runs when the
/// menu builds its rows, not as the menu moves or its highlight slides.
typedef GlassMenuRowBuilder = Widget Function(
  BuildContext context,
  GlassMenuRowDetails details,
);

/// Builds a section's header of a glass menu from [details]; it runs when
/// the menu builds its rows.
typedef GlassMenuHeaderBuilder = Widget Function(
  BuildContext context,
  GlassMenuHeaderDetails details,
);

/// Builds the header of a submenu's card from [details]; it runs when the menu
/// builds the card, not as the card opens.
typedef GlassMenuSubmenuHeaderBuilder = Widget Function(
  BuildContext context,
  GlassMenuSubmenuHeaderDetails details,
);

/// Builds the background of a glass menu or of a submenu's card from
/// [details]; it runs when the menu builds its cards, not as they move.
typedef GlassMenuBackgroundBuilder = Widget Function(
  BuildContext context,
  GlassMenuBackgroundDetails details,
);

/// Builds the highlight of a glass menu's card from [details]; it runs when
/// the menu builds the card, not as the highlight slides.
typedef GlassMenuHighlightBuilder = Widget Function(
  BuildContext context,
  GlassMenuHighlightDetails details,
);

/// What a [GlassMenuRowBuilder] builds a menu's row or cell from.
///
/// The menu places what the builder returns at [element]'s frame and keeps
/// the row's semantics, its touch target and its keys around it: screen
/// readers read the entry, a touch or a key chooses it, whatever is drawn.
///
/// See also:
///
///  * [GlassMenuStyle.rowBuilder], which gets them.
///  * [GlassMenuRow], the default row, a part a builder may keep.
@immutable
final class const GlassMenuRowDetails({
  required super.entry,
  required super.element,
  required super.enabled,
  required super.highlighted,
  required super.metrics,
  required super.textDirection,

  /// The look the menu draws with: its own style over the theme's and the
  /// defaults, every field set.
  ///
  /// [GlassMenuRow] draws with it unless it is given a style of its own, so
  /// a builder set on the theme that keeps the part keeps each menu's
  /// colors.
  required final GlassMenuStyle style,
}) extends RawGlassMenuRowDetails {
  /// Describes a row.
  this;
}

/// What a [GlassMenuHeaderBuilder] builds a menu section's header from.
///
/// The menu places what the builder returns at [element]'s frame and keeps
/// the header's semantics around it.
///
/// See also:
///
///  * [GlassMenuStyle.headerBuilder], which gets them.
///  * [GlassMenuSectionHeader], the default section header.
@immutable
final class const GlassMenuHeaderDetails({
  required super.title,
  required super.element,
  required super.metrics,
  required super.textDirection,

  /// The look the menu draws with: its own style over the theme's and the
  /// defaults, every field set.
  ///
  /// [GlassMenuSectionHeader] draws with it unless it is given a style of
  /// its own.
  required final GlassMenuStyle style,
}) extends RawGlassMenuHeaderDetails {
  /// Describes a header.
  this;
}

/// What a [GlassMenuSubmenuHeaderBuilder] builds the header of a submenu's card
/// from.
///
/// A card grows out of the row of its submenu and its header takes the place of
/// that row, so the first frame of [frame] looks like the row and the last
/// like a header. The menu places what the builder returns at [element]'s frame
/// and keeps what the header stands for around it: a tap on it goes back, as a
/// screen reader and the keys do.
///
/// See also:
///
///  * [GlassMenuStyle.submenuHeaderBuilder], which gets them.
///  * `GlassMenuSubmenuHeader`, the default header, a part a builder may keep.
@immutable
final class const GlassMenuSubmenuHeaderDetails({
  required super.entry,
  required super.element,
  required super.row,
  required super.frame,
  required super.metrics,
  required super.textDirection,

  /// The look the menu draws with: its own style over the theme's and the
  /// defaults, every field set.
  ///
  /// `GlassMenuSubmenuHeader` draws with it unless it is given a style of its
  /// own.
  required final GlassMenuStyle style,
}) extends RawGlassMenuSubmenuHeaderDetails {
  /// Describes a header.
  this;
}

/// What a [GlassMenuBackgroundBuilder] builds the background of a menu or of a
/// submenu's card from.
///
/// What the builder returns is laid out in a box as large as the menu's layer
/// for the menu itself, as large as the card for a submenu's, under the rows,
/// and takes no touches. The menu clips its rows to the body of [frame], so a
/// background is that body: [GlassClip.live] cuts a widget to it, and a painter
/// draws the path [GlassBody.of] gives.
///
/// A menu grows out of its control, and the glass of a glass control is not the
/// builder's to draw: the menu fades it out as the background comes.
///
/// See also:
///
///  * [GlassMenuStyle.backgroundBuilder], which gets them.
///  * [GlassMenuBackground], the default background, a part a builder may keep.
@immutable
final class const GlassMenuBackgroundDetails({
  required super.frame,
  required super.isSubmenu,

  /// The look the menu draws with: its own style over the theme's and the
  /// defaults.
  ///
  /// [GlassMenuBackground] draws with it unless it is given a style of its
  /// own.
  required final GlassMenuStyle style,
}) extends RawGlassMenuBackgroundDetails {
  /// Describes a background.
  this;
}

/// What a [GlassMenuHighlightBuilder] builds a card's highlight from.
///
/// The builder's widget fills the card's content, under its rows.
///
/// See also:
///
///  * [GlassMenuStyle.highlightBuilder], which gets them.
///  * [GlassMenuHighlight], the default highlight.
@immutable
final class const GlassMenuHighlightDetails({
  required super.rrect,

  /// The look the menu draws with: its own style over the theme's and the
  /// defaults, every field set.
  ///
  /// [GlassMenuHighlight] draws with it unless it is given a style of its
  /// own.
  required final GlassMenuStyle style,
}) extends RawGlassMenuHighlightDetails {
  /// Describes a highlight.
  this;
}

/// The text of a menu's row in [role], scaled by the text size, in [base]
/// and [color].
@internal
Widget menuText(
  BuildContext context,
  String text,
  GlassTextRole role,
  TextStyle base,
  Color color, {
  int maxLines = 1,
  TextAlign? align,
  bool inRow = false,
}) {
  final own = GlassTextScale.of(context, role: role);
  final scale = inRow ? own.inRow : own;
  return Text(
    text,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    textScaler: scale.scaler,
    textHeightBehavior: scale.lineBehavior,
    style: scale.resolve(base).copyWith(color: color).alone,
  );
}

/// A glass menu's row or cell, the default look and a part a
/// [GlassMenuStyle.rowBuilder] may keep: the selection mark, the glyph, the
/// title and the subtitle of a row, and a submenu's chevron; or a palette,
/// small or medium cell's glyph and title.
///
/// It fills the frame it is given, which the menu gives it from
/// [GlassMenuRowDetails.element]. A disabled row is drawn in the disabled
/// color, a destructive one in the destructive color.
///
/// See also:
///
///  * [GlassMenuRowDetails], what it draws.
///  * [GlassMenuCheckmark], its selection mark.
class const GlassMenuRow({
  /// The row it draws.
  required final GlassMenuRowDetails details,

  /// The row's look in place of the menu's ([GlassMenuRowDetails.style]),
  /// over the theme's menu style and the defaults; null draws the menu's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default row for [details].
  this;

  @override
  Widget build(BuildContext context) {
    final look = GlassMenuStyleInternal.resolve(
      context,
      style ?? details.style,
    );
    return switch (details.element.kind) {
      MenuPlacedKind.palette ||
      MenuPlacedKind.small ||
      MenuPlacedKind.medium => _cell(context, look),
      _ => _row(context, look),
    };
  }

  Color _colorOf(GlassMenuStyle look, {required bool destructive}) =>
      !details.enabled
      ? look.disabledColor!
      : destructive
      ? look.destructiveColor!
      : look.textStyle!.color!;

  static Widget _at(double center, double extent, Widget child) =>
      PositionedDirectional(
        start: center - extent / 2,
        width: extent,
        top: 0,
        bottom: 0,
        child: Center(child: child),
      );

  Widget _row(BuildContext context, GlassMenuStyle look) {
    final entry = details.entry;
    final element = details.element;
    final String title;
    final String? subtitle;
    final Widget? icon;
    final bool destructive;
    var state = GlassMenuItemState.off;
    var submenu = false;
    Color? iconColor;
    switch (entry) {
      case GlassMenuItem():
        title = entry.title;
        subtitle = entry.subtitle;
        state = entry.state;
        icon = state != GlassMenuItemState.off && entry.selectedIcon != null
            ? entry.selectedIcon
            : entry.icon;
        destructive = entry.destructive;
        iconColor = entry.iconColor;
      case GlassSubmenu():
        title = entry.title;
        subtitle = entry.subtitle;
        icon = entry.icon;
        destructive = entry.destructive;
        submenu = true;
      default:
        return const SizedBox.shrink();
    }
    final color = _colorOf(look, destructive: destructive);
    final check = element.checkCenter;
    final image = element.imageCenter;
    return Stack(
      children: [
        if (check != null && state != GlassMenuItemState.off)
          _at(
            check,
            details.metrics.checkSize.width,
            GlassMenuCheckmark(
              state: state,
              color: color,
              size: details.metrics.checkSize,
            ),
          ),
        if (image != null && icon != null)
          _at(
            image,
            MenuLook.imageSlot,
            IconTheme.merge(
              data: IconThemeData(
                size: MenuLook.rowIconSize,
                color: iconColor ?? color,
              ),
              child: icon,
            ),
          ),
        PositionedDirectional(
          start: element.titleStart,
          end: element.rect.width - element.titleEnd,
          top: 0,
          bottom: 0,
          child: Column(
            mainAxisAlignment: .center,
            crossAxisAlignment: .start,
            children: [
              menuText(
                context,
                title,
                MenuRowText.titleRole,
                look.textStyle!,
                color,
                maxLines: element.maxLines,
              ),
              if (subtitle != null) ...[
                SizedBox(height: details.metrics.subtitleGap),
                menuText(
                  context,
                  subtitle,
                  MenuRowText.subtitleRole,
                  GlassTheme.textStyleOf(context, MenuRowText.subtitleRole),
                  look.secondaryColor!,
                  maxLines: element.maxLines,
                ),
              ],
            ],
          ),
        ),
        // The layout ends the title before the keys where it makes them room.
        if (element.titleEnd < details.metrics.titleEnd)
          if (entry case GlassMenuItem(:final shortcut?))
            PositionedDirectional(
              start: element.titleEnd + MenuRowText.trailingGap,
              end: element.rect.width - details.metrics.titleEnd,
              top: 0,
              bottom: 0,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: menuText(
                  context,
                  shortcut.label,
                  MenuRowText.titleRole,
                  look.textStyle!,
                  details.enabled ? look.secondaryColor! : look.disabledColor!,
                ),
              ),
            ),
        if (submenu)
          _at(
            details.metrics.chevronCenter,
            details.metrics.chevronSize.width,
            Transform.flip(
              flipX: details.textDirection == TextDirection.rtl,
              child: CustomPaint(
                size: details.metrics.chevronSize,
                painter: SubmenuChevronPainter(color: color),
              ),
            ),
          ),
      ],
    );
  }

  // A cell keeps its size at every text size, and so does its glyph: an
  // `Icon` by itself, and an emoji, which is a text, by this.
  static Widget _unscaled(BuildContext context, Widget icon) =>
      icon is Icon ? icon : GlassTextScale.fixed(context).apply(icon);

  Widget _cell(BuildContext context, GlassMenuStyle look) {
    final entry = details.entry;
    final metrics = details.metrics;
    final String title;
    final Widget? icon;
    final bool destructive;
    var selected = false;
    Color? iconColor;
    switch (entry) {
      case GlassMenuItem():
        title = entry.title;
        selected = entry.state != GlassMenuItemState.off;
        icon = selected && entry.selectedIcon != null
            ? entry.selectedIcon
            : entry.icon;
        destructive = entry.destructive;
        iconColor = entry.iconColor;
      case GlassSubmenu():
        title = entry.title;
        icon = entry.icon;
        destructive = entry.destructive;
      default:
        return const SizedBox.shrink();
    }
    final color = _colorOf(look, destructive: destructive);
    final kind = details.element.kind;
    if (icon == null && kind == MenuPlacedKind.medium) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: menuText(
            context,
            title,
            GlassTextRole.caption1,
            GlassTheme.textStyleOf(context, GlassTextRole.caption1),
            color,
            align: TextAlign.center,
          ),
        ),
      );
    }
    if (icon == null && kind == MenuPlacedKind.small) {
      return Center(
        child: SizedBox(
          width: MenuLook.smallTitleWidth,
          child: menuText(
            context,
            title,
            MenuRowText.titleRole,
            GlassTheme.textStyleOf(context, MenuRowText.titleRole),
            color,
            inRow: true,
          ),
        ),
      );
    }
    if (kind == MenuPlacedKind.medium) {
      return Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: metrics.mediumLabelTop,
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(
                  size: MenuLook.rowIconSize,
                  color: iconColor ?? color,
                ),
                child: _unscaled(context, icon!),
              ),
            ),
          ),
          Positioned(
            left: 2,
            right: 2,
            top: metrics.mediumLabelTop,
            child: menuText(
              context,
              title,
              GlassTextRole.caption1,
              GlassTheme.textStyleOf(
                context,
                GlassTextRole.caption1,
              ).merge(const TextStyle(fontWeight: FontWeight.w500)),
              color,
              maxLines: 2,
              align: TextAlign.center,
              inRow: true,
            ),
          ),
        ],
      );
    }
    final palette = kind == MenuPlacedKind.palette;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (palette && selected)
          SizedBox.square(
            dimension: metrics.palettePlatter,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.paletteSelectionColor,
                borderRadius: .circular(metrics.palettePlatterRadius),
              ),
            ),
          ),
        if (icon != null)
          IconTheme.merge(
            data: IconThemeData(
              size: palette ? metrics.paletteImageSize : MenuLook.rowIconSize,
              color: iconColor ?? color,
            ),
            child: _unscaled(context, icon),
          ),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        EnumProperty<MenuPlacedKind>('kind', details.element.kind),
      )
      ..add(
        FlagProperty('enabled', value: details.enabled, ifFalse: 'disabled'),
      )
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      );
  }
}

/// A glass menu row's selection mark, the default one and a part a
/// [GlassMenuStyle.rowBuilder] may keep: a checkmark for
/// [GlassMenuItemState.on], a dash for [GlassMenuItemState.mixed], nothing
/// for [GlassMenuItemState.off].
///
/// Measured on an iPhone 16 Pro, iOS 27: the mark's bounds (menu API
/// passport, "Measured").
///
/// See also:
///
///  * [GlassMenuRow], which draws it in a row's mark column.
class const GlassMenuCheckmark({
  /// The mark's state.
  required final GlassMenuItemState state,

  /// The mark's color, resolved.
  required final Color color,

  /// The size of the checkmark, which the dash is smaller than: in a row of a
  /// menu [GlassMenuMetrics.checkSize], which grows with the row's title. By
  /// default the one beside a title of 17 points.
  final Size? size,
  super.key,
}) extends StatelessWidget {
  /// Creates the mark of [state].
  this;

  @override
  Widget build(BuildContext context) {
    if (state == GlassMenuItemState.off) return const SizedBox.shrink();
    final mixed = state == GlassMenuItemState.mixed;
    final standard = GlassMenuMetrics.ios.checkSize;
    final check = size ?? standard;
    return CustomPaint(
      size: mixed ? MenuLook.mixedSize * (check.width / standard.width) : check,
      painter: MenuMarkPainter(color: color, mixed: mixed),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(EnumProperty<GlassMenuItemState>('state', state))
      ..add(ColorProperty('color', color))
      ..add(DiagnosticsProperty<Size>('size', size, defaultValue: null));
  }
}

/// A glass menu section's header, the default one and a part a
/// [GlassMenuStyle.headerBuilder] may keep: the title in the footnote style
/// and the secondary color, at the title's column.
///
/// It fills the frame it is given, which the menu gives it from
/// [GlassMenuHeaderDetails.element].
///
/// See also:
///
///  * [GlassMenuHeaderDetails], what it draws.
class const GlassMenuSectionHeader({
  /// The header it draws.
  required final GlassMenuHeaderDetails details,

  /// The header's look in place of the menu's
  /// ([GlassMenuHeaderDetails.style]), over the theme's menu style and the
  /// defaults; null draws the menu's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default section header for [details].
  this;

  @override
  Widget build(BuildContext context) {
    final look = GlassMenuStyleInternal.resolve(
      context,
      style ?? details.style,
    );
    final element = details.element;
    return Stack(
      // A script with tall lines reaches past the header's height.
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          start: element.titleStart,
          end: element.rect.width - element.titleEnd,
          top: details.metrics.headerLabelTop,
          child: menuText(
            context,
            details.title,
            MenuRowText.subtitleRole,
            GlassTheme.textStyleOf(context, MenuRowText.subtitleRole),
            look.secondaryColor!,
          ),
        ),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('title', details.title))
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      );
  }
}

/// A glass menu card's highlight, the default one and a part a
/// [GlassMenuStyle.highlightBuilder] may keep: a pill of the highlight color
/// where [GlassMenuHighlightDetails.rrect] says, painted as it slides.
///
/// It fills the card's content.
///
/// See also:
///
///  * [GlassMenuHighlightDetails], what it paints.
class const GlassMenuHighlight({
  /// The highlight it paints.
  required final GlassMenuHighlightDetails details,

  /// The highlight's look in place of the menu's
  /// ([GlassMenuHighlightDetails.style]), over the theme's menu style and
  /// the defaults; null draws the menu's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default highlight for [details].
  this;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HighlightPainter(
      rrect: details.rrect,
      color: GlassMenuStyleInternal.resolve(
        context,
        style ?? details.style,
      ).highlightColor!,
    ),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
    );
  }
}

/// A glass menu's background, the default one and a part a
/// [GlassMenuStyle.backgroundBuilder] may keep: liquid glass in the body of
/// [GlassMenuBackgroundDetails.frame], tinted in the style's
/// [GlassMenuStyle.backgroundColor].
///
/// It fills the box it is given.
///
/// See also:
///
///  * [GlassMenuBackgroundDetails], what it draws.
class const GlassMenuBackground({
  /// The background it draws.
  required final GlassMenuBackgroundDetails details,

  /// The background's look in place of the menu's
  /// ([GlassMenuBackgroundDetails.style]), over the theme's menu style and
  /// the defaults; null draws the menu's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default background for [details].
  this;

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    role: GlassRole.panel,
    glass: Glass.regular(
      tint: GlassMenuStyleInternal.resolve(
        context,
        style ?? details.style,
      ).backgroundColor,
    ),
    frame: details.frame,
    child: const SizedBox.expand(),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        FlagProperty('isSubmenu', value: details.isSubmenu, ifTrue: 'submenu'),
      )
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      );
  }
}

class _HighlightPainter({
  required final ValueListenable<RRect?> rrect,
  required final Color color,
}) extends CustomPainter {
  this : super(repaint: rrect.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final shown = rrect.value;
    if (shown == null) return;
    final paint = Paint();
    paint.color = color;
    canvas.drawRRect(shown, paint);
  }

  @override
  bool shouldRepaint(_HighlightPainter oldDelegate) =>
      !identical(oldDelegate.rrect, rrect) || oldDelegate.color != color;
}
