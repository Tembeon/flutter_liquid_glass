import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/surfaces.dart'
    show GlassPresentationBoundary;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion brand
/// Two corners cut off. Everything in the app has this shape.
Path cut(Rect box, [double corner = 14]) {
  final by = math.min(corner, box.shortestSide / 2);
  return Path()..addPolygon([
    box.topLeft + Offset(by, 0),
    box.topRight,
    box.bottomRight - Offset(0, by),
    box.bottomRight - Offset(by, 0),
    box.bottomLeft,
    box.topLeft + Offset(0, by),
  ], true);
}

Path _plate(Size size) => cut(Offset.zero & size);

/// Everything in the app moves on this.
const _spring = Spring(duration: 0.55, bounce: 0.3, reduced: Spring.smooth);
// #enddocregion brand

enum const Habit(final String title, final Color color, final int days) {
  read('READ', Color(0xFFF2C230), 5),
  run('RUN', Color(0xFFFF6A2B), 21),
  swim('SWIM', Color(0xFF4FC3A1), 9),
}

// #docregion motion
/// A page that is poured out of a plate, and pulled back into it.
final class PourMotion(final Size screen, {super.clock})
    extends PresentedProgress
    with Sourced, PulledOpen {
  this : super(openAnimation: _spring);

  Rect? _plate;
  double _travel = 0;

  /// How far a finger goes from the plate to the whole page.
  double get reach => screen.height * 0.5;

  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry == null) return;
    advance(t);
    _plate = geometry.rect;
    changed();
  }

  bool get _fades => traits.reduceMotion && !isHeld;

  Rect get body => _fades
      ? Offset.zero & screen
      : Rect.lerp(_plate, Offset.zero & screen, progress)!;

  double get corner => lerpDouble(14, 0, _fades ? 1 : opacity)!;

  /// How the page is drawn, laid out for the whole screen, to be as wide as the
  /// [body] and stand at its top.
  MotionPose get pose =>
      MotionPose(offset: body.topLeft, scale: body.width / screen.width);

  /// How far the page covers the glass, all of it while that is still small.
  double get page =>
      _fades ? opacity : const Ramp(start: 0.15, end: 0.5).at(opacity);

  bool get showsGlass => !_fades && page < 1;

  double get label => _fades ? 0 : 1 - Ramp.fraction(opacity, 0, 0.25);

  // The finger that opens it.
  @override
  bool isPulled = false;

  @override
  bool pullStarted(double t, AxisDirection direction) {
    hold(t, 0);
    return isPulled = true;
  }

  @override
  void pullMoved(double t, double travel) =>
      hold(t, ((_travel = travel) / reach).clamp(0, 1));

  @override
  bool pullOpens(double velocity) =>
      Projection.fast.landing(_travel, velocity) > 90;

  @override
  void pullEnded(double t) {
    isPulled = false;
    release(t, shown: true);
  }

  @override
  bool leave(double t) {
    isPulled = false;
    return super.leave(t);
  }
}
// #enddocregion motion

// #docregion route
class PourRoute({
  required final MotionSource source,
  required final Habit habit,
}) extends PresentationPageRoute<void> {
  @override
  late final presentation = Presentation<void, PourMotion>(
    source: source,
    motion: (environment) =>
        PourMotion(environment.bounds, clock: environment.clock),
    dim: (motion) => 0.6 * motion.opacity,
    semanticsLabel: habit.title,
    builder: (context, motion) => GlassPresentationBoundary(
      level: GlassInterfaceLevel.base,
      child: PouredPage(motion: motion, habit: habit),
    ),
  );
}
// #enddocregion route

// #docregion page
class const PouredPage({
  required final PourMotion motion,
  required final Habit habit,
  super.key,
}) extends StatefulWidget {
  @override
  State<PouredPage> createState() => _PouredPageState();
}

class _PouredPageState() extends State<PouredPage> {
  late final _motion = widget.motion;
  late final _glass = _motion.select(
    (pour) => pour.showsGlass
        ? GlassFrame(shape: const LiquidPathShape(_plate), rect: pour.body)
        : const GlassFrame(opacity: 0),
  );
  late final _page = _motion.select((pour) => pour.page);
  late final _pose = _motion.select((pour) => pour.pose);
  late final _label = _motion.select((pour) => pour.label);
  late final _labelAt = _motion.select((pour) => pour.body.center);

  // The finger that pulls it back.
  var _from = 1.0;
  late final _pull = DragInteraction(
    axis: Axis.vertical,
    global: true,
    onStart: (drag) {
      _handle.beginInteraction();
      _motion.hold(drag.time, _from = _motion.progress);
    },
    onUpdate: (drag) => _motion.hold(
      drag.time,
      (_from - drag.translation.dy / _motion.reach).clamp(0, 1),
    ),
    onEnd: (drag) {
      final speed = drag.heldStill ? 0.0 : drag.velocity.dy;
      final leaves = Projection.fast.landing(drag.translation.dy, speed) > 110;
      _letGo(drag.time, -speed / _motion.reach, leaves: leaves);
    },
    onCancel: (t) => _letGo(t, 0, leaves: false),
  );
  late final _handle = PresentationHandle.of(context);

  void _letGo(double t, double speed, {required bool leaves}) {
    _motion.release(t, shown: true, velocity: speed);
    if (leaves) _handle.dismiss(DismissTrigger.interaction);
    _handle.endInteraction();
  }

  late final _scroll = ScrollHandoffController.drag(
    _pull,
    isAway: () => _motion.progress < 0.99,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      GlassSurface.live(
        frame: _glass,
        glass: Glass.regular(tint: widget.habit.color),
        child: const SizedBox.expand(),
      ),
      MotionTransition(
        opacity: _page,
        pose: _pose,
        alignment: Alignment.topLeft,
        child: MotionDriven(
          template: () => ClipPath(
            clipper: _Cut(
              _motion.body.size / _motion.pose.scale,
              _motion.corner / _motion.pose.scale,
            ),
          ),
          child: InputRegion(
            interactions: [_pull],
            child: HabitDays(habit: widget.habit, scroll: _scroll),
          ),
        ),
      ),
      Align(
        alignment: Alignment.topLeft,
        child: MotionTransition(
          offset: _labelAt,
          pose: _centered,
          opacity: _label,
          child: PlateLabel(widget.habit),
        ),
      ),
    ],
  );

  static final _centered = ValueNotifier(
    const MotionPose(offsetFraction: Offset(-0.5, -0.5)),
  );
}

class const _Cut(final Size shown, final double corner)
    extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => cut(Offset.zero & shown, corner);

  @override
  bool shouldReclip(_Cut old) => old.shown != shown || old.corner != corner;
}
// #enddocregion page

// #docregion plate
class const HabitPlate(final Habit habit, {super.key}) extends StatefulWidget {
  @override
  State<HabitPlate> createState() => _HabitPlateState();
}

class _HabitPlateState() extends State<HabitPlate> {
  final _source = MotionSource();

  @override
  Widget build(BuildContext context) => GlassZoomSource(
    source: _source,
    pullToOpen: AxisDirection.up,
    openRoute: () => PourRoute(source: _source, habit: widget.habit),
    child: GlassSurface.interactive(
      shape: const LiquidPathShape(_plate),
      glass: Glass.regular(tint: widget.habit.color),
      child: SizedBox(
        height: 76,
        width: double.infinity,
        child: Center(child: PlateLabel(widget.habit)),
      ),
    ),
  );
}
// #enddocregion plate

class const PlateLabel(final Habit habit, {super.key}) extends StatelessWidget {
  static const ink = Color(0xFF17110F);

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      habit.title,
      style: const TextStyle(
        color: ink,
        fontSize: 20,
        fontWeight: FontWeight.w900,
        letterSpacing: 1,
      ),
    ),
  );
}

/// The days of a habit, under a head that gives way to them.
class const HabitDays({
  required final Habit habit,
  required final ScrollController scroll,
  super.key,
}) extends StatelessWidget {
  static const paper = Color(0xFFF3E7D3);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: paper,
    child: ListView(
      controller: scroll,
      padding: EdgeInsets.zero,
      children: [
        ColoredBox(
          color: habit.color,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 96, 24, 20),
            child: Text(
              '${habit.title}\n${habit.days} DAYS',
              style: const TextStyle(
                color: PlateLabel.ink,
                fontSize: 52,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var day = habit.days; day > 0; day--)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: ClipPath(
              clipper: const _Slab(),
              child: ColoredBox(
                color: const Color(0xFFE2D2B8),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    'Day $day',
                    style: const TextStyle(color: PlateLabel.ink),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 40),
      ],
    ),
  );
}

class const _Slab() extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => cut(Offset.zero & size);

  @override
  bool shouldReclip(_Slab old) => false;
}

class const HabitsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _Seams(),
    child: SafeArea(
      minimum: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KILN',
            style: TextStyle(
              color: HabitDays.paper,
              fontSize: 44,
              fontWeight: FontWeight.w900,
            ),
          ),
          const Spacer(),
          Row(
            spacing: 10,
            children: [
              for (final habit in Habit.values)
                Expanded(child: HabitPlate(habit)),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The seams of a kiln, warmer toward its foot.
class const _Seams() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(PlateLabel.ink, BlendMode.src);
    for (var i = 1; i <= 9; i++) {
      final y = size.height * i / 9.4;
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..lineTo(size.width * 0.4, y)
          ..lineTo(size.width * 0.4 + 24, y - 24)
          ..lineTo(size.width, y - 24),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = Color.lerp(
            const Color(0xFF2A1F1B),
            Habit.run.color,
            i / 14,
          )!,
      );
    }
  }

  @override
  bool shouldRepaint(_Seams old) => false;
}
// #enddocregion

const demo = Demo(
  child: HabitsPage(),
  frame: DemoFrame.phone,
  brightness: Brightness.dark,
);
