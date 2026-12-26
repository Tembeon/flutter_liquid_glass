---
title: Brand blossom
---

# Brand blossom

Six gems of glass with cut corners pour together into the mark of a brand, and open into its menu.

*Recording: A blossom of colored glass lies over mountains. A tap opens it: six gems with cut corners pull out of its heart on necks that thin and break, and each shows an icon. A finger drags one away and it springs back. Another tap pours them together again.*

Tap the blossom to open it, tap again to pour it back, and pull a petal while it is open.

A brand often has a shape of its own: a cut corner, a leaf, a shard of its logo. Here it is a gem with
two pairs of corners cut, drawn once as a path. The mark is six of them around a hexagon. When they lie
in its heart the glass is one body, and what looks like a drawn logo is only where they stopped.

[`moves/brand_blossom.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/moves/brand_blossom.dart)

```dart
/// The one shape of the brand, a gem with its corners cut, that points away
/// from the middle of the blossom at [angle].
LiquidPathShape _facet(double angle) => LiquidPathShape(
  (size) => Path()
    ..addPolygon([
      for (final (along, across) in const [
        (-0.5, 0.0),
        (-0.06, -0.33),
        (0.3, -0.33),
        (0.5, -0.13),
        (0.5, 0.13),
        (0.3, 0.33),
        (-0.06, 0.33),
      ])
        size.center(Offset.zero) +
            Offset.fromDirection(angle, along * size.width) +
            Offset.fromDirection(angle + math.pi / 2, across * size.width),
    ], true),
);

/// The heart of the blossom: the hexagon the facets leave between them.
Path _heart(Size size) => Path()
  ..addPolygon([
    for (var corner = 0; corner < 6; corner++)
      size.center(Offset.zero) +
          Offset.fromDirection(corner * math.pi / 3, size.width / 2),
  ], true);
```

## Worth taking

**Draw the shape, not the logo.** Nobody drew the blossom, its necks or the way the colors run into each
other. The petals are `GlassSurface.live`s in one `GlassGroup`, and `GlassMerge.spacing` says how near is
near enough. A `LiquidPathShape` fuses like any circle:

```dart
GlassGroup(
  merge: const GlassMerge.spacing(28),
  child: Stack(
    children: [
      for (final petal in petals)
        Positioned.fill(
          child: GlassSurface.live(
            frame: petal.frame,
            glass: Glass.regular(tint: petal.tint),
            child: PetalIcon(petal),
          ),
        ),
    ],
  ),
)
```

**Turn the path, not the widget.** Each petal has a path of its own, turned to where it points, and
keeps it for good. The box around it never turns, so the icon stays upright, and the outline is
measured once. After that a petal only moves, which costs no more than a circle that moves.

**Let them go one after another.** Every petal starts 50 milliseconds after the one before. That is
short enough to read as one gesture and long enough to see the necks break in turn:

```dart
withSpring(
  const Spring(duration: 0.9, bounce: 0.25),
  delay: petal.place * 0.05,
  () => petal.out.target = isOpen ? 1 : 0,
);
```

Fusing needs real liquid glass. On fake or flat glass the petals overlap in the heart as separate
bodies, and the menu works the same.

[`moves/brand_blossom.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/moves/brand_blossom.dart)

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

/// The one shape of the brand, a gem with its corners cut, that points away
/// from the middle of the blossom at [angle].
LiquidPathShape _facet(double angle) => LiquidPathShape(
  (size) => Path()
    ..addPolygon([
      for (final (along, across) in const [
        (-0.5, 0.0),
        (-0.06, -0.33),
        (0.3, -0.33),
        (0.5, -0.13),
        (0.5, 0.13),
        (0.3, 0.33),
        (-0.06, 0.33),
      ])
        size.center(Offset.zero) +
            Offset.fromDirection(angle, along * size.width) +
            Offset.fromDirection(angle + math.pi / 2, across * size.width),
    ], true),
);

/// The heart of the blossom: the hexagon the facets leave between them.
Path _heart(Size size) => Path()
  ..addPolygon([
    for (var corner = 0; corner < 6; corner++)
      size.center(Offset.zero) +
          Offset.fromDirection(corner * math.pi / 3, size.width / 2),
  ], true);

final class _Petal(
  final int place,
  final Color tint,
  final IconData icon,
  final String label,
) {
  late final double angle = (place - 1.5) * math.pi / 3;
  late final LiquidPathShape shape = _facet(angle);

  /// How far out it is, 0 in the heart to 1 in the open ring.
  final out = MotionValue<double>(0);

  /// How far a finger holds it from its place.
  final pull = MotionValue(Offset.zero);

  Offset get center =>
      _BrandBlossomState._middle +
      Offset.fromDirection(angle, 36 + 88 * out.value) +
      pull.value;

  late final frame = MotionSelection(
    () => GlassFrame(
      shape: shape,
      rect: Rect.fromCenter(
        center: center,
        width: _BrandBlossomState._petal,
        height: _BrandBlossomState._petal,
      ),
    ),
  );
}

/// The mark of a brand, which opens into its menu and pours together again.
class const BrandBlossom({super.key}) extends StatefulWidget {
  @override
  State<BrandBlossom> createState() => _BrandBlossomState();
}

class _BrandBlossomState() extends State<BrandBlossom> {
  static const _size = Size.square(380);
  static const _middle = Offset(190, 190);
  static const double _petal = 116;

  final _petals = [
    _Petal(0, const Color(0xC8FF6A3D), CupertinoIcons.camera_fill, 'Camera'),
    _Petal(1, const Color(0xC8FF2E74), CupertinoIcons.heart_fill, 'Likes'),
    _Petal(2, const Color(0xC8C233FF), CupertinoIcons.music_note, 'Music'),
    _Petal(3, const Color(0xC86A48FF), CupertinoIcons.moon_fill, 'Sleep'),
    _Petal(4, const Color(0xC81E8BFF), CupertinoIcons.map_fill, 'Map'),
    _Petal(5, const Color(0xC810C9B7), CupertinoIcons.bolt_fill, 'Power'),
  ];

  var _isOpen = false;
  _Petal? _held;

  void _toggle() {
    setState(() => _isOpen = !_isOpen);
    for (final petal in _petals) {
      withSpring(
        const Spring(duration: 0.9, bounce: 0.25),
        delay: petal.place * 0.05,
        () => petal.out.target = _isOpen ? 1 : 0,
      );
    }
  }

  void _grab(Offset finger) {
    _Petal nearest(_Petal a, _Petal b) =>
        (a.center - finger).distance < (b.center - finger).distance ? a : b;
    final petal = _petals.reduce(nearest);
    if ((petal.center - finger).distance < _petal * 0.6) _held = petal;
  }

  void _drag(Offset by) {
    final held = _held;
    if (held == null) return;
    withSpring(Spring.interactive, () => held.pull.target += by);
  }

  void _letGo() {
    final held = _held;
    _held = null;
    if (held == null) return;
    withSpring(Spring.bouncy, () => held.pull.target = Offset.zero);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanDown: (details) => _grab(details.localPosition),
    onPanUpdate: (details) => _drag(details.delta),
    onPanEnd: (_) => _letGo(),
    onPanCancel: _letGo,
    onTap: _toggle,
    child: Semantics(
      button: true,
      label: _isOpen ? 'Close the menu' : 'Open the menu',
      child: SizedBox.fromSize(
        size: _size,
        child: GlassGroup(
          merge: const GlassMerge.spacing(28),
          child: Stack(
            children: [
              const Center(
                child: GlassSurface(
                  shape: LiquidPathShape(_heart),
                  child: SizedBox.square(dimension: 78),
                ),
              ),
              for (final petal in _petals)
                Positioned.fill(
                  child: GlassSurface.live(
                    frame: petal.frame,
                    glass: Glass.regular(tint: petal.tint),
                    child: _PetalIcon(petal),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class const _PetalIcon(final _Petal petal) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: petal.out,
    builder: (context, out, icon) =>
        Opacity(opacity: (out * 1.6 - 0.6).clamp(0, 1), child: icon),
    child: Center(
      child: Icon(
        petal.icon,
        size: 30,
        color: const Color(0xFFFFFFFF),
        semanticLabel: petal.label,
      ),
    ),
  );
}

const demo = Demo(
  child: BrandBlossom(),
  backdrop: Backdrop.alpine,
  height: 440,
  padding: EdgeInsets.all(12),
);
```

See also: [A shape from a path](renderer/path-shapes), [Containers](glass/containers),
[Pulled drop](gallery/pulled-drop).
