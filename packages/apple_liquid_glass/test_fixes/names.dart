import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

List<Widget> menus(List<GlassMenuEntry> entries, Widget child) => [
  GlassMenuAnchor(menuChildren: entries, order: GlassMenuOrder.fixed),
  GlassContextMenu(
    menuChildren: entries,
    order: GlassMenuOrder.fixed,
    child: child,
  ),
  GlassPopUpButton<int>(
    value: 0,
    menuChildren: entries,
    onChanged: null,
    order: GlassMenuOrder.fixed,
  ),
];

GlassMenuOrder orderOf(GlassMenuAnchor anchor) => anchor.order;

List<GlassBarItem> barItems({required bool on}) => [
  GlassBarButton(label: const Text('Filter'), selected: on),
  GlassBarButton.prominent(label: const Text('Filter'), selected: on),
  GlassBarItem(label: const Text('Filter'), selected: on),
  GlassBarItem.prominent(label: const Text('Filter'), selected: on),
];

bool isOn(GlassBarButton button) => button.selected;

const sidebar = GlassWidthRange(minimum: 200, preferred: 280, maximum: 400);
const half = GlassWidthRange.fraction(0.5, minimum: 200, maximum: 400);

double spread(GlassWidthRange range) => range.maximum - range.minimum;

Widget columns(Widget list, Widget detail) => GlassSplitView(
  primary: list,
  secondary: detail,
  minimumSecondaryWidth: GlassSplitView.defaultMinimumSecondaryWidth,
);

GlassSplitViewMode modeOf(GlassEnvironment environment) =>
    GlassSplitViewMode.automatic(environment, 900, minimumSecondaryWidth: 400);

const tabs = [
  GlassTabLayout.sidebar(minimumContentWidth: 300),
  GlassTabLayout.sidebar(
    minimumContentWidth: GlassTabLayout.defaultMinimumContentWidth,
  ),
];

const policies = [
  GlassTabLayoutPolicy.automatic(minimumContentWidth: 300),
  GlassTabLayoutPolicy.desktop(minimumContentWidth: 300),
];

double? narrowest(GlassTabSidebar bar) => bar.minimumWidth;

const toastMetrics = GlassToastMetrics(radius: 16);
const tooltipMetrics = GlassTooltipMetrics(radius: 6);

List<Object> squarer(GlassToastMetrics toast, GlassTooltipMetrics tooltip) => [
  toast.copyWith(radius: toast.radius / 2),
  tooltip.copyWith(radius: tooltip.radius / 2),
];
