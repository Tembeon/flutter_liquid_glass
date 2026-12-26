import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Friends({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 300,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Friend(name: 'Ada', did: '12 km along the river'),
        Friend(name: 'Bo', did: 'Closed all three rings', cheers: 4),
      ],
    ),
  );
}

class const Friend({
  required final String name,
  required final String did,
  final int cheers = 0,
  super.key,
}) extends StatefulWidget {
  @override
  State<Friend> createState() => _FriendState();
}

class _FriendState() extends State<Friend> {
  // #docregion look
  final _hands = MotionSource();
  final _count = MotionSource();
  late var _cheers = widget.cheers;

  void _cheer() => showMotionFlight(
    context,
    from: _hands,
    to: _count,
    rise: 56,
    poseAt: (way) => MotionPose(
      scale: 1 + 1.6 * way * (1 - way),
      rotation: -0.8 * way * (1 - way),
      opacity: 1 - Ramp.fraction(way, 0.85, 1),
    ),
    onArrived: () => setState(() => _cheers++),
    child: const Hands(),
  );

  Widget _counted(TextStyle style) => MotionSourceBox(
    source: _count,
    child: MotionReaction(
      trigger: _cheers,
      effect: const BounceSymbolEffect(),
      haptic: MotionHaptic.softImpact,
      child: MotionNumericText('$_cheers', style: style),
    ),
  );

  Widget _button() => GlassButton.gray(
    onPressed: _cheer,
    semanticLabel: 'Cheer ${widget.name}',
    child: MotionSourceBox(source: _hands, child: const Hands()),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    final headline = GlassTheme.textStyleOf(
      context,
      GlassTextRole.headline,
    ).copyWith(color: colors.label);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: GlassDynamicColor.resolve(
          GlassColors.secondarySystemGroupedBackground,
          context,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Text(widget.name, style: headline),
                      _counted(
                        headline.copyWith(color: GlassTheme.tintOf(context)),
                      ),
                    ],
                  ),
                  Text(
                    widget.did,
                    style: GlassTheme.textStyleOf(
                      context,
                      GlassTextRole.footnote,
                    ).copyWith(color: colors.secondaryLabel),
                  ),
                ],
              ),
            ),
            _button(),
          ],
        ),
      ),
    );
  }
}

class const Hands({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Icon(
    CupertinoIcons.hand_thumbsup_fill,
    size: 24,
    color: GlassDynamicColor.resolve(GlassColors.systemOrange, context),
  );
}
// #enddocregion

const demo = Demo(child: Friends(), height: 340, zoom: 1.3);
