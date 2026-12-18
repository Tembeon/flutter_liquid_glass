---
name: apple-liquid-glass-app
description: >-
  Use when building, theming or changing screens of a Flutter app with the
  apple_liquid_glass package (GlassScope, GlassTabScaffold,
  GlassPageScaffold, GlassButton, GlassListSection, showGlassSheet,
  GlassMenuAnchor, GlassSurface and the other Glass widgets): how to set up
  an app, which widget stands for which iOS control, how presentations,
  themes and renderers work, and how to make a control of your own.
---

# Apps on apple_liquid_glass

The package draws iOS 27 Liquid Glass controls, bars and presentations that
move by motion measured on iOS. Every widget draws through one of three
renderers: liquid glass, fake glass or flat.

## Setup

- Full glass needs Impeller and Flutter GPU. Turn Flutter GPU on in the app:
  `FLTEnableFlutterGPU` in `Info.plist` (iOS, macOS), the
  `io.flutter.embedding.android.EnableFlutterGPU` meta-data in
  `AndroidManifest.xml`, `project.set_enable_flutter_gpu(true)` in
  `windows/runner/main.cpp`, `fl_dart_project_set_enable_flutter_gpu` in
  `linux/runner/my_application.cc`. Without it the app runs and draws fake
  glass.
- `await precacheGlass()` before `runApp`, so the first frame draws the
  renderer's pick.
- Put one `GlassScope` in `WidgetsApp.builder` (or the builder of
  `MaterialApp` or `CupertinoApp`), above the navigator, so pushed pages and
  presentations share its theme and renderer. Without a `GlassScope` or a
  `GlassRendererScope` above, controls draw flat.
- Route pages through `GlassPageRoute` (`pageRouteBuilder`).
- The package installs the renderer's frame composer itself. Don't call
  `installLiquidGlassComposer` again unless you change `readsCopies`.

## Rules

- Build pages from the scaffolds: `GlassTabScaffold` with `GlassTab`s at the
  root, `GlassPageScaffold` per page with a `GlassNavigationBar` and an
  optional `GlassToolbar`, and the page's scroll view inside a
  `GlassContentScroll` so the bars follow it and draw their edge effect.
- Push inside a tab with `GlassTabStack.of(context).push(GlassPage(...))`.
  Don't branch on the window's width: the scaffold's `layout` policy
  (`GlassTabLayoutPolicy.automatic`, UIKit's) puts the tabs in a bar at the
  bottom on a phone and in a sidebar on an iPad, and shows a tab with a
  `detailPlaceholderBuilder` as its root page beside the page pushed on it
  where the window is wide enough. Pages keep their state across a change
  of layout.
- Bar buttons are `GlassBarItem`s (`GlassBarButton`, `GlassBarButton.prominent`,
  `GlassBarSearchItem`, `GlassBarCustomItem`), separated into capsules by
  `GlassBarSpacer`. Give every item with only an icon a `semanticLabel`.
- Use the package's widget for an iOS control, not a Material or Cupertino
  one, so it draws with the app's renderer:

  | iOS | apple_liquid_glass |
  | --- | --- |
  | `UIButton`, SwiftUI `Button` with `.glass` | `GlassButton` (`.prominent`, `.clear`, `.plain`, `.gray`, `.tinted`, `.filled`) |
  | `UISwitch`, `UISlider`, `UIStepper` | `GlassSwitch`, `GlassSlider`, `GlassStepper` |
  | `UISegmentedControl`, `UIPageControl` | `GlassSegmentedControl`, `GlassPageControl` |
  | `UITextField`, `UITextView`, `UISearchBar` | `GlassTextField`, `GlassTextView`, `GlassSearchField` |
  | inset grouped `UITableView` | `GlassListSection` of `GlassListRow`s in a `ListView` |
  | `UIDatePicker`, `UIPickerView` | `GlassDatePicker`, `GlassTimePicker`, `GlassCompactDatePicker`, `GlassPicker` |
  | `UIProgressView`, `UIActivityIndicatorView`, `UIRefreshControl` | `GlassProgressView`, `GlassActivityIndicator`, `GlassSliverRefreshControl` |
  | `UIMenu` from a button, context menu | `GlassMenuAnchor`, `GlassContextMenu` |
  | alert, action sheet, sheet, popover | `showGlassAlert`, `showGlassActionSheet`, `showGlassSheet`, `showGlassPopover` |
  | `UISplitViewController` | `GlassSplitView` |
  | SwiftUI `GlassEffectContainer`, `glassEffectID` | `GlassContainer`, `GlassIsland` |

- A list row's controls go in its `accessories`:
  `GlassListAccessory.custom(GlassSwitch(...))`,
  `GlassListAccessory.disclosureIndicator()`, `GlassListAccessory.detail()`.
- Presentations complete with their result: `await showGlassAlert(...)` gives
  the `GlassAlertAction` chosen. `showGlassToast` needs a `GlassToaster`
  above the navigator, under the `GlassScope`.
- Theme once in `GlassScope(theme: GlassThemeData(...))`: `primaryColor` (the
  accent), `fontFamily`, a `GlassTextTheme`, a `GlassColorScheme` and
  `styles`, one `*Style` per widget class built with its `styleFrom`. One
  widget's `style:` overrides the theme's. A nested `GlassTheme` merges into
  the enclosing one.
- Light and dark are traits, not theme: follow the platform, or set
  `GlassScope(traits: GlassTraitsOverrideData(brightness: ...))`, or a
  `GlassTraitsOverride` for a subtree.
- Colors: `GlassColors` (`label`, `systemBlue`, `systemGroupedBackground`,
  and the rest of the iOS palette) and `GlassDynamicColor` for light, dark
  and high contrast. Text styles: `GlassTheme.textStyleOf(context, role)`,
  which scales by the role's own Dynamic Type curve.
- Renderers: `GlassScope` uses `AdaptiveGlassRenderer` (liquid glass where
  the device draws it well, fake glass elsewhere and on the web).
  `GlassRendererScope` changes it for a subtree; `FlatGlassRenderer` draws
  no glass at all. Controls keep their state when the renderer changes.
- A control of your own look, in order of effort: the widget's `style`, the
  theme's `styles`, then the `Raw*` core of `raw.dart` (`RawGlassButton`,
  `RawGlassSwitch`, `RawGlassSlider`, ...), which runs the control's motion,
  input, focus, keys and semantics while your builder draws it.
- Glass of your own is a `GlassSurface` (or `GlassSurface.live` for a body
  that moves every frame), which follows the app's renderer. Don't put the
  renderer's `LiquidGlassLayer` in an app on this package: it bypasses the
  renderer the app picks.
- A sheet or page that grows out of a control and lands back in it: wrap
  the control in `GlassZoomSource(source: ...)` and pass the same
  `MotionSource` to `showGlassSheet(source: ...)` or `GlassPage(source: ...)`.
- Glass that grows out of, merges with and flies to other glass is a
  `GlassContainer` of `GlassIsland`s with ids.
- Motion of your own (springs, interactions, presentations) is the
  `apple-liquid-glass-motion` skill. Tests are `apple_liquid_glass_test`'s.
- Reduce Motion, Reduce Transparency, Increase Contrast, Bold Text and text
  scale reach every widget through `GlassTraits`; don't read them yourself
  to restyle a package widget.

## Examples

An app of two tabs. Every sample here imports the main library, Flutter's
widgets and, for icons, `CupertinoIcons` from the `cupertino_ui` package
(with `cupertino_icons` for its font):

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(const GardenApp());
}

class GardenApp extends StatelessWidget {
  const GardenApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF34C759),
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, child) => GlassScope(
      theme: const GlassThemeData(primaryColor: GlassColors.systemGreen),
      child: GlassToaster(child: child!),
    ),
    home: GlassTabScaffold(
      tabs: [
        GlassTab(
          id: 'plants',
          icon: const Icon(CupertinoIcons.leaf_arrow_circlepath),
          label: const Text('Plants'),
          builder: (context) => const PlantsPage(),
        ),
        GlassTab(
          id: 'settings',
          icon: const Icon(CupertinoIcons.gear),
          label: const Text('Settings'),
          builder: (context) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(largeTitle: Text('Settings')),
            child: Center(child: Text('Nothing to set')),
          ),
        ),
      ],
    ),
  );
}

class PlantsPage extends StatefulWidget {
  const PlantsPage({super.key});

  @override
  State<PlantsPage> createState() => _PlantsPageState();
}

class _PlantsPageState extends State<PlantsPage> {
  var _watered = false;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Plants'),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.add),
          semanticLabel: 'Add a plant',
          onPressed: () => showGlassSheet<void>(
            context: context,
            detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
            builder: (context) => const Center(child: Text('New plant')),
          ),
        ),
      ],
    ),
    child: GlassContentScroll(
      child: ListView(
        children: [
          GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Watered today'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassSwitch(
                      value: _watered,
                      onChanged: (on) => setState(() => _watered = on),
                    ),
                  ),
                ],
              ),
              GlassListRow(
                title: const Text('Fern'),
                accessories: const [GlassListAccessory.disclosureIndicator()],
                onPressed: () => GlassTabStack.of(context).push(
                  const GlassPage(
                    title: 'Fern',
                    child: GlassPageScaffold(
                      navigationBar: GlassNavigationBar(title: Text('Fern')),
                      child: Center(child: Text('Water weekly')),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
```

A button whose glass grows into a menu, and an alert that completes with
the action chosen:

```dart
Widget sortButton(BuildContext context) => GlassMenuAnchor(
  menuChildren: [
    GlassMenuItem(title: 'Name', onPressed: () => debugPrint('by name')),
    GlassMenuItem(
      title: 'Delete All',
      destructive: true,
      onPressed: () async {
        final chosen = await showGlassAlert(
          context: context,
          title: const Text('Delete every plant?'),
          actions: const [
            GlassAlertAction.cancel(child: Text('Cancel')),
            GlassAlertAction.destructive(child: Text('Delete')),
          ],
        );
        if (chosen?.isDestructive ?? false) debugPrint('deleted');
      },
    ),
  ],
  builder: (context, controller, child) => GlassButton(
    onPressed: controller.open,
    child: const Text('Sort'),
  ),
);
```

A sheet that zooms out of the button that shows it:

```dart
class DetailsButton extends StatefulWidget {
  const DetailsButton({super.key});

  @override
  State<DetailsButton> createState() => _DetailsButtonState();
}

class _DetailsButtonState extends State<DetailsButton> {
  final _source = MotionSource(debugLabel: 'details');

  @override
  Widget build(BuildContext context) => GlassZoomSource(
    source: _source,
    child: GlassButton(
      onPressed: () => showGlassSheet<void>(
        context: context,
        source: _source,
        builder: (context) => const Center(child: Text('Details')),
      ),
      child: const Text('Details'),
    ),
  );
}
```

A theme for the whole app, and one button's own style:

```dart
const leafGreen = GlassDynamicColor.withBrightness(
  color: Color(0xFF34C759),
  darkColor: Color(0xFF30D158),
);

Widget themedApp(Widget app) => GlassScope(
  theme: GlassThemeData(
    primaryColor: leafGreen,
    textTheme: const GlassTextTheme(body: TextStyle(fontFamily: 'Inter')),
    styles: [GlassSwitch.styleFrom(activeTrackColor: leafGreen)],
  ),
  child: app,
);

Widget bigSave(VoidCallback onSave) => GlassButton.prominent(
  onPressed: onSave,
  style: GlassButton.styleFrom(padding: const EdgeInsets.all(20)),
  child: const Text('Save'),
);
```

A glass card that follows the app's renderer:

```dart
const card = GlassSurface(
  shape: LiquidRoundedSuperellipse(radius: 24),
  role: GlassRole.panel,
  child: Padding(padding: EdgeInsets.all(20), child: Text('A glass card')),
);
```

A button of your own look on the glass button's behavior:

```dart
Widget pillButton(VoidCallback onPressed) => RawGlassButton(
  onPressed: onPressed,
  builder: (context, details) => GlassSurface.live(
    frame: details.body,
    states: details.statesListenable,
    glass: const Glass.regular(tint: Color(0xFFFF9500)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: details.label,
    ),
  ),
  child: const Text('Water'),
);
```
