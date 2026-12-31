---
title: Install
words: pubspec, pub add, dependency, setup, flutter gpu, impeller, git
---

# Install

Add the packages, turn on Flutter GPU for each platform you ship, and load the shaders before the first frame.

*Recording: The same disc and pill twice over tulips. The first pair bends the flowers at its edge, the second is a plain translucent fill*

The same two widgets with every step done, and without Flutter GPU or a GlassApp around them.

Three things have to be in place: the packages, a switch in each platform's folder, and a `GlassApp`
in `lib/main.dart`. A step you miss does not crash the app. It draws flat glass, a plain fill, which is
easy to take for a bug.

## What you need

| | |
| --- | --- |
| Flutter | 3.47.1 or newer. 3.47.0 works too, but its Windows and Linux runners cannot turn on Flutter GPU |
| Dart | 3.13 or newer, which every Flutter above has |
| iOS | 15 or newer, built with an Xcode that has the iOS 27.1 SDK or a later one |
| Android | API 24 or newer |
| macOS | 12 or newer |
| Impeller | On by default everywhere but the web. Skia is not supported |
| To see liquid glass | An iPhone, an Android phone or a desktop. The iOS Simulator draws [flat glass](guide/renderers) with every step done: a translucent fill that blurs and bends nothing |

## Add the packages

`apple_liquid_glass` has the widgets and brings `liquid_glass_renderer`, the shaders under them.
`cupertino_ui` and `cupertino_icons` are for `CupertinoIcons`: the widgets draw their own glyphs, and
the samples on this site use these for everything else. An app that still imports
`package:flutter/material.dart` [leaves `cupertino_ui` out](guide/existing-app).

**Take them from Git until the beta is on pub.dev** `flutter pub add apple_liquid_glass` still resolves to `1.0.0-dev.3`, which has the name and none of
the widgets, and `apple_liquid_glass_test` is not on pub.dev at all. Until `1.0.0-beta.1` is
published, take all three from Git, as below.

Add these lines to the `pubspec.yaml` of your app, or of a new one from `flutter create`. Keep what
else is in it, and run `flutter pub get`:

```yaml title="pubspec.yaml"
environment:
  sdk: ^3.13.0

dependencies:
  flutter:
    sdk: flutter
  apple_liquid_glass: ^1.0.0-dev.3
  cupertino_icons: ^1.0.8
  cupertino_ui: ^1.1.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  apple_liquid_glass_test: any

dependency_overrides:
  apple_liquid_glass:
    git:
      url: https://github.com/Tembeon/flutter_liquid_glass.git
      ref: main
      path: packages/apple_liquid_glass
  apple_liquid_glass_test:
    git:
      url: https://github.com/Tembeon/flutter_liquid_glass.git
      ref: main
      path: packages/apple_liquid_glass_test
  liquid_glass_renderer:
    git:
      url: https://github.com/Tembeon/flutter_liquid_glass.git
      ref: main
      path: packages/liquid_glass_renderer
```

They are overrides because the packages ask for each other by version, and pub does not take a
package from Git where another one asks pub.dev for it. Override all of them: with the renderer left
out, pub takes the old one and the widgets do not compile. Put a commit in place of `main`, the same
one three times, to stay on one version: the API may still change before 1.0.

Set `sdk` to `^3.13.0` or higher even if your Flutter is newer. The samples here declare classes with
[primary constructors](guide/first-app#a-word-on-the-syntax), and Dart reads your files in the
language version that line names.

## Turn on Flutter GPU

Liquid glass draws part of its picture through Flutter GPU, which Flutter leaves off. Each platform
folder has a switch of its own. Without it the app runs and draws flat glass.

### iOS and macOS

In `ios/Runner/Info.plist` and `macos/Runner/Info.plist`:

```xml title="Info.plist"
<key>FLTEnableFlutterGPU</key>
<true/>
```

The case matters: `FLTEnableFlutterGpu` is a different key, and nobody reads it.

The package also compiles a few Objective-C files when your app builds, which read the window and
the accessibility settings. They use classes of the iOS 27.1 SDK, so an older Xcode stops at an
unknown type such as `UIVerticalBarBehavior`. Where there is no SDK at all, as with the Command Line Tools
alone, the build stops and says how to install and choose Xcode. The app you build still runs on iOS 15.

### Android

In `android/app/src/main/AndroidManifest.xml`, inside `<application>`:

```xml title="AndroidManifest.xml"
<meta-data
    android:name="io.flutter.embedding.android.EnableFlutterGPU"
    android:value="true" />
```

Full glass also needs Vulkan. On a phone where Impeller falls back to OpenGL ES the app draws flat glass:
[which ones those are](guide/platforms#what-each-one-draws).

### Windows

In `windows/runner/main.cpp`, right after the project is made:

```cpp title="main.cpp" ins={2}
flutter::DartProject project(L"data");
project.set_enable_flutter_gpu(true);
```

On Windows on Arm, point `JAVA_HOME` at an ARM64 JDK before you build.

### Linux

In `linux/runner/my_application.cc`, right after the project is made:

```cpp title="my_application.cc" ins={2}
g_autoptr(FlDartProject) project = fl_dart_project_new();
fl_dart_project_set_enable_flutter_gpu(project, TRUE);
```

In a virtual machine under Parallels, start the app with `LIBGL_ALWAYS_SOFTWARE=1`, or some of the
glass is missing.

### Web

Nothing to turn on. The web has no Impeller, so the app draws flat glass there, or
[fake glass if you ask for it](guide/renderers#name-one-yourself).

**For one run** `flutter run --enable-flutter-gpu` turns it on for that run on every platform, without a change to
the project.

## Load the shaders before the first frame

This is a whole `lib/main.dart` for a new one, with your first page in place of
`HomePage`. [Your first app](guide/first-app) starts from it:

```dart title="lib/main.dart"
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

void main() => runApp(const GlassApp(home: HomePage()));
```

`GlassApp` keeps the launch screen up until the shaders are in, so the first frame already draws
liquid glass. It also puts a [scope](guide/scope) above your pages, which gives every widget below
it the theme, the accessibility settings and the renderer.

[An app you already have](guide/existing-app) keeps its `MaterialApp`. It takes a `GlassScope` in
its `builder` and waits for the shaders itself:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(const MyApp());
}
```

Without the wait the app starts a little sooner, and its first glass is flat for a frame or two.

`precacheGlass(warmUp: true)` also draws each kind of glass once out of sight. That costs an
offscreen frame on every launch, and saves a hitch the first time a mid-range Android phone meets a
kind of glass after the app was installed.

## See that it works

`precacheGlass` gives back what the device can draw, and the reason when that is not liquid glass.
Print it in `main`:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint(switch (await precacheGlass()) {
    LiquidGlassAvailableSupport(deviceClass: LiquidGlassDeviceClass.capable) =>
      'Liquid glass',
    LiquidGlassAvailableSupport(:final deviceClass) =>
      'Flat glass, for a weak GPU: ${deviceClass.name}',
    LiquidGlassUnavailableSupport(:final reason) => 'Flat glass: $reason',
    LiquidGlassPendingSupport() => 'The shaders are still loading',
  });
  runApp(const MyApp());
}
```

The second line is what the iOS Simulator prints, with `appleBeforeA13`: its GPU passes for an old
one.

## Check the setup

`doctor` looks for each step in the folder of your app, and says what is missing and what to write:

```sh
dart run apple_liquid_glass:doctor
dart run apple_liquid_glass:doctor --fix
```

```text
[✓] ios: Flutter GPU is on.
[!] android: Flutter GPU is off, so every glass is flat glass.
    Add this to android/app/src/main/AndroidManifest.xml, inside <application>:
    <meta-data
        android:name="io.flutter.embedding.android.EnableFlutterGPU"
        android:value="true" />
[✓] A GlassApp is there, with its scope.
[✓] The shaders load before the first frame.

1 missing. To turn Flutter GPU on: dart run apple_liquid_glass:doctor --fix
Each step in full: dart run apple_liquid_glass:docs show guide/install
```

It exits with 1 when something is missing, so your CI can ask too. `--fix` turns Flutter GPU on in each
platform folder where it is off, and changes nothing else. The Dart code it only reads, as text: a scope
that comes from another package of yours counts as missing.

## When something looks wrong

| What you see | What is missing |
| --- | --- |
| Glass is a plain fill that neither blurs nor bends what is behind it, and the log has an error "while loading liquid glass shaders" | Flutter GPU is off in this platform's folder, or the app was not rebuilt after you turned it on. The error ends in the line this platform needs |
| The same, and the log of a debug build says that the GPU draws full glass slowly, or nothing at all | The device: the iOS Simulator, an iPhone or iPad before the A13, OpenGL ES on Android, or the web, which logs nothing. `GlassScope` picks flat glass there by itself, and [the policy](guide/renderers#how-the-adaptive-renderer-decides) turns liquid glass on where the GPU can draw it |
| Buttons and bars are plain fills with no blur, and the log of a debug build says that glass draws flat | No `GlassScope` above them. A page pushed on a navigator that stands above the scope has none either |
| Plain text on a glass page of a `MaterialApp` is red, in a monospaced font | The `GlassScope` stands around the app. Put it [in the app's `builder`](guide/existing-app#put-the-scope-in-the-builder) |
| "showGlassToast found no GlassToaster." | A `GlassToaster` under the scope and above the navigator |
| "GlassToaster found no Directionality." | The `GlassToaster` stands around the app. It goes in the app's `builder` too |
| Icons are boxes with a cross | `cupertino_icons` is not in your `pubspec.yaml` |
| `GlassScope` is undefined after `pub add` | The package came from pub.dev. Take it [from Git](#add-the-packages) |
| The build stops in `package:liquid_glass_renderer` with "Read-only file system" or "Permission denied" | A pub cache you may write to. The renderer compiles its shaders into its folder there, for the Flutter you build with: point `PUB_CACHE` at a folder of your own |
| Errors at `class const` | `environment: sdk:` is below `^3.13.0` |
| Errors inside `package:apple_liquid_glass` as it compiles | Only that package is from Git. Override `liquid_glass_renderer` as well |
| "version solving failed", with "from hosted is required" or "from git is forbidden" | A package from Git stands under `dependencies` and not under `dependency_overrides` |

## Leave the Liquid Glass slider out

iOS 27 has a slider in its settings for how clear glass is, and the package follows it. UIKit does
not declare a way to read it, so the package looks up symbols that Apple has not made public. App
Review has let them through so far, and may stop doing so. This leaves them out of your build:

```yaml title="pubspec.yaml"
hooks:
  user_defines:
    apple_liquid_glass:
      liquid_glass_slider: false
```

Your glass then looks as it does with the slider at Clear, wherever the user puts it.

## Next

[Build a small app](guide/first-app) step by step, or
[add glass to one you have](guide/existing-app). What each platform draws is in
[Platforms](guide/platforms). Your tests run with a plain `flutter test`, as
[Testing an app](testing/overview) shows. Only a test that draws liquid glass needs two flags, and
[Goldens](testing/goldens#pick-the-glass) has them.
