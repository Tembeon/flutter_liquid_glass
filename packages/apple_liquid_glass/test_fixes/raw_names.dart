import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';

Widget wheel(ValueChanged<int> onChanged) => RawGlassWheel(
  count: 12,
  value: 4,
  animatesValue: true,
  rowBuilder: (context, row) => Text('$row'),
  onChanged: onChanged,
);

int rowsOf(RawGlassWheel wheel) => wheel.count;

bool turns(RawGlassWheel wheel) => wheel.animatesValue;

Widget bubble(
  RawGlassPopover shown,
  GlassPopoverGlassBuilder draw,
) => RawGlassPopover(
  anchor: shown.anchor,
  motion: shown.motion,
  glassBuilder: draw,
  child: shown.child,
);

GlassPopoverGlassBuilder drawnBy(RawGlassPopover popover) =>
    popover.glassBuilder;

Widget row({required bool on}) => RawGlassListRow(
  selected: on,
  highlighted: on,
  builder: (context, details) => const SizedBox(),
);

bool stands(RawGlassListRow row) => row.selected || row.highlighted;

Widget oneOpen(Widget list) => SwipeGroup(child: list);

String? told(BuildContext context) => RawTooltipScope.maybeOf(context)?.message;

abstract class Dial extends State<StatefulWidget> with RawTooltipClaim {}
