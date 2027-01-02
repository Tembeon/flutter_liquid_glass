import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/raw/menu_layout_delegate.dart'
    show MenuRowText;
import 'package:apple_liquid_glass/src/raw/menu_rows.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_parts.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The header of a submenu's card, the default one and a part a
/// [GlassMenuStyle.submenuHeaderBuilder] may keep: the row the card grew out
/// of, its title turning bold and its chevron turning down as the card opens,
/// over a separator.
///
/// It fills the frame it is given, which the menu gives it from
/// [GlassMenuSubmenuHeaderDetails.element], and follows the details' frames
/// without a rebuild.
///
/// See also:
///
///  * [GlassMenuSubmenuHeaderDetails], what it draws.
///  * [GlassMenuSectionHeader], the header of a section.
class const GlassMenuSubmenuHeader({
  /// The header it draws.
  required final GlassMenuSubmenuHeaderDetails details,

  /// The header's look in place of the menu's
  /// ([GlassMenuSubmenuHeaderDetails.style]), over the theme's menu style and
  /// the defaults; null draws the menu's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default header for [details].
  this;

  bool get _rtl => details.textDirection == TextDirection.rtl;

  Rect _span(double start, double extent) {
    final Size(:width, :height) = details.element.rect.size;
    return Rect.fromLTWH(
      _rtl ? width - start - extent : start,
      0,
      extent,
      height,
    );
  }

  // The title as [placed] lays it out, in [role] and [base] and as opaque as
  // [opacity] has it: it keeps its lines as it moves.
  Widget _text(
    BuildContext context,
    MenuPlaced placed,
    GlassTextRole role,
    TextStyle base,
    Color color,
    double Function(GlassMenuSubmenuHeaderFrame frame) opacity,
  ) => menuDriven(
    details.frame,
    (now) => menuPlacement(
      _span(now.titleStart, placed.titleEnd - placed.titleStart),
    ),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: menuDriven(
        details.frame,
        (now) => Opacity(opacity: opacity(now)),
        child: menuText(
          context,
          details.entry.title,
          role,
          base,
          color,
          maxLines: placed.maxLines,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final look = GlassMenuStyleInternal.resolve(
      context,
      style ?? details.style,
    );
    final GlassMenuSubmenuHeaderDetails(
      :entry,
      :element,
      :row,
      :frame,
      :metrics,
    ) = details;
    final color = entry.destructive
        ? look.destructiveColor!
        : look.textStyle!.color!;
    final icon = entry.icon;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (element.imageCenter != null && icon != null)
          menuDriven(
            frame,
            (now) => menuPlacement(
              _span(
                now.imageCenter! - MenuLook.imageSlot / 2,
                MenuLook.imageSlot,
              ),
            ),
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(size: MenuLook.rowIconSize, color: color),
                child: icon,
              ),
            ),
          ),
        _text(
          context,
          row,
          MenuRowText.titleRole,
          look.textStyle!,
          color,
          (now) => 1 - now.boldness,
        ),
        _text(
          context,
          element,
          MenuRowText.headerRole,
          MenuRowText.headerStyle(look.textStyle!),
          color,
          (now) => now.boldness,
        ),
        PositionedDirectional(
          start: metrics.chevronCenter - metrics.chevronSize.longestSide / 2,
          width: metrics.chevronSize.longestSide,
          top: 0,
          bottom: 0,
          child: Center(
            child: Transform.flip(
              flipX: _rtl,
              child: menuDriven(
                frame,
                (now) => Transform.rotate(angle: now.chevronTurn * math.pi / 2),
                child: CustomPaint(
                  size: metrics.chevronSize,
                  painter: SubmenuChevronPainter(color: color),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: metrics.separatorInset,
          right: metrics.separatorInset,
          bottom: 0,
          height: 1,
          child: menuDriven(
            frame,
            (now) => Opacity(opacity: now.separatorOpacity),
            child: ColoredBox(color: look.separatorColor!),
          ),
        ),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('title', details.entry.title))
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      );
  }
}
