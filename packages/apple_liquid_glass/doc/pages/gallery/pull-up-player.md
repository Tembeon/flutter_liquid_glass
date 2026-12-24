---
title: A player to pull up
words: lyrics, karaoke, mini player, miniplayer, sliding_up_panel, drag to open, pull up, interactive transition, expanding player
---

# A player to pull up

A mini player that a finger pulls open over the whole app, or a tap. The cover flies to its place, the lyrics follow the song, and a flick down puts it away.

*Recording: A finger pulls a glass mini player up from the foot of the dunes. It grows into a card under the finger, its cover grows with it, and it opens to the whole screen as the finger lets go. A line of the lyrics is bright, then the next. A flick down shrinks the player back into its bar.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// The bar growing into the screen and back, on a spring or under a finger:
/// at 0 the card is the bar, at 1 the whole screen.
final class PlayerMotion() extends Motion with Presented {
  final bar = MotionSource(debugLabel: 'mini player');
  Size screen = Size.zero;
  Rect _bar = Rect.zero;
  bool _held = false;
  double _from = 0;

  late final _shown = own(
    Presence(
      openAnimation: const Spring(
        bounce: 0.12,
        reduced: Spring(duration: 0.3),
      ),
      leaveAnimation: const Spring(duration: 0.42),
    ),
  );

  double get progress => _shown.progress;
  Size get barSize => _bar.size;
  Rect get card => Rect.lerp(_bar, Offset.zero & screen, progress)!;

  // Keeps the clock running under a finger that rests, in a test too.
  @override
  bool get holds => _held;

  @override
  PresenceStatus get presence => _held ? PresenceStatus.opening : _shown.status;

  @override
  void open(double t) {
    advance(t);
    _bar = bar.geometry?.rect ?? _bar;
    if (!_held) _shown.open(t);
  }

  @override
  bool leave(double t) {
    advance(t);
    _held = false;
    _bar = bar.geometry?.rect ?? _bar;
    if (_shown.isHidden) return false;
    _shown.leave(t);
    return true;
  }

  /// The finger that pulls the card, on the bar and on the open player alike.
  /// [onEnd] hears whether the player opens from where it was let go.
  Interaction drag({
    required void Function({required bool opens}) onEnd,
    VoidCallback? onStart,
  }) => DragInteraction(
    axis: Axis.vertical,
    global: true,
    onStart: (drag) {
      advance(drag.time);
      _held = true;
      _bar = bar.geometry?.rect ?? _bar;
      _shown.hold(drag.time, _from = progress);
      onStart?.call();
    },
    onUpdate: (drag) {
      advance(drag.time);
      final share = _from - drag.translation.dy / _bar.top;
      _shown.hold(drag.time, share.clamp(0, 1));
    },
    onEnd: (drag) =>
        onEnd(opens: _letGo(drag.time, drag.heldStill ? 0 : drag.velocity.dy)),
    onCancel: (t) => onEnd(opens: _letGo(t, 0)),
  );

  bool _letGo(double t, double velocity) {
    advance(t);
    _held = false;
    final speed = -velocity / _bar.top;
    _shown.setVelocity(t, speed);
    final opens = Projection.normal.landing(progress, speed) > 0.5;
    if (opens) _shown.open(t);
    return opens;
  }
}

class const PullUpPlayer({super.key}) extends StatefulWidget {
  @override
  State<PullUpPlayer> createState() => _PullUpPlayerState();
}

class _PullUpPlayerState() extends State<PullUpPlayer> {
  final _portal = PresentationPortalController();
  final _motion = PlayerMotion();
  late final _covered = _motion.select((m) => m.progress > 0.5);

  late final _player = Presentation<Object?, PlayerMotion>(
    motion: (environment) => _motion..screen = environment.bounds,
    source: _motion.bar,
    dim: (motion) => 0.3 * motion.progress.clamp(0, 1),
    builder: (context, motion) => OpenPlayer(motion),
    semanticsLabel: 'Now playing',
  );

  late final List<Interaction> _interactions = [
    _motion.drag(
      onStart: _portal.present,
      onEnd: ({required opens}) => opens
          ? MotionHaptic.softImpact.play(context)
          : _portal.dismiss(DismissTrigger.interaction),
    ),
    TapInteraction(onTap: (t) => _portal.present()),
  ];

  @override
  Widget build(BuildContext context) => PresentationPortal(
    controller: _portal,
    presentation: _player,
    child: ValueListenableBuilder(
      valueListenable: _covered,
      builder: (context, covered, page) =>
          ExcludeSemantics(excluding: covered, child: page),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(image: Photo.dunes.image, fit: BoxFit.cover),
          Positioned(
            left: 16,
            right: 16,
            bottom: 40,
            child: InputRegion(
              interactions: _interactions,
              semantics: const SemanticsProperties(
                label: 'Now playing',
                button: true,
              ),
              child: MotionSourceBox(
                source: _motion.bar,
                child: const GlassSurface(child: MiniRow(cover: true)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class const Cover({required final double radius, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(radius),
    child: Image(image: Photo.bloom.image, fit: BoxFit.cover),
  );
}

/// What the bar shows; the open player draws it without its cover, which is
/// on its way already.
class const MiniRow({required final bool cover, super.key})
    extends StatelessWidget {
  /// The cover's place in the bar.
  static const place = Rect.fromLTWH(10, 9, 38, 38);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Row(
      children: [
        const SizedBox(width: 10),
        SizedBox.square(
          dimension: 38,
          child: cover ? const Cover(radius: 8) : null,
        ),
        const SizedBox(width: 12),
        const Expanded(child: Text('Ranunculus', maxLines: 1)),
        const Icon(CupertinoIcons.pause_fill, size: 22),
        const SizedBox(width: 20),
      ],
    ),
  );
}

class const OpenPlayer(final PlayerMotion motion, {super.key})
    extends StatefulWidget {
  @override
  State<OpenPlayer> createState() => _OpenPlayerState();
}

class _OpenPlayerState() extends State<OpenPlayer> {
  PlayerMotion get _motion => widget.motion;

  /// The cover's place on the open page.
  Rect get _open {
    final side = math.min(
      _motion.screen.width - 48,
      _motion.screen.height / 2.4,
    );
    return Rect.fromLTWH((_motion.screen.width - side) / 2, 96, side, side);
  }

  late final _card = _motion.select((m) => m.card);
  late final _cover = _motion.select((m) {
    final start = Directionality.of(context) == TextDirection.ltr
        ? MiniRow.place.left
        : m.barSize.width - MiniRow.place.right;
    final small = Offset(start, MiniRow.place.top) & MiniRow.place.size;
    return Rect.lerp(small, _open, m.progress)!.shift(m.card.topLeft);
  });
  late final _flight = MotionSelection(
    () => MotionPose(
      offset: _cover.value.center - _open.center,
      scale: _cover.value.width / _open.width,
    ),
  );

  late final _top = _motion.select((m) => m.card.topLeft);
  late final _fill = _motion.select((m) => Ramp.fraction(m.progress, 0, 0.12));
  late final _row = _motion.select(
    (m) => 1 - Ramp.fraction(m.progress, 0, 0.2),
  );
  late final _page = _motion.select(
    (m) => Ramp.fraction(m.progress, 0.3, 0.9),
  );

  late final List<Interaction> _interactions = [
    _motion.drag(
      onEnd: ({required opens}) {
        if (opens) return;
        PresentationHandle.of(context).dismiss(DismissTrigger.interaction);
      },
    ),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: ClipRRect(
      clipper: _CardClip(_card),
      child: Stack(
        children: [
          Positioned.fill(
            child: MotionTransition(
              opacity: _fill,
              child: const ColoredBox(color: Color(0xFF7A3410)),
            ),
          ),
          MotionTransition(
            offset: _top,
            opacity: _row,
            child: SizedBox(
              width: _motion.barSize.width,
              child: const MiniRow(cover: false),
            ),
          ),
          Positioned.fromRect(
            rect: _open,
            child: MotionTransition(
              pose: _flight,
              child: const Cover(radius: 24),
            ),
          ),
          Positioned.fill(
            top: _open.bottom + 24,
            child: MotionTransition(
              offset: _top,
              opacity: _page,
              child: const Lyrics(),
            ),
          ),
        ],
      ),
    ),
  );
}

class const _CardClip(final ValueListenable<Rect> card)
    extends CustomClipper<RRect> {
  this : super(reclip: card);

  @override
  RRect getClip(Size size) {
    final rect = card.value;
    final round = math.min(rect.height / 2, math.min(rect.top, 38));
    return RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.max(0, round.toDouble())),
    );
  }

  @override
  bool shouldReclip(_CardClip oldClipper) => card != oldClipper.card;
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

`Photo` is this site's set of pictures. Put an image of yours in its place.

A page that [zooms out of a bar](gallery/now-playing) opens on a tap, and a finger only takes it back.
Take that one where a tap is enough: it is a few lines, and it brings the drag back and the accessibility
along. This block is for a bar that follows the finger on the way up too.

`Photo` is this site's set of pictures. Put an image of yours in its place.

## How it is built

### One number, two hands on it

Where the card stands is one progress, from the bar at 0 to the screen at 1. A spring moves it after a tap,
and a finger holds it with `Presence.hold`. On release it keeps the finger's speed, and `Projection` says
where a throw would land, so a short flick is enough. A finger that rested before it lifted counts as no
speed (`heldStill`):

`website/demos/lib/demos/blocks/pull_up_player.dart`

```dart
/// The bar growing into the screen and back, on a spring or under a finger:
/// at 0 the card is the bar, at 1 the whole screen.
final class PlayerMotion() extends Motion with Presented {
  final bar = MotionSource(debugLabel: 'mini player');
  Size screen = Size.zero;
  Rect _bar = Rect.zero;
  bool _held = false;
  double _from = 0;

  late final _shown = own(
    Presence(
      openAnimation: const Spring(
        bounce: 0.12,
        reduced: Spring(duration: 0.3),
      ),
      leaveAnimation: const Spring(duration: 0.42),
    ),
  );

  double get progress => _shown.progress;
  Size get barSize => _bar.size;
  Rect get card => Rect.lerp(_bar, Offset.zero & screen, progress)!;

  // Keeps the clock running under a finger that rests, in a test too.
  @override
  bool get holds => _held;

  @override
  PresenceStatus get presence => _held ? PresenceStatus.opening : _shown.status;

  @override
  void open(double t) {
    advance(t);
    _bar = bar.geometry?.rect ?? _bar;
    if (!_held) _shown.open(t);
  }

  @override
  bool leave(double t) {
    advance(t);
    _held = false;
    _bar = bar.geometry?.rect ?? _bar;
    if (_shown.isHidden) return false;
    _shown.leave(t);
    return true;
  }

  /// The finger that pulls the card, on the bar and on the open player alike.
  /// [onEnd] hears whether the player opens from where it was let go.
  Interaction drag({
    required void Function({required bool opens}) onEnd,
    VoidCallback? onStart,
  }) => DragInteraction(
    axis: Axis.vertical,
    global: true,
    onStart: (drag) {
      advance(drag.time);
      _held = true;
      _bar = bar.geometry?.rect ?? _bar;
      _shown.hold(drag.time, _from = progress);
      onStart?.call();
    },
    onUpdate: (drag) {
      advance(drag.time);
      final share = _from - drag.translation.dy / _bar.top;
      _shown.hold(drag.time, share.clamp(0, 1));
    },
    onEnd: (drag) =>
        onEnd(opens: _letGo(drag.time, drag.heldStill ? 0 : drag.velocity.dy)),
    onCancel: (t) => onEnd(opens: _letGo(t, 0)),
  );

  bool _letGo(double t, double velocity) {
    advance(t);
    _held = false;
    final speed = -velocity / _bar.top;
    _shown.setVelocity(t, speed);
    final opens = Projection.normal.landing(progress, speed) > 0.5;
    if (opens) _shown.open(t);
    return opens;
  }
}
```

`presence` says `PresenceStatus.opening` while the finger is down. Otherwise a finger that drags the card
all the way back would end the presentation under itself.

### A portal, because the finger goes on

A route cancels the touches below as it is pushed, so the finger that opened it would be lost. A
`PresentationPortal` [pushes nothing](motion/presentations#show-it):

`website/demos/lib/demos/blocks/pull_up_player.dart`

```dart
final _portal = PresentationPortalController();
final _motion = PlayerMotion();
late final _covered = _motion.select((m) => m.progress > 0.5);

late final _player = Presentation<Object?, PlayerMotion>(
  motion: (environment) => _motion..screen = environment.bounds,
  source: _motion.bar,
  dim: (motion) => 0.3 * motion.progress.clamp(0, 1),
  builder: (context, motion) => OpenPlayer(motion),
  semanticsLabel: 'Now playing',
);

late final List<Interaction> _interactions = [
  _motion.drag(
    onStart: _portal.present,
    onEnd: ({required opens}) => opens
        ? MotionHaptic.softImpact.play(context)
        : _portal.dismiss(DismissTrigger.interaction),
  ),
  TapInteraction(onTap: (t) => _portal.present()),
];
```

Put the portal around the whole shell of your app, such as a `GlassTabScaffold` with the bar in its
`bottomAccessory`. The player then outlives the bar when the window turns the tab bar into a sidebar.

### The cover flies inside the card

The cover is laid out once, at its open size. Its two places are measured from the corner of the card, so it
rides along with the card and never lags behind the finger:

`website/demos/lib/demos/blocks/pull_up_player.dart`

```dart
/// The cover's place on the open page.
Rect get _open {
  final side = math.min(
    _motion.screen.width - 48,
    _motion.screen.height / 2.4,
  );
  return Rect.fromLTWH((_motion.screen.width - side) / 2, 96, side, side);
}

late final _card = _motion.select((m) => m.card);
late final _cover = _motion.select((m) {
  final start = Directionality.of(context) == TextDirection.ltr
      ? MiniRow.place.left
      : m.barSize.width - MiniRow.place.right;
  final small = Offset(start, MiniRow.place.top) & MiniRow.place.size;
  return Rect.lerp(small, _open, m.progress)!.shift(m.card.topLeft);
});
late final _flight = MotionSelection(
  () => MotionPose(
    offset: _cover.value.center - _open.center,
    scale: _cover.value.width / _open.width,
  ),
);
```

### The lyrics

Each line is a `MotionPosed` that says where it stands from the line that is sung. A new line is one build,
and the springs do the rest:

`website/demos/lib/demos/blocks/pull_up_player.dart`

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

- A portal leaves the page below to screen readers, so the block takes it from them with an
  `ExcludeSemantics` while the player covers it.
- The bar is one button to them and to the keyboard, and opens as on a tap. Escape, Back and a screen reader's
  dismiss close the player.
- Under Reduce Motion the card opens on a calmer spring, and a finger still moves it.

## Take it further

- A list on the open player keeps every drag along its axis. To let a pull past its top move the player,
  listen for `OverscrollNotification` around a list with `ClampingScrollPhysics`, and hold the motion from
  there.
- The page below stays built and drawn under the open player, as a portal covers nothing for the
  navigator. A finder in a test finds what is on both.
- Give the player buttons of its own: they take their touches before the drag does.

The parts of this page: [presentations of your own](motion/presentations),
[motions of many parts](motion/motions), [presses, drags and holds](motion/gestures) and
[follow and throw](motion/follow).
