import 'package:apple_liquid_glass/widgets.dart';
import 'package:flutter/widgets.dart';

BorderRadius fieldCorners() => BorderRadius.circular(GlassTextField.radius);

double fieldHeight() => GlassTextField.height;

Widget toaster(Widget app) => GlassToaster(maxShownCount: 2, child: app);

Object listState() => GlassTabListState(width: 300, shown: false);

GlassTabListState? noListState() => null;

Object tabPage() => GlassTabPage(title: 'About', child: const SizedBox());

List<GlassTabPage> tabPages() => [];

GlassTabListMode listMode() => GlassTabListMode.stacked;

Object besideMode() => GlassTabListMode.beside;

Widget searchTabBar(GlassSearchController search) => GlassTabBar(
  destinations: const [],
  selectedIndex: 0,
  onDestinationSelected: null,
  searchController: search,
);

Widget actionTabBar(GlassTabBarAction action) => GlassTabBar(
  destinations: const [],
  selectedIndex: 0,
  onDestinationSelected: null,
  action: action,
);

Widget customTabBar() => GlassTabBar(
  destinations: const [],
  selectedIndex: 0,
  onDestinationSelected: null,
  trailingBuilder: (context, details) => const SizedBox(),
);

Widget tintedSplit() => GlassSplitView(
  primary: const SizedBox(),
  secondary: const SizedBox(),
  primaryBackgroundColor: const Color(0xFF00AA00),
);

Future<void> sheet(BuildContext context) =>
    showGlassSheet<void>(context, builder: (context) => const SizedBox());

Route<void> sheetRoute(BuildContext context) => glassSheetRoute<void>(
  context,
  detents: const [GlassSheetDetent.medium],
  builder: (context) => const SizedBox(),
);

Future<void> alert(State<StatefulWidget> state) =>
    showGlassAlert(state.context, title: const Text('Delete?'));

Route<void> alertRoute(BuildContext context) =>
    glassAlertRoute(context, title: const Text('Delete?'));

Future<void> actionSheet(BuildContext context) => showGlassActionSheet(
  context,
  actions: const [GlassAlertAction.cancel(child: Text('Cancel'))],
);

Route<void> actionSheetRoute(BuildContext context) =>
    glassActionSheetRoute(context);

Future<void> fullScreen(BuildContext context) =>
    showGlassFullScreen<void>(context, builder: (context) => const SizedBox());

Future<void> popover(BuildContext context, GlassAnchor anchor) =>
    showGlassPopover<void>(
      context,
      anchor: anchor,
      builder: (context) => const SizedBox(),
    );

Route<void> popoverRoute(BuildContext context, GlassAnchor anchor) =>
    glassPopoverRoute<void>(
      context,
      anchor: anchor,
      builder: (context) => const SizedBox(),
    );

Object splitState() => GlassSplitViewState(width: 300, shown: false);

GlassTab tab(VoidCallback reselect) => GlassTab(
  id: 'inbox',
  icon: const SizedBox(),
  label: const Text('Inbox'),
  builder: (context) => const SizedBox(),
  detailPlaceholder: (context) => const Text('Nothing open'),
  onReselect: reselect,
);

Object? tabReselect(GlassTab tab) => tab.onReselect;

Object? tabPlaceholder(GlassTab tab) => tab.detailPlaceholder;

Widget sheetDragHandle(GlassSheetGrabberDetails details) =>
    GlassSheetGrabber(details: details);

GlassSheetGrabberBuilder? sheetDragHandleBuilder(GlassSheetStyle style) =>
    style.grabberBuilder;

GlassSheetStyle sheetStyle(GlassSheetGrabberBuilder builder) =>
    GlassSheetStyle(grabberBuilder: builder).copyWith(grabberBuilder: builder);

GlassSheetBackgroundDetails sheetBackground(GlassSheetBackgroundDetails details) =>
    GlassSheetBackgroundDetails(
      frame: details.frame,
      fill: details.fill,
      placement: details.placement,
      style: details.style,
    );

Widget swipeRow(Widget row) =>
    GlassSwipeActions(trailing: const [], fullSwipe: false, child: row);

bool swipesFully(GlassSwipeActions actions) => actions.fullSwipe;
