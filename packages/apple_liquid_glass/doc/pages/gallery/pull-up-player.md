---
title: A player to pull up
words: lyrics, karaoke, mini player, miniplayer, sliding_up_panel, drag to open, pull up, interactive transition, expanding player
---

# A player to pull up

A mini player that a finger pulls open over the whole app, or a tap. The cover goes along to its place, the lyrics follow the song, and a flick down puts it away.

*Recording: A finger pulls a glass mini player up from the foot of the dunes. It grows into a page under the finger, its cover grows with it, and it opens to the whole screen as the finger lets go. A line of the lyrics is bright, then the next. A flick down shrinks the player back into its bar.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PullUpPlayer({super.key}) extends StatefulWidget {
  @override
  State<PullUpPlayer> createState() => _PullUpPlayerState();
}

class _PullUpPlayerState() extends State<PullUpPlayer> {
  final _bar = MotionSource(debugLabel: 'mini player');

  GlassPageRoute<void> _open() => GlassPageRoute(
    source: _bar,
    title: 'Now playing',
    builder: (context) => const OpenPlayer(),
  );

  Widget _miniPlayer() => GlassZoomSource(
    source: _bar,
    borderRadius: BorderRadius.circular(28),
    pullToOpen: AxisDirection.up,
    openRoute: _open,
    child: const GlassSurface(child: MiniRow()),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image(image: Photo.dunes.image, fit: BoxFit.cover),
      Positioned(
        left: 16,
        right: 16,
        bottom: 40,
        child: SafeArea(top: false, bottom: false, child: _miniPlayer()),
      ),
    ],
  );
}

class const Cover({required final double radius, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Matched(
    id: 'cover',
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 1,
        child: Image(image: Photo.bloom.image, fit: BoxFit.cover),
      ),
    ),
  );
}

class const MiniRow({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 56,
    child: Row(
      children: [
        SizedBox(width: 10),
        SizedBox.square(dimension: 38, child: Cover(radius: 8)),
        SizedBox(width: 12),
        Expanded(child: Text('Ranunculus', maxLines: 1)),
        Icon(CupertinoIcons.pause_fill, size: 22),
        SizedBox(width: 20),
      ],
    ),
  );
}

class const OpenPlayer({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFF7A3410),
    child: Column(
      children: [
        SizedBox(height: 96),
        Flexible(
          flex: 5,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Cover(radius: 24),
          ),
        ),
        SizedBox(height: 24),
        Expanded(
          flex: 4,
          child: SafeArea(top: false, bottom: false, child: Lyrics()),
        ),
      ],
    ),
  );
}

/// The words of the song. The line that is sung is bright, and the others
/// slide past it.
class const Lyrics({super.key}) extends StatefulWidget {
  static const lines = [
    'Paper petals, layer on layer',
    'Open slowly in the sun',
    'Count them, and you start again',
    'Never at the final one',
    'Leave the window as it is',
  ];

  @override
  State<Lyrics> createState() => _LyricsState();
}

class _LyricsState() extends State<Lyrics> {
  final _sung = Stream.periodic(
    const Duration(seconds: 2),
    (i) => (i + 2) % Lyrics.lines.length,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _sung,
    initialData: 1,
    builder: (context, sung) => ClipRect(
      child: Stack(
        children: [
          for (final (i, words) in Lyrics.lines.indexed)
            Positioned.directional(
              textDirection: Directionality.of(context),
              top: 48,
              start: 24,
              end: 24,
              child: MotionPosed(
                alignment: AlignmentDirectional.centerStart,
                pose: MotionPose(
                  offset: Offset(0, 48.0 * (i - sung.data!)),
                  scale: i == sung.data ? 1 : 0.94,
                  opacity: i == sung.data ? 1 : 0.4,
                ),
                child: GlassDefaultTextStyle(
                  role: GlassTextRole.title2,
                  style: const TextStyle(color: Color(0xFFFFFFFF)),
                  maxLines: 1,
                  child: Text(words),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`Photo` is this site's set of pictures. Put an image of yours in its place.

## How it is built

### A bar that opens a page

The mini player is a `GlassZoomSource`, and `openRoute` makes the page that zooms out of it. That gives you
the tap, the keyboard, the screen reader and the drag that closes the page. `pullToOpen` adds the finger
on the way up:

[`blocks/pull_up_player.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/pull_up_player.dart)

```dart
final _bar = MotionSource(debugLabel: 'mini player');

GlassPageRoute<void> _open() => GlassPageRoute(
  source: _bar,
  title: 'Now playing',
  builder: (context) => const OpenPlayer(),
);

Widget _miniPlayer() => GlassZoomSource(
  source: _bar,
  borderRadius: BorderRadius.circular(28),
  pullToOpen: AxisDirection.up,
  openRoute: _open,
  child: const GlassSurface(child: MiniRow()),
);
```

The page is pushed as the pull begins, and the same touch goes on into it. The top of the page stays under
the finger, up and down again. A short flick is enough to open it, and a finger that rested before it
lifted counts as no speed. [Open it by a finger](widgets/page-route#open-it-by-a-finger) has the rules.

Once the player covers the screen, the page below stops drawing, its glass included.

### The cover goes along

The bar and the page show the same cover, each in its own layout. Give both a `Matched` with the same
`id`, and the two are one cover that grows with the page:

[`blocks/pull_up_player.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/pull_up_player.dart)

```dart
class const Cover({required final double radius, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Matched(
    id: 'cover',
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 1,
        child: Image(image: Photo.bloom.image, fit: BoxFit.cover),
      ),
    ),
  );
}
```

Nothing measures where it stands, so the layouts are free to change with the window.
[Matched geometry](motion/matched#parts-of-a-page-that-zooms) has more.

### The lyrics

Each line is a `MotionPosed` that says where it stands from the line that is sung. A new line is one build,
and the springs do the rest:

[`blocks/pull_up_player.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/pull_up_player.dart)

```dart
/// The words of the song. The line that is sung is bright, and the others
/// slide past it.
class const Lyrics({super.key}) extends StatefulWidget {
  static const lines = [
    'Paper petals, layer on layer',
    'Open slowly in the sun',
    'Count them, and you start again',
    'Never at the final one',
    'Leave the window as it is',
  ];

  @override
  State<Lyrics> createState() => _LyricsState();
}

class _LyricsState() extends State<Lyrics> {
  final _sung = Stream.periodic(
    const Duration(seconds: 2),
    (i) => (i + 2) % Lyrics.lines.length,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _sung,
    initialData: 1,
    builder: (context, sung) => ClipRect(
      child: Stack(
        children: [
          for (final (i, words) in Lyrics.lines.indexed)
            Positioned.directional(
              textDirection: Directionality.of(context),
              top: 48,
              start: 24,
              end: 24,
              child: MotionPosed(
                alignment: AlignmentDirectional.centerStart,
                pose: MotionPose(
                  offset: Offset(0, 48.0 * (i - sung.data!)),
                  scale: i == sung.data ? 1 : 0.94,
                  opacity: i == sung.data ? 1 : 0.4,
                ),
                child: GlassDefaultTextStyle(
                  role: GlassTextRole.title2,
                  style: const TextStyle(color: Color(0xFFFFFFFF)),
                  maxLines: 1,
                  child: Text(words),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
```

## Accessibility

- The bar is one button to a screen reader and to the keyboard, and opens as on a tap. Escape, Back and a
  screen reader's dismiss close the player.
- The page below is hidden from screen readers while the player is up.
- With Reduce Motion a tap fades the player in. A finger still moves it.

## Take it further

- Put the mini player in the `bottomAccessory` of a `GlassTabScaffold`. The scaffold draws the glass for it, so
  leave out the `GlassSurface`.
- Give the player a list. A swipe down that begins at its top takes the page along.
- Give the bar a pause button. It keeps its taps, and a pull that starts on it still opens the player.
- For controls, a scrubber and a tint from the artwork, see [Now playing](gallery/now-playing).

The parts of this page: [page transitions](widgets/page-route), [matched geometry](motion/matched) and
[layout that moves](motion/layout).
