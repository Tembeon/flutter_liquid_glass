import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/alert_action.dart';
import 'package:apple_liquid_glass/src/raw/zone_slots.dart';
import 'package:apple_liquid_glass/src/raw/zone_states_mirror.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show InputZoneArrows;
export 'package:apple_liquid_glass/motion_laws.dart' show AlertMotion;
export 'package:apple_liquid_glass/src/raw/alert_action.dart'
    show GlassAlertAction, GlassAlertCancel, GlassAlertCommand;

/// The place and the motion of an iOS 27 alert around [child], a body of the
/// app's own: in the middle of the screen above the keyboard, coming in and
/// leaving as [motion] runs.
///
/// UIKit: `UIAlertController`'s presentation. Flutter: none.
///
/// It stands in what shows it, a route of a `Presentation` or an overlay, which
/// dims the page, keeps its touches and ends with the answer. [child] takes its
/// own size in the room there is, [margin] in from the safe area and the
/// keyboard. On a view that a hinge or a fold splits it stands on the part
/// closest to [anchorPoint], in global coordinates, or without it on the left
/// part, in either reading direction, or on the lower one.
///
/// [child] shrinks to its size as it comes in, and under Reduce Motion stands
/// at it. It fades by the opacity of [AlertMotion.pose] itself, as glass fades
/// otherwise than what stands on it:
///
/// ```dart
/// PresentationRoute<bool>(
///   presentation: Presentation<bool, AlertMotion>(
///     motion: (environment) => AlertMotion(clock: environment.clock),
///     dim: (motion) => 0.3 * motion.dimming,
///     dismiss: DismissPolicy.allButOutside,
///     builder: (context, motion) => RawGlassAlert(
///       motion: motion,
///       margin: const EdgeInsets.all(24),
///       child: MotionTransition(
///         opacity: motion.select((motion) => motion.pose.opacity),
///         child: const LeaveCard(),
///       ),
///     ),
///   ),
/// )
/// ```
///
/// Fidelity. Measured on an iPhone 16 Pro: the spring and the scale it comes
/// in from (alerts passport, "Alert").
///
/// See also:
///
///  * `showGlassAlert`, the alert built on it, whose
///    `GlassAlertStyle.builder` is the shorter way to a body of your own.
///  * [RawGlassAlertActions], the input of its buttons.
class const RawGlassAlert({
  /// What moves the alert, which the presentation around it drives.
  required final AlertMotion motion,

  /// The body, as large as it likes in the room it is given.
  required final Widget child,

  /// The point, in global coordinates, whose part of a split view the alert
  /// stands on, or null for the left part or the lower one.
  final Offset? anchorPoint,

  /// The space between the alert and the edges of the safe area, or the
  /// keyboard.
  final EdgeInsets margin = EdgeInsets.zero,

  /// Where the alert stands in the room it is given.
  final AlignmentGeometry alignment = Alignment.center,

  /// The point of the body its motion scales and turns it about.
  final AlignmentGeometry pivot = Alignment.center,
  super.key,
}) extends StatefulWidget {
  /// Places [child] as an alert.
  this;

  @override
  State<RawGlassAlert> createState() => _RawGlassAlertState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<AlertMotion>('motion', motion))
      ..add(
        DiagnosticsProperty<Offset>(
          'anchorPoint',
          anchorPoint,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'margin',
          margin,
          defaultValue: EdgeInsets.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.center,
        ),
      )
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'pivot',
          pivot,
          defaultValue: Alignment.center,
        ),
      );
  }
}

class _RawGlassAlertState() extends State<RawGlassAlert> {
  late MotionSelection<MotionPose> _pose = _poseOf(widget.motion);

  static MotionSelection<MotionPose> _poseOf(AlertMotion motion) =>
      motion.select((motion) => motion.pose.copyWith(opacity: 1));

  @override
  void didUpdateWidget(RawGlassAlert oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.motion, oldWidget.motion)) {
      _pose = _poseOf(widget.motion);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets(:left, :top, :right, :bottom) = widget.margin;
    final onPart = GlassMediaQueryDataInternal.onSubScreenOf(
      context,
      GlassInsets.paddingAboveKeyboardOf(context) +
          EdgeInsets.only(top: top, bottom: bottom),
      anchorPoint: widget.anchorPoint,
    );
    return Padding(
      padding: onPart + EdgeInsets.only(left: left, right: right),
      child: Align(
        alignment: widget.alignment,
        child: MotionTransition(
          pose: _pose,
          alignment: widget.pivot,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Builds what the buttons of a [RawGlassAlertActions] stand in.
typedef RawGlassAlertActionsBuilder = Widget Function(
  BuildContext context,
  RawGlassAlertActionsDetails details,
);

/// What a [RawGlassAlertActions] gives its builder: what makes the buttons of
/// an app's widgets.
final class const RawGlassAlertActionsDetails._(
  final _RawGlassAlertActionsState<Object> _host,
) {
  /// Makes [child] the button of the action at [index] of
  /// [RawGlassAlertActions.actions], anywhere in what the builder gives.
  ///
  /// The button is as large as [child], and its input goes with it where it
  /// scrolls. A screen reader reads the action's [GlassAlertAction.child] where
  /// that is a [Text], and nothing of [child] then.
  Widget button(int index, {required Widget child}) => _host._slots.slot(
    index,
    child: ExcludeSemantics(
      excluding: _host._nameOf(index) != null,
      child: child,
    ),
  );

  /// What input does to the button of the action at [index], as it changes:
  /// pressed, hovered and focused, and disabled while the action is not enabled
  /// ([GlassAlertAction.isEnabled]).
  ///
  /// The builder does not run again as they change, but for disabled, so what
  /// follows them listens to them, as `GlassHighlightPaint` and a
  /// [ValueListenableBuilder] do.
  ValueListenable<Set<WidgetState>> states(int index) =>
      _host._zones.states(index);
}

/// The buttons of an alert or an action sheet with the behavior of iOS's and no
/// look of its own: one touch that slides from a button to another, the keys
/// and a screen reader.
///
/// UIKit: the actions of a `UIAlertController`. Flutter: none.
///
/// The [builder] draws the body, as much of it as a finger slides over, and
/// puts a widget in the place of each of the [actions]
/// ([RawGlassAlertActionsDetails.button]):
///
///  * a finger slides between the buttons, over what stands between them too,
///    and chooses the one it lifts from, with a selection click as it reaches
///    another;
///  * each button is a Tab stop, the arrows go between them as [arrows] says,
///    and Return and Space choose the focused one. The enabled default action
///    ([GlassAlertAction.isDefaultAction]) has the focus from the start, so
///    Return chooses it, unless [autofocus] is off. A button that comes to the
///    focus past the edge of a scroll view in the body scrolls into view;
///  * a screen reader reads each as a button by its [GlassAlertAction.child]
///    where that is a [Text], and else what the builder drew;
///  * an action that is not enabled takes nothing, and one that turns so while
///    it shows ([GlassAlertAction.enabledListenable]) builds the body again.
///
/// Nothing closes by itself: [onChosen] hears the action, and in a presentation
/// the app dismisses it with the action's value and calls its
/// [GlassAlertAction.onPressed].
///
/// A screen reader finds a button past the edge of a scroll view in the body as
/// far as that view keeps its content ready (`scrollCacheExtent`).
///
/// ```dart
/// RawGlassAlertActions<bool>(
///   actions: const [
///     GlassAlertAction(value: true, child: Text('Leave')),
///     GlassAlertCancel(child: Text('Stay')),
///   ],
///   onChosen: (action) => Navigator.pop(context, action.value),
///   builder: (context, details) => Column(
///     children: [
///       const Text('Leave the game?'),
///       details.button(0, child: const WoodenButton('Leave')),
///       details.button(1, child: const WoodenButton('Stay')),
///     ],
///   ),
/// )
/// ```
///
/// See also:
///
///  * `GlassAlertActions`, the stock buttons built on it, which order the
///    actions as iOS does too.
///  * [RawGlassAlert], the place and the motion of an alert.
class const RawGlassAlertActions<T extends Object>({
  /// The actions in the order Tab and the arrows go through their buttons.
  required final List<GlassAlertAction<T>> actions,

  /// Called with the action the user chooses; never with one that is not
  /// enabled.
  required final ValueChanged<GlassAlertAction<T>> onChosen,

  /// Draws the body and the buttons in it.
  required final RawGlassAlertActionsBuilder builder,

  /// Which arrow keys go from a button to the next: up and down by default,
  /// for buttons in a column.
  final InputZoneArrows arrows = InputZoneArrows.vertical,

  /// Whether the enabled default action takes the focus when it is first built;
  /// off for a body with text fields, whose first takes it.
  final bool autofocus = true,

  /// The space kept around a button that scrolls into view.
  final EdgeInsets scrollPadding = EdgeInsets.zero,
  super.key,
}) extends StatefulWidget {
  /// Gives the buttons of [actions] their input.
  this;

  @override
  State<RawGlassAlertActions<T>> createState() =>
      _RawGlassAlertActionsState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassAlertAction<T>>('actions', actions))
      ..add(
        ObjectFlagProperty<ValueChanged<GlassAlertAction<T>>>.has(
          'onChosen',
          onChosen,
        ),
      )
      ..add(
        EnumProperty<InputZoneArrows>(
          'arrows',
          arrows,
          defaultValue: InputZoneArrows.vertical,
        ),
      )
      ..add(
        FlagProperty(
          'autofocus',
          value: autofocus,
          ifFalse: 'leaves the focus alone',
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'scrollPadding',
          scrollPadding,
          defaultValue: EdgeInsets.zero,
        ),
      );
  }
}

class _RawGlassAlertActionsState<T extends Object>()
    extends State<RawGlassAlertActions<T>> {
  final _zones = InputZonesController<int>();
  late final _mirror = ZoneStatesMirror<int>(_zones);
  final _slots = ZoneSlots<int>();
  final List<List<Interaction>> _presses = [];
  Listenable? _enablings;

  @override
  void initState() {
    super.initState();
    _hearEnablings();
  }

  @override
  void didUpdateWidget(RawGlassAlertActions<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _slots.keep({for (var i = 0; i < widget.actions.length; i++) i});
    _hearEnablings();
  }

  @override
  void dispose() {
    _enablings?.removeListener(_enablingChanged);
    _mirror.dispose();
    _zones.dispose();
    _slots.dispose();
    super.dispose();
  }

  // An action whose enabled state changes while it shows draws and takes
  // taps as it now stands.
  void _hearEnablings() {
    _enablings?.removeListener(_enablingChanged);
    _enablings = Listenable.merge([
      for (final action in widget.actions) ?action.enabledListenable,
    ])..addListener(_enablingChanged);
  }

  void _enablingChanged() => setState(() {});

  String? _nameOf(int index) => index < widget.actions.length
      ? glassLabelTextOf(widget.actions[index].child)
      : null;

  void _choose(int index) {
    if (index >= widget.actions.length) return;
    final action = widget.actions[index];
    if (action.isEnabled) tellApp(() => widget.onChosen(action));
  }

  List<Interaction> _pressOf(int index) {
    while (_presses.length <= index) {
      final i = _presses.length;
      _presses.add([
        PressInteraction(
          role: InteractionRole.content,
          onTap: (_) => _choose(i),
        ),
      ]);
    }
    return _presses[index];
  }

  static MotionHaptic? _feedback(int action, InteractionEvent event) =>
      switch (event) {
        ScrubChangeEvent() => MotionHaptic.selection,
        _ => null,
      };

  void _reveal(int index) =>
      _slots.reveal(index, padding: widget.scrollPadding);

  @override
  Widget build(BuildContext context) {
    final actions = widget.actions;
    _mirror.update([
      for (final (i, action) in actions.indexed)
        if (action.statesController case final controller?)
          (controller: controller, zone: i, enabled: action.isEnabled),
    ]);
    return InputZones<int>(
      zones: [
        for (final (i, action) in actions.indexed)
          InputZone<int>(
            id: i,
            interactions: _pressOf(i),
            enabled: action.isEnabled,
            reach: glassTargetReach,
            autofocus:
                widget.autofocus && action.isDefaultAction && action.isEnabled,
            focusNode: action.focusNode,
            semantics: SemanticsProperties(
              label: _nameOf(i),
              button: true,
              // Read where its button stands, among the rest of the body.
              traversalChildIdentifier: _slots.identifierOf(i),
            ),
          ),
      ],
      frameOf: _slots.frameOf,
      frames: _slots.moves,
      onReveal: _reveal,
      controller: _zones,
      arrows: widget.arrows,
      slides: true,
      feedback: _feedback,
      excludeChildSemantics: false,
      child: _slots.host(
        child: widget.builder(context, RawGlassAlertActionsDetails._(this)),
      ),
    );
  }
}
