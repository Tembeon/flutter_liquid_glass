import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// The look of a [GlassReactionBar]; a null field is the theme's, then the
/// default.
@immutable
final class const ReactionBarStyle({
  final Glass? glass,
  final double? itemExtent,
  final Color? selectedColor,
}) extends GlassStyle<ReactionBarStyle> {
  @override
  ReactionBarStyle merge(ReactionBarStyle? other) => ReactionBarStyle(
    glass: glass ?? other?.glass,
    itemExtent: itemExtent ?? other?.itemExtent,
    selectedColor: selectedColor ?? other?.selectedColor,
  );

  @override
  ReactionBarStyle lerp(ReactionBarStyle? other, double t) {
    if (other == null || this == other) return this;
    return ReactionBarStyle(
      glass: GlassStyle.lerpNullable(Glass.lerp)(glass, other.glass, t),
      itemExtent: GlassStyle.lerpNullable(lerpDouble)(
        itemExtent,
        other.itemExtent,
        t,
      ),
      selectedColor: GlassDynamicColor.lerp(
        selectedColor,
        other.selectedColor,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReactionBarStyle &&
      other.glass == glass &&
      other.itemExtent == itemExtent &&
      other.selectedColor == selectedColor;

  @override
  int get hashCode => Object.hash(glass, itemExtent, selectedColor);
}

/// One reaction: what [GlassReactionBar.onReacted] hears, its picture and
/// its name.
class const Reaction(final Object id, final Widget child, final String label) {}

/// A bar that grows out of its source, and the swell of each item.
final class ReactionMotion(
  final MotionSource source,
  final int count,
  final double extent,
  Size bounds, {
  super.clock,
}) extends PresentedProgress {
  this
    : home = source.geometry!.rect,
      super(
        openAnimation: const Spring(
          duration: 0.4,
          bounce: 0.3,
          reduced: Spring(duration: 0.2),
        ),
      ) {
    final width = count * extent + 12;
    final left = (home.center.dx - width / 2).clamp(
      12.0,
      bounds.width - 12 - width,
    );
    final above = home.top - 10 - extent - 12;
    bar = Rect.fromLTWH(
      left,
      above < 60 ? home.bottom + 10 : above,
      width,
      extent + 12,
    );
  }

  final Rect home;
  late final Rect bar;
  late final _swells = [
    for (var i = 0; i < count; i++) own(MotionValue<double>(1)),
  ];

  double swell(int i) => _swells[i].valueAt(now);

  void hover(double t, int? at) {
    advance(t);
    for (final (i, swell) in _swells.indexed) {
      swell.retarget(t, i == at ? 1.35 : 1, spring: Spring.snappy);
    }
  }

  @override
  bool get hidesSource => false;

  GlassFrame get frame {
    final p = progress;
    return GlassFrame(
      rect: Rect.fromCenter(
        center: Offset.lerp(home.center, bar.center, p)! - bar.topLeft,
        width: bar.height + (bar.width - bar.height) * p,
        height: bar.height * (0.6 + 0.4 * p),
      ),
      opacity: opacity,
    );
  }
}

/// Opens a bar of [reactions] over [child] by a hold, and lets the finger
/// that opened it slide on over them. Keyboard and screen readers open it by
/// Enter, the context menu key and a long press action.
class const GlassReactionBar({
  required final Widget child,
  required final List<Reaction> reactions,
  required final ValueChanged<Object> onReacted,
  required final String semanticLabel,

  /// What screen readers call the area around the bar, which closes it.
  required final String closeLabel,
  final Object? selected,
  final ReactionBarStyle? style,
  super.key,
}) extends StatefulWidget {
  @override
  State<GlassReactionBar> createState() => _GlassReactionBarState();
}

class _GlassReactionBarState() extends State<GlassReactionBar> {
  final _source = MotionSource(debugLabel: 'reactions');
  final _portal = PresentationPortalController();
  final _port = InputPort();
  late final _interactions = <Interaction>[
    LongPressInteraction(
      duration: 0.3,
      onStart: (_) => _portal.present(),
    ).sequenced(_port.forward),
    CommandInteraction(onActivate: (_) => _portal.present()),
    SecondaryClickInteraction(onClick: (_, _) => _portal.present()),
  ];

  void _pick(Reaction reaction) {
    widget.onReacted(reaction.id);
    _portal.dismiss(DismissTrigger.programmatic);
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      const ReactionBarStyle(
        glass: Glass.regular(),
        itemExtent: 44,
        selectedColor: GlassColors.systemFill,
      ),
    );
    return PresentationPortal(
      controller: _portal,
      presentation: Presentation<void, ReactionMotion>(
        source: _source,
        motion: (environment) => ReactionMotion(
          _source,
          widget.reactions.length,
          look.itemExtent!,
          environment.bounds,
          clock: environment.clock,
        ),
        semanticsLabel: widget.semanticLabel,
        barrierLabel: widget.closeLabel,
        builder: (context, motion) => _Bar(
          motion: motion,
          port: _port,
          reactions: widget.reactions,
          selected: widget.selected,
          look: look,
          onPick: _pick,
        ),
      ),
      child: InputRegion(
        interactions: _interactions,
        feedback: (event) =>
            event is LongPressStartEvent ? MotionHaptic.mediumImpact : null,
        semantics: SemanticsProperties(
          label: widget.semanticLabel,
          button: true,
        ),
        child: MotionSourceBox(source: _source, child: widget.child),
      ),
    );
  }
}

class const _Bar({
  required final ReactionMotion motion,
  required final InputPort port,
  required final List<Reaction> reactions,
  required final Object? selected,
  required final ReactionBarStyle look,
  required final ValueChanged<Reaction> onPick,
}) extends StatefulWidget {
  @override
  State<_Bar> createState() => _BarState();
}

class _BarState() extends State<_Bar> {
  final _zones = InputZonesController<int>();
  late final _frame = widget.motion.select((m) => m.frame);
  late final _still = widget.motion.select((m) => m.now);
  late final _swells = [
    for (var i = 0; i < widget.reactions.length; i++)
      widget.motion.select((m) => m.swell(i)),
  ];
  late final _interactions = [
    for (final (i, reaction) in widget.reactions.indexed)
      <Interaction>[
        PressInteraction(
          onHighlightChanged: (t, {required highlighted}) =>
              widget.motion.hover(t, highlighted ? i : null),
          onTap: (_) => widget.onPick(reaction),
        ),
      ],
  ];

  Rect _rect(int i) {
    final extent = widget.look.itemExtent!;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final at = rtl ? widget.reactions.length - 1 - i : i;
    return Rect.fromLTWH(6 + at * extent, 6, extent, extent);
  }

  @override
  void dispose() {
    _zones.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(
        rect: widget.motion.bar,
        // The zones stay around the glass: a handed on touch is placed once,
        // by where its receiver stood then, so one that rides the flying
        // glass would miss its zones.
        child: InputZones<int>(
          controller: _zones,
          port: widget.port,
          slides: true,
          slidesFrom: (_) => true,
          stops: InputZoneStops.one,
          feedback: (_, event) =>
              event is ScrubChangeEvent ? MotionHaptic.selection : null,
          frames: _still,
          frameOf: (i) =>
              InputZoneFrame(_rect(i), opacity: widget.motion.opacity),
          zones: [
            for (final (i, reaction) in widget.reactions.indexed)
              InputZone(
                id: i,
                autofocus: i == 0,
                states: {
                  if (reaction.id == widget.selected) WidgetState.selected,
                },
                interactions: _interactions[i],
                semantics: SemanticsProperties(
                  label: reaction.label,
                  button: true,
                  selected: reaction.id == widget.selected,
                ),
              ),
          ],
          child: GlassSurface.live(
            role: GlassRole.panel,
            glass: widget.look.glass!,
            frame: _frame,
            child: Stack(
              children: [
                for (final (i, reaction) in widget.reactions.indexed)
                  Positioned.fromRect(
                    rect: _rect(i),
                    child: GlassHighlightPaint(
                      statesListenable: _zones.states(i),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: reaction.id == widget.selected
                              ? GlassDynamicColor.resolve(
                                  widget.look.selectedColor!,
                                  context,
                                )
                              : null,
                        ),
                        child: MotionTransition(
                          scale: _swells[i],
                          alignment: Alignment.bottomCenter,
                          child: Center(child: reaction.child),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
