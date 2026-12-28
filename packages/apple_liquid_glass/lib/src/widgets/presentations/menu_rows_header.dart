import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_parts.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How bold a card header's title is, how far its chevron has turned and
/// the opacity of its separator, each from 0 to 1.
@internal
typedef MenuHeaderValues = ({double bold, double turn, double separator});

/// Where a card header's glyph is centered, null where it has none, and its
/// title starts, from the leading edge.
@internal
typedef MenuHeaderColumns = ({double? image, double title});

/// The header of a submenu card: the row it grew out of, its title
/// turning bold and its chevron turning down as the card opens, each read
/// again on every frame of [frames]. A style's header builder draws section
/// headers only.
@internal
class const MenuCardHeader({
  /// The frames on which the header reads [columns] and [values] again.
  required final MotionSelection<Object?> frames,

  /// The header as the card's layout places it.
  required final MenuPlaced header,

  /// The row it grew out of, whose title it draws until its own is bold.
  required final MenuPlaced row,

  /// The header's columns now, on their way from the row's to its own.
  required final MenuHeaderColumns Function() columns,

  /// The header's moving values now.
  required final MenuHeaderValues Function() values,

  /// The colors.
  required final GlassMenuStyle style,

  /// The card's width.
  required final double width,

  /// The menu's entries and their state.
  required final MenuContent content,
  super.key,
}) extends StatelessWidget {
  /// Creates the header [header] of a card.
  this;

  Color get _title => switch (header.entry) {
    GlassSubmenu(destructive: true) => style.destructiveColor!,
    _ => style.textStyle!.color!,
  };

  // The title as [placed] lays it out, in [role] and [base] and as opaque as
  // [opacity] has it: it keeps its lines as it moves.
  Widget _text(
    BuildContext context,
    MenuPlaced placed,
    GlassTextRole role,
    TextStyle base,
    ValueGetter<double> opacity,
  ) => menuDriven(
    frames,
    (_) => menuPlacement(
      _span(
        columns().title,
        placed.titleEnd - placed.titleStart,
        header.rect.height,
        content.rtl,
      ),
    ),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: menuDriven(
        frames,
        (_) => Opacity(opacity: opacity()),
        child: menuText(
          context,
          header.title ?? '',
          role,
          base,
          _title,
          maxLines: placed.maxLines,
        ),
      ),
    ),
  );

  Rect _span(double start, double extent, double height, bool rtl) =>
      Rect.fromLTWH(rtl ? width - start - extent : start, 0, extent, height);

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final entry = header.entry;
    final icon = entry is GlassSubmenu ? entry.icon : null;
    final rtl = content.rtl;
    final metrics = content.metrics;
    final height = header.rect.height;
    return Positioned.fromRect(
      rect: header.rect,
      // The header is the back target, described by its zone.
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (header.imageCenter != null && icon != null)
              menuDriven(
                frames,
                (_) => menuPlacement(
                  _span(
                    columns().image! - MenuLook.imageSlot / 2,
                    MenuLook.imageSlot,
                    height,
                    rtl,
                  ),
                ),
                child: Center(
                  child: IconTheme.merge(
                    data: IconThemeData(
                      size: MenuLook.rowIconSize,
                      color: _title,
                    ),
                    child: icon,
                  ),
                ),
              ),
            _text(
              context,
              row,
              MenuLook.titleRole,
              style.textStyle!,
              () => 1 - values().bold,
            ),
            _text(
              context,
              header,
              MenuLook.headerRole,
              MenuLook.headerStyle(style.textStyle!),
              () => values().bold,
            ),
            PositionedDirectional(
              start:
                  metrics.chevronCenter - metrics.chevronSize.longestSide / 2,
              width: metrics.chevronSize.longestSide,
              top: 0,
              bottom: 0,
              child: Center(
                child: Transform.flip(
                  flipX: rtl,
                  child: menuDriven(
                    frames,
                    (_) => Transform.rotate(
                      angle: values().turn * math.pi / 2,
                    ),
                    child: CustomPaint(
                      size: metrics.chevronSize,
                      painter: SubmenuChevronPainter(color: _title),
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
                frames,
                (_) => Opacity(opacity: values().separator),
                child: ColoredBox(color: style.separatorColor!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
