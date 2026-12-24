import 'dart:async';
import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';
import 'support/windows.dart';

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
    child: const SizedBox(width: 40, height: 20),
  );
}

const _child = _Child();
const _other = Text('Other');
const _red = Color(0xFFFF0000);

/// A widget around [_child], with and without the one thing that changes.
typedef _Change = Widget Function({required bool on});

void _nothing() {}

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
  'GlassGroup': {
    'merge': ({required on}) => GlassGroup(
      merge: on ? const GlassMerge.spacing(20) : const GlassMerge.none(),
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
    'selected': ({required on}) => GlassListRow(title: _child, selected: on),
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
        GlassZoomSource(source: _source, preview: on, child: _child),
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
  'GlassButtonFill': "a part of a button's look, built around its label",
  'GlassButtonLabel': "a part of a button's look, built around its label",
  'GlassDefaultTextStyle': 'always one text style around the child',
  'GlassFloatingTabBar': 'the child lies beside the bar',
  'GlassKeyboardBar': 'the child lies beside the bar',
  'GlassKeyboardInsets': 'always one media query around the child',
  'GlassListBackground': 'always one fill under the child',
  'GlassPlatformScope': 'one scope for the life of the app',
  'GlassPresentationBoundary': 'its level is one for its life',
  'GlassSafeAreaBar': 'the child lies beside the bar',
  'GlassSectionIndex': 'the child lies beside the index',
  'GlassSource': 'a part of a control, built around its label',
  'GlassSourceContent': 'a part of a control, built around its label',
  'GlassStepperPlatter': "a part of a stepper's look",
  'GlassTintDimming': 'always one scope around the child',
  'GlassToastAction': 'a label',
  'GlassToaster': 'the child lies beside the toasts',
  'LiquidLensContent': 'the child alone',
  'RawGlassButton': 'its builder places the child',
  'RawGlassListRow': 'its builder makes the content',
  'RawGlassPopover': 'shown once',
  'RawGlassReorderHandle': 'a grip',
  'RawGlassSectionIndex': 'the child lies beside the index',
  'RawGlassSwipeActions': 'held as GlassSwipeActions, which builds it',
  'SwipeGroup': 'always one scope around the child',
  'VisibleTickerMode': 'always one ticker mode around the child',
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
            GlassAlertAction(onPressed: _nothing, child: Text('OK')),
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

  test('every public widget with a child is held here, or says why its child '
      'stays', () {
    final holds = {
      for (final declaration in readApiListing(
        File('test/api/public_api.txt').readAsStringSync(),
      ))
        if (declaration.kind == 'class' &&
            !declaration.byReference &&
            !declaration.reExported &&
            declaration.library ==
                'package:apple_liquid_glass/apple_liquid_glass.dart' &&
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
      ..._steady.keys,
    };
    expect(holds.difference(told), isEmpty);
  });
}

final _holdsChild = RegExp(r'^  final Widget\?? child$');
