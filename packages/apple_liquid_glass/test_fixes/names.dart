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
  GlassPopUpButton<int>(
    value: 0,
    menuChildren: entries,
    onChanged: null,
    builder: (context, details) => details.label,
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

GlassPickerColumn hours(ValueChanged<int> onChanged) =>
    GlassPickerColumn.builder(
      count: 24,
      value: 7,
      itemBuilder: (context, hour) => Text('$hour'),
      rowLabel: (hour) => '$hour',
      onChanged: onChanged,
    );

int rowsOf(GlassPickerColumn column) => column.count;

Widget still(List<GlassMenuEntry> entries) =>
    GlassMenuAnchor(menuChildren: entries, scalesOnPress: false);

bool scales(GlassMenuAnchor anchor) => anchor.scalesOnPress;

Widget clear(VoidCallback onPressed) => GlassClearButton.searchField(
  onPressed: onPressed,
  fill: const Color(0xFF8E8E93),
  cross: const Color(0xFFFFFFFF),
);

const pill = LiquidRoundedSuperellipse.capsule;

const menuMetrics = GlassMenuMetrics.standard;

const segmented = GlassSegmentedStyle(
  metrics: GlassSegmentedMetrics(height: 44, inset: 2, padding: 12),
);
final GlassSegmentedMetrics segmentedSize = GlassSegmentedMetrics.ios;

Widget range(ValueChanged<String> onChanged) => GlassSegmentedControl<String>(
  segments: const [GlassSegment(value: 'day', label: Text('Day'))],
  groupValue: 'day',
  onChanged: onChanged,
);

String? shownBy(GlassSegmentedControl<String> control) => control.groupValue;

Widget cover(MotionSource source, Route<void> Function() open) =>
    GlassZoomSource(
      source: source,
      onOpen: open,
      preview: true,
      child: const SizedBox(),
    );

bool opensItself(GlassZoomSource source) =>
    source.onOpen != null && !source.preview;

Widget current({required bool on}) =>
    GlassListRow(title: const Text('Inbox'), selected: on);

bool isCurrent(GlassListRow row) => row.selected;

Widget circle({required bool on}) => GlassListRowMark.multiselect(selected: on);

bool isPicked(GlassListRowMark mark) => mark.selected;

bool isPickedDay(GlassDatePickerDayDetails day) => day.selected || day.today;

bool isShownTab(GlassTabSidebarRowDetails row) => row.selected;

Widget folder(VoidCallback open) =>
    MotionDropTarget<String>(opens: open, child: const SizedBox());

VoidCallback? openerOf(MotionDropTarget<String> target) => target.opens;

Widget card(WidgetBuilder lifted) => MotionDragSource<String>(
  item: 'card',
  preview: lifted,
  child: const SizedBox(),
);

WidgetBuilder? liftedOf(MotionDragSource<String> source) => source.preview;

const nod = WiggleSymbolEffect(horizontal: false);
const shake = WiggleSymbolEffect(horizontal: true);

GlassListDrag<String> listDrag(GlassListDrag<String> drag) =>
    GlassListDrag(label: drag.label, onDrop: drag.onDrop);

Widget dragRows(SliverMotionDragList<String> rows) => SliverMotionDragList<String>(
  items: rows.items,
  itemBuilder: rows.itemBuilder,
  label: rows.label,
);

Widget dragLayout(MotionDragLayout<String> layout) => MotionDragLayout<String>(
  items: layout.items,
  itemBuilder: layout.itemBuilder,
  delegate: layout.delegate,
  label: layout.label,
);

Widget bin(MotionDropTarget<String> bin, ValueChanged<MotionDrop<String>> drop) =>
    MotionDropTarget<String>(label: bin.label ?? 'Bin', onDrop: drop);

GlassTabDrop<String> tabDrop(GlassTabDrop<String> drop) =>
    GlassTabDrop(label: drop.label, onDrop: drop.onDrop);
