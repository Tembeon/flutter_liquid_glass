---
title: Pins on a map
words: marker, markers, cluster, clustering, google maps, flutter_map, mapbox, callout, annotation
---

# Pins on a map

Drops of glass on a map that run together as it zooms out, part as it zooms in, and open into a card.

*Recording: Two fingers draw a map of islands together, and drops of colored glass on it run into two larger drops that say 3 and 2. The fingers part, the drops come apart again. A tap on the green one opens it into a card with a harbour's name, which goes along as the map is thrown aside.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

const _white = Color(0xFFFFFFFF);

/// Where the map lies: its middle on the screen, how many times it is
/// enlarged and how far it is turned.
class MapCamera() {
  final place = MotionValue<Offset>(Offset.zero);
  final zoom = MotionValue<double>(1, restDistance: () => 0.0005);
  final turn = MotionValue<double>(0);
  var _began = (zoom: 1.0, turn: 0.0);

  late final Listenable moves = Listenable.merge([place, zoom, turn]);

  /// Where [world], a point of the map, is on the screen.
  Offset at(Offset world) {
    final (sin, cos) = (math.sin(turn.value), math.cos(turn.value));
    return place.value +
        Offset(
              world.dx * cos - world.dy * sin,
              world.dx * sin + world.dy * cos,
            ) *
            zoom.value;
  }

  void _start(PinchInteractionDetails pinch) {
    // A finger that lands in a glide catches the map where it is.
    place.target = place.value;
    zoom.target = zoom.value;
    turn.target = turn.value;
    _began = (zoom: zoom.value, turn: turn.value);
  }

  void _update(PinchInteractionDetails pinch) {
    final grown = (_began.zoom * pinch.scale).clamp(0.6, 4.0);
    final turned = _began.turn + pinch.rotation;
    place.target = pinch.carry(
      place.target,
      scaledBy: grown / zoom.target,
      turnedBy: turned - turn.target,
    );
    zoom.target = grown;
    turn.target = turned;
  }

  void _throw(PinchInteractionDetails pinch) {
    if (pinch.heldStill) return;
    final speed = pinch.velocity;
    place.velocity = speed;
    withAnimation(
      ScrollDeceleration.normal.glide(),
      () => place.target = Offset(
        Projection.normal.landing(place.value.dx, speed.dx),
        Projection.normal.landing(place.value.dy, speed.dy),
      ),
    );
  }

  /// Zooms about [center], a point of the screen, by a key or a screen reader.
  void step(ValueCommand command, Offset center) {
    final grown = switch (command) {
      ValueCommand.increase || ValueCommand.increaseLarge => zoom.target * 1.5,
      ValueCommand.decrease || ValueCommand.decreaseLarge => zoom.target / 1.5,
      ValueCommand.toMinimum => 0.6,
      ValueCommand.toMaximum => 4.0,
    }.clamp(0.6, 4.0);
    withSpring(Spring.smooth, () {
      place.target = center + (place.target - center) * (grown / zoom.target);
      zoom.target = grown;
    });
  }
}

class const Harbour(
  final String name,
  final String berths,
  final Offset at,
  final Color color,
);

const _harbours = [
  Harbour('Heron Quay', '12 berths free', Offset(-96, -136), Color(0xFFFF7A1A)),
  Harbour('Salt Steps', '3 berths free', Offset(-46, -100), Color(0xFFE0407B)),
  Harbour('Lantern Bay', '7 berths free', Offset(-112, -72), Color(0xFF8A5CF0)),
  Harbour('Anvil Point', 'Full tonight', Offset(80, -42), Color(0xFF2F9E6E)),
  Harbour('Pilot House', '5 berths free', Offset(124, 8), Color(0xFF1E88E5)),
  Harbour('Kelp Landing', '9 berths free', Offset(-24, 128), Color(0xFFDE9A00)),
];

/// A drop of glass on the map. Drops that come close on the screen run into
/// the first of them, which counts them, and a drop opens into its card.
class _Pin(final MapCamera camera, final Harbour harbour) {
  static const _card = Size(216, 92);

  /// Where it stands on the map: at its harbour, or in the middle of the
  /// cluster it is in.
  late final stands = MotionValue<Offset>(harbour.at);
  final radius = MotionValue<double>(22);
  final open = MotionValue<double>(0);
  final face = MotionValue<double>(1);
  final count = ValueNotifier<int>(1);

  late final frame = MotionSelection(() {
    final grown = open.value;
    final at = camera.at(stands.value);
    final drop = Rect.fromCircle(center: at, radius: radius.value);
    final card = Rect.fromCenter(
      center: at - Offset(0, _card.height / 2 - 22),
      width: _card.width,
      height: _card.height,
    );
    final rect = Rect.lerp(drop, card, grown)!;
    return GlassFrame(
      shape: LiquidRoundedSuperellipse(
        radius: math.min(rect.shortestSide / 2, 30),
      ),
      rect: rect,
      tint: Color.lerp(
        harbour.color.withValues(alpha: 0.72),
        harbour.color.withValues(alpha: 0.2),
        grown.clamp(0.0, 1.0),
      ),
    );
  });
  late final closed = MotionSelection(
    () => face.value * (1 - open.value * 2.5).clamp(0.0, 1.0),
  );
  late final opened = MotionSelection(
    () => (open.value * 2 - 1).clamp(0.0, 1.0),
  );
}

class const HarbourMap({super.key}) extends StatefulWidget {
  @override
  State<HarbourMap> createState() => _HarbourMapState();
}

class _HarbourMapState() extends State<HarbourMap> {
  final _camera = MapCamera();
  late final _pins = [for (final at in _harbours) _Pin(_camera, at)];
  late final _moves = Listenable.merge([
    _camera.moves,
    for (final pin in _pins) pin.frame,
  ]);
  late var _leads = List.of(_pins);
  _Pin? _opened;
  Size _size = Size.zero;

  late final _map = <Interaction>[
    PinchInteraction(
      movesWithOneFinger: () => true,
      wheelZooms: true,
      onStart: _camera._start,
      onUpdate: (pinch) {
        _camera._update(pinch);
        _gather();
      },
      onEnd: _camera._throw,
    ),
    TapInteraction(onTap: (_, _) => _open(null)),
    CommandInteraction(
      onAdjust: (input) {
        _camera.step(input.command, _size.center(Offset.zero));
        _gather();
      },
    ),
  ];

  /// Puts the pins that lie within 46 points of each other on the screen into
  /// clusters, and takes one apart once they lie 58 apart.
  void _gather() {
    final zoom = _camera.zoom.target;
    final clusters = <_Pin, List<_Pin>>{};
    for (final pin in _pins) {
      final lead = clusters.keys.where((lead) {
        final apart = (lead.harbour.at - pin.harbour.at).distance * zoom;
        final joined = !_leads.contains(pin);
        return apart < (joined ? 58 : 46);
      }).firstOrNull;
      (clusters[lead ?? pin] ??= []).add(pin);
    }
    final leads = clusters.keys.toList();
    if (leads.length == _leads.length && leads.every(_leads.contains)) return;
    withSpring(const Spring(bounce: 0.25), () {
      for (final MapEntry(key: lead, value: pins) in clusters.entries) {
        final middle =
            pins.map((pin) => pin.harbour.at).reduce((a, b) => a + b) /
            pins.length.toDouble();
        for (final pin in pins) {
          pin.stands.target = middle;
          pin.radius.target = pin == lead ? 20.0 + 2 * pins.length : 10;
          pin.face.target = pin == lead ? 1 : 0;
        }
        lead.count.value = pins.length;
      }
      if (!leads.contains(_opened)) _opened?.open.target = 0;
      setState(() => _leads = leads);
    });
  }

  void _open(_Pin? pin) {
    if (pin != null && pin.count.value > 1) {
      // A cluster comes apart: the map zooms in on it.
      withSpring(const Spring(duration: 0.6), () {
        _camera.place.target =
            _size.center(Offset.zero) +
            (_camera.place.target - _camera.at(pin.stands.value)) *
                (2.2 / _camera.zoom.target);
        _camera.zoom.target = 2.2;
      });
      return _gather();
    }
    withSpring(const Spring(duration: 0.45, bounce: 0.2), () {
      _opened?.open.target = 0;
      _opened = pin == _opened ? null : pin;
      _opened?.open.target = 1;
    });
    setState(() {});
  }

  @override
  void dispose() {
    for (final pin in _pins) {
      pin.count.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size) {
        _camera.place.target +=
            size.center(Offset.zero) - _size.center(Offset.zero);
        _size = size;
      }
      return InputRegion(
        interactions: _map,
        semantics: const SemanticsProperties(
          label: 'Map of the sound, six harbours',
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _Sound(
                  _camera,
                  dark: GlassTraits.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
            _glass(),
          ],
        ),
      );
    },
  );

  Widget _glass() => InputZones<_Pin>(
    frames: _moves,
    frameOf: (pin) => InputZoneFrame(pin.frame.value.rect!),
    zones: [
      for (final pin in _leads)
        InputZone(
          id: pin,
          interactions: [TapInteraction(onTap: (_, _) => _open(pin))],
          semantics: SemanticsProperties(
            button: true,
            expanded: pin.count.value > 1 ? null : pin == _opened,
            label: pin.count.value > 1
                ? '${pin.count.value} harbours'
                : '${pin.harbour.name}, ${pin.harbour.berths}',
          ),
        ),
    ],
    child: GlassGroup(
      merge: const GlassMerge.spacing(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final pin in _pins)
            GlassSurface.live(frame: pin.frame, child: _PinFace(pin)),
        ],
      ),
    ),
  );
}

class const _PinFace(final _Pin pin) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      MotionTransition(
        opacity: pin.closed,
        child: IconTheme(
          data: const IconThemeData(color: _white, size: 21),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              color: _white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
            child: ValueListenableBuilder(
              valueListenable: pin.count,
              builder: (context, count, _) => MotionContentTransition(
                child: count > 1
                    ? Text('$count', key: ValueKey(count))
                    : const Icon(CupertinoIcons.sun_haze_fill),
              ),
            ),
          ),
        ),
      ),
      MotionTransition(
        opacity: pin.opened,
        child: SizedBox.fromSize(
          size: _Pin._card,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: FittedBox(
              alignment: AlignmentDirectional.centerStart,
              fit: BoxFit.scaleDown,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    pin.harbour.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(pin.harbour.berths),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The map: islands in a sound, each with its shallows, its beach, its hills
/// and a road round them.
class _Sound(final MapCamera camera, {required final bool dark})
    extends CustomPainter {
  this : super(repaint: camera.moves);

  static final _islands = [
    for (final (at, size, seed) in const [
      (Offset(-90, -104), 86.0, 3),
      (Offset(104, -12), 74.0, 8),
      (Offset(-20, 136), 60.0, 5),
      (Offset(150, 170), 44.0, 2),
      (Offset(60, -210), 50.0, 6),
      (Offset(-190, 60), 56.0, 9),
      (Offset(-230, -230), 70.0, 4),
      (Offset(260, -180), 90.0, 7),
      (Offset(-150, 300), 96.0, 1),
      (Offset(270, 330), 70.0, 10),
    ])
      (
        at,
        [
          for (final share in const [1.0, 0.7, 0.44, 0.2])
            _shore(size * share, seed),
        ],
      ),
  ];

  static Path _shore(double radius, int seed) {
    final random = math.Random(seed);
    final phases = [for (var i = 0; i < 4; i++) random.nextDouble() * 6.3];
    return Path()..addPolygon([
      for (var i = 0; i < 72; i++)
        Offset.fromDirection(
          i * math.pi / 36,
          radius *
              (1 +
                  [
                    for (final (n, phase) in phases.indexed)
                      0.13 /
                          (n + 1) *
                          math.sin((n + 2) * i * math.pi / 36 + phase),
                  ].reduce((a, b) => a + b)),
        ),
    ], true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    Paint fill(int light, int night) =>
        Paint()..color = Color(dark ? night : light);
    Paint line(int light, int night, double width) => fill(light, night)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width;
    final place = camera.place.value;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPaint(fill(0xFF5DB7D9, 0xFF0B2A3D))
      ..translate(place.dx, place.dy)
      ..rotate(camera.turn.value)
      ..scale(camera.zoom.value);
    for (final (at, _) in _islands.skip(1)) {
      canvas.drawLine(_islands.first.$1, at, line(0x66FFFFFF, 0x333F8FB5, 1.2));
    }
    for (final (at, heights) in _islands) {
      final [shore, hill, ridge, top] = heights;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..drawPath(shore, line(0xFF7FCBE4, 0xFF103A52, 34))
        ..drawPath(shore, line(0xFFA6DFEE, 0xFF174A63, 16))
        ..drawPath(shore, fill(0xFFF6E7BE, 0xFF4B4A3C))
        ..drawPath(shore, line(0xFFF6E7BE, 0xFF4B4A3C, 5))
        ..drawPath(hill, line(0xFFA9D490, 0xFF24493A, 14))
        ..drawPath(hill, fill(0xFFA9D490, 0xFF24493A))
        ..drawPath(hill, line(0xFFFFFFFF, 0xFF6B7F74, 2.6))
        ..drawPath(ridge, fill(0xFF86BE78, 0xFF2E5D47))
        ..drawPath(top, fill(0xFF6BA765, 0xFF3A7157))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Sound oldDelegate) =>
      dark != oldDelegate.dark || camera != oldDelegate.camera;
}
```

One finger moves the map, two zoom and turn it, and so do a trackpad and a mouse wheel. The islands are a
`CustomPainter`, so the app needs no network and no key. Open `HarbourMap` as a page of an app that has a
`GlassScope` above its navigator, as in [Your first app](guide/first-app): without one, glass draws flat.

## How it is built

### The map is three values

Where the middle of the map lies, how many times it is enlarged and how far it is turned are `MotionValue`s, so
fingers write them, springs move them and everything on the map reads them:

[`apps/map_pins.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/apps/map_pins.dart)

```dart
/// Where the map lies: its middle on the screen, how many times it is
/// enlarged and how far it is turned.
class MapCamera() {
  final place = MotionValue<Offset>(Offset.zero);
  final zoom = MotionValue<double>(1, restDistance: () => 0.0005);
  final turn = MotionValue<double>(0);
  var _began = (zoom: 1.0, turn: 0.0);

  late final Listenable moves = Listenable.merge([place, zoom, turn]);

  /// Where [world], a point of the map, is on the screen.
  Offset at(Offset world) {
    final (sin, cos) = (math.sin(turn.value), math.cos(turn.value));
    return place.value +
        Offset(
              world.dx * cos - world.dy * sin,
              world.dx * sin + world.dy * cos,
            ) *
            zoom.value;
  }

  void _start(PinchInteractionDetails pinch) {
    // A finger that lands in a glide catches the map where it is.
    place.target = place.value;
    zoom.target = zoom.value;
    turn.target = turn.value;
    _began = (zoom: zoom.value, turn: turn.value);
  }

  void _update(PinchInteractionDetails pinch) {
    final grown = (_began.zoom * pinch.scale).clamp(0.6, 4.0);
    final turned = _began.turn + pinch.rotation;
    place.target = pinch.carry(
      place.target,
      scaledBy: grown / zoom.target,
      turnedBy: turned - turn.target,
    );
    zoom.target = grown;
    turn.target = turned;
  }

  void _throw(PinchInteractionDetails pinch) {
    if (pinch.heldStill) return;
    final speed = pinch.velocity;
    place.velocity = speed;
    withAnimation(
      ScrollDeceleration.normal.glide(),
      () => place.target = Offset(
        Projection.normal.landing(place.value.dx, speed.dx),
        Projection.normal.landing(place.value.dy, speed.dy),
      ),
    );
  }

  /// Zooms about [center], a point of the screen, by a key or a screen reader.
  void step(ValueCommand command, Offset center) {
    final grown = switch (command) {
      ValueCommand.increase || ValueCommand.increaseLarge => zoom.target * 1.5,
      ValueCommand.decrease || ValueCommand.decreaseLarge => zoom.target / 1.5,
      ValueCommand.toMinimum => 0.6,
      ValueCommand.toMaximum => 4.0,
    }.clamp(0.6, 4.0);
    withSpring(Spring.smooth, () {
      place.target = center + (place.target - center) * (grown / zoom.target);
      zoom.target = grown;
    });
  }
}
```

`PinchInteractionDetails.carry` keeps what lies between the fingers between them.
[Pinch and turn](motion/gestures#pinch-and-turn) explains it, and the throw after it.

### A pin is a frame

A pin works its place out from the camera, and what it draws is one `GlassFrame`: a round drop, its card, or any
shape between the two.

[`apps/map_pins.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/apps/map_pins.dart)

```dart
/// A drop of glass on the map. Drops that come close on the screen run into
/// the first of them, which counts them, and a drop opens into its card.
class _Pin(final MapCamera camera, final Harbour harbour) {
  static const _card = Size(216, 92);

  /// Where it stands on the map: at its harbour, or in the middle of the
  /// cluster it is in.
  late final stands = MotionValue<Offset>(harbour.at);
  final radius = MotionValue<double>(22);
  final open = MotionValue<double>(0);
  final face = MotionValue<double>(1);
  final count = ValueNotifier<int>(1);

  late final frame = MotionSelection(() {
    final grown = open.value;
    final at = camera.at(stands.value);
    final drop = Rect.fromCircle(center: at, radius: radius.value);
    final card = Rect.fromCenter(
      center: at - Offset(0, _card.height / 2 - 22),
      width: _card.width,
      height: _card.height,
    );
    final rect = Rect.lerp(drop, card, grown)!;
    return GlassFrame(
      shape: LiquidRoundedSuperellipse(
        radius: math.min(rect.shortestSide / 2, 30),
      ),
      rect: rect,
      tint: Color.lerp(
        harbour.color.withValues(alpha: 0.72),
        harbour.color.withValues(alpha: 0.2),
        grown.clamp(0.0, 1.0),
      ),
    );
  });
  late final closed = MotionSelection(
    () => face.value * (1 - open.value * 2.5).clamp(0.0, 1.0),
  );
  late final opened = MotionSelection(
    () => (open.value * 2 - 1).clamp(0.0, 1.0),
  );
}
```

A drag builds nothing: the painter repaints, and each frame of a pin goes straight to its glass. The card
follows the map while it grows because both are the same frame.

### A cluster is a place they share

When two pins come close on the screen, both get the same place to stand, on one spring:

[`apps/map_pins.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/apps/map_pins.dart)

```dart
/// Puts the pins that lie within 46 points of each other on the screen into
/// clusters, and takes one apart once they lie 58 apart.
void _gather() {
  final zoom = _camera.zoom.target;
  final clusters = <_Pin, List<_Pin>>{};
  for (final pin in _pins) {
    final lead = clusters.keys.where((lead) {
      final apart = (lead.harbour.at - pin.harbour.at).distance * zoom;
      final joined = !_leads.contains(pin);
      return apart < (joined ? 58 : 46);
    }).firstOrNull;
    (clusters[lead ?? pin] ??= []).add(pin);
  }
  final leads = clusters.keys.toList();
  if (leads.length == _leads.length && leads.every(_leads.contains)) return;
  withSpring(const Spring(bounce: 0.25), () {
    for (final MapEntry(key: lead, value: pins) in clusters.entries) {
      final middle =
          pins.map((pin) => pin.harbour.at).reduce((a, b) => a + b) /
          pins.length.toDouble();
      for (final pin in pins) {
        pin.stands.target = middle;
        pin.radius.target = pin == lead ? 20.0 + 2 * pins.length : 10;
        pin.face.target = pin == lead ? 1 : 0;
      }
      lead.count.value = pins.length;
    }
    if (!leads.contains(_opened)) _opened?.open.target = 0;
    setState(() => _leads = leads);
  });
}
```

That is all the code there is for merging. The pins lie in one `GlassGroup` with a `GlassMerge.spacing`, so
their glass flows together on the way and parts again on the way back, their colors with it.

A pair joins at 46 points and parts at 58. With one number for both, a finger that rests near it would have
them flicker.

### Touches and screen readers

The glass takes no touch of its own here, since each surface is laid out over the whole map. An `InputZones`
has a zone for each pin instead, at the place it is drawn:

[`apps/map_pins.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/apps/map_pins.dart)

```dart
Widget _glass() => InputZones<_Pin>(
  frames: _moves,
  frameOf: (pin) => InputZoneFrame(pin.frame.value.rect!),
  zones: [
    for (final pin in _leads)
      InputZone(
        id: pin,
        interactions: [TapInteraction(onTap: (_, _) => _open(pin))],
        semantics: SemanticsProperties(
          button: true,
          expanded: pin.count.value > 1 ? null : pin == _opened,
          label: pin.count.value > 1
              ? '${pin.count.value} harbours'
              : '${pin.harbour.name}, ${pin.harbour.berths}',
        ),
      ),
  ],
  child: GlassGroup(
    merge: const GlassMerge.spacing(16),
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final pin in _pins)
          GlassSurface.live(frame: pin.frame, child: _PinFace(pin)),
      ],
    ),
  ),
);
```

A tap claims nothing before the finger has lifted, so a drag that starts on a pin moves the map. A screen
reader finds the pins as buttons with their names, a cluster as "3 harbours", and zooms the map by its
adjust gesture. The zones are there only for pins that show, and move with them.

## What it costs

A group reads one rectangle around all of its glass, and pins far apart make that large. The library shades only
the drops in it, and blurs all of it. With pins over a whole city, keep one group for each part of the map
whose pins may meet.

## Take it further

- Put the map under a sheet whose edge its buttons ride on, as [Map and places](gallery/map-sheet) does.
- Point a [popover](widgets/popover#keep-the-page-in-use) at a place in place of the card, with
  `modal: false`: it follows its anchor too, and finds the side where it fits.
- Let the user's own place pulse with a [`MotionIdle`](motion/transitions#keep-something-moving).

The widgets of this page: [GlassSurface](glass/surface), [input regions](motion/input),
[zones](motion/keyboard#many-parts-one-control) and [MotionValue](motion/values).
