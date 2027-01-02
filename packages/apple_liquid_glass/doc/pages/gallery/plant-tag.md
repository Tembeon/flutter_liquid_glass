---
title: Plant tag
---

# Plant tag

A tooltip as the wooden tag of a plant, its point toward the thing it names. No glass anywhere.

*Recording: Three glass buttons in a row: a drop, scissors, a camera. Under each in turn a wooden tag appears with its point toward the button: Water, Prune the dry leaves, Add to the diary, each with its key.*

Nothing in this library has to be made of glass. The tag is light wood with dark ink, the same in
light and dark, and all of it is one painter behind two texts.

`GlassTooltip` waits until a mouse has rested on a control for half a second, then shows the hint under
it. In the clip a mouse goes from button to button. A touch shows none. `GlassTooltipStyle.builder`
gets the message and the shortcut, and returns what to show:

```dart
GlassTooltip(
  message: 'Prune the dry leaves',
  shortcut: const Text('P'),
  style: GlassTooltipStyle(
    builder: (context, details) => PlantTag(details: details),
  ),
  child: button,
)
```

## Worth taking

**Make room for the point in the padding.** The tag is 12 points taller at the top and at the bottom than
its board, and the point is painted on the side of the control. The tooltip measures one box and needs no
word about arrows.

**Point at the control, not up.** With no room below, a tooltip goes over its control, and near a side edge
of the window it slides inward. `details.anchor` says where the control lies from the tag through all of
it. The painter listens to it, so the point stays on a button that scrolls:

```dart
final at = pot.value.center;
final x = at.dx.clamp(board.left + 16, board.right - 16);
final (tip, foot, half) = at.dy < board.center.dy
    ? (0.0, board.top + 1, 9)
    : (size.height, board.bottom - 1, -9);
```

**Put the shapes in one path.** The board and the point overlap by a point in the same `Path`, so
they get one shadow with no seam where they meet:

```dart
canvas
  ..drawShadow(tag, const Color(0xFF000000), 3, false)
  ..drawPath(tag, Paint()..color = const Color(0xFFEBCB98));
```

**Style the shortcut from outside.** The app passes it as a widget. A `DefaultTextStyle` around it
sets the size and the color, and whatever the app gave still draws.

Keep this tag for a few words: its text stays on one line.

`example/lib/looks/plant_tag.dart`

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// A tooltip as the wooden tag of a plant, its point toward the pot.
///
/// A `GlassTooltipStyle.builder` hands it the [details]; the wait, the place
/// and the fade stay the tooltip's.
class const PlantTag({
  required final GlassTooltipDetails details,
  super.key,
}) extends StatelessWidget {
  static const _point = 12.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TagPainter(_point, pot: details.anchor),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, _point + 7, 14, _point + 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            details.message,
            style: DefaultTextStyle.of(context).style.copyWith(
              color: const Color(0xFF4A3018),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (details.shortcut case final shortcut?) ...[
            const SizedBox(width: 8),
            DefaultTextStyle.merge(
              style: const TextStyle(color: Color(0xFF9A7A52), fontSize: 12),
              child: shortcut,
            ),
          ],
        ],
      ),
    ),
  );
}

class _TagPainter(
  final double point, {
  required final ValueListenable<Rect> pot,
}) extends CustomPainter {
  this : super(repaint: pot.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final board = Rect.fromLTRB(0, point, size.width, size.height - point);
    final at = pot.value.center;
    final x = at.dx.clamp(board.left + 16, board.right - 16);
    final (tip, foot, half) = at.dy < board.center.dy
        ? (0.0, board.top + 1, 9)
        : (size.height, board.bottom - 1, -9);
    final tag = Path()
      ..addRRect(RRect.fromRectAndRadius(board, const Radius.circular(7)))
      ..addPolygon([
        Offset(x - half, foot),
        Offset(x, tip),
        Offset(x + half, foot),
      ], true);
    canvas
      ..drawShadow(tag, const Color(0xFF000000), 3, false)
      ..drawPath(tag, Paint()..color = const Color(0xFFEBCB98));
  }

  @override
  bool shouldRepaint(_TagPainter oldDelegate) =>
      point != oldDelegate.point || pot != oldDelegate.pot;
}
```

See also: [Tooltip](widgets/tooltip), [Seed packets](gallery/seed-packets), also made without
glass.
