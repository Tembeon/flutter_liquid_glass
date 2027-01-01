import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/held_stop.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/raw/tooltip_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Builds a part of a glass list row from [details]; it runs when the part
/// builds, such as when its states change, never on a frame of the
/// highlight.
typedef GlassListRowBuilder = Widget Function(
  BuildContext context,
  GlassListRowDetails details,
);

/// What a [GlassListRowBuilder] builds a part of a list row from.
///
/// See also:
///
///  * [RawGlassListRow], which describes its parts with these.
///  * `GlassListRowMark`, the marks a builder may keep.
@immutable
final class const GlassListRowDetails({
  /// The states the part is in.
  required final Set<WidgetState> states,

  /// How strongly the row shows highlighted, 0 to 1, with the measured
  /// timing of `ListRowHighlightMotion`: a builder hands it to what paints the
  /// row's fill (`GlassHighlightPaint.pressed`), which follows it without a
  /// build.
  required final ValueListenable<double> highlight,

  /// How strongly the row shows a touch, 0 to 1: [highlight] without what the
  /// row shows as a highlighted one ([RawGlassListRow.isHighlighted]), for a
  /// look that answers a finger in another way than it marks a selection, as
  /// the rows of a sidebar do.
  required final ValueListenable<double> pressed,

  /// The part's states as they change: a builder hands it to the highlight
  /// of the part, which then draws the focus ring and the hover response.
  required final ValueListenable<Set<WidgetState>> statesListenable,
}) {
  /// Describes a part of a list row.
  this;
}

/// A row of a list with the behavior of an iOS 27 table cell and no look of
/// its own: [builder] decides how the row looks and [infoBuilder] how its
/// info button looks.
///
/// UIKit: `UITableViewCell` with its accessory button. SwiftUI: a row of a
/// `List`. Flutter: `CupertinoListTile`.
///
/// With [onPressed] the row is a button: its highlight shows while a finger
/// is down on it, with UIKit's timing (`ListRowHighlightMotion`: inside a
/// scroll view after its 0.15 s touch delay, gone at once when a scroll takes
/// the touch, faded out over 0.5 s after a tap), and Space and Enter press it.
/// With [onLongPress], a finger held still on the row for 0.5 s calls it,
/// as a `UILongPressGestureRecognizer` on a cell does: the highlight goes at
/// once and the release presses nothing; a screen reader offers it as its
/// long press action. Without [onPressed] and [onLongPress] the row takes no
/// input, and a screen reader reads it as text; it takes the focus only where
/// the keyboard opens something of it, its swipe actions or its context menu,
/// and it holds no control to open them from. A row that is
/// not [enabled] ignores presses; either way its highlight clears and
/// [builder] sees [WidgetState.disabled]. A [isHighlighted] row keeps its
/// highlight at full strength whatever touches do, with or without
/// [onPressed].
///
/// With [infoBuilder] the row has an info button (UIKit's detail button),
/// centered [infoCenterInset] from the row's end edge and as tall as the
/// row. It is a target of its own beside the row, not inside it: a touch on
/// it does not press the row, it is a Tab stop of its own, takes a finger
/// in at least 44 by 44 points, and a screen reader reads it as a button
/// labeled [infoSemanticLabel]. It takes presses while the row is
/// [enabled] and [onInfoPressed] is set.
///
/// A look of its own: a row that grays as the measured highlight comes and
/// goes.
///
/// ```dart
/// RawGlassListRow(
///   onPressed: open,
///   builder: (context, details) => ValueListenableBuilder(
///     valueListenable: details.highlight,
///     builder: (context, highlight, child) => ColoredBox(
///       color: Color.lerp(white, gray, highlight)!,
///       child: child,
///     ),
///     child: const Padding(padding: EdgeInsets.all(12), child: Text('Wi-Fi')),
///   ),
/// )
/// ```
///
/// Fidelity. Measured: the highlight's touch delay of 0.15 s and its fade of
/// 0.5 s after a tap (lists passport, "Not reproduced / open").
///
/// See also:
///
///  * `GlassListRow`, the iOS row built on it.
///  * `GlassListStyle`, the look of that row.
///  * [ListRowHighlightMotion], the timing of its highlight.
///  * `RawGlassList`, whose rows it can be.
class const RawGlassListRow({
  /// Builds the row's look.
  required final GlassListRowBuilder builder,

  /// Called when the row is pressed; null, with [onLongPress] null too,
  /// makes the row inert.
  final VoidCallback? onPressed,

  /// Called when a finger holds the row for 0.5 s without moving more than 10
  /// points.
  ///
  /// Measured: the defaults of `UILongPressGestureRecognizer`.
  final VoidCallback? onLongPress,

  /// Whether the row and its info button take presses.
  final bool enabled = true,

  /// Whether a screen reader reads the row as selected, as a row with a
  /// checkmark is.
  final bool isSelected = false,

  /// Whether the row stays highlighted, as UIKit draws the selected row of a
  /// table that keeps its selection (`isSelected`, a sidebar's current row):
  /// the highlight shows at once and stays, and fades out over 0.5 s when
  /// this turns false, as after a tap, or goes at once while the keyboard is in
  /// use.
  final bool isHighlighted = false,

  /// Whether the row reads as focused ([WidgetState.focused]), for a row whose
  /// keys are its list's, as those below a `GlassListSelection` are: a screen
  /// reader reads the row as this turns true. Null for the row's own focus
  /// while the keyboard is in use.
  final bool? isFocused,

  /// Builds the info button's look inside its target, or null for a row
  /// without one.
  final GlassListRowBuilder? infoBuilder,

  /// Called when the info button is pressed (UIKit
  /// `accessoryButtonTappedForRowWith`); null leaves it inert.
  final VoidCallback? onInfoPressed,

  /// How far the center of the info button lies from the row's end edge.
  final double infoCenterInset = 0,

  /// What accessibility reads for the info button; the localized
  /// [GlassLocalizations.moreInfoLabel] when null.
  final String? infoSemanticLabel,

  /// Where the info button publishes its states, or null for its own.
  final WidgetStatesController? infoStatesController,

  /// The info button's focus node, or null for its own.
  final FocusNode? infoFocusNode,

  /// Where the row publishes its states, or null for its own.
  ///
  /// The row is its only writer: what else writes to it is written over.
  final WidgetStatesController? statesController,

  /// The row's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the row takes focus when it first appears.
  final bool autofocus = false,
  super.key,
}) extends StatefulWidget {
  /// Creates a row whose look [builder] builds.
  this;

  @override
  State<RawGlassListRow> createState() => _RawGlassListRowState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty<VoidCallback>.has('onPressed', onPressed))
      ..add(ObjectFlagProperty<VoidCallback>.has('onLongPress', onLongPress))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(FlagProperty('isSelected', value: isSelected, ifTrue: 'selected'))
      ..add(
        FlagProperty(
          'isHighlighted',
          value: isHighlighted,
          ifTrue: 'highlighted',
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('isFocused', isFocused, defaultValue: null),
      )
      ..add(
        ObjectFlagProperty<GlassListRowBuilder>.has('infoBuilder', infoBuilder),
      )
      ..add(
        ObjectFlagProperty<VoidCallback>.has('onInfoPressed', onInfoPressed),
      )
      ..add(DoubleProperty('infoCenterInset', infoCenterInset, defaultValue: 0))
      ..add(
        StringProperty(
          'infoSemanticLabel',
          infoSemanticLabel,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'infoStatesController',
          infoStatesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'infoFocusNode',
          infoFocusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('autofocus', value: autofocus, ifTrue: 'autofocus'));
  }
}

class _RawGlassListRowState()
    extends State<RawGlassListRow>
    with
        ControlStates<RawGlassListRow>,
        RowActionsClaim<RawGlassListRow>,
        RawGlassTooltipClaim<RawGlassListRow> {
  // The look keeps its state as the row comes to act or no longer does, which
  // editing turns off and on.
  final _look = GlobalKey();

  late final _highlight = ListRowHighlightMotion(
    clock: MotionClockScope.of(context),
  );
  late final _strength = _highlight.select((h) => h.opacity);
  late final _touched = _highlight.select((h) => h.pressed);
  late final _press = PressInteraction(
    role: InteractionRole.content,
    onTap: (t) => widget.onPressed?.call(),
  );
  late final _follow = FollowInteraction(
    _highlight,
    role: InteractionRole.content,
  );
  late final _longPress = LongPressInteraction(
    role: InteractionRole.content,
    onStart: (t) => widget.onLongPress?.call(),
  );
  // The highlight before the press: a tap takes the finger from what has not
  // heard it lift yet, and that is a highlight that goes at once.
  late final _pressed = [_follow, _press];
  late final _held = [_longPress];
  late final _both = [_follow, _press, _longPress];
  late final _unpressed = [_Unpressed()];

  // The focus of a row that takes no press, whose swipe actions or context menu
  // the keyboard opens.
  HeldStopNode? _stop;

  // A recognized hold cancels the press and the highlight for the rest of
  // the touch.
  List<Interaction> get _interactions => widget.onLongPress == null
      ? _pressed
      : widget.onPressed == null
      ? _held
      : _both;

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  void initState() {
    super.initState();
    _hold();
  }

  @override
  void didUpdateWidget(RawGlassListRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!enabled) _highlight.clear(_highlight.clock.now);
    _hold();
  }

  // Keys move a highlight from row to row faster than it fades: what they leave
  // is unlit at once, or a held arrow would trail half lit rows behind it.
  void _hold() {
    final now = _highlight.clock.now;
    _highlight.setSelected(now, selected: widget.isHighlighted);
    if (_highlighted && !widget.isHighlighted && KeyboardUse.inUse) {
      _highlight.clear(now);
    }
    _highlighted = widget.isHighlighted;
  }

  bool _highlighted = false;

  bool get enabled =>
      (widget.onPressed != null || widget.onLongPress != null) &&
      widget.enabled;

  @override
  void dispose() {
    _stop?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget look(BuildContext context, Set<WidgetState> states) => KeyedSubtree(
      key: _look,
      child: widget.builder(
        context,
        GlassListRowDetails(
          states: states,
          statesListenable: widgetStates,
          highlight: _strength,
          pressed: _touched,
        ),
      ),
    );
    final selected = widget.isSelected ? true : null;
    final longPress = widget.onLongPress == null ? onRowLongPress : null;
    final acts = widget.onPressed != null || widget.onLongPress != null;
    final offers = rowActions != null || onRowLongPress != null;
    final stop = offers && !acts && widget.focusNode == null
        ? _stop ??= HeldStopNode(debugLabel: 'GlassListRow')
        : null;
    final row = Semantics(
      container: true,
      child: !acts && !offers
          ? Semantics(
              button: false,
              enabled: widget.enabled ? null : false,
              selected: selected,
              tooltip: tooltip,
              customSemanticsActions: rowActions,
              onLongPress: longPress,
              child: look(context, {
                if (!widget.enabled) WidgetState.disabled,
              }),
            )
          : InputRegion(
              interactions: acts ? _interactions : _unpressed,
              enabled: acts ? enabled : widget.enabled,
              statesController: widgetStates,
              focusNode: stop ?? widget.focusNode,
              autofocus: widget.autofocus,
              isFocused: widget.isFocused,
              semantics: SemanticsProperties(
                liveRegion: (widget.isFocused ?? false) ? true : null,
                button: widget.onPressed != null,
                selected: selected,
                tooltip: tooltip,
                onLongPress: longPress,
                customSemanticsActions: rowActions,
              ),
              child: stop == null
                  ? withStates(look)
                  : HeldStops(
                      stop: stop,
                      anchor: context.findRenderObject,
                      child: withStates(look),
                    ),
            ),
    );
    final infoBuilder = widget.infoBuilder;
    if (infoBuilder == null) return row;
    const target = Size.square(glassMinimumTargetExtent);
    // The info button lies over the row, not inside its region, so a
    // pointer on it hovers the button alone.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Stack(
        children: [
          row,
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: widget.infoCenterInset - target.width / 2,
            width: target.width,
            child: Center(
              child: _InfoButton(
                builder: infoBuilder,
                highlight: _strength,
                pressed: _touched,
                enabled: widget.enabled && widget.onInfoPressed != null,
                onPressed: widget.onInfoPressed,
                statesController: widget.infoStatesController,
                focusNode: widget.infoFocusNode,
                label:
                    widget.infoSemanticLabel ??
                    GlassLocalizations.of(context).moreInfoLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps what a row that nothing presses holds in reach of a touch: a region
/// that hears no pointer is not hit, its child included.
final class _Unpressed() extends Interaction {
  this : super(role: InteractionRole.content);

  @override
  bool accepts(PointerDownInput down) => false;

  @override
  InteractionUpdate handle(InteractionInput input) => InteractionUpdate.none;
}

/// The info button of a row: its own region, states and semantics.
class const _InfoButton({
  required final GlassListRowBuilder builder,
  required final ValueListenable<double> highlight,
  required final ValueListenable<double> pressed,
  required final bool enabled,
  required final VoidCallback? onPressed,
  required final String label,
  required final WidgetStatesController? statesController,
  required final FocusNode? focusNode,
}) extends StatefulWidget {
  @override
  State<_InfoButton> createState() => _InfoButtonState();
}

class _InfoButtonState()
    extends State<_InfoButton>
    with ControlStates<_InfoButton> {
  late final List<Interaction> _interactions = [
    PressInteraction(onTap: (t) => widget.onPressed?.call()),
  ];

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    enabled: widget.enabled,
    statesController: widgetStates,
    focusNode: widget.focusNode,
    semantics: SemanticsProperties(label: widget.label, button: true),
    reach: glassTargetReach,
    child: withStates(
      (context, states) => widget.builder(
        context,
        GlassListRowDetails(
          states: states,
          statesListenable: widgetStates,
          highlight: widget.highlight,
          pressed: widget.pressed,
        ),
      ),
    ),
  );
}
