import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/anchored_placement.dart'
    show AnchoredPlacement;
import 'package:apple_liquid_glass/src/raw/tooltip_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Builds the panel of a [RawGlassTooltip] from [RawGlassTooltipDetails].
typedef RawGlassTooltipBuilder = Widget Function(
  BuildContext context,
  RawGlassTooltipDetails details,
);

/// What a [RawGlassTooltip] gives the builder of its panel.
///
/// See also:
///
///  * [RawGlassTooltip.builder], which gets them.
///  * `GlassTooltipDetails`, the same with the glass tooltip's look.
@immutable
base class const RawGlassTooltipDetails({
  /// What the hint says: the message of the region the mouse rests on
  /// ([GlassTooltipConfiguration.message]), or the tooltip's own.
  required final String message,

  /// What the hint points at, in the panel's own box: the child, or the region
  /// of it that the mouse is over ([GlassTooltipConfiguration.rect]).
  ///
  /// It lies over the panel's top where the panel stands below it, and under
  /// its bottom where the panel stands above, and off the panel's middle where
  /// the edge of the screen holds the panel back. So a bubble draws its tail
  /// from it. The tooltip does not build the panel again as the child moves: a
  /// painter listens to it, through [RenderListening.inFrame], and draws the
  /// tail in the frame that moved it.
  required final ValueListenable<Rect> anchor,

  /// What follows [message], such as the keys of the command, or null for
  /// none ([RawGlassTooltip.shortcut]).
  final Widget? shortcut,
}) {
  /// Details of a panel that says [message].
  this;
}

/// What a tooltip shows over one region of its child: a message and the rect
/// the hint stands by.
///
/// UIKit: `UIToolTipConfiguration`, which a tool tip interaction's delegate
/// gives for a point (`configurationAtPoint:`).
///
/// See also:
///
///  * `GlassTooltip.configurationAt` and [RawGlassTooltip.configurationAt],
///    which give one for a point.
@immutable
final class const GlassTooltipConfiguration(
  /// What the hint says over the region.
  final String message, {

  /// The region in the child's own box, which the hint stands under, or
  /// over where the room under it runs out; null for the whole box. UIKit:
  /// the configuration's `sourceRect`.
  final Rect? rect,

  /// What follows the message for this region in place of the tooltip's own
  /// shortcut (`GlassTooltip.shortcut`); null for that. Two answers that differ
  /// in it alone are the same region.
  final Widget? shortcut,
}) {
  /// A hint that says [message] by [rect].
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassTooltipConfiguration &&
      other.message == message &&
      other.rect == rect;

  @override
  int get hashCode => Object.hash(message, rect);

  @override
  String toString() => 'GlassTooltipConfiguration($message, rect: $rect)';
}

/// How long a mouse is over a tooltip's child before the hint shows.
@internal
const Duration tooltipWait = Duration(milliseconds: 500);

/// A hint over [child] with the behavior of a tooltip and no look of its own:
/// [builder] draws the panel.
///
/// UIKit: `UIToolTipInteraction`. SwiftUI: `help(_:)`. Flutter: `RawTooltip`.
///
/// Once a mouse has been over [child] for [waitDuration], moving or still, the
/// panel stands below it and centered on it, or above it where the room below
/// runs out, [gap] away and inside the screen's safe area less [margin]. It
/// follows [child], and leaves at once as the mouse leaves or presses, and on
/// Escape; then it waits for the mouse to come back. It takes no pointer and no
/// focus, and [child] gets every touch it would get without it. A touch shows
/// nothing.
///
/// Screen readers read [message] as the tooltip of [child], on the node of a
/// control that takes it ([RawGlassTooltipClaim]), and nothing of the panel.
///
/// This hint is a bubble with a tail that stays on what it names:
///
/// ```dart
/// RawGlassTooltip(
///   message: 'New letter',
///   gap: 10,
///   margin: 8,
///   builder: (context, details) => CustomPaint(
///     painter: BubblePainter(tail: details.anchor),
///     child: Padding(
///       padding: const EdgeInsets.all(10),
///       child: Text(details.message),
///     ),
///   ),
///   child: LetterButton(onPressed: compose),
/// )
/// ```
///
/// The panel stands in the nearest `Overlay` and takes the text style and the
/// theme of where [child] stands; a `GlassPresentationBoundary` around what
/// [builder] gives starts it afresh, as the panel of a `GlassTooltip` does.
///
/// Fidelity. Not measured on iOS: the wait and the place are stand-ins, and the
/// hint shows and leaves without a fade.
///
/// See also:
///
///  * `GlassTooltip`, the glass tooltip built on it.
///  * [RawGlassTooltipScope], which hands [message] to the controls of [child].
///  * `RawTooltip`, Flutter's core of a hint.
class const RawGlassTooltip({
  /// Builds the panel: its look, and its size by what it holds.
  ///
  /// It runs as the hint comes and as the tooltip is built again while the hint
  /// shows, not as [child] moves ([RawGlassTooltipDetails.anchor]).
  required final RawGlassTooltipBuilder builder,

  /// What the hint is over.
  required final Widget child,

  /// What the hint says, and what screen readers read as the tooltip of
  /// [child]; null for a child that says itself what its parts are, whose hints
  /// come from [configurationAt] alone.
  final String? message,

  /// What follows the message in the hint, such as the keys of the command, or
  /// null for none. It follows the message of every region [configurationAt]
  /// gives without a shortcut of its own.
  final Widget? shortcut,

  /// Whether a resting mouse shows the hint; screen readers read [message]
  /// either way.
  final bool enabled = true,

  /// How long a mouse is over [child], moving or still, before the hint shows.
  final Duration waitDuration = tooltipWait,

  /// The space between [child], or the region of it, and the panel.
  final double gap = 0,

  /// The least space between the panel and the edges of the safe area.
  final double margin = 0,

  /// The widest the panel grows.
  final double maxWidth = double.infinity,

  /// The hint for the region of [child] at a mouse's position, in [child]'s
  /// own box, or null for no hint there; with no function the hint says
  /// [message] for the whole of [child].
  ///
  /// The position and the region's rect run left to right whatever the
  /// text direction. Moving into another region hides the hint and starts the
  /// wait again. A rebuild of the tooltip asks again where the mouse rests.
  final GlassTooltipConfiguration? Function(Offset position)? configurationAt,
  super.key,
}) extends StatefulWidget {
  /// Shows the panel of [builder] over [child].
  this
    : assert(
        message != null || configurationAt != null,
        'A RawGlassTooltip has something to say: give it a message, or a '
        'configurationAt that names the parts of its child.',
      );

  @override
  State<RawGlassTooltip> createState() => _RawGlassTooltipState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('message', message, defaultValue: null))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<Duration>(
          'waitDuration',
          waitDuration,
          defaultValue: tooltipWait,
        ),
      )
      ..add(DoubleProperty('gap', gap, defaultValue: 0))
      ..add(DoubleProperty('margin', margin, defaultValue: 0))
      ..add(
        DoubleProperty('maxWidth', maxWidth, defaultValue: double.infinity),
      )
      ..add(
        ObjectFlagProperty<
          GlassTooltipConfiguration? Function(Offset position)
        >.has('configurationAt', configurationAt),
      );
  }
}

class _RawGlassTooltipState() extends State<RawGlassTooltip> {
  final _portal = OverlayPortalController();
  final _claims = ValueNotifier(0);
  late final _follow = FollowInteraction(
    _HoverFollower(this),
    role: InteractionRole.observer,
  );
  late final _anchor = MotionSignal(
    Rect.zero,
    clock: MotionClockScope.of(context),
  );
  VoidCallback? _cancelWait;
  GlassTooltipConfiguration? _at;
  // Where the mouse last rested over the child, in its box.
  Offset _position = Offset.zero;
  bool _pressed = false;

  bool get _active => _portal.isShowing || _cancelWait != null;

  GlassTooltipConfiguration? _configurationAt(Offset position) =>
      switch (widget.configurationAt) {
        final configurationAt? => configurationAt(position),
        null => GlassTooltipConfiguration(widget.message!),
      };

  @override
  void didUpdateWidget(RawGlassTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _drop();
    } else if (_active) {
      // The region under the mouse may say something else now, or be gone.
      final at = _configurationAt(_position);
      if (at == null) {
        _drop();
      } else {
        _at = at;
      }
    }
  }

  @override
  void dispose() {
    _cancelWait?.call();
    if (_portal.isShowing) {
      FocusManager.instance.removeEarlyKeyEventHandler(_key);
    }
    _claims.dispose();
    super.dispose();
  }

  void _hover(PointerHoverInput input) {
    if (!input.inside) {
      _pressed = false;
      _hide();
      return;
    }
    if (!widget.enabled || _pressed) return;
    _position = input.position;
    final at = _configurationAt(_position);
    if (_active && at == _at) return;
    _hide();
    if (at == null) return;
    _at = at;
    final clock = MotionClockScope.of(context);
    final wait = widget.waitDuration.inClockSeconds;
    _cancelWait = clock.schedule(clock.now + wait, (_) {
      _cancelWait = null;
      if (mounted && widget.enabled) _show();
    });
  }

  void _show() {
    _portal.show();
    FocusManager.instance.addEarlyKeyEventHandler(_key);
  }

  // Escape takes the hint from what it covers, as a press does, and goes on to
  // what else it closes.
  KeyEventResult _key(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _down();
    }
    return KeyEventResult.ignored;
  }

  void _down() {
    _pressed = true;
    _hide();
  }

  void _hide() {
    _cancelWait?.call();
    _cancelWait = null;
    if (!_portal.isShowing) return;
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    _portal.hide();
  }

  // Takes the hint away in a rebuild: it draws nothing from this frame on.
  void _drop() {
    _cancelWait?.call();
    _cancelWait = null;
    _at = null;
    if (!_portal.isShowing) return;
    // The hint is gone from this frame; its portal cannot hide in the build.
    tellApp(() {
      if (mounted && _at == null) _hide();
    });
  }

  @override
  Widget build(BuildContext context) => KeptChild(
    around: (child) => switch (widget.message) {
      null => child,
      final message => _TooltipSemantics(
        message: message,
        claims: _claims,
        child: RawGlassTooltipScope(
          message: message,
          claims: _claims,
          child: child,
        ),
      ),
    },
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _tip,
      child: InputRegion(interactions: [_follow], child: widget.child),
    ),
  );

  // The box the hint stands by; null in a frame it is out of the tree in.
  RenderBox? _childBox() {
    if (!mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  Widget _tip(BuildContext context) {
    final at = _at;
    if (at == null) return const SizedBox.shrink();
    final details = RawGlassTooltipDetails(
      message: at.message,
      shortcut: at.shortcut ?? widget.shortcut,
      anchor: _anchor,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: _TipPlace(
            overlay: Overlay.of(context).context,
            childBox: _childBox,
            region: at.rect,
            gap: widget.gap,
            margin: widget.margin,
            maxWidth: widget.maxWidth,
            anchor: _anchor,
            child: Builder(
              builder: (context) => widget.builder(context, details),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hears the mouse come over a tooltip's child, move over it and leave it,
/// and the presses on it.
final class _HoverFollower(final _RawGlassTooltipState state)
    extends PointerFollower {
  @override
  void down(PointerDownInput input) => state._down();

  @override
  void move(PointerMoveInput input) {}

  @override
  void up(PointerUpInput input) {}

  @override
  void cancel(PointerCancelInput input) {}

  @override
  void hover(PointerHoverInput input) => state._hover(input);
}

/// Places a tooltip's hint under its anchor, the [region] of the box
/// [childBox] gives, or over it where the room under it runs out, inside
/// [overlay] less what a floating layer keeps clear there and the [margin], and
/// tells [anchor] where that lies in the hint's box.
class const _TipPlace({
  required final BuildContext overlay,
  required final RenderBox? Function() childBox,
  required final Rect? region,
  required final double gap,
  required final double margin,
  required final double maxWidth,
  required final MotionSignal<Rect> anchor,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderTipPlace createRenderObject(BuildContext context) =>
      _RenderTipPlace(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTipPlace renderObject) =>
      renderObject.update(this);
}

// It learns where the anchor stands in the resolve phase, once the view is laid
// out, and again where a later round moved the anchor: a layout builder of the
// portal takes one layout a frame.
class _RenderTipPlace(var _TipPlace _place)
    extends RenderShiftedBox
    with MotionResolveHost {
  this : super(null);

  void update(_TipPlace place) {
    if (place.gap != _place.gap ||
        place.margin != _place.margin ||
        place.maxWidth != _place.maxWidth) {
      markNeedsLayout();
    }
    _place = place;
  }

  // The anchor, and what is kept clear around it, as the hint was laid out.
  (Rect, EdgeInsets)? _placed;

  (Rect, EdgeInsets)? get _now {
    final box = _place.childBox();
    if (box == null || !hasSize || !_place.overlay.mounted) return _placed;
    final anchor = MatrixUtils.transformRect(
      transformBetween(box, this),
      _place.region ?? Offset.zero & box.size,
    );
    return (
      anchor,
      GlassInsets.overlayPaddingOf(_place.overlay, anchorPoint: anchor.center),
    );
  }

  @override
  bool get resolvesEveryFrame => _now != _placed;

  @override
  void resolve() {
    _placed = _now;
    markNeedsLayout();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    final (anchor, padding) = _placed ?? (Rect.zero, EdgeInsets.zero);
    final _TipPlace(:gap, :margin, :maxWidth) = _place;
    final room = AnchoredPlacement.safeArea(
      size,
      padding,
      horizontalMargin: margin,
      verticalMargin: margin,
    );
    final child = this.child!
      ..layout(
        BoxConstraints.loose(
          Size(math.max(0, math.min(room.width, maxWidth)), room.height),
        ),
        parentUsesSize: true,
      );
    final Size(:width, :height) = child.size;
    final aboveBottom = anchor.top - gap;
    final placed = AnchoredPlacement.placeVertically(
      belowTop: anchor.bottom + gap,
      aboveBottom: aboveBottom,
      height: height,
      safe: room,
      forceBelow: aboveBottom - height < room.top,
    );
    final offset = Offset(
      AnchoredPlacement.clampHorizontal(
        idealLeft: anchor.center.dx - width / 2,
        width: width,
        safe: room,
      ),
      math.max(room.top, math.min(placed.top, room.bottom - height)),
    );
    (child.parentData! as BoxParentData).offset = offset;
    if (_placed == null) return;
    final pointsAt = anchor.shift(-offset);
    final told = _place.anchor;
    if (pointsAt != told.value) told.write(told.clock.now, pointsAt);
  }
}

// Names the node [child] stands in with [message] while no control under
// it has taken the message as its own.
class const _TooltipSemantics({
  required final String message,
  required final ValueNotifier<int> claims,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderTooltipSemantics createRenderObject(BuildContext context) =>
      _RenderTooltipSemantics(message, claims, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTooltipSemantics renderObject,
  ) {
    renderObject
      ..message = message
      ..claims = claims
      ..direction = Directionality.of(context);
  }
}

class _RenderTooltipSemantics(
  var String _message,
  var ValueNotifier<int> _claims,
  var TextDirection _direction,
) extends RenderProxyBox {
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsSemanticsUpdate();
  }

  String get message => _message;
  set message(String value) {
    if (value == _message) return;
    _message = value;
    markNeedsSemanticsUpdate();
  }

  ValueNotifier<int> get claims => _claims;
  set claims(ValueNotifier<int> value) {
    if (identical(value, _claims)) return;
    if (attached) {
      _claims.removeListener(markNeedsSemanticsUpdate);
      value.addListener(markNeedsSemanticsUpdate);
    }
    _claims = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _claims.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    _claims.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_claims.value > 0) return;
    config
      ..tooltip = _message
      ..textDirection = _direction;
  }
}
