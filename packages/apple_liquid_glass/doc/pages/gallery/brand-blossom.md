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

`website/demos/lib/demos/moves/brand_blossom.dart`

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

`website/demos/lib/demos/moves/brand_blossom.dart`

See also: [A shape from a path](renderer/path-shapes), [Containers](glass/containers),
[Pulled drop](gallery/pulled-drop).
