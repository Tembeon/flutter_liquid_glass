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
