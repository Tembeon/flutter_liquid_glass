---
title: Goldens
words: golden, screenshot test, matchesGoldenFile
---

# Goldens

Compare a screen with a picture of it, with the glass that lies over the page in the picture.

A golden is a picture of a widget that a test compares with the one it draws now. Glass draws what
lies behind it and loads its shaders late, so a golden of glass needs a call of its own.

*Recording: The same button and label three times over the same stripes: flat, as fake glass, and as liquid glass that bends the stripes at its rim.*

One screen under three renderers. A golden of flat glass is the same on every machine. Compare the other two on one system.

## Compare a screen with its picture

`GlassTester.expectGlassGolden` takes a finder and a golden file, as `matchesGoldenFile` does:

```dart title="test/beds_golden_test.dart" {5,9-12}
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpGlassGoldens(window: GlassTestWindows.iPhone);

  testWidgets('the beds page', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
    await tester.expectGlassGolden(
      find.byType(BedsPage),
      'goldens/beds.png',
    );
  });
}
```

`setUpGlassGoldens` sets the file up in one line. It loads the fonts your app bundles, its icon fonts
among them, loads the glass, and takes the debug banner off. Before each test it starts a fresh motion
clock, has liquid glass draw as if no test had drawn any before, lays the view out as the `window`, and
gives the platform the `locale` you name. It works as well in the `testExecutable` of a
`flutter_test_config.dart`, for every file of a folder. A date the page reads from `DateTime.now` is
yours to fix.

Run `flutter test --update-goldens` to write the picture, look at it, and commit it. Later runs
compare against it pixel for pixel.

`expectGlassGolden` takes the place of `matchesGoldenFile` for two reasons.

**The page under the glass.** `matchesGoldenFile` captures a widget from the nearest repaint
boundary. Glass draws what lies under it, and that is outside the widget's own layers, so the picture
shows glass over nothing. `expectGlassGolden` captures the whole view and cuts the widget's rectangle
out of it, rounded out to whole device pixels.

**The wait.** Liquid glass draws as fake glass until its shaders have loaded. That takes real time,
which a pump does not pass. So the call waits for the shaders, then for 200 ms of real time in which
painted glass loads the rest, then for the motion to rest, as [`settleMotion`](testing/motion) does.
Without the wait the picture depends on how fast the machine was.

## Pick the glass

| Renderer | What the picture proves | Where to compare it |
| --- | --- | --- |
| `FlatGlassRenderer`, the default of `GlassTestApp` | Layout, text, colors, the state of each control | Every machine that draws text the same way |
| `FakeGlassRenderer` | The above, with blur and tint in place of the glass | One operating system |
| `LiquidGlassRenderer` | What a user sees on a phone that runs liquid glass | One operating system |

Most screens need flat glass alone. Take liquid glass for the few pictures where the glass is the
point, and give the renderer to `GlassTestApp`, so what the page presents draws with it too:

```dart title="test/glass_golden_test.dart" {8,11,14,20-23}
import 'dart:io';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';

final _skip = !Platform.isMacOS || !ui.ImageFilter.isShaderFilterSupported;

void main() {
  setUpGlassGoldens(window: GlassTestWindows.iPhone);

  testWidgets(
    'the beds page in liquid glass',
    tags: 'golden',
    skip: _skip,
    (tester) async {
      await tester.pumpWidget(
        const GlassTestApp(
          renderer: LiquidGlassRenderer(),
          home: BedsPage(),
        ),
      );
      await tester.expectGlassGolden(
        find.byType(BedsPage),
        'goldens/beds_glass.png',
      );
    },
  );
}
```

Liquid glass needs Impeller and Flutter GPU, which `flutter test` leaves off:

```sh
flutter test --enable-impeller --enable-flutter-gpu --tags golden
```

Without `--enable-impeller` the engine runs no shader filter, `isShaderFilterSupported` is false, and
liquid glass draws as fake glass. The `skip` turns that run into a skipped test. Without it the test
would compare fake glass with a picture of liquid glass, or write fake glass into the picture. The
`skip` can't see the second flag: a run with Impeller alone passes it and draws fake glass, so keep
the two together in one script.

`setUpGlassGoldens` loads the shaders outside any test, as `precacheGlass` in a `setUpAll` does. A load
that starts inside a test can only finish inside that test, so in a file without either, where an
earlier test pumped liquid glass, `expectGlassGolden` waits 10 s and fails with `The glass did not load`.
Keep the line at the top of `main`: in a group that runs after such a test the load never returns.

## Show an open menu

[`pickGlassMenuItem`](testing/overview#act-as-a-finger) waits until the menu has closed. For a
picture of the open menu tap its button yourself. `HomePage` stands here for a page with a Sort button
that opens a menu:

```dart {4-6}
testWidgets('the page with its sort menu open', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: HomePage()));
  await tester.tap(find.text('Sort'));
  await tester.expectGlassGolden(
    find.byType(HomePage),
    'goldens/home_sort.png',
  );
});
```

`expectGlassGolden` waits until the menu rests, so there is no wait between the two. The picture shows
the page with the menu over it. A `GlassButton` that opened the menu isn't in it, because its glass has
turned into the menu.

Give it the page and not the button. The menu is drawn above the page and belongs to no widget in it,
and the picture is cut to the rectangle of the widget you name. For the button that leaves the few
points of the menu that lie over it.

For a submenu, call `settleMotion` and tap its title before you take the picture. For a context menu,
`openGlassContextMenu` holds the widget and leaves the menu open. A sheet or an alert needs no more
than the tap that opens it.

## Keep one system for them

`matchesGoldenFile` counts every pixel, and one that is a single level off fails the test. Under
`flutter test` your graphics card plays no part: the tester draws Impeller's frames on the processor,
through a software Vulkan. The operating system still matters. In this repository's own tests a pixel
of glass came out one level different on Linux than on macOS.

So the repository keeps its goldens of fake and liquid glass to one system. It renders them on macOS
27.2.1, compares them on a CI image with macOS 27.0.1, which was checked to draw the same pixels, and
skips them on Linux. How far apart other systems are, nobody has measured.

- Tag the tests `golden`, and leave the tag out of the everyday run with `--exclude-tags golden`.
- Compare on one CI image, and pin its version. When the image moves on, render the references again
  in a change of their own.
- Update them on the image that compares them, or on a machine whose pixels you have checked against
  it.

```yaml title="dart_test.yaml"
tags:
  golden:
```

Declaring the tag keeps `flutter test` from warning about it.

## Read the picture you get

flutter_test draws text in a font of its own, a box a letter, unless the test loads fonts first.
`setUpGlassGoldens` loads those of your app's bundle, so text and icons in them read as they do in the
app. Text in the system's font, which glass widgets use unless their theme names another, stays boxes:
no test has that font, and no machine's fonts get into the picture. For a page people read in the
picture, bundle a font and name it in the theme.

Without `setUpGlassGoldens` the picture also shows Flutter's red debug banner in the corner.

Shadows come out as hard edges, which flutter_test does so that pictures match across machines. A
golden that is about a shadow sets `debugDisableShadows = false` before it pumps the screen, and back
to true before the test ends.

## Prefer a finder where one will do

A golden says that something changed, and leaves you to find out what. A test that taps a switch and
reads the count under it says what broke. It also survives the next change of the font. Keep goldens
for what no finder can ask: the glass itself, a gradient, a chart, the order things overlap in.
