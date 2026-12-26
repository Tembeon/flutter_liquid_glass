import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Shop({super.key}) extends StatefulWidget {
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState() extends State<Shop> {
  var _liked = false;
  var _bag = 0;

  // #docregion look
  static const _hop = MotionKeyframes(
    duration: 0.6,
    mode: KeyframeMode.cubic,
    stops: [
      KeyframeStop(0, MotionPose.identity),
      KeyframeStop(0.15, MotionPose(scale: 0.88)),
      KeyframeStop(
        0.45,
        MotionPose(offset: Offset(0, -22), rotation: 0.12, scale: 1.08),
      ),
      KeyframeStop(0.75, MotionPose(scale: 0.94)),
      KeyframeStop(1, MotionPose.identity),
    ],
  );

  Widget _heart() => MotionReaction(
    trigger: _liked,
    when: (before, liked) => liked,
    effect: const BounceSymbolEffect(),
    haptic: MotionHaptic.lightImpact,
    child: _Icon(
      _liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
      color: _liked ? GlassColors.systemPink : GlassColors.secondaryLabel,
    ),
  );

  Widget _shoppingBag() => MotionReaction.keyframes(
    trigger: _bag,
    keyframes: _hop,
    haptic: MotionHaptic.success,
    alignment: Alignment.bottomCenter,
    child: const _Icon(CupertinoIcons.bag_fill, color: GlassColors.systemBlue),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 28,
    children: [
      GestureDetector(
        onTap: () => setState(() => _liked = !_liked),
        child: _heart(),
      ),
      GlassButton(
        onPressed: () => setState(() => _bag++),
        child: const Text('Add to bag'),
      ),
      _shoppingBag(),
    ],
  );
}
// #enddocregion

class const _Icon(final IconData icon, {required final Color color})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Icon(
    icon,
    size: 40,
    color: GlassDynamicColor.resolve(color, context),
  );
}

const demo = Demo(child: Shop(), height: 260, zoom: 1.7);
