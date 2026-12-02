import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/widgets.dart';

/// The liquid renderers' magnifier: the renderer's backdrop filter, so
/// where the frame's composer is installed it filters a copy of what lies
/// under it, planned with the frame's other reads.
class LiquidMagnifier extends StatelessWidget {
  /// The magnifier [details] describes.
  const LiquidMagnifier({required this.details, super.key});

  /// What to magnify.
  final GlassMagnifierDetails details;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: details.clipper,
    child: MotionDriven(
      template: () => LiquidGlassBackdropFilter(
        effect: LiquidGlassFilterEffect.image(
          details.filter,
          reach: details.reach,
        ),
      ),
      child: const SizedBox.expand(),
    ),
  );
}
