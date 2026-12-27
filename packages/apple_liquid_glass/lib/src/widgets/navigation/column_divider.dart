import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/input.dart' show ValueCommand;
export 'package:apple_liquid_glass/motion/widgets.dart' show AdjustRange;

part 'package:apple_liquid_glass/src/widgets/navigation/column_divider.style.g.dart';

/// Builds what a [GlassColumnDivider] draws in its zone; it runs again only
/// when the divider's look does, not as a mouse or a hand comes over it.
typedef GlassColumnDividerBuilder = Widget Function(
  BuildContext context,
  GlassColumnDividerDetails details,
);

/// What a [GlassColumnDividerBuilder] builds a divider from.
///
/// The builder is given the whole zone, [GlassColumnDivider.width] wide and as
/// tall as the column, centered on the column's edge. The divider keeps the
/// drag, the keys, the cursor and what screen readers hear.
///
/// See also:
///
///  * [GlassColumnDividerStyle.builder], which takes it.
@immutable
final class const GlassColumnDividerDetails({
  /// The divider's states as they change: hovered, dragged, and focused while
  /// focus shows.
  required final ValueListenable<Set<WidgetState>> statesListenable,

  /// The grabber the divider draws by default, in the middle of the zone.
  required final Widget child,
}) {
  /// Describes a divider.
  this;
}

/// The look of a [GlassColumnDivider]; a null field leaves it to the theme's
/// style, then the default.
///
/// A split view's style holds one for its divider
/// (`GlassSplitViewStyle.dividerStyle`); a theme's style reaches every
/// divider, the tab scaffold's sidebar edge too.
///
/// See also:
///
///  * [GlassColumnDivider], which wears it.
@immutable
final class const GlassColumnDividerStyle({
  /// The color of the grabber a mouse over the divider shows, resolved for
  /// [WidgetState.hovered]; [GlassColors.tertiaryLabel] by default, and a
  /// transparent color shows none.
  ///
  /// The grabber shows only under a mouse, easing in and out as a hover
  /// does, so the other states are not measured.
  final WidgetStateProperty<Color?>? grabberColor,

  /// The size of the grabber: 5 points wide and 36 long by default, the
  /// package's own.
  final Size? grabberSize,

  /// Builds what the divider draws in place of the grabber, which it may keep:
  /// a line along the columns' edge, or a handle that always shows.
  ///
  /// ```dart
  /// GlassColumnDividerStyle(
  ///   builder: (context, details) => Stack(
  ///     alignment: Alignment.center,
  ///     children: [
  ///       const SizedBox(width: 1, child: ColoredBox(color: brand)),
  ///       details.child,
  ///     ],
  ///   ),
  /// )
  /// ```
  ///
  /// Null leaves it to the theme's builder, then the grabber.
  final GlassColumnDividerBuilder? builder,
}) extends GlassStyle<GlassColumnDividerStyle> with _$GlassColumnDividerStyle {
  /// Creates a style.
  this;
}

/// The divider at the trailing edge of a column that a hand resizes: a split
/// view's between its columns, a tab scaffold's at its sidebar's edge.
///
/// UIKit: none; the edge of a column a hand resizes. SwiftUI: none. Flutter:
/// none.
///
/// It is a zone [width] wide, centered on the edge, with the column resize
/// cursor; a mouse over it shows an upright grabber, focus from the keyboard
/// rings it. A drag reports the hand's travel toward the trailing side, the
/// arrow keys and a screen reader's increment and decrement step it as a
/// slider over [range], and a double tap asks to forget the width a hand
/// gave the column.
///
/// The divider moves nothing itself: a shell of its own stands it as tall
/// as the column, centered on the column's edge, and sets the column's
/// width from what it reports, as `GlassSplitView` and the tab scaffold do.
/// A `ColumnFold` turns the travel into widths that stop at a minimum and
/// fold the column past it.
///
/// See also:
///
///  * `GlassSplitView`, which resizes its columns by it.
///  * `GlassTabScaffold`, which resizes its sidebar by it.
class const GlassColumnDivider({
  /// The column's width and its limits, as a screen reader's slider.
  required final AdjustRange range,

  /// What a screen reader reads as the slider's value, and what it reads
  /// after a step up and down.
  required final String value,

  /// What a screen reader reads after a step up.
  required final String increasedValue,

  /// What a screen reader reads after a step down.
  required final String decreasedValue,

  /// Called when a hand starts dragging the divider.
  required final VoidCallback onDragStart,

  /// Called with the hand's travel since the start, toward the trailing
  /// side.
  required final ValueChanged<double> onDragUpdate,

  /// Called when the hand lets go or the drag is cancelled.
  required final VoidCallback onDragEnd,

  /// Called with a step of the keyboard or a screen reader.
  required final ValueChanged<ValueCommand> onStep,

  /// Called on a double tap: the column returns to its preferred width.
  required final VoidCallback onReset,

  /// The divider's look over the theme's ([GlassColumnDividerStyle]), or
  /// null for the theme's, then the default.
  final GlassColumnDividerStyle? style,

  /// Where the divider publishes its states (hovered, focused, dragged), or
  /// null for its own.
  ///
  /// The divider never disposes a given one.
  final WidgetStatesController? statesController,

  /// The divider's focus node, or null for its own.
  ///
  /// The divider never disposes a given one.
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  /// Creates the divider of a column whose width lies in [range].
  this;

  /// The width of the zone a hand grabs: the package's own.
  static const double width = 16;

  /// The width of the grabber a mouse over the divider shows: a sheet's
  /// grabber stood upright, the package's own.
  static const double _grabberWidth = 5;

  /// The length of the grabber a mouse over the divider shows.
  static const double _grabberLength = 36;

  /// How far an arrow key moves a divider in a view [width] wide: a
  /// twentieth of the view in whole points, at least one.
  static double keyStepOf(double width) =>
      math.max(1, (width / ColumnDividerTuning.keyboardSteps).roundToDouble());

  /// How far [command] moves a divider in a view [width] wide, from a
  /// column [from] wide that stays between [min] and [max]: [keyStepOf]
  /// the view, five of those for a large step, or the rest of the way to
  /// an end. A step may pass an end: hold the column between them yourself.
  ///
  /// A shell of its own steps its column by it from [onStep], as
  /// `GlassSplitView` and the tab scaffold do.
  static double stepOf(
    ValueCommand command, {
    required double width,
    required double from,
    required double min,
    required double max,
  }) {
    final step = keyStepOf(width);
    return switch (command) {
      ValueCommand.increase => step,
      ValueCommand.decrease => -step,
      ValueCommand.increaseLarge => 5 * step,
      ValueCommand.decreaseLarge => -5 * step,
      ValueCommand.toMaximum => max - from,
      ValueCommand.toMinimum => min - from,
    };
  }

  /// A style from plain values: [grabberColor] is the grabber's under a mouse,
  /// and a null value keeps the default.
  static GlassColumnDividerStyle styleFrom({
    Color? grabberColor,
    Size? grabberSize,
    GlassColumnDividerBuilder? builder,
  }) => GlassColumnDividerStyle(
    grabberColor: GlassStyle.allOrNull(grabberColor),
    grabberSize: grabberSize,
    builder: builder,
  );

  static const _defaults = GlassColumnDividerStyle(
    grabberColor: WidgetStateMapper<Color?>({
      WidgetState.hovered: GlassColors.tertiaryLabel,
    }),
    grabberSize: Size(_grabberWidth, _grabberLength),
  );

  @override
  State<GlassColumnDivider> createState() => _GlassColumnDividerState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<AdjustRange>('range', range))
      ..add(StringProperty('value', value))
      ..add(StringProperty('increasedValue', increasedValue))
      ..add(StringProperty('decreasedValue', decreasedValue))
      ..add(ObjectFlagProperty<VoidCallback>.has('onDragStart', onDragStart))
      ..add(
        ObjectFlagProperty<ValueChanged<double>>.has(
          'onDragUpdate',
          onDragUpdate,
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onDragEnd', onDragEnd))
      ..add(
        ObjectFlagProperty<ValueChanged<ValueCommand>>.has('onStep', onStep),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onReset', onReset))
      ..add(
        DiagnosticsProperty<GlassColumnDividerStyle>(
          'style',
          style,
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
      );
  }
}

class _GlassColumnDividerState() extends State<GlassColumnDivider> {
  late final _range = ValueNotifier(widget.range);
  WidgetStatesController? _ownStates;
  late final _drag = DragInteraction(
    axis: Axis.horizontal,
    slop: 1,
    global: true,
    trackpadPans: false,
    onStart: (details) {
      widget.onDragStart();
      _moved(details);
    },
    onUpdate: _moved,
    onEnd: (details) => widget.onDragEnd(),
    onCancel: (t) => widget.onDragEnd(),
  );
  late final _steps = CommandInteraction(
    onAdjust: (input) => widget.onStep(input.command),
  );
  late final _reset = _PointerTaps(onTap: (_, _) => widget.onReset());

  WidgetStatesController get _states =>
      widget.statesController ?? (_ownStates ??= WidgetStatesController());

  void _moved(DragInteractionDetails details) {
    final dx = details.translation.dx;
    widget.onDragUpdate(
      context.isRightToLeft ? -dx : dx,
    );
  }

  @override
  void didUpdateWidget(GlassColumnDivider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _range.value = widget.range;
  }

  @override
  void dispose() {
    _range.dispose();
    _ownStates?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassColumnDivider._defaults,
    );
    final shown = Center(
      child: GlassHighlightPaint(
        statesListenable: _states,
        hoverColor:
            look.grabberColor!.resolve(const {WidgetState.hovered}) ??
            const Color(0x00000000),
        child: SizedBox.fromSize(size: look.grabberSize),
      ),
    );
    return InputRegion(
      interactions: [_drag, _steps, _reset],
      mouseCursor: SystemMouseCursors.resizeColumn,
      adjustRange: _range,
      statesController: _states,
      focusNode: widget.focusNode,
      semantics: SemanticsProperties(
        label: GlassLocalizations.of(context).columnDividerLabel,
        slider: true,
        value: widget.value,
        increasedValue: widget.increasedValue,
        decreasedValue: widget.decreasedValue,
      ),
      child: switch (look.builder) {
        final build? => Builder(
          builder: (context) => build(
            context,
            GlassColumnDividerDetails(statesListenable: _states, child: shown),
          ),
        ),
        null => shown,
      },
    );
  }
}

// A double tap of a pointer alone: a slider takes no Space, Enter or
// screen reader tap.
final class _PointerTaps({super.onTap}) extends TapInteraction {
  this : super(count: 2);

  @override
  Set<InputKind> get takes => const {InputKind.pointer};
}

/// The keyboard and screen reader steps of [GlassColumnDivider].
@internal
abstract final class ColumnDividerTuning() {
  /// How many arrow key presses cross the view a divider stands in, and
  /// how many steps of a screen reader cross a column's share of it: the
  /// package's own.
  static const int keyboardSteps = 20;
}
