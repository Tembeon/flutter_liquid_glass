import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/anchored_placement.dart'
    show AnchoredPlacement;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/tooltip.style.g.dart';

/// Builds the panel of a [GlassTooltip] from [GlassTooltipDetails].
typedef GlassTooltipBuilder = Widget Function(
  BuildContext context,
  GlassTooltipDetails details,
);

/// What a [GlassTooltip] gives the builder of its panel.
///
/// See also:
///
///  * [GlassTooltipStyle.builder], which takes them.
@immutable
final class const GlassTooltipDetails({
  /// What the hint says: the message of the region the mouse rests on
  /// ([GlassTooltipConfiguration.message]), or the tooltip's own.
  required final String message,

  /// The tooltip's geometry: the tooltip places the panel by its
  /// [GlassTooltipMetrics.gap], [GlassTooltipMetrics.margin] and
  /// [GlassTooltipMetrics.maxWidth], and the panel draws by the rest.
  required final GlassTooltipMetrics metrics,

  /// What follows [message], such as the keys of the command, or null for
  /// none ([GlassTooltip.shortcut]).
  final Widget? shortcut,
}) {
  /// Details of a panel that says [message].
  this;
}

/// What a [GlassTooltip] shows over one region of its child: a message and
/// the rect the hint stands by.
///
/// UIKit: `UIToolTipConfiguration`, which a tool tip interaction's delegate
/// gives for a point (`configurationAtPoint:`).
///
/// See also:
///
///  * [GlassTooltip.configurationAt], which gives one for a point.
@immutable
final class const GlassTooltipConfiguration(
  /// What the hint says over the region.
  final String message, {

  /// The region in the child's own box, which the hint stands under, or
  /// over where the room under it runs out; null for the whole box. UIKit:
  /// the configuration's `sourceRect`.
  final Rect? rect,

  /// What follows the message for this region in place of the tooltip's own
  /// [GlassTooltip.shortcut]; null for that. Two answers that differ in it
  /// alone are the same region.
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

/// The geometry of a [GlassTooltip]: its panel and where the panel stands.
///
/// The tooltip places the panel by [gap], [margin] and [maxWidth]; the
/// default panel draws with [cornerRadius], [padding] and [shortcutGap], and a
/// panel of the app's own ([GlassTooltipStyle.builder]) reads them from its
/// [GlassTooltipDetails].
///
/// Fidelity. Not measured on iOS: the defaults are stand-ins.
///
/// See also:
///
///  * [GlassTooltipStyle.metrics], which holds them.
@immutable
final class const GlassTooltipMetrics({
  /// The radius of the panel's corners, 10 by default.
  final double cornerRadius = 10,

  /// The space around the panel's text, 10 across and 6 down by default.
  final EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  ),

  /// The space between the message and the shortcut, 12 by default.
  final double shortcutGap = 12,

  /// The widest the panel grows, 320 by default.
  final double maxWidth = 320,

  /// The space between the child and the panel, 6 by default.
  final double gap = 6,

  /// The least space between the panel and the edges of the safe area, 8
  /// by default.
  final double margin = 8,
}) with Diagnosticable {
  /// Describes a tooltip's geometry; a field left out takes its default.
  this;

  /// These metrics with the given fields replaced.
  GlassTooltipMetrics copyWith({
    double? cornerRadius,
    EdgeInsetsGeometry? padding,
    double? shortcutGap,
    double? maxWidth,
    double? gap,
    double? margin,
  }) => GlassTooltipMetrics(
    cornerRadius: cornerRadius ?? this.cornerRadius,
    padding: padding ?? this.padding,
    shortcutGap: shortcutGap ?? this.shortcutGap,
    maxWidth: maxWidth ?? this.maxWidth,
    gap: gap ?? this.gap,
    margin: margin ?? this.margin,
  );

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassTooltipMetrics? lerp(
    GlassTooltipMetrics? a,
    GlassTooltipMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassTooltipMetrics(
      cornerRadius: lerpDouble(a.cornerRadius, b.cornerRadius, t)!,
      padding: EdgeInsetsGeometry.lerp(a.padding, b.padding, t)!,
      shortcutGap: lerpDouble(a.shortcutGap, b.shortcutGap, t)!,
      maxWidth: lerpDouble(a.maxWidth, b.maxWidth, t)!,
      gap: lerpDouble(a.gap, b.gap, t)!,
      margin: lerpDouble(a.margin, b.margin, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassTooltipMetrics &&
      other.cornerRadius == cornerRadius &&
      other.padding == padding &&
      other.shortcutGap == shortcutGap &&
      other.maxWidth == maxWidth &&
      other.gap == gap &&
      other.margin == margin;

  @override
  int get hashCode =>
      Object.hash(cornerRadius, padding, shortcutGap, maxWidth, gap, margin);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('cornerRadius', cornerRadius))
      ..add(DiagnosticsProperty<EdgeInsetsGeometry>('padding', padding))
      ..add(DoubleProperty('shortcutGap', shortcutGap))
      ..add(DoubleProperty('maxWidth', maxWidth))
      ..add(DoubleProperty('gap', gap))
      ..add(DoubleProperty('margin', margin));
  }
}

/// The look of a [GlassTooltip]; a null field leaves it to the theme's
/// style, then the default.
///
/// Flutter: `TooltipThemeData`.
///
/// See also:
///
///  * [GlassTooltip], the tooltip it styles.
///  * [GlassTooltipMetrics], its geometry.
@immutable
final class const GlassTooltipStyle({
  /// The tint of the panel's glass, or null for untinted glass, the
  /// default.
  final Color? backgroundColor,

  /// The panel's text, the message and the shortcut, over the theme's
  /// footnote style, 13 points regular; its color is the message's.
  ///
  /// It merges before the text size setting resolves the role, so a weight
  /// given here draws on the system font's weight axis.
  final TextStyle? textStyle,

  /// The shortcut; the secondary label of [GlassTheme.colorsOf] by default.
  final Color? shortcutColor,

  /// How long a mouse is over the child, moving or still, before the hint
  /// shows, half a second by default.
  final Duration? waitDuration,

  /// The geometry of the panel and of its place; null leaves it to the
  /// theme, then the defaults of [GlassTooltipMetrics].
  final GlassTooltipMetrics? metrics,

  /// Builds the panel in place of the default glass panel, or null for the
  /// default.
  ///
  /// The tooltip calls it inside its `GlassPresentationBoundary`, so the
  /// panel starts afresh as the default panel does, and places what it
  /// gives as it places its own: by [metrics], taking no pointer and no
  /// focus, and not read by screen readers. [backgroundColor], [textStyle]
  /// and [shortcutColor] are the default panel's.
  final GlassTooltipBuilder? builder,
}) extends GlassStyle<GlassTooltipStyle> with _$GlassTooltipStyle {
  /// Creates a style.
  this;
}

/// A hint that names [child] while a mouse is over it.
///
/// UIKit: `UIToolTipInteraction`. SwiftUI: `help(_:)`. Flutter: `Tooltip`.
///
/// ```dart
/// GlassTooltip(
///   message: 'New letter',
///   child: GlassButton(
///     onPressed: compose,
///     child: const Icon(CupertinoIcons.square_pencil),
///   ),
/// )
/// ```
///
/// Once a mouse has been over [child], moving or still, for the style's
/// [GlassTooltipStyle.waitDuration], half a second by default, the hint
/// shows [message] in footnote text, and [shortcut] after it, on a small
/// glass panel below [child] and centered on it, or above it where the room
/// below runs out, inside the screen's safe area (a window's buttons are
/// not in it, `GlassWindowControls`); the style's
/// [GlassTooltipStyle.metrics] give the gap, 6 points by default, the
/// margin, 8, and the widest the panel grows, 320. It follows
/// [child] while it shows and leaves at once when the mouse leaves [child]
/// or presses a button, a scroll that carries [child] away from the mouse
/// included, and on Escape; after a press or Escape it waits for the mouse to
/// come back. It is not
/// modal: it dims nothing, takes no focus and no pointer, so every click
/// reaches what lies under it, and it hears the mouse over [child] without
/// joining the gesture arena, so [child] gets every touch it would get
/// without it. A touch shows nothing.
///
/// A child that draws several things in one box, such as a chart or a
/// keyboard, names each of them through [configurationAt]: the hint says
/// the message of the region the mouse is over and stands by its rect,
/// and moving into another region hides it and starts the wait again.
///
/// [style] changes the panel's colors, its text, its geometry and the wait,
/// and its [GlassTooltipStyle.builder] draws a panel of the app's own in
/// place of the glass one.
///
/// Screen readers read [message] as the tooltip of [child], which names a
/// glyph button that has no label of its own: a glass button under it takes
/// the message into its own node, any other child has it on the node it
/// stands in; the hint itself is not read, nor are the regions'
/// messages.
///
/// The hint is laid out in the nearest `Overlay` from where [child] stands,
/// with no layer around [child] while it is closed or open, so glass beside
/// [child] keeps reading what lies under it the way it would without the
/// tooltip.
///
/// Fidelity. Not measured on iOS: the wait, the place, the type and the
/// panel are stand-ins, and so is a new wait between two regions; the hint
/// shows and leaves without a fade. A rebuild of the tooltip asks
/// [configurationAt] again where the mouse rests, and the hint shown or
/// waiting takes the region's new message and rect, or leaves; a region
/// that comes under a resting mouse as [child] moves without a rebuild
/// shows nothing until the mouse moves.
///
/// See also:
///
///  * `GlassButton`, whose glyph it can name.
///  * [GlassTooltipStyle], its look.
///  * `Tooltip`, Flutter's hint.
class const GlassTooltip({
  /// What the hint says, and what screen readers read as the tooltip of
  /// [child].
  required final String message,

  /// What the hint names.
  required final Widget child,

  /// What follows the message in the hint, such as the keys of the command,
  /// in the style's [GlassTooltipStyle.shortcutColor], the secondary label
  /// by default; null for none. It follows the message of every region
  /// [configurationAt] gives without a shortcut of its own.
  final Widget? shortcut,

  /// Whether a resting mouse shows the hint; screen readers read [message]
  /// either way.
  final bool enabled = true,

  /// The look, over the theme's and the tooltip's defaults.
  final GlassTooltipStyle? style,

  /// The hint for the region of [child] at a mouse's position, in [child]'s
  /// own box, or null for no hint there; with no function the hint says
  /// [message] for the whole of [child].
  ///
  /// The position and the region's rect run left to right whatever the
  /// text direction: a [child] laid out right to left finds its first
  /// region at the right end.
  ///
  /// UIKit: `UIToolTipInteractionDelegate`'s `configurationAtPoint:`.
  final GlassTooltipConfiguration? Function(Offset position)? configurationAt,
  super.key,
}) extends StatefulWidget {
  /// Names [child] with [message].
  this;

  /// How long a mouse is over the child by default before the hint shows
  /// ([GlassTooltipStyle.waitDuration]).
  static const Duration waitDuration = Duration(milliseconds: 500);

  static GlassTooltipStyle _defaults(BuildContext context) => GlassTooltipStyle(
    shortcutColor: GlassTheme.colorsOf(context).secondaryLabel,
    waitDuration: waitDuration,
    metrics: const GlassTooltipMetrics(),
  );

  @override
  State<GlassTooltip> createState() => _GlassTooltipState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('message', message))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<GlassTooltipStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<
          GlassTooltipConfiguration? Function(Offset position)
        >.has('configurationAt', configurationAt),
      );
  }
}

class _GlassTooltipState() extends State<GlassTooltip> {
  final _claims = ValueNotifier(0);

  @override
  void dispose() {
    _claims.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _TooltipSemantics(
    message: widget.message,
    claims: _claims,
    child: RawGlassTooltipScope(
      message: widget.message,
      claims: _claims,
      child: GlassTooltipArea(
        enabled: widget.enabled,
        shortcut: widget.shortcut,
        style: widget.style,
        configurationAt:
            widget.configurationAt ??
            (_) => GlassTooltipConfiguration(widget.message),
        child: widget.child,
      ),
    ),
  );
}

/// The hints of a [GlassTooltip] over the regions of [child], which name
/// nothing for a screen reader: a control that shows them for parts of its own
/// says there what they are.
@internal
class const GlassTooltipArea({
  /// The hint at a position in [child]'s box, or null for none.
  required final GlassTooltipConfiguration? Function(Offset position)
  configurationAt,

  /// What the hints are over.
  required final Widget child,

  /// What follows the message of a region without a shortcut of its own.
  final Widget? shortcut,

  /// Whether a resting mouse shows a hint.
  final bool enabled = true,

  /// The look, over the theme's and the tooltip's defaults.
  final GlassTooltipStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Shows hints over [child].
  this;

  @override
  State<GlassTooltipArea> createState() => _GlassTooltipAreaState();
}

class _GlassTooltipAreaState() extends State<GlassTooltipArea> {
  final _portal = OverlayPortalController();
  late final _follow = FollowInteraction(
    _HoverFollower(this),
    role: InteractionRole.observer,
  );
  late GlassTooltipStyle _look;
  VoidCallback? _cancelWait;
  GlassTooltipConfiguration? _at;
  // Where the mouse last rested over the child, in its box.
  Offset _position = Offset.zero;
  bool _pressed = false;

  bool get _active => _portal.isShowing || _cancelWait != null;

  @override
  void didUpdateWidget(GlassTooltipArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _drop();
    } else if (_active) {
      // The region under the mouse may say something else now, or be gone.
      final at = widget.configurationAt(_position);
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
    final at = widget.configurationAt(_position);
    if (_active && at == _at) return;
    _hide();
    if (at == null) return;
    _at = at;
    final clock = MotionClockScope.of(context);
    final wait = _look.waitDuration!.inClockSeconds;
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
  Widget build(BuildContext context) {
    _look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassTooltip._defaults(context),
    );
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _tip,
      child: InputRegion(interactions: [_follow], child: widget.child),
    );
  }

  // The box the hint stands by; null in a frame it is out of the tree in.
  RenderBox? _childBox() {
    if (!mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  Widget _tip(BuildContext context) {
    final look = _look;
    final at = _at;
    if (at == null) return const SizedBox.shrink();
    final GlassTooltipConfiguration(:message, :rect, :shortcut) = at;
    final details = GlassTooltipDetails(
      message: message,
      shortcut: shortcut ?? widget.shortcut,
      metrics: look.metrics!,
    );
    final builder =
        look.builder ??
        (context, details) => _TooltipPanel(look: look, details: details);
    return GlassPresentationBoundary(
      level: null,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: ExcludeFocus(
            child: _TipPlace(
              overlay: Overlay.of(context).context,
              childBox: _childBox,
              region: rect,
              metrics: details.metrics,
              child: Builder(builder: (context) => builder(context, details)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The default panel of a tooltip: [details]' message and shortcut in a
/// row on a small glass panel, in [look]'s colors and text.
class const _TooltipPanel({
  required final GlassTooltipStyle look,
  required final GlassTooltipDetails details,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final GlassTooltipDetails(:message, :shortcut, :metrics) = details;
    return GlassSurface(
      shape: LiquidRoundedSuperellipse(radius: metrics.cornerRadius),
      glass: Glass.regular(tint: look.backgroundColor),
      child: Padding(
        padding: metrics.padding,
        child: GlassDefaultTextStyle(
          role: GlassTextRole.footnote,
          style: look.textStyle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(message)),
              if (shortcut != null) ...[
                SizedBox(width: metrics.shortcutGap),
                DefaultTextStyle.merge(
                  style: TextStyle(
                    color: GlassDynamicColor.maybeResolve(
                      look.shortcutColor,
                      context,
                    ),
                  ),
                  child: shortcut,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Hears the mouse come over a tooltip's child, move over it and leave it,
/// and the presses on it.
final class _HoverFollower(final _GlassTooltipAreaState state)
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
/// [overlay] less what a floating layer keeps clear there and the [metrics]'
/// margin.
class const _TipPlace({
  required final BuildContext overlay,
  required final RenderBox? Function() childBox,
  required final Rect? region,
  required final GlassTooltipMetrics metrics,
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
    if (place.metrics != _place.metrics) markNeedsLayout();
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
    final metrics = _place.metrics;
    final room = AnchoredPlacement.safeArea(
      size,
      padding,
      horizontalMargin: metrics.margin,
      verticalMargin: metrics.margin,
    );
    final child = this.child!
      ..layout(
        BoxConstraints.loose(
          Size(
            math.max(0, math.min(room.width, metrics.maxWidth)),
            room.height,
          ),
        ),
        parentUsesSize: true,
      );
    final Size(:width, :height) = child.size;
    final aboveBottom = anchor.top - metrics.gap;
    final placed = AnchoredPlacement.placeVertically(
      belowTop: anchor.bottom + metrics.gap,
      aboveBottom: aboveBottom,
      height: height,
      safe: room,
      forceBelow: aboveBottom - height < room.top,
    );
    (child.parentData! as BoxParentData).offset = Offset(
      AnchoredPlacement.clampHorizontal(
        idealLeft: anchor.center.dx - width / 2,
        width: width,
        safe: room,
      ),
      math.max(room.top, math.min(placed.top, room.bottom - height)),
    );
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
