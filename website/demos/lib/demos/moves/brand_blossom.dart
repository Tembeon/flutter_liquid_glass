import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion shapes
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
// #enddocregion shapes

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
        // #docregion group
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
        // #enddocregion group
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
// #enddocregion

const demo = Demo(
  child: BrandBlossom(),
  backdrop: Backdrop.alpine,
  height: 440,
  padding: EdgeInsets.all(12),
);
