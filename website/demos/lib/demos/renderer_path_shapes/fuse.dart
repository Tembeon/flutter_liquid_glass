import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

// #docregion
// #docregion look
Path _gem(Size size) {
  final Size(width: w, height: h) = size;
  const cut = 34.0;
  return Path()..addPolygon([
    const Offset(cut, 0),
    Offset(w, 0),
    Offset(w, h - cut),
    Offset(w - cut, h),
    Offset(0, h),
    const Offset(0, cut),
  ], true);
}

Path _star(Size size) => const StarBorder(
  points: 6,
  innerRadiusRatio: 0.62,
  pointRounding: 0.3,
).getOuterPath(Offset.zero & size);

class const TwoOutlines({super.key}) extends StatefulWidget {
  @override
  State<TwoOutlines> createState() => _TwoOutlinesState();
}

class _TwoOutlinesState() extends State<TwoOutlines> {
  var _by = Offset.zero;

  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    child: LiquidGlassBlendGroup(
      blend: 36,
      child: SizedBox(
        width: 340,
        height: 180,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              right: 0,
              top: 10,
              child: LiquidGlass(
                shape: LiquidPathShape(_star),
                tint: Color(0x99FF9500),
                child: SizedBox.square(dimension: 160),
              ),
            ),
            Positioned(
              left: _by.dx,
              top: 30 + _by.dy,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) => setState(() => _by += details.delta),
                child: const LiquidGlass(
                  shape: LiquidPathShape(_gem),
                  tint: Color(0x995E5CE6),
                  child: SizedBox(width: 130, height: 120),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
// #enddocregion look
// #enddocregion

const demo = Demo(child: TwoOutlines(), backdrop: Backdrop.coast, height: 280);
