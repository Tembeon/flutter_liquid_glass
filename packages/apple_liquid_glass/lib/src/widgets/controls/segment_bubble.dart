import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/popover.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The timing and the sizes of the bubble a segmented control opens.
///
/// Measured on the iOS 27.3 simulator at the first, third and fifth
/// accessibility text sizes.
@internal
abstract final class SegmentBubbleTuning() {
  /// How long a finger holds the control before the bubble opens, in seconds
  /// from contact.
  ///
  /// NEAR: it came between 0.52 and 0.6 s.
  static const double hold = 0.57;

  /// How the bubble grows out of its arrow's tip and shrinks back into it.
  static const motion = GlassPresentationMotionStyle(
    open: TimingCurve(duration: 0.17),
    close: TimingCurve(duration: 0.17),
    transition: ContentTransition.scale(scale: 0.55),
  );

  /// What a row's height is over a line of its text.
  static const double rowSpace = 16;

  /// What the bubble's width is over the widest of its titles, selected.
  static const double titleSpace = 41;

  /// How far inside its row the capsule of the selected one stands.
  static const capsuleInset = EdgeInsets.symmetric(
    horizontal: 28 / 3,
    vertical: 14 / 3,
  );

  /// The box a glyph is grown to, as a multiple of the text's size.
  static const double glyphScale = 1.19;

  /// The opacity of what the row of a disabled segment shows.
  static const double disabledOpacity = 0.3;

  /// How far the bubble keeps from the window's sides, past a popover's own
  /// margin: 28 points from an iPhone's at every size.
  static const margin = EdgeInsets.symmetric(
    horizontal: 28 - PopoverMotion.margin,
  );

  /// How far it keeps from the window's bottom edge, the home indicator's
  /// room and all.
  ///
  /// NEAR: seen on an iPhone Duo's cover on its side alone.
  static const double bottomMargin = 8;
}

/// One row of a [SegmentBubble].
typedef SegmentBubbleRow = ({
  Widget label,
  String? semanticLabel,
  bool enabled,
});

/// A segmented control with the bubble that a held finger opens at the
/// accessibility text sizes: its segments one under the other in body text of
/// the text size, in a popover over the control.
///
/// The control takes the touch as anywhere until the bubble opens. Then the
/// finger has nothing more to say, and the bubble stands until a tap: on a row,
/// which selects its segment, or anywhere else, which closes it.
@internal
class const SegmentBubble({
  /// The segments.
  required final List<SegmentBubbleRow> rows,

  /// The selected one, or null for none.
  required final int? selectedIndex,

  /// Whether the segments act as buttons, none of which stays selected.
  required final bool momentary,

  /// Told of the segment the user selects, or null for a control that takes
  /// none.
  required final ValueChanged<int>? onChanged,

  /// Told of the selected segment as the user selects it again.
  required final ValueChanged<int>? onReselected,

  /// What accessibility reads for the bubble.
  required final String? semanticLabel,

  /// The color of the titles.
  required final WidgetStateProperty<Color?>? foregroundColor,

  /// The color of the capsule under the selected one.
  required final WidgetStateProperty<Color?>? thumbColor,

  /// The ring of a row focused from the keyboard.
  required final Color? focusColor,

  /// What a mouse over a row adds to it.
  required final Color? hoverColor,

  /// Builds the control, which tells the changes to what it is given.
  required final Widget Function(ValueChanged<int>? onChanged) builder,
  super.key,
}) extends StatefulWidget {
  /// Opens a bubble over what [builder] builds.
  this;

  @override
  State<SegmentBubble> createState() => _SegmentBubbleState();
}

class _SegmentBubbleState() extends State<SegmentBubble> {
  late final _interactions = <Interaction>[
    _BubbleHold(onStart: (_) => _open(), onFail: (_) => _pressed = null),
  ];

  // What the open bubble shows. It stands on a route of its own, whose build is
  // not this widget's, so it hears of a change before the next build.
  final _shown = ValueNotifier<SegmentBubble?>(null);
  VoidCallback? _cancelTelling;

  // The segment a momentary control was pressed at by the touch that is down.
  int? _pressed;

  @override
  void didUpdateWidget(SegmentBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shown.value == null) return;
    _cancelTelling ??= MotionClockScope.of(context).schedulePublish(() {
      _cancelTelling = null;
      if (_shown.value != null) _shown.value = widget;
    });
  }

  @override
  void dispose() {
    _cancelTelling?.call();
    _shown.dispose();
    super.dispose();
  }

  void _changed(int index) {
    if (widget.momentary) _pressed = index;
    tellApp(() => widget.onChanged?.call(index));
  }

  void _open() {
    if (_shown.value != null) return;
    _shown.value = widget;
    final pressed = _pressed;
    _pressed = null;
    unawaited(
      showPresentation(
        context,
        popoverRoute<void>(
          context: context,
          anchor: GlassAnchor.context(context),
          safeArea: (window) =>
              window.copyWith(bottom: SegmentBubbleTuning.bottomMargin),
          permittedArrowDirections: const {
            GlassPopoverArrowDirection.down,
            GlassPopoverArrowDirection.up,
          },
          style: const GlassPopoverStyle(
            motion: SegmentBubbleTuning.motion,
            margin: SegmentBubbleTuning.margin,
          ),
          semanticLabel: widget.semanticLabel,
          onDismissed: () {
            if (mounted) _shown.value = null;
          },
          builder: (_) => _Rows(
            bubble: _shown,
            pressed: pressed,
            choose: _choose,
          ),
        ),
      ),
    );
  }

  void _choose(int index) {
    if (!mounted) return;
    final told = index == widget.selectedIndex
        ? widget.onReselected
        : widget.onChanged;
    tellApp(() => told?.call(index));
  }

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    enabled:
        (widget.onChanged ?? widget.onReselected) != null &&
        GlassTextScale.of(context).isAccessibilitySize &&
        Navigator.maybeOf(context) != null,
    reach: glassButtonReach,
    child: widget.builder(widget.onChanged == null ? null : _changed),
  );
}

// A screen reader has the segments themselves, so it is offered no long press.
final class _BubbleHold({super.onStart, super.onFail})
    extends LongPressInteraction {
  this
    : super(
        duration: SegmentBubbleTuning.hold,
        contendsWithControls: true,
      );

  @override
  Set<InputKind> get takes => const {InputKind.pointer};
}

class const _Rows({
  required final ValueNotifier<SegmentBubble?> bubble,
  required final int? pressed,
  required final ValueChanged<int> choose,
}) extends StatefulWidget {
  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState() extends State<_Rows> {
  // The control as it was last, which its rows still show once it is gone or
  // the bubble closes.
  late SegmentBubble _bubble = widget.bubble.value!;
  late final int _opensAt = widget.pressed ?? _bubble.selectedIndex ?? 0;
  final _scroll = ScrollController();
  int? _chosen;

  @override
  void initState() {
    super.initState();
    widget.bubble.addListener(_told);
  }

  @override
  void dispose() {
    widget.bubble.removeListener(_told);
    _scroll.dispose();
    super.dispose();
  }

  void _told() {
    if (widget.bubble.value case final bubble?) {
      setState(() => _bubble = bubble);
    }
  }

  // The bubble goes first: what the app does as it hears of the choice may ask
  // the page to go.
  void _choose(int index) {
    setState(() => _chosen = index);
    PresentationHandle.of(context).dismiss(DismissTrigger.programmatic);
    widget.choose(index);
  }

  @override
  Widget build(BuildContext context) {
    const role = GlassTextRole.body;
    final scale = GlassTextScale.of(context, role: role);
    final style = GlassTheme.textStyleOf(context, role);
    final rowHeight =
        role.lineHeightFor(scale.scaler).ceilToDouble() +
        SegmentBubbleTuning.rowSpace;
    final glyphSide =
        role.sizeFor(scale.scaler) * SegmentBubbleTuning.glyphScale;
    final rows = _bubble.rows;
    final titles = [for (final row in rows) _titleOf(row.label)];
    final selectedStyle = style.copyWith(fontWeight: FontWeight.w600);
    final widest = [
      for (final title in titles)
        if (title == null)
          glyphSide
        else
          scale
              .measure(
                title,
                selectedStyle,
                textDirection: Directionality.of(context),
                maxLines: 1,
              )
              .size
              .width,
    ].fold<double>(0, math.max);
    final selected = _chosen ?? widget.pressed ?? _bubble.selectedIndex;
    return SizedBox(
      width: widest + SegmentBubbleTuning.titleSpace,
      child: GlassScrollIndicator(
        controller: _scroll,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: ListView(
            controller: _scroll,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemExtent: rowHeight,
            physics: _OpensAtRow(_opensAt, rowHeight),
            children: [
              for (final (index, row) in rows.indexed)
                _row(
                  index,
                  row,
                  title: titles[index],
                  isSelected: index == selected,
                  scale: scale,
                  style: index == selected ? selectedStyle : style,
                  glyphSide: glyphSide,
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String? _titleOf(Widget label) =>
      label is Icon ? null : glassLabelTextOf(label);

  Widget _row(
    int index,
    SegmentBubbleRow row, {
    required String? title,
    required bool isSelected,
    required GlassTextScale scale,
    required TextStyle style,
    required double glyphSide,
  }) {
    final colors = StateColors(context, {if (isSelected) WidgetState.selected});
    final own = colors(_bubble.foregroundColor);
    final color = row.enabled
        ? own
        : own.withValues(alpha: own.a * SegmentBubbleTuning.disabledOpacity);
    final takes = (_bubble.onChanged ?? _bubble.onReselected) != null;
    return RawGlassButton(
      onPressed: row.enabled && takes ? () => _choose(index) : null,
      isSelected: isSelected,
      semanticLabel: row.semanticLabel ?? title,
      builder: (context, details) => GlassHighlightPaint(
        statesListenable: details.statesListenable,
        focusColor: _bubble.focusColor,
        hoverColor: _bubble.hoverColor,
        inside: true,
        wash: true,
        child: details.label,
      ),
      child: Stack(
        children: [
          if (isSelected)
            Positioned.fill(
              child: Padding(
                padding: SegmentBubbleTuning.capsuleInset,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.maybe(_bubble.thumbColor),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SegmentBubbleTuning.titleSpace / 2,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: title == null
                    ? SizedBox.square(
                        dimension: glyphSide,
                        child: FittedBox(
                          child: IconTheme(
                            data: IconThemeData(size: 24, color: color),
                            child: MotionCopy(child: row.label),
                          ),
                        ),
                      )
                    : Text(
                        title,
                        style: scale.resolve(style.copyWith(color: color)),
                        textScaler: scale.scaler,
                        maxLines: 1,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Rows that do not all fit open scrolled as far as shows the middle of [row] at
// the lower edge, and keep to that while the bubble takes its size, until a
// finger scrolls them. NEAR: seen once, with the last of five rows.
class const _OpensAtRow(final int row, final double rowHeight, {super.parent})
    extends ScrollPhysics {
  @override
  _OpensAtRow applyTo(ScrollPhysics? ancestor) =>
      _OpensAtRow(row, rowHeight, parent: buildParent(ancestor));

  double _opening(ScrollMetrics metrics) => clampDouble(
    (row + 0.5) * rowHeight - metrics.viewportDimension,
    metrics.minScrollExtent,
    metrics.maxScrollExtent,
  );

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) => !isScrolling && oldPosition.pixels == _opening(oldPosition)
      ? _opening(newPosition)
      : super.adjustPositionForNewDimensions(
          oldPosition: oldPosition,
          newPosition: newPosition,
          isScrolling: isScrolling,
          velocity: velocity,
        );
}
