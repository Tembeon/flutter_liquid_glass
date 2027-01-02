import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion look
/// A signpost that swings down on its chains and asks where to go: true for the
/// summit, false for the valley, null for the way back.
Route<bool> crossroads() => PresentationRoute(
  presentation: Presentation<bool, AlertMotion>(
    motion: (environment) => AlertMotion(
      clock: environment.clock,
      openAnimation: const Spring.response(0.6, dampingRatio: 0.55),
      look: (progress) => MotionPose(
        offsetFraction: Offset(0, 1.2 * (progress - 1)),
        rotation: 0.16 * (1 - progress),
      ),
    ),
    dim: (motion) => 0.35 * motion.dimming,
    dismiss: DismissPolicy.allButOutside,
    semanticLabel: 'Crossroads',
    builder: (context, motion) => RawGlassAlert(
      motion: motion,
      alignment: Alignment.topCenter,
      pivot: Alignment.topCenter,
      child: RawGlassAlertActions<bool>(
        actions: const [
          GlassAlertAction(
            value: true,
            isDefaultAction: true,
            child: Text('Summit'),
          ),
          GlassAlertAction(value: false, child: Text('Valley')),
          GlassAlertCancel(child: Text('Turn back')),
        ],
        onChosen: (action) => Navigator.of(context).pop(action.value),
        builder: (context, details) => CustomPaint(
          painter: const _Chains(),
          child: Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                details.button(
                  0,
                  child: Plank('Summit', details.states(0), points: 1),
                ),
                details.button(
                  1,
                  child: Plank('Valley', details.states(1), points: -1),
                ),
                details.button(2, child: Plank('Turn back', details.states(2))),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
// #enddocregion look

/// A board of the signpost, which tips under a finger and [points] right at 1,
/// left at -1.
class const Plank(
  final String label,
  final ValueListenable<Set<WidgetState>> states, {
  final double points = 0,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: states,
    builder: (context, states, board) => MotionPosed(
      animation: const Spring.response(0.25, dampingRatio: 0.5),
      pose: states.contains(WidgetState.pressed)
          ? MotionPose(rotation: points == 0 ? 0.02 : 0.05 * points)
          : MotionPose.identity,
      child: CustomPaint(
        painter: _Board(
          points: points,
          isPressed: states.contains(WidgetState.pressed),
          isFocused: states.contains(WidgetState.focused),
        ),
        child: board,
      ),
    ),
    child: SizedBox(
      width: 230,
      height: 58,
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFFFFF3D6),
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}

class const _Board({
  required final double points,
  required final bool isPressed,
  required final bool isFocused,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tip = 24 * points;
    final outline = Path()
      ..moveTo(math.max(0, -tip), 0)
      ..lineTo(size.width - math.max(0, tip), 0)
      ..lineTo(size.width, points > 0 ? size.height / 2 : 0)
      ..lineTo(size.width - math.max(0, tip), size.height)
      ..lineTo(math.max(0, -tip), size.height)
      ..lineTo(0, points < 0 ? size.height / 2 : size.height)
      ..close();
    final wood = isPressed ? const Color(0xFF5E3A1C) : const Color(0xFF7C4F27);
    canvas
      ..drawShadow(outline, const Color(0xFF000000), 4, false)
      ..drawPath(outline, Paint()..color = wood);
    if (!isFocused) return;
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFF2C14E),
    );
  }

  @override
  bool shouldRepaint(_Board oldDelegate) =>
      points != oldDelegate.points ||
      isPressed != oldDelegate.isPressed ||
      isFocused != oldDelegate.isFocused;
}

class const _Chains() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final link = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF2B2622);
    for (final x in [size.width * 0.28, size.width * 0.72]) {
      for (var y = -4.0; y < size.height - 40; y += 14) {
        canvas.drawOval(Rect.fromLTWH(x - 4, y, 8, 16), link);
      }
    }
  }

  @override
  bool shouldRepaint(_Chains oldDelegate) => false;
}

class const Trail({super.key}) extends StatefulWidget {
  @override
  State<Trail> createState() => _TrailState();
}

class _TrailState() extends State<Trail> {
  var _going = 'Walk on';

  Future<void> _ask() async {
    final up = await Navigator.of(context).push(crossroads());
    if (!mounted) return;
    setState(
      () => _going = switch (up) {
        true => 'Up to the summit',
        false => 'Down to the valley',
        null => 'Walk on',
      },
    );
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: const Alignment(0, 0.9),
    child: RawGlassButton(
      onPressed: _ask,
      builder: (context, details) => DecoratedBox(
        decoration: BoxDecoration(
          color: details.states.contains(WidgetState.pressed)
              ? const Color(0xFFDCC9A3)
              : const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: details.label,
        ),
      ),
      child: SizedBox(
        width: 140,
        child: Text(
          _going,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF3B2A1A),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: Trail(),
  backdrop: Backdrop.alpine,
  height: 500,
  zoom: 1.4,
);
