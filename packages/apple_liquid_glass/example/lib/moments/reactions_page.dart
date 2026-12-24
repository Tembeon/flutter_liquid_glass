import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

const _reactions = [
  ('❤️', 'Heart'),
  ('😂', 'Laughter'),
  ('👍', 'Thumbs up'),
  ('🔥', 'Fire'),
  ('😮', 'Surprise'),
  ('😢', 'Tears'),
];

class _Message(
  final String text, {
  final bool isMine = false,
  var int? reaction,
}) {}

/// Reactions to a message: a hold lifts it, a strip of emoji grows out of its
/// corner, and the same finger slides along the strip, which swells under it.
/// The one it leaves on flies back and lands on the message with weight.
///
/// The finger never lifts between the message and the strip. The hold is
/// joined with an [InputPort], which hands the touch on to the [InputZones] of
/// a strip that was not there when the finger came down.
class const ReactionsPage({super.key}) extends StatefulWidget {
  @override
  State<ReactionsPage> createState() => _ReactionsPageState();
}

class _ReactionsPageState() extends State<ReactionsPage> {
  final _messages = [
    _Message('Did you see the light over the harbor?'),
    _Message('I ran out with no shoes on', isMine: true),
    _Message('Took forty photos. One is good.'),
    _Message('Send the one', isMine: true, reaction: 1),
    _Message('Only if you come tomorrow'),
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    hidesTabBar: true,
    backgroundColor: GlassColors.systemBackground,
    navigationBar: GlassNavigationBar(
      title: const Text('Reactions'),
      trailing: galleryItems(context),
    ),
    child: GlassContentScroll(
      child: CustomScrollView(
        slivers: [
          SliverSafeArea(
            minimum: const EdgeInsets.only(bottom: 40),
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 90, 16, 0),
              sliver: SliverList.separated(
                itemCount: _messages.length,
                itemBuilder: (context, i) => _Reactable(message: _messages[i]),
                separatorBuilder: (context, i) => const SizedBox(height: 16),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A message lifted off its page, its strip of emoji, and the emoji that flies
/// back onto it.
final class ReactionMotion({
  required final Size room,

  /// Whether the message stands at the right.
  required final bool isAtRight,
  required final bool isRtl,

  /// How far the finger has pressed the message as it lifts off.
  required final double pressed,
  super.clock,
}) extends Motion with Presented, Sourced, PointerFollower {
  static const item = 46.0;
  static const _padding = 8.0;
  static const _height = 58.0;
  static final _count = _reactions.length;
  static final _width = item * _count + _padding * 2;
  static const _flightTime = 0.42;
  static const _open = Spring(duration: 0.42, bounce: 0.28);
  static const _leave = Spring.smooth;

  late final _shown = own(
    Presence(openAnimation: _open, leaveAnimation: _leave),
  );
  late final _lift = own(MotionValue<double>(1));
  late final _finger = own(MotionValue<double>(0));
  late final _nearness = own(MotionValue<double>(0));
  late final _flight = own(MotionValue<double>(0));
  late final _weight = own(MotionValue<double>(0));
  Offset _from = Offset.zero;
  int? _picked;

  /// Runs as the emoji lands.
  VoidCallback? onLanded;

  /// Where the message lies on the screen.
  Rect message = Rect.zero;

  double get shown => _shown.opacity;

  @override
  PresenceStatus get presence =>
      _picked != null && (isScheduled(#landing) || !_weight.restsAt(now))
      ? PresenceStatus.leaving
      : _shown.status;

  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry != null) message = geometry.rect;
  }

  @override
  void open(double t) {
    advance(t);
    _picked = null;
    _shown.open(t);
    if (!traits.reduceMotion) {
      _lift
        ..snap(t, pressed)
        ..retarget(t, 1.045, spring: _open);
    }
  }

  @override
  bool leave(double t) {
    advance(t);
    _shown.leave(t);
    _lift.retarget(t, 1, spring: _leave);
    _nearness.retarget(t, 0);
    return true;
  }

  /// The strip at rest: over the message, or under it where there is no room.
  late final Rect strip = () {
    final left = isAtRight ? message.right - _width : message.left;
    final above = message.top - _height - 12;
    return Rect.fromLTWH(
      left.clamp(12, math.max(12, room.width - 12 - _width)),
      above < 110 ? message.bottom + 12 : above,
      _width,
      _height,
    );
  }();

  /// Where the item [i] is picked, in the strip.
  Rect slot(int i) => Rect.fromLTWH(
    _padding + (isRtl ? _count - 1 - i : i) * item,
    0,
    item,
    _height,
  );

  // How much the finger swells the item at [place], counted from the left.
  double _swell(int place) {
    final away =
        (_finger.valueAt(now) - _padding - (place + 0.5) * item) / item;
    return 0.75 * _nearness.valueAt(now) * math.exp(-0.9 * away * away);
  }

  // A swollen item pushes the others aside, and the strip grows by as much.
  double _roomOf(int place) => item * (1 + 0.6 * _swell(place));
  double get _growth => [
    for (var place = 0; place < _count; place++) _roomOf(place) - item,
  ].fold(0, (sum, more) => sum + more);

  // The grown strip keeps clear of the window's edges.
  double get _left {
    final left = strip.left - _growth / 2;
    final most = math.max<double>(8, room.width - 8 - _width - _growth);
    return left.clamp(math.min(8, strip.left), most) - strip.left;
  }

  GlassFrame get glass {
    final corner = isAtRight ? message.topRight : message.topLeft;
    final seed = Rect.fromCircle(
      center: corner + Offset(isAtRight ? -24 : 24, 0) - strip.topLeft,
      radius: 12,
    );
    final whole = Rect.fromLTWH(_left, 0, _width + _growth, _height);
    return GlassFrame(
      rect: Rect.lerp(seed, whole, _shown.progress),
      opacity: _shown.opacity,
    );
  }

  /// How the item [i] stands in the strip.
  MotionPose poseOf(int i) {
    if (i == _picked) return const MotionPose(opacity: 0);
    final place = isRtl ? _count - 1 - i : i;
    var x = _left + _padding + _roomOf(place) / 2;
    for (var before = 0; before < place; before++) {
      x += _roomOf(before);
    }
    // One after another, from the message's side.
    final order = isAtRight ? _count - 1 - place : place;
    final here = Ramp(
      start: 0.08 * order + 0.1,
      end: 0.08 * order + 0.6,
    ).at(_shown.progress);
    final swell = _swell(place);
    return MotionPose(
      offset: Offset(
        x - item / 2,
        (_height - item) / 2 - swell * 26 + (1 - here) * 18,
      ),
      scale: here * (1 + swell),
      opacity: here,
    );
  }

  /// Where the reaction lies on the message: at the corner toward the middle.
  Offset get _badge => isAtRight ? message.topLeft : message.topRight;

  /// The picked emoji on an arc from the strip to the message.
  MotionPose get flying {
    if (_picked == null) return const MotionPose(opacity: 0);
    final p = _flight.valueAt(now);
    final top = Offset.lerp(_from, _badge, 0.5)! - const Offset(0, 90);
    final arc = math.sin(math.pi * p);
    return MotionPose(
      offset:
          Offset.lerp(
            Offset.lerp(_from, top, p),
            Offset.lerp(top, _badge, p),
            p,
          )! -
          const Offset(item / 2, item / 2),
      scale: lerpDouble(1.7, 0.55, p * p)! * (1 + 0.4 * arc),
      rotation: (isAtRight ? -0.5 : 0.5) * arc,
    );
  }

  /// The message: lifted while the strip is out, pressed down by the landing.
  MotionPose get lifted {
    final weight = _weight.valueAt(now);
    return MotionPose(
      offset: Offset(0, 7 * weight),
      scale: _lift.valueAt(now) - 0.05 * weight,
    );
  }

  /// Sends the item [i] to the message.
  void pick(double t, int i) {
    advance(t);
    _from = strip.topLeft + poseOf(i).offset + const Offset(item / 2, item / 2);
    _picked = i;
    final flight = traits.reduceMotion ? 0.0 : _flightTime;
    _flight
      ..snap(t, traits.reduceMotion ? 1 : 0)
      ..animate(
        t,
        1,
        animation: TimingCurve(
          duration: flight,
          curve: const Cubic(0.45, 0, 0.75, 0.6),
        ),
      );
    at(t + flight, (t) {
      if (!traits.reduceMotion) {
        _weight
          ..setVelocity(t, 26)
          ..retarget(t, 0, spring: const Spring(duration: 0.35, bounce: 0.45));
      }
      onLanded?.call();
    }, slot: #landing);
  }

  // The finger over the strip, in the strip's coordinates.

  @override
  void down(PointerDownInput input) => _near(input.time, input.position.dx);

  @override
  void move(PointerMoveInput input) => _near(input.time, input.position.dx);

  @override
  void up(PointerUpInput input) => _far(input.time);

  @override
  void cancel(PointerCancelInput input) => _far(input.time);

  @override
  void hover(PointerHoverInput input) {}

  void _near(double t, double x) {
    advance(t);
    if (traits.reduceMotion) return;
    if (_nearness.target == 0) _finger.snap(t, x);
    _finger.retarget(t, x, spring: Spring.interactive);
    _nearness.retarget(t, 1, spring: Spring.snappy);
  }

  void _far(double t) {
    advance(t);
    _nearness.retarget(t, 0, spring: Spring.snappy);
  }
}

class const _Reactable({required final _Message message})
    extends StatefulWidget {
  @override
  State<_Reactable> createState() => _ReactableState();
}

class _ReactableState() extends State<_Reactable> {
  final _source = MotionSource(debugLabel: 'message');
  final _portal = PresentationPortalController();
  final _port = InputPort();
  final _press = MotionValue<double>(1);

  late final _interactions = <Interaction>[
    LongPressInteraction(
      duration: 0.35,
      armAfter: 0.12,
      onArmed: (_) => _pressTo(0.96),
      onStart: (_) {
        _pressTo(1);
        _portal.present();
      },
      onCancel: (_) => _pressTo(1),
      onFail: (_) => _pressTo(1),
    ).sequenced(_port.forward),
    CommandInteraction(onActivate: (_) => _portal.present()),
    SecondaryClickInteraction(onClick: (_, _) => _portal.present()),
  ];

  void _pressTo(double scale) =>
      withSpring(Spring.snappy, () => _press.target = scale);

  void _landed(int reaction) {
    if (!mounted) return;
    MotionHaptic.rigidImpact.play(context);
    final message = widget.message;
    // The same one again takes it back.
    setState(
      () => message.reaction = message.reaction == reaction ? null : reaction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Align(
      alignment: message.isMine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: PresentationPortal(
        controller: _portal,
        presentation: Presentation<void, ReactionMotion>(
          source: _source,
          motion: (environment) => ReactionMotion(
            room: environment.bounds,
            isAtRight: message.isMine != isRtl,
            isRtl: isRtl,
            pressed: _press.value,
            clock: environment.clock,
          ),
          dim: (motion) => 0.22 * motion.shown,
          semanticsLabel: 'Reactions',
          barrierLabel: 'Close',
          builder: (context, motion) => _Lifted(
            motion: motion,
            message: message,
            port: _port,
            onLanded: _landed,
          ),
        ),
        child: InputRegion(
          interactions: _interactions,
          feedback: (event) =>
              event is LongPressStartEvent ? MotionHaptic.mediumImpact : null,
          semantics: SemanticsProperties(
            button: true,
            label: message.text,
            value: switch (message.reaction) {
              final reaction? => _reactions[reaction].$2,
              null => null,
            },
            hint: 'Reacts to it',
          ),
          // The source is the message at rest, so what lifts off is laid out
          // as wide as it was.
          child: MotionSourceBox(
            source: _source,
            child: MotionTransition(
              scale: _press,
              child: _Bubble(message: message),
            ),
          ),
        ),
      ),
    );
  }
}

class const _Bubble({required final _Message message}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Color of(Color color) => GlassDynamicColor.resolve(color, context);
    final isMine = message.isMine;
    final color = of(
      isMine ? GlassColors.systemBlue : GlassColors.secondarySystemBackground,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 270),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: color,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: ExcludeSemantics(
                child: Text(
                  message.text,
                  style: isMine
                      ? const TextStyle(color: Color(0xFFFFFFFF))
                      : null,
                ),
              ),
            ),
          ),
        ),
        if (message.reaction case final reaction?)
          PositionedDirectional(
            top: -16,
            start: isMine ? -16 : null,
            end: isMine ? null : -16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: of(GlassColors.secondarySystemBackground),
                border: Border.all(
                  color: of(GlassColors.systemBackground),
                  width: 2,
                ),
              ),
              child: SizedBox.square(
                dimension: 32,
                child: _Emoji(reaction, size: 16),
              ),
            ),
          ),
      ],
    );
  }
}

class const _Emoji(final int reaction, {final double size = 30})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: ExcludeSemantics(
      child: Text(
        _reactions[reaction].$1,
        style: TextStyle(fontSize: size, height: 1.1),
        textScaler: TextScaler.noScaling,
      ),
    ),
  );
}

/// What the presentation shows: the message, the strip and the flight.
class const _Lifted({
  required final ReactionMotion motion,
  required final _Message message,
  required final InputPort port,
  required final ValueChanged<int> onLanded,
}) extends StatefulWidget {
  @override
  State<_Lifted> createState() => _LiftedState();
}

class _LiftedState() extends State<_Lifted> {
  ReactionMotion get _motion => widget.motion;
  late final _bubble = _motion.select((m) => m.lifted);
  late final _glass = _motion.select((m) => m.glass);
  late final _opacity = _motion.select((m) => m.shown);
  late final _flying = _motion.select((m) => m.flying);
  late final _poses = [
    for (final (i, _) in _reactions.indexed) _motion.select((m) => m.poseOf(i)),
  ];
  int? _picked;

  late final _zones = [
    for (final (i, (_, name)) in _reactions.indexed)
      InputZone(
        id: i,
        autofocus: i == 0,
        states: {if (i == widget.message.reaction) WidgetState.selected},
        interactions: [PressInteraction(onTap: (t) => _pick(t, i))],
        semantics: SemanticsProperties(
          button: true,
          label: name,
          selected: i == widget.message.reaction,
        ),
      ),
  ];

  void _pick(double t, int reaction) {
    setState(() => _picked = reaction);
    _motion
      ..onLanded = (() => widget.onLanded(reaction))
      ..pick(t, reaction);
    PresentationHandle.of(context).dismiss(DismissTrigger.programmatic);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(
        rect: _motion.message,
        child: MotionTransition(
          pose: _bubble,
          child: _Bubble(message: widget.message),
        ),
      ),
      Positioned.fromRect(rect: _motion.strip, child: _strip()),
      if (_picked case final reaction?) _item(_flying, reaction),
    ],
  );

  // The zones stand still where the items rest, and the glass and the items
  // move inside them, so what the finger is over never jumps under it.
  Widget _strip() => InputZones<int>(
    zones: _zones,
    port: widget.port,
    slides: true,
    slidesFrom: (_) => true,
    stops: InputZoneStops.one,
    interactions: [
      FollowInteraction(_motion, role: InteractionRole.observer),
    ],
    feedback: (_, event) =>
        event is ScrubChangeEvent ? MotionHaptic.selection : null,
    frames: _opacity,
    frameOf: (i) => InputZoneFrame(_motion.slot(i), opacity: _motion.shown),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: GlassSurface.live(
            role: GlassRole.panel,
            frame: _glass,
            child: const SizedBox.expand(),
          ),
        ),
        for (final (i, pose) in _poses.indexed) _item(pose, i),
      ],
    ),
  );

  Widget _item(MotionSelection<MotionPose> pose, int reaction) => Positioned(
    left: 0,
    top: 0,
    width: ReactionMotion.item,
    height: ReactionMotion.item,
    child: IgnorePointer(
      child: MotionTransition(pose: pose, child: _Emoji(reaction)),
    ),
  );
}
