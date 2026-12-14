import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

/// The height of a row of [scrollUnderChrome]'s list.
const scrollRowExtent = 44.0;

/// A 44-point round glass button of [settings] at [left], [top] of a
/// [Stack].
Widget chromeButton(double left, double top, GlassOptics settings) =>
    Positioned(
      left: left,
      top: top,
      width: 44,
      height: 44,
      child: RawGlassLayer(
        settings: settings,
        child: const RawGlass(
          shape: LiquidRoundedSuperellipse(radius: 22),
          child: SizedBox.expand(),
        ),
      ),
    );

/// A list scrolling under chrome: [buttons] buttons along the bottom over a
/// list with [rows] rows, each its own colour.
Widget scrollUnderChrome(
  ScrollController controller, {
  int buttons = 5,
  int rows = 80,
}) {
  const settings = GlassOptics.ios27Regular();
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(400, 800)),
      child: Stack(
        children: [
          Positioned.fill(
            child: ListView.builder(
              controller: controller,
              itemCount: rows,
              itemExtent: scrollRowExtent,
              itemBuilder: (_, i) => ColoredBox(
                color: Color(0xFF000000 | (i * 2654435761) & 0x7F7F7F),
              ),
            ),
          ),
          for (var i = 0; i < buttons; i++)
            chromeButton(8 + i * 76.0, 700, settings),
        ],
      ),
    ),
  );
}
