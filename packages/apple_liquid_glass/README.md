# apple_liquid_glass

iOS 27 Liquid Glass for Flutter: controls, bars, menus and sheets that move by
UIKit's measured motion, and the parts they are made of for building your own.
Every widget draws with one of three renderers: liquid glass, fake glass or
flat.

![Greenhouse on two phones. By day a held button fills a leaf of glass with water, a pill grows into a card and its switch turns the page to night. At night a lens is dragged between modes, a menu opens into a submenu and a sheet grows out of its button](doc/readme/greenhouse.webp)

This is [Greenhouse](example/lib/greenhouse/greenhouse_page.dart), a screen of
the [example](#example). It uses nothing but this package's public API:

- The leaf is a `GlassSurface` with a path for its `outline`: glass takes any
  shape, and the water is painted inside it.
- The button pours while it is held. One `withAnimation` raises a
  `MotionValue`, and on release a spring takes over at the speed the water
  had.
- The pills are `GlassIsland`s. A `setState` inside
  `withGlassContainerAnimation` lays them out anew, and the glass flows from
  one layout to the other.
- The switch turns a `GlassTraitsOverride` dark, and everything on the page
  follows, its navigation bar included.
- The sheet and the menu grow out of the buttons that open them and go back
  into them (`GlassZoomSource`, `GlassMenuAnchor`).

## Status

Beta. The widgets are built and tested on every platform below; the API
may still change before 1.0, from what the beta turns up.

## Requirements

- Flutter 3.47 or newer and Dart 3.13 or newer.
- Liquid glass needs Impeller and Flutter GPU. Without Flutter GPU, full
  glass does not load and the glass draws as fake glass. Turn Flutter GPU on
  in the app. The example app does it on every platform:
  - iOS, in `ios/Runner/Info.plist`:

    ```xml
    <key>FLTEnableFlutterGPU</key>
    <true/>
    ```

  - macOS, in `macos/Runner/Info.plist`: the same key.
  - Android, in `android/app/src/main/AndroidManifest.xml`, inside
    `<application>`:

    ```xml
    <meta-data
        android:name="io.flutter.embedding.android.EnableFlutterGPU"
        android:value="true" />
    ```

  - Windows, in `windows/runner/main.cpp`, after the `DartProject` is made:

    ```cpp
    project.set_enable_flutter_gpu(true);
    ```

  - Linux, in `linux/runner/my_application.cc`, after
    `fl_dart_project_new()`:

    ```c
    fl_dart_project_set_enable_flutter_gpu(project, TRUE);
    ```

  The example also sets `FLTEnableImpeller` (iOS, macOS) and
  `io.flutter.embedding.android.EnableImpeller` (Android) to `true`; Windows
  and Linux run on Impeller by default. To try
  an app without editing these files, pass `--enable-flutter-gpu` to
  `flutter run`.
- Platforms: iOS, Android, macOS, Windows and Linux draw liquid glass. The
  web draws fake glass, because it has no shader filters.

## Install

```sh
flutter pub add apple_liquid_glass
```

## Agent skills

The package ships skills for AI coding agents: how to build an app on it
(`apple-liquid-glass-app`) and how to move things the way the widgets do
(`apple-liquid-glass-motion`). `apple_liquid_glass_test` ships one for
widget tests. Install them into your app's agent folder from its root,
naming your agent (`claude`, `cursor`, `codex`, `copilot`, `cline`,
`opencode`, `antigravity` or `generic`):

```sh
dart run skills@ get --agent claude --all
```

Run it again after an upgrade to update them.

## Quick start

Put a `GlassScope` at the root, then build pages from the scaffolds. This
app has two tabs, a navigation bar with a button that shows an alert, a
switch, a slider and a pushed page. The icons are `CupertinoIcons` from
[`cupertino_ui`](https://pub.dev/packages/cupertino_ui), drawn with the font
of [`cupertino_icons`](https://pub.dev/packages/cupertino_icons).

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF007AFF),
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, child) => GlassScope(child: child!),
    home: const Home(),
  );
}

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    tabs: [
      GlassTab(
        id: 'home',
        icon: const Icon(CupertinoIcons.house),
        label: const Text('Home'),
        builder: (context) => const HomePage(),
      ),
      GlassTab(
        id: 'settings',
        icon: const Icon(CupertinoIcons.gear),
        label: const Text('Settings'),
        builder: (context) => const SettingsPage(),
      ),
    ],
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _ask(BuildContext context) async {
    final action = await showGlassAlert(
      context: context,
      title: const Text('Add a note?'),
      actions: [
        const GlassAlertAction.cancel(child: Text('Cancel')),
        GlassAlertAction(
          isDefaultAction: true,
          child: const Text('Add'),
          onPressed: () {},
        ),
      ],
    );
    debugPrint('Chosen: $action');
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Home'),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.add),
          semanticLabel: 'Add',
          onPressed: () => _ask(context),
        ),
      ],
    ),
    child: GlassContentScroll(
      child: ListView.builder(
        itemCount: 40,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Row $index'),
        ),
      ),
    ),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  var _wifi = true;
  var _volume = 0.5;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Settings')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Wi-Fi'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassSwitch(
                      value: _wifi,
                      onChanged: (on) => setState(() => _wifi = on),
                    ),
                  ),
                ],
              ),
              GlassListRow(
                child: GlassSlider(
                  value: _volume,
                  onChanged: (value) => setState(() => _volume = value),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: GlassButton.prominent(
              onPressed: () => GlassTabStack.of(
                context,
              ).push(const GlassPage(title: 'About', child: AboutPage())),
              child: const Text('About'),
            ),
          ),
        ],
      ),
    ),
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) => const GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('About')),
    child: Center(child: Text('Made with apple_liquid_glass')),
  );
}
```

`GlassScope` sits in `WidgetsApp.builder`, above the navigator, so pushed
pages and presentations get the same theme and renderer. Each tab keeps its
own stack: `GlassTabStack.of(context).push` opens a page in the tab, under
the tab bar, and the same call puts it beside the tab's list on a wider
window when the tab has a `detailPlaceholderBuilder`. On an iPhone in
landscape and on an iPad in portrait the tab bar lays out wide, 44 points
tall with each title beside its glyph; on an iPad in landscape the tabs
move to a tab sidebar beside the content, which hides into its button; the
app does not branch on the width. A hand
drags the sidebar's edge to resize it, past its minimum folds it into a rail
of icons and past the rail hides it, and drags a list's column the same way.
`GlassContentScroll` marks the scroll view the bars follow and draws the edge
effect where the content passes under a bar.

## Renderers

A renderer decides how every glass surface is drawn. A control never asks
which renderer draws it, and keeps its state when the renderer changes, even
mid-press.

| Renderer | Draws |
| --- | --- |
| `LiquidGlassRenderer` | Liquid glass. The members of a group share one glass layer. On a device without shader filters it draws fake glass. |
| `FakeGlassRenderer` | Glass blurred and lit, with no refraction and no touch glow. Cheaper than real glass, and the glass the web can draw. |
| `FlatGlassRenderer` | A fill per role, a hairline rim and a soft shadow under floating parts. No backdrop reads, no shader. |
| `AdaptiveGlassRenderer` | `capable` (liquid glass by default) where full glass runs well, `fallback` (fake glass by default) elsewhere, on the web, and while the system prefers that apps reduce their resource usage. |

- `GlassScope` uses `AdaptiveGlassRenderer` by default. Pass `renderer:` to
  pick another one.
- `GlassRendererScope` sets the renderer for a subtree.
- Without a `GlassScope` or a `GlassRendererScope` above, controls draw flat.
- `precacheGlass()` loads the shaders and finds what the device draws before
  the first glass frame, so the adaptive renderer draws its pick from that
  frame on. An app can await it before `runApp`. With `warmUp: true` it also
  draws every glass pipeline once offscreen. That costs one offscreen frame
  on every launch, and it spares a mid-range Android phone a stall on the
  first glass frame after an install.

```dart
GlassScope(
  renderer: const AdaptiveGlassRenderer(fallback: FlatGlassRenderer()),
  child: app,
)
```

```dart
GlassRendererScope(renderer: const FakeGlassRenderer(), child: panel)
```

An app's own renderer extends `GlassRenderer`, using public API only.

## Make it your own

Take a control as far from iOS as your design needs. Its touch, keys,
semantics and motion stay the same at every step:

![A slider, a switch, a segmented control and a button, each as iOS draws it, restyled, redrawn in part and built from scratch, played by the same finger](doc/readme/levels.webp)

1. **As iOS draws it.** `GlassSlider(value: v, onChanged: set)`.
2. **Restyled.** `GlassSlider.styleFrom(activeTrackColor: mint)` on one slider,
   or in the theme for all of them.
3. **Redrawn in part.** A style's `builder` draws the control from its public
   parts. Keep the ones you like:

   ```dart
   GlassSwitch(
     value: day,
     onChanged: turn,
     style: GlassSwitchStyle(
       builder: (context, details) => Stack(
         children: [
           Positioned.fill(child: SkyTrack(details: details)),
           GlassSwitchThumb(details: details),
         ],
       ),
     ),
   )
   ```

4. **Built from scratch.** A raw control (`RawGlassSwitch`, `RawGlassSlider`,
   `RawGlassSelector`, `RawGlassButton` and more) has the behavior and no
   look. Your builder draws it.

The custom looks above are in [`example/lib/looks`](example/lib/looks), and
the example's component pages switch a live control between these levels.

## Widgets in motion

Each animation shows a widget's code and a finger using it, in light and
dark. They're recorded in a widget test with Impeller, so they show the
frames a device draws.

### Controls

![A switch dragged on and tapped off](doc/readme/switch.webp)
![A glass button and a prominent button, each pressed and slid](doc/readme/button.webp)
![A slider dragged up and back](doc/readme/slider.webp)
![A stepper counting plants up and down](doc/readme/stepper.webp)
![The lens of a segmented control dragged from Shade to Sun](doc/readme/segmented_control.webp)
![A search field filling with a query and clearing](doc/readme/search_field.webp)
![A date picker choosing a day and flipping a month](doc/readme/date_picker.webp)

### Lists and bars

![A finger drags the tab bar's lens from Plants to Light](doc/readme/tab_bar.webp)
![A list row swiped open to its actions](doc/readme/list.webp)
![A large title folding into the navigation bar as the list scrolls](doc/readme/navigation_bar.webp)

### Presentations

![A button growing into a menu, then a submenu](doc/readme/menu.webp)
![A sheet opening at its medium detent, pulled to large and dismissed](doc/readme/sheet.webp)
![An alert and an action sheet](doc/readme/alert.webp)

## What is in the package

`package:apple_liquid_glass/apple_liquid_glass.dart` exports the part of
`motion.dart` an app needs (springs, `MotionValue`, `withSpring`, the
presentation routes, `MotionHapticScope`), every other library of the package but `motion_laws.dart`,
and through `foundation.dart` the glass renderer's shapes (`LiquidShape` and
its kinds) and fields (`LiquidGlassField`). `widgets.dart` holds the controls, navigation and
presentations below, and `surfaces.dart` the surfaces. The others are
`foundation.dart` (colors, type, theme, traits, `GlassEnvironment`: the
form factor, the size classes and what the window and the hardware cover,
which `GlassPlatformScope` reads from the platform and
`GlassEnvironmentOverride` sets for a subtree, and the values the widgets
take, such as `GlassSheetDetent` and the controls' metrics), `liquid.dart` (`GlassScope`,
the glass renderers and `precacheGlass`) and `raw.dart`. Each library can
also be imported alone; `motion_laws.dart` and the rest of `motion.dart` are
imported by name.

### Controls

| Name | What it is |
| --- | --- |
| `GlassButton` | A button: glass (`GlassButton`, `.clear`, `.prominent`, `.prominentClear`) or without glass (`.plain`, `.gray`, `.tinted`, `.filled`); `styleFrom` sets a `GlassControlSize` and a shape, and `loading` shows a spinner. |
| `GlassPopUpButton` | A button that shows its selected item and picks another from a menu. |
| `GlassSwitch` | A switch; `GlassSwitchTrack` and `GlassSwitchThumb` are the parts of its look a `RawGlassSwitch` builder can keep. |
| `GlassSlider` | A slider, optionally with ticks; `GlassSliderTrack` and `GlassSliderThumb` are the parts of its look. |
| `GlassStepper` | A stepper with a minus and a plus half, or icons of your own; `GlassStepper.custom` steps through anything with its own callbacks. |
| `GlassSegmentedControl` | A segmented control of `GlassSegment`s. |
| `GlassPageControl` | A page control that looks and steps like `UIPageControl`, across or on end; `GlassPageControlTimer` turns its pages by itself. |
| `GlassSearchField` | A search field. |
| `GlassTextField` | A text field with UIKit's border styles (`GlassTextFieldBorderStyle`: none by default, line, bezel, rounded rect), a placeholder, side views, a clear button and an error. |
| `GlassTextView` | Text of any length that fills its box and scrolls within it, as `UITextView`. |
| `GlassSearchController`, `GlassSearchScope` | A search's query and open state; `GlassSearchController.of(context)` reads the search a page belongs to. |
| `GlassSearchIcon`, `GlassCloseIcon` | The search magnifier and the close cross. |
| `GlassListSection` | One section of a list: header, rows on a card, footer; inset grouped, grouped or plain (`GlassListLayout`). |
| `GlassSliverListSection` | A list section as a sliver that builds its rows lazily. |
| `GlassListRow` | A row of an inset grouped list: title, subtitle, detail, leading, trailing, accessory. |
| `GlassListBackground` | The page behind an inset grouped list. |
| `GlassSwipeActions` | A row that a finger swipes to show trailing `GlassSwipeAction`s. |
| `GlassDatePicker` | A month calendar date picker, in place. |
| `GlassTimePicker` | Hour and minute wheels, with an AM/PM wheel in 12-hour time. |
| `GlassCountDownPicker`, `GlassMonthYearPicker` | A timer's hours and minutes, and a month and year, on wheels. |
| `GlassProgressView`, `GlassActivityIndicator` | A progress bar, of a value or over a time interval (`GlassProgressView.timer`), and a spinner. |
| `GlassSliverRefreshControl` | Pull to refresh at the top of a scroll view. |
| `GlassBadge` | A badge on a tab: a count, a short text or a dot. |

### Navigation

| Name | What it is |
| --- | --- |
| `GlassPageScaffold` | A page whose content scrolls under a navigation bar and a toolbar. |
| `GlassNavigationBar` | A navigation bar: leading and trailing items, a title or large title, an optional search field. |
| `GlassToolbar` | Glass capsules floating over the bottom of the screen. |
| `GlassTabScaffold` | The selected tab's page under a tab bar floating over the bottom of the screen, wide on a wide window, or on an iPad in landscape beside a tab sidebar that hides into its button. |
| `GlassTab`, `GlassTabStack` | A tab of a `GlassTabScaffold`, and its stack of pages: `GlassTabStack.of(context).push(GlassPage(...))` opens a page over the tab on a phone, or beside the tab's list on a wider window. A tab given `pages` and `onDidRemovePage` shows the app's own list instead. |
| `GlassTabController` | The selected tab, each tab's pages, whether the tab sidebar shows, its width and its rail, and each list's column, for links, notifications and restoring them. |
| `GlassTabLayoutPolicy`, `GlassTabLayout` | Where a `GlassTabScaffold` stands its tabs for the window: `automatic()` as UIKit does, `desktop()` with a sidebar that folds into a rail, or `custom()`. |
| `GlassTabSidebar` | The tab sidebar and its rail as a block of its own, with a header, a footer and tabs at its end, for a shell of your own. |
| `GlassSplitView`, `GlassSplitViewController` | A sidebar column beside its content, collapsing into one stack on a narrow window; the controller shows and hides the sidebar. |
| `GlassColumnDivider` | The edge of a column that a hand drags to resize it. |
| `GlassToggleSidebarIntent`, `GlassSelectTabIntent` | Show or hide the sidebar (control-command-S) and select a tab from the keyboard. |
| `GlassTabBar` | A tab bar of `GlassTabDestination`s, with an optional search tab and bottom accessory; `GlassTabBar.metricsOf` says whether it lays out compact or wide. |
| `GlassBarItem` | An item of a bar: a button (`GlassBarButton`), plain or prominent (`GlassBarButton.prominent`), a toolbar's search field (`GlassBarSearchItem`), or custom content (`GlassBarCustomItem`). |
| `GlassBarSpacer` | A break between capsules in a bar. |
| `GlassContentScroll` | Marks the scroll view the bars follow and draws its edge effects. |
| `GlassSafeAreaBar` | A bar of the app's own under the navigation bar or above the toolbar: the content keeps clear of it and the edge effect lies under it, as SwiftUI's `safeAreaBar`. |
| `GlassPageRoute` | A pushed page that slides in over the page below, or grows out of a `GlassZoomSource`. |

### Presentations

| Name | What it is |
| --- | --- |
| `GlassMenuAnchor` | Wraps a control, such as a `GlassButton`, whose glass grows into a menu. |
| `GlassContextMenu` | Shows a menu beside a lifted preview of its child when it is held. |
| `GlassMenuController` | Opens and closes a menu from code. |
| `GlassMenuItem`, `GlassSubmenu`, `GlassMenuSection`, `GlassMenuDivider`, `GlassMenuDeferred`, `GlassMenuWidget` | The entries of a menu. |
| `showGlassAlert` | Shows an alert and completes with the `GlassAlertAction` chosen. |
| `showGlassActionSheet` | Shows an action sheet and completes with the action chosen. |
| `showGlassSheet` | Shows a sheet over the page, with detents; a `GlassSheetController` reads and sets its detent from outside. |
| `showGlassFullScreen` | Shows a page over the whole screen, sliding up from the bottom. |
| `showGlassPopover` | Shows content in a popover next to its source. |
| `GlassCompactDatePicker` | A label that opens its picker in an overlay. |
| `GlassTooltip` | A short message that shows beside its child when it is held or hovered. |
| `showGlassToast`, `GlassToaster` | Shows a `GlassToast` at the top of the screen for a while. |
| `GlassEditMenu` | The edit menu over selected text or content. |

### Surfaces (`surfaces.dart`)

| Name | What it is |
| --- | --- |
| `GlassSurface` | A glass body behind its child, drawn by the ambient renderer, in a capsule, a rounded shape or any `outline`. `GlassSurface.live` follows a moving frame without rebuilding. |
| `GlassGroup` | Surfaces that belong together, for renderers and the parts of controls; apps use `GlassContainer`. `GlassMerge` says how they fuse. |
| `GlassContainer`, `GlassIsland` | Glass that morphs by id, as SwiftUI's `GlassEffectContainer` and `glassEffectID`: an island added beside another grows out of it, one that leaves shrinks back, one whose id another island takes flies there, and the rest materialize (`GlassIslandTransition`). |
| `GlassClip` | Clips its child to a glass body. |
| `GlassMaterialScope` | Says what the content below sits on, glass or an opaque fill. `GlassMaterialScope.opaque(color: ...)` around a card of your own color also draws the glass on it over that color, with no read of the screen. |
| `GlassRendererScope` | Sets the renderer below it. |
| `GlassRenderer` | The base class of every renderer. |
| `FlatGlassRenderer` | The flat renderer. |

A glass card of your own follows the renderer the app picks:

```dart
const GlassSurface(
  shape: LiquidRoundedSuperellipse(radius: 24),
  role: GlassRole.panel,
  child: Padding(padding: EdgeInsets.all(20), child: Text('A glass card')),
)
```

## Theming

`GlassScope(theme: GlassThemeData(...))` themes everything below it, and a
`GlassTheme` themes a subtree. A nested theme merges into the enclosing one.
When `data` changes, `GlassScope` moves to the new theme on a spring, or at
once under Reduce Motion.

- `GlassThemeData` holds `primaryColor` (the accent), `fontFamily`, a
  `GlassTextTheme` (a `TextStyle` per text role), a `GlassColorScheme`
  (every label level) and `styles`.
- A role's text style from the theme, `GlassTheme.textStyleOf(context,
  role)`, grows on that role's own Dynamic Type curve, as UIKit scales a
  custom font: a footnote in the app's font still grows as a footnote.
  `GlassDefaultTextStyle(role: ...)` sets it for the text below.
  `GlassTheme.colorsOf(context)` gives the scheme's label colors resolved
  for the traits at a place.
- Behind a modal presentation the accent dims to gray, as iOS dims the tint
  of what a modal covers; `GlassTintAdjustment` sets the mode for a subtree.
- Light and dark are traits, not theme: `GlassScope(traits:
  GlassTraitsOverrideData(brightness: Brightness.dark))` sets dark for the
  app and a `GlassTraitsOverride` for a subtree, a page with its bars among
  them. Flutter's own widgets, the renderer's glass and the default text below
  follow it, as they follow the platform's appearance. A bar unlike its page
  takes `GlassNavigationBarStyle(brightness: ...)` or the same field of
  `GlassToolbarStyle`. Three doors set traits over the same carriers:
  `MediaQuery` for Flutter's own fields, `MotionTraitsOverride`
  for Reduce Motion, and `GlassTraitsOverride` for all of them at once.
- Every control has a `*Style` (`GlassButtonStyle`, `GlassSwitchStyle`,
  `GlassSliderStyle`, and so on) shaped like Flutter's `ButtonStyle`, and a
  static `styleFrom` that builds one from plain values. A control reads a
  field from its own `style`, then from the theme's style of that type, then
  from its defaults (`GlassTheme.resolveStyle`). The theme keeps one style
  per widget class: every kind of `GlassButton` reads the one
  `GlassButtonStyle`.
- `GlassDynamicColor` resolves against brightness, contrast and interface
  level. `GlassColors` holds the iOS palette (`label`, `systemBlue`,
  `systemGroupedBackground`, and more). `GlassDynamicColor.resolve(color,
  context)` gives the color for the traits at `context`.

```dart
const accent = GlassDynamicColor.withBrightness(
  color: Color(0xFF34C759),
  darkColor: Color(0xFF30D158),
);

Widget themed(Widget app) => GlassScope(
  theme: GlassThemeData(
    primaryColor: accent,
    textTheme: const GlassTextTheme(
      body: TextStyle(fontFamily: 'Inter'),
      footnote: TextStyle(fontFamily: 'Inter', fontSize: 14),
    ),
    styles: [
      GlassSwitch.styleFrom(activeTrackColor: accent),
      GlassButton.styleFrom(foregroundColor: const Color(0xFFFF9500)),
    ],
  ),
  child: app,
);
```

```dart
GlassButton(
  onPressed: save,
  style: GlassButton.styleFrom(padding: const EdgeInsets.all(20)),
  child: const Text('Save'),
)
```

## Motion

The widgets move on the package's motion libraries
(`package:apple_liquid_glass/motion.dart`; the main import exports the part
an app needs): springs (`Spring`), values that keep their velocity when
retargeted (`MotionValue`, `withSpring`), gestures as pure logic, and the
presentations under the menus, alerts and sheets. A motion that is
interrupted continues from where it is, at the speed it has. A control or a
presentation of your own built on them moves as the package's do.

- `raw.dart` holds the behavior cores without a look (`RawGlassButton`,
  `RawGlassSwitch`, `RawGlassSlider`, `RawGlassStepper`, `RawGlassSelector`,
  and more). A core runs its control's motion and takes its input, focus,
  keys and semantics, and your builder draws it. Use one for a control with a
  look of your own.
- `motion_laws.dart` holds the laws themselves (`SwitchMotion`,
  `SliderMotion`, `SheetMotion`, `MenuMotion`, and more) as pure classes on
  `Motion`, for a component of your own and for tests. The main import
  leaves it out; import it on its own.

### The motion libraries

`package:apple_liquid_glass/motion.dart` exports the first four libraries
below. Each can also be imported alone.

| Library | What it holds |
| --- | --- |
| `package:apple_liquid_glass/motion/animation.dart` | The motion kernel: `MotionAnimation` (`Spring` in SwiftUI duration/bounce, UIKit response/dampingRatio, physical mass/stiffness/damping, and UIKit's legacy duration/damping form `Spring.settling`; `TimingCurve` with UIKit curves and additive stacking; `MotionSimulation`, an app's own kind on a Flutter `Simulation`), `MotionKeyframes` and `KeyframeValue`, `MotionAnimator` (scrubbable, reversible, interruptible animator), `MotionValue` and `MotionConverter` (`MotionConverter.of` names the built-in types; `TextStyleMotionConverter` moves `FontVariation` axes too), `withAnimation`, `withSpring` and `withoutAnimation`, `MotionSelection`, `MotionClock`, `ScrollDeceleration`, `PagingPhysics`, `ScrollToTopCurve`, `CaretBlinkMotion`, `SymbolEffectMotion`, `MotionPose` (the one look value: move, scale, turn, opacity, blur), `Motion` with parts such as `Presence`, `MotionRect` and `LayoutMotion`, and laws such as `Projection`, `RubberBand` and `Ramp`. No widgets. |
| `package:apple_liquid_glass/motion/input.dart` | Gestures as pure logic: `PressInteraction`, `TapInteraction`, `LongPressInteraction`, `DragInteraction`, `FollowInteraction` and more, side by side in one region or combined with `exclusively` and `sequenced`, and `InteractionSession`, which replays stamped input. Keyboard and accessibility commands arrive on the same path as touches. No widgets. |
| `package:apple_liquid_glass/motion/widgets.dart` | Motion and input in the widget tree: `MotionTransition` (with configurable alignment pivot) and `MotionDriven`, `MotionText` (zero-rebuild `RenderParagraph` style and variable-font animation), `MotionNumericText` (one render object; digits roll glyph by glyph and the width slides, through `NumericTextTransition.roll`, `.fade` or a subclass), `MotionContentTransition` (the size slides between children; `ContentTransition.fade`, `blurReplace`, `scale`, `slide` or a subclass answering a `MotionPose`), `MotionSymbol`, `MotionLayout` and `SliverMotionList`, `MotionMeasure`, `MotionScroll`, `MotionHaptic` and `MotionHapticScope` (the selection throttle and a `MotionHapticPlayer`: `GlassScope` installs UIKit's feedback generators on iOS and the Force Touch trackpad on macOS, through FFI), `InputRegion` and `InputZones`, `MotionScope`, `VisibleTickerMode` (an endless animation stops while it is off the screen), `MotionTraitsOverride`, `FrameCadenceScope` (the app's frame rate on a fast display), `MotionSource`, and `Matched` with `MotionNamespace` (an identity whose geometry flies to each new owner, as SwiftUI's `matchedGeometryEffect`). |
| `package:apple_liquid_glass/motion/presentation.dart` | Overlays: `Presentation` (the motion and the content), shown by `PresentationRoute` (a popup), `PresentationPageRoute` (a page), `PresentationRouteMixin` (custom modal routes), or `PresentationPortal` (no route), and `showPresentation`. Every shell handles focus, Escape, Back and screen readers. A route also follows Android's predictive back when its motion mixes in `PredictiveBack`. |
| `package:apple_liquid_glass/motion/testing.dart` | `ManualMotionClock`, a clock that moves only when told to, and `debugDrawnClocks`, the clocks a box draws its child from. Not exported by `motion.dart` or the main import. |

### A spring-driven value

A tap springs the square's scale between 1 and 1.5. A tap mid-flight turns it
around without a jump. `MotionTransition` applies the value to one composited
layer, so a frame of motion rebuilds no widget.

```dart
import 'package:flutter/widgets.dart';
import 'package:apple_liquid_glass/motion.dart';

class Grow extends StatefulWidget {
  const Grow({super.key});

  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> {
  final _scale = MotionValue<double>(1);

  void _toggle() => withSpring(
    Spring.bouncy,
    () => _scale.target = _scale.target == 1 ? 1.5 : 1,
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _toggle,
    child: MotionTransition(
      scale: _scale,
      child: const SizedBox.square(
        dimension: 80,
        child: ColoredBox(color: Color(0xFF007AFF)),
      ),
    ),
  );
}
```

`withSpring(spring, changes, completion: (finished) {})` hears when every value
the changes sent has rested (`true`), or that a later change sent one
elsewhere first (`false`). A `MotionValue<double>` also reads as a Flutter
`Animation` (`asAnimation`), for the SDK's transitions such as
`FadeTransition`.

### An interaction

A puck follows the finger and, on release, springs home with the finger's
velocity. Setting `target` outside `withSpring` makes the value jump, which
is what a value under a finger wants. `InputRegion` stamps every event with
its own time, so the drag ends exactly as a replay of it would.

```dart
class Puck extends StatefulWidget {
  const Puck({super.key});

  @override
  State<Puck> createState() => _PuckState();
}

class _PuckState extends State<Puck> {
  final _offset = MotionValue(Offset.zero);

  late final _drag = DragInteraction(
    onUpdate: (details) => _offset.target = details.translation,
    onEnd: (details) {
      _offset.velocity = details.velocity;
      withSpring(Spring.bouncy, () => _offset.target = Offset.zero);
    },
  );

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: [_drag],
    child: MotionTransition(
      offset: _offset,
      child: const SizedBox.square(
        dimension: 64,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFF9500),
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}
```

### A presentation

A presentation is a motion plus the content drawn over it. The motion mixes
in `Presented`: the shell calls `open` when it is shown and `leave` when it
is dismissed, and ends the route once `presence` is hidden. `Motion.select`
turns a read of the motion into a listenable for `MotionTransition`.

```dart
final class CardMotion extends Motion with Presented {
  CardMotion({super.clock});

  late final Presence _shown = own(Presence(openAnimation: Spring.snappy));

  late final MotionSelection<double> opacity = select((m) => m._shown.opacity);

  late final MotionSelection<double> scale = select(
    (m) => 0.9 + 0.1 * m._shown.progress,
  );

  @override
  PresenceStatus get presence => _shown.status;

  @override
  void open(double t) => _shown.open(t);

  @override
  bool leave(double t) {
    _shown.leave(t);
    return true;
  }
}

Future<void> showCard(BuildContext context) => showPresentation(
  context,
  PresentationRoute(
    presentation: Presentation<void, CardMotion>(
      motion: (environment) => CardMotion(clock: environment.clock),
      dim: (motion) => 0.3 * motion.opacity.value,
      semanticsLabel: 'Card',
      builder: (context, motion) => Center(
        child: MotionTransition(
          opacity: motion.opacity,
          scale: motion.scale,
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: const SizedBox(
              width: 240,
              height: 160,
              child: ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ),
    ),
  ),
);
```

### Testing

Every operation also has a form with an explicit time, so a motion built
from these values is a pure function of its inputs. `ManualMotionClock` runs
the frame phases only when told to:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';

void main() {
  test('the width springs to 200', () {
    final clock = ManualMotionClock();
    final width = MotionValue<double>(100, clock: clock);
    withSpring(Spring.snappy, () => width.target = 200);

    clock.advanceTo(0.1);
    expect(width.value, greaterThan(100));

    clock.advanceTo(2);
    expect(width.value, closeTo(200, 1));
  });
}
```

In a widget tree, `MotionClockScope` gives a subtree its clock, such as a
`ManualMotionClock`; `apple_liquid_glass_test` runs such a tree frame by frame
(`runMotionClock`) and checks it moves on that clock alone
(`expectOnMotionClock`).

## Accessibility

What the widgets do today:

- Semantics: controls take a `semanticLabel`. The stepper also takes
  `incrementSemanticLabel`, `decrementSemanticLabel` and
  `semanticFormatterCallback`. The
  words the widgets say to assistive technology come from
  `GlassLocalizations`: English (`DefaultGlassLocalizations`) unless the app
  lists a `LocalizationsDelegate<GlassLocalizations>` of its own in
  `localizationsDelegates`, beside Flutter's. The package's
  `DefaultGlassLocalizations.delegate` supports English alone, and in debug
  mode a locale the app loads no strings for is noted in the log once.
- Keyboard and focus: controls take a `focusNode` and `autofocus`. A button
  is pressed by the app's `ActivateIntent` (Space and Enter under a
  `WidgetsApp`) and by the accessibility tap. A control focused from the
  keyboard draws Flutter's Cupertino focus ring, and one under a mouse a
  hover response. A presentation moves focus in when it opens, keeps Tab
  inside while it is modal, closes on Escape and Back, and returns focus to
  the control that opened it.
- Touch targets: a button takes a finger within a 44 by 44 point area around
  a smaller body, where its parent leaves that room.
- Text scale: text follows the app's text scale. Some fixed-size parts cap
  it at a documented `maxTextScale` (`GlassTabBar`, `GlassDatePicker`,
  `RawGlassSearchField`).
- Contrast and bold text come from `MediaQuery` into `GlassTraits`.
  `GlassDynamicColor` has high-contrast variants.
- Reduce Motion is read from the platform (Reduce Motion or disabled
  animations) or from `MotionTraitsOverride`. A widget that moves
  differently under it says so in its dartdoc.
- Reduce Transparency: Flutter does not report it. `GlassScope` reads it on
  iOS, macOS and Windows through FFI, along with Show Borders on iOS and
  macOS and, on iOS, Prefer Cross-Fade Transitions, the Liquid Glass slider
  (unless the app's pubspec opts out, see `GlassTraits.glassSliderPosition`
  and the known issues below)
  and, from iOS 27, whether the system prefers that apps reduce their
  resource usage. Elsewhere, or to
  override it, pass it in with `GlassTraitsOverride(data:
  GlassTraitsOverrideData(reduceTransparency: true), child: ...)`. The liquid and
  fake renderers then draw glass as iOS 27 does under it: no refraction, a
  wide blur and a nearly flat face. A lifted lens keeps its glass but does
  not bend what it shows, and a scroll edge, soft or hard, covers its bar
  with the background and a hairline.

## Fidelity

Motion and metrics are measured on iOS 27 (iPhone 16 Pro) and replayed in
the package's tests. Where a widget departs from UIKit, or a value is not
measured, its dartdoc says so.

## Performance

Liquid glass costs GPU time on every frame it is on screen. Fake glass is
cheaper, and flat glass reads no backdrop and runs no shader. An app can let
its users choose by switching the renderer of its `GlassScope` at run time.
The controls keep their state across the switch. `AdaptiveGlassRenderer`
switches to its fallback on its own while
`GlassTraits.prefersReducedResourceUsage` is on, which `GlassScope` reads
from iOS 27.

The package installs the renderer's composer, so glass draws from copies of
what lies under it instead of reading the backdrop. An app that wants every
glass to read its backdrop calls `installLiquidGlassComposer(readsCopies:
false)` from `package:liquid_glass_renderer/composer.dart` before `runApp`.

## Known issues

- The Liquid Glass slider (Settings, Appearance) is read through symbols
  UIKit exports without declaring them, so they are in every iOS build of
  the app. App Review has not rejected them so far, but it may. To leave
  them out, opt out in the app's pubspec; the slider then reads as 0:

  ```yaml
  hooks:
    user_defines:
      apple_liquid_glass:
        liquid_glass_slider: false
  ```
- On Flutter 3.47, a glass container in a baseline row under an intrinsic
  height asserts in debug builds: Flutter's proxy boxes fall back to an
  asserting dry baseline there. Flutter 3.48 fixed it
  ([flutter/flutter#189723](https://github.com/flutter/flutter/issues/189723)).
- On Flutter 3.47, `flutter_test` checks for running animations right after
  a test's body, before its `addTearDown` callbacks run. A test there lets go
  of the motions it started inside its body; from 3.50 the check runs after
  the tear-downs.
- On macOS and Windows a text field's context menu is the platform's modal
  menu, which runs its own loop inside the call that opens it. Frames go on
  while it is open; on macOS timers and platform messages wait for it to
  close, as under any AppKit menu.
- On iOS before 16 a text field shows no edit menu: UIKit's edit menu
  interaction came with iOS 16. Pass a `contextMenuBuilder` to give such a
  field a menu. Over a read-only field UIKit's menu has Copy and Select All
  of its own and the field's Look Up, Search Web and Share by Flutter's
  titles: the system's Look Up and Translate need a text view of UIKit's.
- On Windows on Arm, an app's build links the `jni` package's plugin (the
  Android edit menu's) against the JDK CMake finds. An x64 JDK there fails
  the link (`LNK4272`, then `JNI_CreateJavaVM` unresolved); set `JAVA_HOME`
  to an ARM64 JDK before `flutter build windows`.
- In a Linux virtual machine under Parallels Desktop, whose OpenGL is virgl,
  some glass draws only in a few rectangles: see the renderer's
  limitations. `LIBGL_ALWAYS_SOFTWARE=1` draws it right there, on llvmpipe.
  Glass on a Linux machine with a GPU of its own has not been tried yet.
- Islands of a `GlassContainer` closer than its spacing fuse into one body
  only on liquid glass. Fake glass and the flat renderer draw each island on
  its own.
- On the iPhone Duo, `GlassTabScaffold` keeps its tab bar at the bottom,
  where UIKit stands its bars along the trailing edge.
- `GlassNavigationBar.preferredSize` gives the row of an iPhone and an iPad,
  54 points high. On the iPhone Duo the row is 58: read `extentOf(context)`
  there, as `GlassPageScaffold` does.
- Right to left, `GlassTimePicker`'s columns keep their left to right
  places, until UIKit's right to left layout of them is measured.
- On Android, what rides the keyboard, as a toolbar's search field does,
  trails it by a frame or two while it rises: Flutter draws the keyboard's
  inset after the system has moved the keyboard, so for the first tenth of a
  second of a fast rise the field sits under it.

## Example

The gallery in [`example`](example) opens every control, menu and
presentation live, with its parameters to turn and the renderer switchable
from any page. Greenhouse is at the top of its catalog:

```sh
cd packages/apple_liquid_glass/example
flutter run --release -t lib/gallery_main.dart
```

Its `lib/main.dart` is a short app of two tabs to copy from.

The animations in this README come from `dart run tool/readme/render.dart`,
which needs `img2webp` from libwebp.

## License

Apache 2.0, see [LICENSE](LICENSE).
