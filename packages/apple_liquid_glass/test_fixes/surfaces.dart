import 'package:apple_liquid_glass/liquid.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';

Widget band(GlassScrollEdgeDetails details) =>
    ScrollEdgeBand(details: details, paint: const SizedBox());

ScrollEdgeMasked masked(GlassScrollEdgeMask mask, Widget child) =>
    ScrollEdgeMasked(mask: mask, child: child);

RenderScrollEdge? edge;

RenderScrollEdgeMasked? content;

Widget bent(GlassSurfaceDetails details, Widget child) =>
    LiquidLensContent(details: details, child: child);
