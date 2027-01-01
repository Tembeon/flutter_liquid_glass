import 'dart:ui';

import 'package:apple_liquid_glass/motion_laws.dart';

const GlassPartnerTuning partner = GlassPartnerTuning.toolbar;

GlassPress? press;
ContextHold? hold;
SmallLens? lens;
SegmentHighlight? segment;
ListRowHighlight? row;

PopoverArrowDirection? side;
MenuMetrics? menuMetrics;
GlassScrollIndicatorStyle? shade;

const third = GlassDimensionRange(
  minimum: GlassDimension.absolute(200),
  maximum: GlassDimension.absolute(400),
);

List<GlassDimension> ends(GlassDimensionRange range) => [
  range.minimum,
  range.maximum,
];

void lift(MenuMotion motion, double t, Offset at) =>
    motion.releaseBeforeOpen(t, at);

void sidebar(TabSidebarMotion motion, double t) => motion
  ..jump(t, toSidebar: false, beside: false)
  ..morph(t, toSidebar: true, beside: true);
