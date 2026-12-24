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
