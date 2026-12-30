---
title: GlassApp and GlassScope
words: root widget, widget preview
names: GlassApp, GlassBarColumnBehavior, GlassKeyboardReader, GlassPlatformScope, GlassScope
---

# GlassApp and GlassScope

The app widget, and the scope it puts above its navigator. The scope holds the theme, the renderer and the settings your app overrides, and reads from the system what Flutter doesn't report.

*Recording: The settings page of a radio app over two photos. Its switches turn the whole app dark and its bars from glass to flat, and a segmented control changes the accent from blue to pink.*

```dart
Widget build(BuildContext context) => GlassScope(
  traits: GlassTraitsOverrideData(brightness: _dark ? Brightness.dark : null),
  theme: GlassThemeData(primaryColor: _accent.color),
  renderer: _glass ? const LiquidGlassRenderer() : const FlatGlassRenderer(),
  child: SettingsPage(
    dark: _dark,
    onDark: (dark) => setState(() => _dark = dark),
    accent: _accent,
    onAccent: (accent) => setState(() => _accent = accent),
    glass: _glass,
    onGlass: (glass) => setState(() => _glass = glass),
  ),
);
```

The whole demo: [`scope/settings.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scope/settings.dart).

Every component looks up the tree for three things: what the reader's settings are, what the app's
theme is, and who draws the glass. A `GlassScope` answers all three. The app above changes itself by
building its scope with other values.

## Put it above the navigator

A `GlassApp` has a scope and hands it its own `theme`, `themeSpring`, `traits`, `renderer`,
`barColumnBehavior` and `maxMotionFrameRate`:

```dart
void main() => runApp(
  const GlassApp(
    theme: GlassThemeData(primaryColor: GlassColors.systemIndigo),
    home: HomePage(),
  ),
);
```

In a `MaterialApp` or a `CupertinoApp` you place the scope, in `builder`:

```dart
CupertinoApp(
  builder: (context, child) => GlassScope(child: GlassToaster(child: child!)),
  home: const HomePage(),
)
```

`builder` wraps the navigator, so every page, sheet and alert is below the scope. Around `home` it
would cover the first page only: the next page you push is a neighbor of that one, not a child, and
would draw flat in the default blue. A `MaterialApp` needs one line more:
[In an existing app](guide/existing-app) goes on from here.

`GlassToaster` is where toasts appear. The scope doesn't bring one, and `showGlassToast` throws without
it.

### What GlassApp puts together

`GlassApp` is Flutter's `WidgetsApp` with these lines around it, and a `HeroController` for the pages of
other packages. Write them yourself when you want something between them, or another order:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(
    WidgetsApp(
      color: const Color(0xFF0088FF),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(settings: settings, builder: builder),
      builder: (context, child) =>
          GlassScope(child: GlassToaster(child: child!)),
      home: const HomePage(),
    ),
  );
}
```

The other parameters of `WidgetsApp` are there under their names. `GlassApp.builder` wraps the navigator
inside the scope, so what you put there has the theme too. `GlassApp.router` takes a
`RouterConfig`, such as a `GoRouter` whose pages are [`GlassPage`s](guide/router).

## What you set

| Argument | Sets | Default |
| --- | --- | --- |
| `GlassScope.theme` | The accent, text and the look of components. See [Theme](guide/theme) | iOS |
| `GlassScope.renderer` | Who draws the glass. See [Renderers](guide/renderers) | Liquid glass where the device draws it well, flat glass elsewhere |
| `GlassScope.traits` | System settings your app overrides, such as dark mode. See [Traits](guide/traits) | What the system says |
| `GlassScope.themeSpring` | How a new theme arrives | `Spring.smooth` |
| `GlassScope.barColumnBehavior` | Whether an iPhone Duo shows its side column | It does |
| `GlassScope.maxMotionFrameRate` | How often components move at most, to save power. See [Performance](guide/performance#save-power-on-a-fast-screen) | In every frame |
| `GlassScope.keyboardReader` | Where the keyboard's frames come from | The system |

All but the keyboard reader can change while the app runs. The components keep their state: a slider
under a finger stays under it when the glass turns flat. A new theme moves in on its spring, and
lands at once under Reduce Motion.

The scope also sets the default text of what's below it: a plain `Text` draws in the body style, 17
points in the label color.

For one part of an app there is a smaller widget for each of the three:

| Widget | Changes below it |
| --- | --- |
| `GlassTheme` | The theme, laid over the one above |
| `GlassTraitsOverride` | Any of the traits |
| `GlassRendererScope` | The renderer |

Around a page they reach its bars too. The bar that the glass pages of a navigator share lies above them all,
so it takes the theme, the traits and the renderer of the page a push or a pop leads to, as the motion
starts. Its language and its reading direction stay the navigator's.

You can nest a whole `GlassScope` too, as the recording does. Its theme is laid over the outer one
and animates by itself. Its renderer isn't: a nested scope that names none starts again from the
default. An app that draws flat has to say `FlatGlassRenderer` in the inner scope as well, or use the
smaller widgets, which leave the renderer alone.

## What it reads from the system

Flutter tells an app its size, its brightness and some of the accessibility settings. iOS decides
more than that, so the scope asks the system:

| Platform | Read |
| --- | --- |
| iOS, the window | Size classes, the fold and side column of an iPhone Duo, areas the hardware covers |
| iOS, settings | Reduce Transparency, Prefer Cross-Fade Transitions, Show Borders, Reduce Highlighting Effects, the Liquid Glass slider, and whether the system wants apps to use fewer resources |
| macOS, settings | Reduce Motion, Increase Contrast, Reduce Transparency, Show Borders, Reduce Highlighting Effects |
| Windows, settings | Animation effects and transparency effects, as Reduce Motion and Reduce Transparency |
| Android, Linux, the web | Nothing. Flutter's own values apply |

A setting the running system doesn't know yet counts as not set. A change on iOS and macOS arrives at
once. Windows doesn't announce one, so the scope looks again when the app comes back to the front,
as it does after a visit to Settings.

The components follow all of it, and your widgets can read it from `GlassTraits`. A setting found
this way only adds to what Flutter says: it never turns Reduce Motion off when Flutter has it on.
Your own `GlassScope.traits` win over both.

In `flutter test` nothing is read, so a test never depends on the settings of the Mac it runs on.

The part that reads is `GlassPlatformScope`. Put one above your `WidgetsApp` if something up there
needs those values. The outermost one does the reading and the others use it.

## The keyboard

On iOS a finger can drag the keyboard down. Flutter keeps the bottom inset at the open height until
that finger lifts. The scope reads where the keyboard is in each frame and puts that in the inset,
so a bar rides on top of it all the way down. The value is in the `viewInsets` of the `MediaQuery`
as usual, so plain Flutter widgets move with it too.

The drag is off until a page asks for it:

```dart
GlassContentScroll(
  keyboardDismissBehavior: GlassKeyboardDismissBehavior.interactive,
  child: messages,
)
```

The scope follows the keyboard through Flutter's text input view. If that view is missing, or already
has an accessory view of its own, the scope uses Flutter's inset and prints the reason once, in a
line that starts with `GlassScope: the keyboard follows the view insets`.

`GlassKeyboardReader` is the seam behind it. A test gives the scope a keyboard it moves by hand,
`GlassTestKeyboard` from `apple_liquid_glass_test`:

```dart
testWidgets('the bar rides the keyboard', (tester) async {
  final keyboard = GlassTestKeyboard();
  await tester.pumpWidget(
    GlassScope(keyboardReader: keyboard, child: const SearchPage()),
  );
});
```

Only the outermost scope reads a keyboard, and only one: pass the same reader in every build.
[Windows and size classes](guide/environment) has the widgets that move with the keyboard.

## The side column of an iPhone Duo

An iPhone Duo has its status bar in a column at the side, and the buttons and tabs of an app's bars
with it. A scope can turn the column off, so the Duo lays out like any iPhone, with the status bar on
top:

```dart
GlassScope(
  barColumnBehavior: GlassBarColumnBehavior.disabled,
  child: child,
)
```

Values of `GlassBarColumnBehavior`:

- `automatic`: The system decides: on the Duo the column shows, and the bars and tabs of this package stand in it. The default.
- `disabled`: No column: the status bar goes back to the top, and the safe area with it.

The deepest scope that says something decides, so one page can turn the column off while it is
shown. A Swift runner with its own view controller that already answers `preferredVerticalBarBehavior`
keeps its answer. [Windows and size classes](guide/environment#the-iphone-duos-bar-column) shows what
moves into the column and how to find it.

## Your own glass

An app that also draws glass with `liquid_glass_renderer` directly gets the reader's settings for it.
The scope puts a `LiquidGlassTheme` in the tree with the Liquid Glass slider, Reduce Transparency,
Reduce Motion and the wish for fewer resources, so your `LiquidGlassLayer` changes together with the
bars. `GlassScope.renderer` doesn't reach it: with a `FlatGlassRenderer` the bars draw flat and
your layer stays glass.

## Without one

Components work without a scope. They draw flat, in iOS's colors, and take the brightness and text
size of the `MediaQuery`. That's what you see in a test that forgot it, or in a preview. An app in a debug
build prints once that glass draws flat, and which widget has it.

[Widget previews](https://docs.flutter.dev/tools/widget-previewer) build each widget outside your app, so
give them a scope as their `wrapper`. The previewer runs on the web, which draws no liquid glass, so ask for
fake glass to see a blur there:

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

abstract final class SavePreviews {
  static Widget withGlass(Widget child) => GlassScope(
    renderer: const AdaptiveGlassRenderer(fallback: FakeGlassRenderer()),
    child: child,
  );

  @Preview(name: 'Save', size: Size(300, 120), wrapper: withGlass)
  static Widget button() => Center(
    child: GlassButton(onPressed: () {}, child: const Text('Save')),
  );
}
```

## Reference

### GlassScope

Parameters of `GlassScope`:

- `child`: `Widget`, required. The subtree the traits, theme and renderer apply to.
- `theme`: `GlassThemeData`, by default `const GlassThemeData()`. The theme of the controls below.
- `traits`: `GlassTraitsOverrideData`, by default `const GlassTraitsOverrideData()`. The traits the app sets over the platform's, such as a dark appearance: a `GlassTraitsOverride` over the whole app.
- `renderer`: `GlassRenderer`, by default `const AdaptiveGlassRenderer()`. The renderer that draws the glass below.
- `themeSpring`: `Spring`, by default `Spring.smooth`. The spring the theme moves on when `theme` changes.
- `barColumnBehavior`: `GlassBarColumnBehavior?`. Whether the iPhone Duo shows its side column; null leaves it to the other scopes.
- `maxMotionFrameRate`: `double?`. The most times a second the widgets' own motion moves, or null, the default, to move it in every frame the app draws (`FrameCadenceScope.maxMotionFrameRate`).
- `keyboardReader`: `GlassKeyboardReader?`. Reads the software keyboard in place of the platform's; null reads UIKit's notifications, and its frames where it lets the keyboard be followed, on iOS.

### GlassApp

Parameters of `GlassApp`:

- `home`: `Widget?`. The first page, or null for an app that starts from `routes`, `onGenerateRoute` or `builder`.
- `theme`: `GlassThemeData`, by default `const GlassThemeData()`. The accent, the text and the look of the widgets (`GlassScope.theme`).
- `themeSpring`: `Spring`, by default `Spring.smooth`. The spring everything moves on when `theme` changes (`GlassScope.themeSpring`).
- `traits`: `GlassTraitsOverrideData`, by default `const GlassTraitsOverrideData()`. The system's settings the app overrides, such as a dark appearance (`GlassScope.traits`).
- `renderer`: `GlassRenderer`, by default `const AdaptiveGlassRenderer()`. Who draws the glass (`GlassScope.renderer`).
- `barColumnBehavior`: `GlassBarColumnBehavior?`. Whether an iPhone Duo shows its side column (`GlassScope.barColumnBehavior`).
- `maxMotionFrameRate`: `double?`. The most times a second the widgets' own motion moves, or null to move it in every frame the app draws (`GlassScope.maxMotionFrameRate`).
- `navigatorKey`: `GlobalKey<NavigatorState>?`. The key of the navigator, to push pages with no context at hand.
- `navigatorObservers`: `List<NavigatorObserver>`, by default `const []`. What hears of the pages the navigator pushes and pops.
- `routes`: `Map<String, WidgetBuilder>`, by default `const {}`. The pages by name, each a `GlassPageRoute`.
- `initialRoute`: `String?`. The name of the first page, or null for what the platform opened the app with.
- `onGenerateRoute`: `RouteFactory?`. Makes the route of a name that `routes` does not have.
- `onGenerateInitialRoutes`: `InitialRouteListFactory?`. Makes the pages of `initialRoute`, for a name with several.
- `onUnknownRoute`: `RouteFactory?`. Makes the route of a name nothing else knows.
- `onNavigationNotification`: `NotificationListenerCallback<NavigationNotification>?`. Called when a navigator below can or cannot take the system's back ([`WidgetsApp.onNavigationNotification`](https://api.flutter.dev/flutter/widgets/WidgetsApp/onNavigationNotification.html)).
- `builder`: `TransitionBuilder?`. Wraps the navigator, under the scope and the toaster: its context has the app's theme and traits, and what it builds is above every page, sheet and alert.
- `title`: `String?`. What the system calls the app, as in Android's recent apps.
- `onGenerateTitle`: `GenerateAppTitle?`. Makes the `title` in the app's language.
- `color`: `Color?`. The color the system shows the app with, as in Android's recent apps, or null for the theme's accent in light.
- `locale`: `Locale?`. The app's language, or null for the system's.
- `localizationsDelegates`: `Iterable<LocalizationsDelegate<Object?>>?`. The words of the app's packages in each language, such as a delegate of `GlassLocalizations`, whose words are English without one.
- `localeListResolutionCallback`: `LocaleListResolutionCallback?`. Picks the app's language from the system's list.
- `localeResolutionCallback`: `LocaleResolutionCallback?`. Picks the app's language from the system's first.
- `supportedLocales`: `Iterable<Locale>`, by default `const [Locale('en', 'US')]`. The languages the app has.
- `scrollBehavior`: `ScrollBehavior?`. How scroll views in the app move, or null for Flutter's, which scrolls as each platform does.
- `shortcuts`: `Map<ShortcutActivator, Intent>?`. The app's keys, in place of [`WidgetsApp.defaultShortcuts`](https://api.flutter.dev/flutter/widgets/WidgetsApp/defaultShortcuts.html).
- `actions`: `Map<Type, Action<Intent>>?`. What the app's intents do, in place of [`WidgetsApp.defaultActions`](https://api.flutter.dev/flutter/widgets/WidgetsApp/defaultActions.html).
- `restorationScopeId`: `String?`. The id the app's state is restored under, or null to restore none.
- `showPerformanceOverlay`: `bool`, by default `false`. Whether the frame times show over the app.
- `showSemanticsDebugger`: `bool`, by default `false`. Whether the app shows what assistive technologies read in place of its pages.
- `debugShowCheckedModeBanner`: `bool`, by default `true`. Whether a debug build says so in a corner.

- GlassApp: An app of glass pages: a [`WidgetsApp`](https://api.flutter.dev/flutter/widgets/WidgetsApp-class.html) with a `GlassScope` and a `GlassToaster` above its navigator, whose pages are `GlassPageRoute`s.
- GlassBarColumnBehavior: Whether the iPhone Duo shows its side column: the vertical bar UIKit puts along one edge of the screen, with the status bar in it.
- GlassKeyboardReader: Reads the software keyboard, and notifies on each of the platform's keyboard notifications.
- GlassPlatformScope: Reads what the operating system decides about the window and gives it to `GlassEnvironment.of` below it, and the accessibility settings Flutter does not report, which it gives to `GlassTraits.of`.
- GlassScope: The root of an app's glass: the traits, theme and renderer of every control below, and the rate the app draws frames at.
