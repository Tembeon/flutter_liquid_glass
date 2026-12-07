import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/widgets.dart';

/// One choice of a [GlassPopUpButton].
///
/// See also:
///
///  * [GlassPopUpButton], which shows items.
///  * [GlassMenuItem], a row of any menu.
@immutable
class const GlassPopUpItem<T>({
  /// What the choice stands for.
  required final T value,

  /// What the menu row and, once chosen, the button show.
  required final String title,

  /// The row's icon, or null for none.
  final Widget? icon,

  /// Whether the row can be chosen.
  final bool enabled = true,
}) {
  /// Creates a choice of [value], shown as [title].
  this;
}

/// Builds the button of a [GlassPopUpButton] from [details]: its label and
/// what opens the menu.
typedef GlassPopUpButtonBuilder = Widget Function(
  BuildContext context,
  GlassPopUpButtonDetails details,
);

/// What a [GlassPopUpButtonBuilder] builds the button from.
///
/// See also:
///
///  * [GlassPopUpButtonBuilder], which gets them.
///  * [GlassPopUpButton], which fills them in.
@immutable
final class const GlassPopUpButtonDetails({
  /// Opens the menu, or null while the button is disabled.
  required final VoidCallback? onPressed,

  /// The chosen value's title with the pop-up chevrons.
  required final Widget label,
}) {
  /// Describes a button showing [label] that [onPressed] opens.
  this;
}

/// A button that shows its chosen value and opens a menu of the others.
///
/// UIKit: `UIButton` with a `menu`, `showsMenuAsPrimaryAction` and
/// `changesSelectionAsPrimaryAction`. SwiftUI: `Picker` in the `.menu`
/// style. Flutter: `DropdownButton`.
///
/// ```dart
/// GlassPopUpButton<String>(
///   value: sort,
///   items: const [
///     GlassPopUpItem(value: 'name', title: 'Name'),
///     GlassPopUpItem(value: 'date', title: 'Date'),
///   ],
///   onChanged: (value) => setState(() => sort = value),
/// )
/// ```
///
/// The button shows the chosen item's title and, 4 points after it, UIKit's
/// up and down chevrons, 12.33 by 14.67: two strokes 8.67 wide, 5 tall,
/// in the label's color. A tap opens a [GlassMenuAnchor] menu of [items],
/// the chosen one checked, and a row chosen calls [onChanged]. [builder]
/// gives the button, a glass [GlassButton] by default:
/// `(context, onPressed, label) => GlassButton.gray(onPressed: onPressed,
/// child: label)` for UIKit's gray one. A null [onChanged] disables it.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the chevrons' box, ink and
/// place, on gray and glass pop-up buttons (button passport, "Pop-up
/// chevrons").
///
/// See also:
///
///  * [GlassMenuAnchor], which opens its menu.
///  * `GlassPicker`, wheels that pick a value in place.
///  * `DropdownButton`, Flutter's button with a menu of values.
class const GlassPopUpButton<T>({
  /// The chosen value; the item that holds it shows on the button.
  required final T value,

  /// The choices, in the menu's order.
  required final List<GlassPopUpItem<T>> items,

  /// Called with the value of a row chosen from the menu; null disables
  /// the button.
  required final ValueChanged<T>? onChanged,

  /// Builds the button around its label, or null for a [GlassButton].
  final GlassPopUpButtonBuilder? builder,

  /// The look of the menu this button opens, over the theme's [GlassMenuStyle].
  final GlassMenuStyle? style,

  /// The order of the menu's items when opening upward or downward.
  final GlassMenuOrder order = GlassMenuOrder.automatic,

  /// Opens and closes the button's menu from code, or null.
  final GlassMenuController? controller,

  /// What the menu is called for screen readers, or null for the button's
  /// label.
  final String? semanticLabel,
  super.key,
}) extends StatelessWidget {
  /// Creates a pop-up button showing the item of [value].
  this;

  @override
  Widget build(BuildContext context) {
    final chosen = items.where((item) => item.value == value).firstOrNull;
    final onChanged = this.onChanged;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(chosen?.title ?? '', maxLines: 1)),
        const SizedBox(width: _PopUpChevrons.gap),
        const _PopUpChevrons(),
      ],
    );
    final build =
        builder ??
        (context, details) =>
            GlassButton(onPressed: details.onPressed, child: details.label);
    return GlassMenuAnchor(
      controller: controller,
      style: style,
      order: order,
      semanticLabel: semanticLabel,
      enabled: onChanged != null,
      menuChildren: [
        for (final item in items)
          GlassMenuItem(
            title: item.title,
            icon: item.icon,
            enabled: item.enabled,
            state: item.value == value
                ? GlassMenuItemState.on
                : GlassMenuItemState.off,
            onPressed: onChanged == null ? null : () => onChanged(item.value),
          ),
      ],
      builder: (context, controller, _) => build(
        context,
        GlassPopUpButtonDetails(
          onPressed: onChanged == null ? null : controller.open,
          label: label,
        ),
      ),
    );
  }
}

/// UIKit's `chevron.up.chevron.down` of a pop-up button: two chevrons 8.67
/// wide and 5 tall in a 12.33 by 14.67 box, 1.67 in from its leading side,
/// the upper from 1 point down, the lower from 8.67 (screenshot of the iOS
/// 27.2 simulator at 3x).
class const _PopUpChevrons() extends StatelessWidget {
  static const double gap = 4;
  static const Size size = Size(12.33, 14.67);

  @override
  Widget build(BuildContext context) {
    final color =
        IconTheme.of(context).color ??
        DefaultTextStyle.of(context).style.color ??
        GlassDynamicColor.resolve(GlassColors.label, context);
    return ExcludeSemantics(
      child: CustomPaint(size: size, painter: _ChevronsPainter(color)),
    );
  }
}

class _ChevronsPainter(final Color color) extends CustomPainter {
  static const double _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    const half = _stroke / 2;
    const left = 1.67 + half;
    const right = 1.67 + 8.67 - half;
    const middle = 1.67 + 8.67 / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        Path()
          ..moveTo(left, 6 - half)
          ..lineTo(middle, 1 + half)
          ..lineTo(right, 6 - half),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(left, 8.67 + half)
          ..lineTo(middle, 13.67 - half)
          ..lineTo(right, 8.67 + half),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ChevronsPainter oldDelegate) =>
      oldDelegate.color != color;
}
