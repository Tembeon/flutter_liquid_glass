---
title: Now playing
words: music player, audio player, album art, artwork, color from image, dominant color, palette_generator
---

# Now playing

A music app in one file. The mini player opens into a full screen by zoom, and the play button takes the color of the artwork.

*Recording: A tap on the mini player opens it into a full screen filled by the artwork, with clear glass buttons over it. A finger drags the position bar, the next track changes the artwork and the color of the play button, and a drag down shrinks the page back into the mini player, where a tap pauses it.*

This is the whole app but for its pictures: `Photo` holds this site's, so give
`Track.art` an `ImageProvider` of your own. Open `MusicApp` as a page of an app that has a
`GlassScope` above its navigator, as in [Your first app](guide/first-app): without one, glass
draws flat.

## How it is built

### The page grows out of the bar

A `GlassZoomSource` marks the widget a page comes from, and a `GlassPageRoute` with the same
`MotionSource` zooms out of it. The way back comes with it: a drag down, a drag from the leading edge
or a pinch shrinks the page under the finger.

`website/demos/lib/demos/apps/now_playing.dart`

The bar is a `RawGlassButton`, because it needs a body no `GlassButton` has: as wide as the page and
tinted by the track. `details.body` is the shape a press moves, so with `GlassSurface.live` the bar
lifts and stretches under a finger as a stock button does. The pause button on it takes its own taps.

It stands in the `toolbar` of a `GlassPageScaffold`, inside a `PreferredSize`, so the albums scroll
under it and the last row ends clear of it.

### One color for the whole page

The play button is never told its color. A `GlassButton.prominent` fills its glass with the theme's
`primaryColor`, and a `TweenAnimationBuilder` moves that one when the track changes:

`website/demos/lib/demos/apps/now_playing.dart`

`GlassTraitsOverride` keeps the page dark in a light app, so its labels and its glass suit the
darkened artwork behind them.

### The artwork is what the glass bends

The small buttons are `GlassButton.clear`, which shows the picture under it and bends it at the rim.
Clear glass adds little contrast of its own, so a gradient darkens the picture under the labels:

`website/demos/lib/demos/apps/now_playing.dart`

The black under the `AnimatedSwitcher` keeps the page opaque: while one picture fades into the next,
both are see-through.

### A second that passes rebuilds one bar

`Player` tells its listeners about a new track and keeps the seconds in a `ValueNotifier` apart. The
clock and the scrubber write only that, so the artwork and the buttons stay as they are while the
position moves:

`website/demos/lib/demos/apps/now_playing.dart`

With `GlassSlider.showsThumb` false the slider takes a finger anywhere on its track and the track
grows under it. `held` stops the clock while a finger is down, or a second that passes would pull the
bar out from under it.

## Take it further

- Put the albums in a `GlassTabScaffold` and the row of the mini player in its `bottomAccessory`: the
  scaffold draws the glass for it, above the tab bar.
- [Let a finger pull the bar open](gallery/pull-up-player), and not only a tap.
- Take the tint from the picture, as below.
- Give each album a menu on a long press with a `GlassContextMenu`.

### Take the color from the picture

The colors here are written down beside each track. For covers from a server, average a small copy of the
picture once, when a track loads. Strong colors count for more, or most pictures come out brown, and a
lightness of at most 0.36 keeps white text readable:

```dart
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

Future<Color> tintOf(ImageProvider picture) async {
  final loaded = Completer<ui.Image>();
  final stream = ResizeImage(picture, width: 12, height: 12).resolve(ImageConfiguration.empty);
  final listener = ImageStreamListener(
    (info, _) => loaded.complete(info.image),
    onError: loaded.completeError,
  );
  stream.addListener(listener);
  final bytes = (await (await loaded.future).toByteData())!;
  stream.removeListener(listener);

  var red = 0.0, green = 0.0, blue = 0.0, sum = 0.0;
  for (var at = 0; at < bytes.lengthInBytes; at += 4) {
    final color = Color.fromARGB(255, bytes.getUint8(at), bytes.getUint8(at + 1), bytes.getUint8(at + 2));
    final HSVColor(:saturation, :value) = HSVColor.fromColor(color);
    final weight = 0.01 + saturation * saturation * value;
    red += color.r * weight;
    green += color.g * weight;
    blue += color.b * weight;
    sum += weight;
  }
  final mean = HSLColor.fromColor(Color.from(alpha: 1, red: red / sum, green: green / sum, blue: blue / sum));
  return mean.withLightness(mean.lightness.clamp(0.2, 0.36)).toColor();
}
```

The widgets of this page: [page transitions](widgets/page-route),
[raw controls](widgets/raw), [slider](widgets/slider), [button](widgets/button),
[page scaffold](widgets/page-scaffold) and the [theme](guide/theme).
