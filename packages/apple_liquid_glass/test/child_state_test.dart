import 'dart:async';
import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show unlikeNew;
import 'support/api_listing.dart';
import 'support/child_state_cases.dart';
import 'support/windows.dart';

part 'child_state_test.g.dart';

/// What an app gives a widget, whose State is to live through every change of
/// what lies around it: its text, its scroll offset, its focus and its open
/// menu are lost with it.
class const _Child() extends StatefulWidget {
  @override
  State<_Child> createState() => _ChildState();
}

class _ChildState() extends State<_Child> {
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'child',
    container: true,
    child: const SizedBox(
      width: 40,
      height: 20,
      // What a style around it shows in: text and an icon.
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Text('a'),
            Positioned(left: 20, child: Icon(IconData(0x41))),
          ],
        ),
      ),
    ),
  );
}

const _child = _Child();
const _other = Text('Other');
const _red = Color(0xFFFF0000);

/// A widget around [_child], with and without the one thing that changes.
typedef _Change = Widget Function({required bool on});

void _nothing() {}

Route<void> _route() => GlassPageRoute<void>(builder: (_) => _other);

const _menu = [GlassMenuItem(title: 'Copy', onPressed: _nothing)];
final _source = MotionSource();
final _scroll = ScrollController();
final _half = ValueNotifier<double>(0.5);
final _frame = ValueNotifier(const GlassFrame());

GlassListRow _deletable({Widget? leading, Widget? title}) => GlassListRow(
  leading: leading,
  title: title,
  onPressed: _nothing,
  accessories: const [GlassListAccessory.delete(onPressed: _nothing)],
);

List<GlassTab> _tabs({int count = 2}) => [
  for (var i = 0; i < count; i++)
    GlassTab(
      id: '$i',
      icon: Text('$i'),
      label: Text('Tab $i'),
      builder: (context) => i == 0 ? _child : _other,
    ),
];

/// The changes an app makes around a child it keeps, by the widget that holds
/// the child.
final Map<String, Map<String, _Change>> _changes = {
  'GlassButton': {
    'enabled': ({required on}) =>
        GlassButton(onPressed: on ? _nothing : null, child: _child),
    'selected': ({required on}) =>
        GlassButton(onPressed: _nothing, isSelected: on, child: _child),
    'loading': ({required on}) =>
        GlassButton(onPressed: _nothing, loading: on, child: _child),
    'subtitle': ({required on}) => GlassButton(
      onPressed: _nothing,
      subtitle: on ? _other : null,
      child: _child,
    ),
  },
  'GlassClip': {
    'the kind of its shape': ({required on}) => GlassClip(
      shape: on
          ? const LiquidOval()
          : const LiquidRoundedSuperellipse(radius: 8),
      child: _child,
    ),
    'live': ({required on}) => on
        ? GlassClip.live(frame: _frame, child: _child)
        : const GlassClip(
            shape: LiquidRoundedRectangle(radius: 8),
            child: _child,
          ),
  },
  'GlassContainer': {
    'spacing': ({required on}) =>
        GlassContainer(spacing: on ? 20 : null, child: _child),
  },
  'GlassContentScroll': {
    'indicators': ({required on}) => GlassContentScroll(
      showsIndicators: on,
      child: ListView(children: const [_child]),
    ),
    'edge effect': ({required on}) => GlassContentScroll(
      edgeEffects: GlassScrollEdgeEffects(
        top: on
            ? GlassScrollEdgeEffect.hidden
            : GlassScrollEdgeEffect.automatic,
      ),
      child: ListView(children: const [_child]),
    ),
    'keyboard dismiss behavior': ({required on}) => GlassContentScroll(
      keyboardDismissBehavior: on
          ? GlassKeyboardDismissBehavior.interactive
          : GlassKeyboardDismissBehavior.manual,
      child: ListView(children: const [_child]),
    ),
  },
  'GlassContextMenu': {
    'enabled': ({required on}) =>
        GlassContextMenu(enabled: on, menuChildren: _menu, child: _child),
    'a preview to press': ({required on}) => GlassContextMenu(
      onPreviewPressed: on ? (_) {} : null,
      menuChildren: _menu,
      child: _child,
    ),
  },
  'GlassEnvironmentOverride': {
    'size class': ({required on}) => GlassEnvironmentOverride(
      horizontalSizeClass: on ? GlassSizeClass.regular : null,
      child: _child,
    ),
  },
  'GlassIsland': {
    'union': ({required on}) => GlassContainer(
      child: Row(
        children: [
          GlassIsland(id: 'a', union: on ? 'both' : null, child: _child),
          GlassIsland(id: 'b', union: on ? 'both' : null, child: _other),
        ],
      ),
    ),
    'interactive': ({required on}) => GlassContainer(
      child: GlassIsland(id: 'a', interactive: on, child: _child),
    ),
    'id': ({required on}) => GlassContainer(
      child: GlassIsland(id: on ? 'a' : 'b', child: _child),
    ),
  },
  'GlassListContextMenu': {
    'primary action': ({required on}) => GlassListContextMenu<int>(
      menuBuilder: (context, ids) => _menu,
      onPrimaryAction: on ? (_) {} : null,
      child: GlassListSection(
        ids: const [1],
        children: const [GlassListRow(title: _child)],
      ),
    ),
  },
  'GlassListEditing': {
    'editing': ({required on}) => GlassListEditing<int>(
      editing: on,
      child: GlassListSection(children: [_deletable(title: _child)]),
    ),
    'editing, a leading image': ({required on}) => GlassListEditing<int>(
      editing: on,
      child: GlassListSection(
        children: [_deletable(leading: _child, title: _other)],
      ),
    ),
  },
  'GlassListRow': {
    'onPressed': ({required on}) =>
        GlassListRow(title: _child, onPressed: on ? _nothing : null),
    'enabled': ({required on}) =>
        GlassListRow(title: _child, enabled: on, onPressed: _nothing),
    'selected': ({required on}) => GlassListRow(title: _child, isSelected: on),
    'subtitle': ({required on}) =>
        GlassListRow(title: _child, subtitle: on ? _other : null),
    'leading': ({required on}) =>
        GlassListRow(title: _child, leading: on ? _other : null),
    'detail': ({required on}) =>
        GlassListRow(title: _child, detail: on ? _other : null),
    'accessory': ({required on}) => GlassListRow(
      title: _child,
      accessories: [if (on) const GlassListAccessory.disclosureIndicator()],
    ),
    'delete accessory': ({required on}) => GlassListRow(
      title: _child,
      accessories: [
        if (on) const GlassListAccessory.delete(onPressed: _nothing),
      ],
    ),
    "an accessory's child": ({required on}) => GlassListRow(
      title: _other,
      onPressed: on ? _nothing : null,
      detail: on ? _other : null,
      accessories: const [GlassListAccessory.custom(_child)],
    ),
  },
  'GlassMenuAnchor': {
    'enabled': ({required on}) =>
        GlassMenuAnchor(enabled: on, menuChildren: _menu, child: _child),
  },
  'GlassPageScaffold': {
    'navigation bar': ({required on}) => GlassPageScaffold(
      navigationBar: on ? const GlassNavigationBar(title: _other) : null,
      child: _child,
    ),
    'toolbar': ({required on}) => GlassPageScaffold(
      toolbar: on
          ? const GlassToolbar(
              items: [GlassBarItem(icon: _other, onPressed: _nothing)],
            )
          : null,
      child: _child,
    ),
    'keyboard': ({required on}) =>
        GlassPageScaffold(resizeToAvoidBottomInset: on, child: _child),
  },
  'GlassPane': {
    'sides': ({required on}) => GlassPane(left: on, top: on, child: _child),
  },
  'GlassScope': {
    'theme': ({required on}) => GlassScope(
      renderer: const FlatGlassRenderer(),
      theme: GlassThemeData(fontFamily: on ? 'Ahem' : null),
      child: _child,
    ),
    'traits': ({required on}) => GlassScope(
      renderer: const FlatGlassRenderer(),
      traits: GlassTraitsOverrideData(
        brightness: on ? Brightness.dark : null,
        reduceMotion: on ? true : null,
        reduceTransparency: on ? true : null,
      ),
      child: _child,
    ),
  },
  'GlassScrollIndicator': {
    'insets': ({required on}) => GlassScrollIndicator(
      controller: _scroll,
      insets: on ? const EdgeInsets.all(4) : EdgeInsets.zero,
      child: ListView(controller: _scroll, children: const [_child]),
    ),
  },
  'GlassSurface': {
    'outline': ({required on}) => GlassSurface(
      outline: on ? const StadiumBorder() : null,
      child: _child,
    ),
    'interactive': ({required on}) => on
        ? const GlassSurface.interactive(child: _child)
        : const GlassSurface(child: _child),
    'glass': ({required on}) => GlassSurface(
      glass: Glass.regular(tint: on ? _red : null),
      child: _child,
    ),
  },
  'GlassSwipeActions': {
    'actions': ({required on}) => GlassSwipeActions(
      trailing: [
        if (on) const GlassSwipeAction(title: 'Delete', onPressed: _nothing),
      ],
      child: _child,
    ),
  },
  'GlassTheme': {
    'tint': ({required on}) => GlassTheme(
      data: GlassThemeData(primaryColor: on ? _red : null),
      child: _child,
    ),
    'font': ({required on}) => GlassTheme(
      data: GlassThemeData(fontFamily: on ? 'Ahem' : null),
      child: _child,
    ),
    'label color': ({required on}) => GlassTheme(
      data: GlassThemeData(
        colorScheme: on ? const GlassColorScheme(label: _red) : null,
      ),
      child: _child,
    ),
  },
  'GlassTintAdjustment': {
    'mode': ({required on}) => GlassTintAdjustment(
      mode: on
          ? GlassTintAdjustmentMode.dimmed
          : GlassTintAdjustmentMode.normal,
      child: _child,
    ),
  },
  'GlassTooltip': {
    'shortcut': ({required on}) => GlassTooltip(
      message: 'Copy',
      shortcut: on ? _other : null,
      child: _child,
    ),
  },
  'GlassTraitsOverride': {
    'every trait': ({required on}) => GlassTraitsOverride(
      data: on
          ? const GlassTraitsOverrideData(
              brightness: Brightness.dark,
              interfaceLevel: GlassInterfaceLevel.elevated,
              highContrast: true,
              reduceMotion: true,
              reduceTransparency: true,
            )
          : const GlassTraitsOverrideData(),
      child: _child,
    ),
  },
  'GlassVibrantFill': {
    'vibrancy': ({required on}) => GlassVibrantFill(
      color: _red,
      vibrancy: on ? const GlassVibrancy(light: 1, dark: 1) : null,
      strength: on ? _half : null,
      child: _child,
    ),
  },
  'GlassMaterialScope': {
    'Reduce Transparency over a page on glass': ({required on}) =>
        GlassMaterialScope(
          glass: _half,
          child: GlassTraitsOverride(
            data: GlassTraitsOverrideData(reduceTransparency: on ? true : null),
            child: const GlassPageScaffold(child: _child),
          ),
        ),
  },
  'GlassZoomSource': {
    'preview': ({required on}) =>
        GlassZoomSource(source: _source, isPreview: on, child: _child),
    'pullToOpen': ({required on}) => GlassZoomSource(
      source: _source,
      pullToOpen: on ? AxisDirection.up : null,
      openRoute: on ? _route : null,
      child: _child,
    ),
  },
  'InputRegion': {
    'interactions': ({required on}) => InputRegion(
      interactions: [if (on) PressInteraction()],
      enabled: on,
      child: _child,
    ),
  },
  'InputZones': {
    'zones': ({required on}) => InputZones<int>(
      zones: [
        if (on) const InputZone(id: 0),
      ],
      frameOf: (_) => null,
      frames: _half,
      excludeChildSemantics: !on,
      child: _child,
    ),
  },
  'MotionContentTransition': {
    'transition': ({required on}) => MotionContentTransition(
      transition: on
          ? const ContentTransition.scale()
          : const ContentTransition.blurReplace(),
      child: _child,
    ),
  },
  'MotionDriven': {
    'what its template returns': ({required on}) => MotionDriven(
      template: () => Padding(padding: EdgeInsets.all(on ? 8 : 0)),
      child: _child,
    ),
  },
  'MotionHapticScope': {
    'enabled': ({required on}) => MotionHapticScope(enabled: on, child: _child),
  },
  'MotionIdle': {
    'moving': ({required on}) => MotionIdle(
      keyframes: MotionKeyframes(
        duration: on ? 1 : 0.5,
        autoreverses: true,
        stops: const [
          KeyframeStop(0, MotionPose.identity),
          KeyframeStop(1, MotionPose(opacity: 0.4)),
        ],
      ),
      active: on,
      child: _child,
    ),
  },
  'MotionPosed': {
    'pose': ({required on}) => MotionPosed(
      pose: on ? const MotionPose(rotation: 1) : MotionPose.identity,
      from: on ? const MotionPose(opacity: 0) : null,
      hitPolicy: on ? MotionHitPolicy.model : MotionHitPolicy.drawn,
      child: _child,
    ),
  },
  'MotionReaction': {
    'trigger': ({required on}) => MotionReaction(
      trigger: on,
      effect: const WiggleSymbolEffect(),
      child: _child,
    ),
    'keyframes in place of an effect': ({required on}) => on
        ? const MotionReaction(
            trigger: 0,
            effect: BounceSymbolEffect(),
            child: _child,
          )
        : const MotionReaction.keyframes(
            trigger: 0,
            keyframes: MotionKeyframes(
              duration: 1,
              stops: [
                KeyframeStop(0, MotionPose.identity),
                KeyframeStop(1, MotionPose.identity),
              ],
            ),
            child: _child,
          ),
  },
  'GlassLoupe': {
    'open': ({required on}) => GlassLoupe(
      at: const AlwaysStoppedAnimation(Offset(20, 10)),
      open: AlwaysStoppedAnimation(on ? 1 : 0),
      child: _child,
    ),
  },
  'MotionSize': {
    'clip': ({required on}) => MotionSize(
      clipBehavior: on ? Clip.none : Clip.hardEdge,
      child: _child,
    ),
  },
  'MotionTraitsOverride': {
    'reduce motion': ({required on}) =>
        MotionTraitsOverride(reduceMotion: on ? true : null, child: _child),
  },
  'MotionTransition': {
    'values': ({required on}) => MotionTransition(
      opacity: on ? _half : null,
      scale: on ? _half : null,
      blur: on ? _half : null,
      child: _child,
    ),
  },
  'MotionValueBuilder': {
    'value': ({required on}) => MotionValueBuilder<double>(
      value: on ? 1 : 0,
      builder: (context, value, child) =>
          Opacity(opacity: value.value.clamp(0, 1), child: child),
      child: _child,
    ),
  },
};

/// The changes around what a widget takes under another name than `child`.
final Map<String, _Change> _parts = {
  for (final layout in GlassListLayout.values)
    for (final ids in [false, true]) ...{
      'GlassListSection ${layout.name}${ids ? ' with ids' : ''}, a row after':
          ({required on}) => GlassListSection(
            layout: layout,
            ids: ids ? ['a', if (on) 'b'] : null,
            children: [
              const GlassListRow(title: _child),
              if (on) const GlassListRow(title: _other),
            ],
          ),
      'GlassListSection ${layout.name}${ids ? ' with ids' : ''}, a footer':
          ({required on}) => GlassListSection(
            layout: layout,
            ids: ids ? ['a'] : null,
            footer: on ? _other : null,
            children: const [GlassListRow(title: _child)],
          ),
    },
  for (final layout in GlassListLayout.values)
    'GlassListSection ${layout.name}, a row before': ({required on}) =>
        GlassListSection(
          layout: layout,
          ids: [if (on) 'b', 'a'],
          children: [
            if (on) const GlassListRow(title: _other),
            const GlassListRow(title: _child),
          ],
        ),
  'GlassListSection, separators': ({required on}) => GlassListSection(
    showsSeparators: on,
    children: const [
      GlassListRow(title: _child),
      GlassListRow(title: _other),
    ],
  ),
  'GlassListSection, reordering': ({required on}) => GlassListSection(
    ids: const [1, 2],
    onReorderItem: on ? (from, to) {} : null,
    children: const [
      GlassListRow(title: _child),
      GlassListRow(title: _other),
    ],
  ),
  'GlassNavigationBar, a large title': ({required on}) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: _child,
      largeTitle: on ? _other : null,
    ),
    child: _other,
  ),
  'GlassNavigationBar, a subtitle': ({required on}) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: _child,
      subtitle: on ? _other : null,
    ),
    child: _other,
  ),
  'GlassNavigationBar, a title menu': ({required on}) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: _child,
      titleMenu: on ? _menu : null,
    ),
    child: _other,
  ),
  'GlassNavigationBar, the width of a title item': ({required on}) =>
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: _other,
          titleItem: const GlassBarItem.custom(child: _child),
          titleItemWidth: on
              ? const GlassTitleItemWidth.fitted()
              : const GlassTitleItemWidth.fill(),
        ),
        child: _other,
      ),
  'GlassListSection, layout': ({required on}) => GlassListSection(
    layout: on ? GlassListLayout.plain : GlassListLayout.insetGrouped,
    children: const [GlassListRow(title: _child)],
  ),
  'GlassPageView, page spacing': ({required on}) => GlassPageView(
    pageSpacing: on ? 20 : 0,
    children: const [_child, _other],
  ),
  'GlassToolbar, an item before': ({required on}) => GlassPageScaffold(
    toolbar: GlassToolbar(
      items: [
        if (on) const GlassBarItem(icon: _other, onPressed: _nothing),
        const GlassBarItem.custom(key: ValueKey('child'), child: _child),
      ],
    ),
    child: _other,
  ),
  'GlassPageView, a page after': ({required on}) => GlassPageView(
    children: [_child, if (on) _other],
  ),
  'GlassTabScaffold, an accessory': ({required on}) =>
      GlassTabScaffold(bottomAccessory: on ? _other : null, tabs: _tabs()),
  'GlassTabScaffold, a tab after': ({required on}) =>
      GlassTabScaffold(tabs: _tabs(count: on ? 3 : 2)),
};

/// The widgets whose child stands in the same widgets whatever else they are
/// given, and why, or which hold no State of the app's.
const Map<String, String> _steady = {
  'GlassPlatformScope': 'one scope for the life of the app',
  'GlassSafeAreaBar': 'the child lies beside the bar',
  'GlassSource': 'a part of a control, built around its label',
  'GlassSourceContent': 'a part of a control, built around its label',
  'GlassContainer.slot': 'only the package makes one',
  'GlassStepperPlatter': "a part of a stepper's look",
  'GlassTintDimming': 'always one scope around the child',
  'GlassToastAction': 'a label',
  'RawGlassToastAction': 'a label',
  'LiquidGlassLensContent': 'the child alone',
  'MotionItemSize': 'always one box around the child',
  'RawGlassListRow': 'its builder makes the content',
  'RawGlassPopover': 'shown once',
  'RawGlassSwipeGroup': 'always one scope around the child',
  'VisibleTickerMode': 'always one ticker mode around the child',
};

// What the written cases ([ChildStateCases]) give the widgets beside the
// child.
const heldOther = Text('Other');
const heldColor = _red;
const heldDecoration = BoxDecoration(color: heldColor);
const heldItem = GlassBarItem(icon: Text('Item'), onPressed: _nothing);
const heldItems = <GlassBarEntry>[heldItem];
const heldEntries = <GlassMenuEntry>[..._menu];
const heldActions = [GlassSwipeAction(title: 'Delete', onPressed: _nothing)];
const heldEdges = GlassScrollEdgeEffects(top: GlassScrollEdgeEffect.hidden);
const heldAction = GlassTabBarAction(
  icon: Text('+'),
  semanticLabel: 'Add',
  onPressed: _nothing,
);
const heldDestinations = [
  GlassTabDestination(icon: Text('A'), label: Text('Tab A')),
  GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
];
final heldTabList = [
  for (final name in ['A', 'B'])
    GlassTab(
      id: name,
      icon: Text(name),
      label: Text('Tab $name'),
      builder: (_) => heldOther,
    ),
];
final heldHalf = _half;
final heldScroll = ScrollController();
final heldPages = PageController();
final heldFocus = FocusNode();
final heldText = TextEditingController();
final heldUndo = UndoHistoryController();
final heldContent = ContentInsertionConfiguration(onContentInserted: (_) {});
final heldSearch = GlassSearchController();
final heldMenu = GlassMenuController();
final heldSwipe = GlassSwipeActionsController();
final heldContainer = GlassContainerController();
final heldIsland = GlassIslandController();
final heldTabs = GlassTabController();
final heldSplit = GlassSplitViewController();
final heldRefresh = GlassRefreshController();
final heldSelection = GlassListSelectionController<Object>();
final heldNamespace = MotionNamespace();
final heldParticipant = MatchedParticipant();
const heldKeyframes = MotionKeyframes<MotionPose>(
  duration: 1,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(1, MotionPose.identity),
  ],
);
final heldSource = MotionSource();
final heldFrame = _frame;
final heldStates = WidgetStatesController();
final heldOffset = ValueNotifier(const Offset(2, 0));
final heldFlag = ValueNotifier(false);
final heldPose = ValueNotifier(MotionPose.identity);
final heldControls = EmptyTextSelectionControls();

/// The parameters of public widgets whose change gives another child, or
/// shows none, and why: a widget alone where that is so of all of them.
const Map<String, String> _another = {
  'GlassAlert.form': 'one for the life of an alert',
  'GlassButton.awaitsOnPressed': 'one way to be pressed for its life',
  'GlassContainer.slot': 'only the package makes one',
  'GlassContextMenu.accessoryAlignment': 'where the accessory stands',
  'GlassContextMenu.accessoryBuilder': 'shown while the menu is open',
  'GlassContextMenu.previewBuilder': 'shown while the menu is open',
  'GlassLargeContentViewer.icon': 'shown while the child is held',
  'GlassListRow.child': 'it stands in place of the titles',
  'GlassListRow.detail, title': 'a row has a title or a child',
  'GlassListRow.leading, title': 'a row has a title or a child',
  'GlassListRow.subtitle, title': 'a row has a title or a child',
  'GlassListSection.drag': 'the rows of a drag lie in things to pick up',
  'GlassListSection.header, layout': 'a header that pins is another sliver',
  'GlassListSection.ids': 'they make a list of rows that move, told by them',
  'GlassMenuAnchor.child, sourceLook': 'given with sourceOf',
  'GlassMenuAnchor.sourceLook, *': 'drawn while the menu opens',
  'GlassNavigationBar.largeSubtitle, largeTitle': 'it stands under one',
  'GlassNavigationBar.largeTitle, title': 'it stands in for a title too',
  'GlassNavigationBar.largeTitleInBar': 'it stands in place of the title',
  'GlassNavigationBar.titleItem': 'it stands in place of the title',
  'GlassNavigationBar.titleItemWidth': 'the width of what stands there',
  'GlassScope.keyboardReader': 'one for the life of the scope',
  'GlassSectionIndexTarget': 'always one sliver around the sliver',
  'GlassSliverListSection.drag': 'the rows of a drag lie in things to pick up',
  'GlassSliverListSection.header, layout':
      'a header that pins is another sliver',
  'GlassSliverListSection.ids':
      'they make a list of rows that move, told by them',
  'GlassSliverRefreshControl.onRefresh': 'given where no controller is',
  'GlassSplitView.onDidRemoveSecondaryPage': 'given with secondaryPages',
  'GlassSplitView.secondaryPages': 'they stand in place of the secondary',
  'GlassSplitView.topColumnWhenCollapsed': 'it says which column shows',
  'GlassStepperPlatter': "a part of a stepper's look",
  'GlassTabScaffold.searchBuilder': 'shown while the search is open',
  'GlassTabScaffold.sidebarFooter': 'held as the footer of GlassTabSidebar',
  'GlassTabScaffold.sidebarHeader': 'held as the header of GlassTabSidebar',
  'GlassTabScaffold.sidebarToggleIcon': 'shown with a tab sidebar alone',
  'GlassTabScaffold.sidebarTopBackground':
      'held as the topBackground of GlassTabSidebar',
  'GlassTabSidebar.toggleIcon, onToggle': 'it stands in the button of onToggle',
  'GlassTextField.expands': 'given with no line counts',
  'GlassTextField.initialValue': 'a field of a form is one for its life',
  'GlassTextField.onSaved': 'a field of a form is one for its life',
  'GlassTextField.validator': 'a field of a form is one for its life',
  'GlassToastAction.onPressed': 'without one the child is the whole action',
  'GlassTooltip.shortcut': 'shown while the tooltip is',
  'GlassWheelFrame': "a part of a wheel's look",
  'RawGlassTooltip.shortcut': 'shown while the tooltip is',
  'LiquidGlassLensContent': 'the child alone',
  'MotionItemSize': 'always one box around the child',
  'MotionDragSource.previewBuilder, *': 'shown while the thing is carried',
  'MotionLayout.motion': 'one for the life of the layout',
  'MotionLayout.planner': 'plans moves, builds nothing',
  'RawGlassPopover': 'shown once',
  'RawGlassSheet': 'shown once; sheet_place_walk_test changes where it stands',
  'GlassScrollEdgeBand': "a part of a renderer's edge",
  'GlassScrollEdgeMasked': "a part of a renderer's edge",
  'GlassZoomSource.pullToOpen': 'given with openRoute',
  'RawGlassContextMenu.accessoryAlignment': 'where the accessory stands',
  'RawGlassContextMenu.accessoryBuilder': 'shown while the menu is open',
  'RawGlassContextMenu.previewBuilder': 'shown while the menu is open',
  'RawGlassMenuAnchor.child, sourceLook': 'given with sourceOf',
  'RawGlassMenuAnchor.sourceLook, *': 'drawn while the menu opens',
};

const Map<String, String> _hosts = {
  'GlassIsland': r'GlassContainer(child: $)',
  'GlassNavigationBar':
      r'GlassPageScaffold(navigationBar: $, child: heldOther)',
  'GlassSliverListSection': r'CustomScrollView(slivers: [$])',
  'GlassSliverRefreshControl': r'CustomScrollView(slivers: [$])',
};

const Map<String, String> _given = {
  'GlassContextMenu.borderRadius': 'const BorderRadius.all(Radius.circular(8))',
  'Matched.borderRadius': 'const BorderRadius.all(Radius.circular(8))',
  'MotionLayout.still': "{const ValueKey('a')}",
  'GlassFloatingTabBar.tabBar!':
      'const GlassTabBar(destinations: '
      'heldDestinations, selectedIndex: 0, onDestinationSelected: null)',
  'GlassLargeContentViewer.icon!': 'heldOther',
  'GlassListRow.title!': 'heldOther',
  'GlassListSection.ids!': "const ['a']",
  'GlassListSelection.ids!': "const ['a']",
  'GlassListSelection.ids': "const ['a', 'b']",
  'GlassListSelection.labelOf': r"(id) => '$id'",
  'GlassMenuAnchor.child!': 'heldOther',
  'GlassTextField.obscuringCharacter': "'*'",
  'GlassNavigationBar.largeTitle!': 'heldOther',
  'GlassNavigationBar.title!': 'heldOther',
  'GlassPageScaffold.navigationBar':
      'const GlassNavigationBar(title: heldOther)',
  'GlassPageScaffold.toolbar': 'const GlassToolbar(items: heldItems)',
  'GlassSlider.min': '-1',
  'GlassSliverListSection.ids!': "const ['a']",
  'GlassSliverRefreshControl.onRefresh!': '() async {}',
  // A row without actions does not open.
  'GlassSwipeActions.trailing!': 'heldActions',
  'GlassTabBarItem.details!':
      'const GlassTabBarItemDetails(index: 0, states: {}, '
      "destination: GlassTabDestination(icon: heldOther, label: Text('a')), "
      'metrics: GlassTabBarMetrics.compact)',
  'GlassTabSidebar.onToggle!': '() {}',
  'GlassToastBackground.details!':
      'const GlassToastDetails(title: heldOther, '
      'metrics: GlassToastMetrics(), style: GlassToastStyle())',
  'GlassZoomSource.openRoute': '_route',
  'RawGlassAlert.anchorPoint': 'const Offset(300, 100)',
  'RawGlassAlert.motion': 'AlertMotion()',
  'RawGlassAlert.motion!': 'AlertMotion()',
  'RawGlassContextMenu.backgroundBuilder!': '(_, _) => heldOther',
  'RawGlassContextMenu.borderRadius':
      'const BorderRadius.all(Radius.circular(8))',
  'RawGlassContextMenu.heldBuilder': '(_, details) => details.child',
  'RawGlassContextMenu.layout':
      'const GlassMenuRowsLayout(metrics: GlassMenuMetrics(width: 200))',
  'RawGlassContextMenu.previewSourceBuilder': '(_, details) => details.child',
  'RawGlassContextMenu.rowBuilder!': '(_, _) => heldOther',
  'RawGlassMenuAnchor.backgroundBuilder!': '(_, _) => heldOther',
  'RawGlassMenuAnchor.child!': 'heldOther',
  'RawGlassMenuAnchor.layout':
      'const GlassMenuRowsLayout(metrics: GlassMenuMetrics(width: 200))',
  'RawGlassMenuAnchor.rowBuilder!': '(_, _) => heldOther',
  'RawGlassTabBar.accessoryBuilder!': '(_, details) => details.child',
  'RawGlassTabBar.builder!': '(_, details) => details.items()',
  'RawGlassTabBar.itemBuilder!': '(_, _) => heldOther',
  'RawGlassTabBar.metrics': 'GlassTabBarMetrics.wide',
  'RawGlassToaster.planner': 'const LayoutPlanner.flip()',
  'RawGlassTooltip.configurationAt!': '(_) => null',
  'RawGlassTooltip.message!': "'hint'",
  'MotionDragSource.carries': "() => const ['a', 'b']",
  'MotionDragSource.item!': "'a'",
  'MotionDragSource.operations': 'const {MotionDragOperation.copy}',
  'MotionDropTarget.accepts': '(_) => false',
  'MotionSpringLoading.accepts': '(_) => false',
  'MotionReaction.trigger!': '0',
  'MotionValueBuilder.builder!': '(_, _, child) => child!',
  'MotionValueBuilder.converter': 'MotionConverter.opacity',
  'MotionValueBuilder.from': '0.5',
  'MotionValueBuilder.value!': '1.0',
  'RawGlassSwipeActions.actionBuilder!': '(_, _) => heldOther',
  'RawGlassSwipeActions.trailing!': 'heldActions',
};

Widget _app(GlobalKey<NavigatorState> navigator, Widget child) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  builder: (context, child) =>
      GlassScope(renderer: const FlatGlassRenderer(), child: child!),
  home: Center(child: child),
);

// What the app under [view] shows and says.
Future<({String semantics, Uint8List pixels})> _look(
  WidgetTester tester,
  GlobalKey view,
) async {
  final said = StringBuffer();
  void say(SemanticsNode node) {
    final data = node.getSemanticsData();
    said.writeln(
      '${node.rect} ${data.label} ${data.value} ${data.tooltip} '
      '${data.flagsCollection.toStrings()} ${data.actions}',
    );
    node.visitChildren((child) {
      say(child);
      return true;
    });
  }

  say(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  final box = view.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final pixels = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return (semantics: '$said', pixels: pixels!);
}

void main() {
  final changes = {
    for (final MapEntry(key: widget, value: each) in _changes.entries)
      for (final MapEntry(key: what, value: change) in each.entries)
        '$widget, $what': change,
    ..._parts,
  };

  for (final MapEntry(key: name, value: change) in changes.entries) {
    testWidgets('$name: the child keeps its state', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      final semantics = tester.ensureSemantics();
      final navigator = GlobalKey<NavigatorState>();
      final on = ValueNotifier(false);
      addTearDown(on.dispose);
      final child = find.byType(_Child, skipOffstage: false);
      await tester.pumpWidget(
        _app(
          navigator,
          ValueListenableBuilder(
            valueListenable: on,
            builder: (context, on, _) => change(on: on),
          ),
        ),
      );
      await tester.pumpMotionFrames(30);
      final state = tester.state(child);

      Future<void> turn() async {
        for (final value in [true, false]) {
          on.value = value;
          await tester.pumpMotionFrames(30);
          expect(tester.state(child), same(state), reason: 'on: $value');
        }
      }

      await turn();
      // Under an alert the page is out of the semantics tree, where a
      // subtree that moved is read again only once the alert has gone.
      unawaited(
        showGlassAlert(
          context: navigator.currentContext!,
          title: _other,
          actions: const [
            GlassAlertCommand(onPressed: _nothing, child: Text('OK')),
          ],
        ),
      );
      await tester.pumpMotionFrames(60);
      await turn();
      navigator.currentState!.pop();
      await tester.pumpMotionFrames(60);
      expect(tester.state(child), same(state));
      semantics.dispose();
    });
  }

  final written = ChildStateCases(
    readApiListing(File('test/api/public_api.txt').readAsStringSync()),
  );
  final text = written.write(not: _another, hosts: _hosts, given: _given);

  test('the written cases are those of the API listing', () {
    expect(
      written.missing.toSet(),
      isEmpty,
      reason:
          'a value for each in ChildStateCases.values or _given, or why '
          'not in _another',
    );
    final file = File('test/child_state_test.g.dart');
    if (Platform.environment['UPDATE_CHILD_STATE'] == '1') {
      file.writeAsStringSync(text);
      Process.runSync('dart', ['format', file.path]);
      return;
    }
    String bare(String text) => text.replaceAll(RegExp(r'[\s,]'), '');
    expect(
      bare(file.readAsStringSync()),
      bare(text),
      reason:
          'the public API changed: UPDATE_CHILD_STATE=1 flutter test '
          'test/child_state_test.dart',
    );
  });

  for (final MapEntry(key: name, value: changes) in _written.entries) {
    testWidgets('$name: kept as any other parameter is set and unset', (
      tester,
    ) async {
      iPhoneWithoutSafeArea.apply(tester);
      final child = find.byType(_Child, skipOffstage: false);
      final lost = <String>[];
      for (final MapEntry(key: parameter, value: change) in changes.entries) {
        final on = ValueNotifier(false);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(
            GlobalKey(),
            ValueListenableBuilder(
              valueListenable: on,
              builder: (context, on, _) => change(on: on),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        if (tester.takeException() case final error?) {
          lost.add('$parameter: ${'$error'.split('\n').first}');
          continue;
        }
        if (child.evaluate().length != 1) {
          lost.add('$parameter: ${child.evaluate().length} children');
          continue;
        }
        final state = tester.state(child);
        for (final value in [true, false]) {
          on.value = value;
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          if (tester.takeException() case final error?) {
            lost.add('$parameter: ${'$error'.split('\n').first}');
          }
          if (!state.mounted || child.evaluate().length != 1) {
            lost.add('$parameter: lost as it is ${value ? 'set' : 'unset'}');
            break;
          }
        }
      }
      expect(lost, isEmpty);
    });
  }

  for (final MapEntry(key: name, value: changes) in _written.entries) {
    testWidgets('$name: a parameter set and unset leaves nothing behind', (
      tester,
    ) async {
      iPhoneWithoutSafeArea.apply(tester);
      final semantics = tester.ensureSemantics();
      final view = GlobalKey();
      final behind = <String>[];
      for (final MapEntry(key: parameter, value: change) in changes.entries) {
        // The focus it took stays.
        if (parameter == 'autofocus') continue;
        final app = GlobalKey<NavigatorState>();
        final on = ValueNotifier(false);
        final page = RepaintBoundary(
          key: view,
          child: _app(
            app,
            ValueListenableBuilder(
              valueListenable: on,
              builder: (context, on, _) => change(on: on),
            ),
          ),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(page);
        await tester.pump(const Duration(seconds: 2));
        final before = await _look(tester, view);
        on.value = true;
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        on.value = false;
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        tester.takeException();
        final after = await _look(tester, view);
        if (after.semantics != before.semantics) {
          behind.add('$parameter: other semantics');
        }
        if (!listEquals(after.pixels, before.pixels)) {
          behind.add('$parameter: other pixels');
        }
      }
      expect(behind, isEmpty);
      semantics.dispose();
    });
  }

  // The same changes, told by what shows: what a widget captured once stays old
  // under a hot reload. A parameter is changed around one child alone.
  final held = <String>{};
  for (final MapEntry(key: name, value: each) in {
    ..._written,
    for (final MapEntry(key: name, value: each) in _changes.entries)
      '$name by hand': each,
    'parts': _parts,
  }.entries) {
    // It turns on its own, and shows another spoke in every frame.
    if (name.startsWith('GlassActivityIndicator')) continue;
    final constructor = name.split(',').first;
    final changes = {
      for (final MapEntry(key: parameter, :value) in each.entries)
        if (!_unlikeNew.containsKey('$constructor.$parameter') &&
            !_unlikeNew.containsKey('*.$parameter') &&
            held.add('$constructor.$parameter'))
          parameter: value,
    };
    if (changes.isEmpty) continue;
    testWidgets('$name: changed on screen is as built there at once', (
      tester,
    ) async {
      iPhoneWithoutSafeArea.apply(tester);
      final semantics = tester.ensureSemantics();
      final wrong = <String>[];
      for (final MapEntry(key: parameter, value: change) in changes.entries) {
        wrong.addAll([
          for (final difference in await unlikeNew(
            tester,
            change(on: false),
            change(on: true),
          ))
            '$parameter, $difference',
        ]);
      }
      expect(wrong, isEmpty);
      semantics.dispose();
    });
  }

  // The widget inspector and every framework error print a widget's properties.
  test('a widget tells the inspector what its author set', () {
    String told(Widget widget) => [
      for (final property in widget.toDiagnosticsNode().getProperties())
        if (!property.isFiltered(DiagnosticLevel.info)) '$property',
    ].join(', ');
    Widget in_(Widget host, String name) => switch (host) {
      _ when '${host.runtimeType}'.split('<').first == name => host,
      GlassContainer(:final child) => in_(child, name),
      GlassPageScaffold(:final navigationBar?) => in_(navigationBar, name),
      CustomScrollView(:final slivers) => in_(slivers.first, name),
      _ => host,
    };
    // The inspector shows a widget given to another in the tree.
    final widgets = {
      for (final declaration in readApiListing(
        File('test/api/public_api.txt').readAsStringSync(),
      ))
        for (final line in declaration.lines)
          if (_takesWidget.firstMatch(line)?.group(1) case final parameter?)
            '${declaration.name}.$parameter',
    };
    final silent = <String>[];
    final empty = <String>{};
    for (final MapEntry(key: cases, value: each) in _written.entries) {
      final constructor = cases.split(',').first;
      final name = constructor.split('.').first;
      for (final MapEntry(key: parameter, value: change) in each.entries) {
        final [before, after] = [
          for (final on in [false, true]) told(in_(change(on: on), name)),
        ];
        if (before == after && !widgets.contains('$name.$parameter')) {
          silent.add('$constructor.$parameter');
        }
        // A list its author left out is a default as any other.
        final shown = in_(change(on: false), name);
        for (final property in shown.toDiagnosticsNode().getProperties()) {
          if (property.isFiltered(DiagnosticLevel.info)) continue;
          if (property.value
              case Iterable(isEmpty: true) || Map(isEmpty: true)) {
            empty.add('$constructor.${property.name}');
          }
        }
      }
    }
    expect(empty, isEmpty);
    expect(told(const GlassApp(home: _other)), isEmpty);
    expect(silent.toSet().difference(_untold.keys.toSet()), isEmpty);
    expect(_untold.keys.toSet().difference(silent.toSet()), isEmpty);
  });

  test('every public widget with a child is held here, or says why its child '
      'stays', () {
    final holds = {
      for (final declaration in readApiListing(
        File('test/api/public_api.txt').readAsStringSync(),
      ))
        if (declaration.kind == 'class' &&
            !declaration.byReference &&
            !declaration.reExported &&
            childStateLibraries.contains(declaration.library) &&
            const {
              'StatelessWidget',
              'StatefulWidget',
            }.contains(declaration.superclass) &&
            declaration.lines.any(_holdsChild.hasMatch))
          declaration.name!,
    };
    final told = {
      for (final MapEntry(:key, :value) in _changes.entries)
        if (value.isNotEmpty) key,
      for (final name in _written.keys) name.split(RegExp('[.,]')).first,
      ..._steady.keys,
    };
    expect(holds.difference(told), isEmpty);
  });
}

/// The parameters whose change no property tells, and why.
final _untold = {
  for (final parameter in const [
    'GlassButtonFill.opacity',
    'GlassProgressView.total',
    'GlassScope.themeSpring',
    'GlassScrollIndicator.displayCorners',
    'GlassSlider.max',
    'GlassStepper.step',
    'GlassSurface.interactive.lens',
    'GlassSurface.live.lens',
    'GlassSurface.lens',
    'GlassZoomSource.borderRadius',
    'MotionDropTarget.borderRadius',
    'MotionPosed.animation',
    'MotionSize.animation',
    'MotionSize.clipBehavior',
    'MotionSourceBox.borderRadius',
    'MotionValueBuilder.animation',
  ])
    parameter: 'the case sets its default',
  'GlassContentScroll.notificationPredicate': 'there is always one',
};

final _takesWidget = RegExp(
  r'^    (?:required )?(?:PreferredSize)?Widget\?? (\w+)',
);

/// The parameters that do nothing to a widget on screen, and why.
const _unlikeNew = {
  '*.autofocus': "a field's first focus, as Flutter's",
  '*.focusNode': "the app's node keeps what the last widget set on it",
  '*.loading': 'its spinner turns on its own',
  'parts.GlassPageView, a page after':
      "Flutter's PageView says it scrolls once its second page has gone too",
};

final _holdsChild = RegExp(r'^  final Widget\?? child$');
