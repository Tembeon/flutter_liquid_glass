import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/row_search_motion.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A navigation bar's search field in its row beside iPhone Duo's column of
/// bars ([RowSearchLayout]).
@internal
class const RowSearch({
  required final Widget field,

  /// The key of [field] in its place, which has it keep its state on the way to
  /// the place under the row.
  required final GlobalKey fieldKey,

  /// Whether the search is active, as [turn] had it last: one that is as this
  /// comes stands there at once.
  required final bool active,

  /// How far in from the sides of its box the row's items stand.
  required final BarSides sides,

  /// How far the search is active, 0 to 1, which it writes.
  required final ValueNotifier<double> shown,

  /// Has the bar make the search active or not: its build that follows starts
  /// the motion, in the frame in which the row's items start theirs.
  required final ValueChanged<bool> turn,
  super.key,
}) extends StatefulWidget {
  @override
  State<RowSearch> createState() => _RowSearchState();
}

class _RowSearchState() extends State<RowSearch> with SearchLaw {
  late final MotionClock _clock;
  late final _motion = RowSearchMotion(starts: widget.active, clock: _clock);
  late final _shown = _motion.select((motion) => motion.shown);
  late final _swell = _motion.select((motion) => motion.swell);
  late final _presence = _motion.select(
    (motion) => motion.shown.clamp(0.0, 1.0),
  );
  late final _closeScale = _motion.select((motion) => motion.closeScale);
  late final _there = _motion.select((motion) => motion.shown > _gone);

  // How much of a search is none: its spring runs past its end by less than a
  // fiftieth, and past that by less than this.
  static const double _gone = 0.001;

  @override
  bool get followsKeyboard => false;

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _shown.addListener(_told);
    _told();
  }

  @override
  void didUpdateWidget(RowSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      _motion.turn(_clock.now, active: widget.active);
    }
  }

  @override
  void activate() {
    super.activate();
    _told();
  }

  @override
  void deactivate() {
    widget.shown.value = 0;
    super.deactivate();
  }

  @override
  void dispose() {
    _shown.removeListener(_told);
    super.dispose();
  }

  void _told() => widget.shown.value = _shown.value;

  @override
  void begin(double t, {required double keyboard}) => widget.turn(true);

  @override
  void end(double t) => widget.turn(false);

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: SearchHost(
      law: this,
      field: KeyedSubtree(key: widget.fieldKey, child: widget.field),
      starts: widget.active,
      controller: searchControllerOf(widget.field),
      fieldHeight: RowSearchLayout.height,
      builder: (context, parts) => CustomMultiChildLayout(
        delegate: _RowSearchLayout(
          sides: widget.sides,
          shown: _shown,
          swell: _swell,
          textDirection: Directionality.of(context),
        ),
        children: [
          LayoutId(id: _Part.field, child: parts.field),
          LayoutId(
            id: _Part.close,
            child: MotionTransition(
              opacity: _presence,
              scale: _closeScale,
              child: MotionVisibility(visible: _there, child: parts.close),
            ),
          ),
        ],
      ),
    ),
  );
}

enum _Part() {
  field,
  close,
}

class _RowSearchLayout({
  required final BarSides sides,
  required final ValueListenable<double> shown,
  required final ValueListenable<Size> swell,
  required final TextDirection textDirection,
}) extends MultiChildLayoutDelegate {
  this : super(relayout: Listenable.merge([shown.inFrame, swell.inFrame]));

  @override
  void performLayout(Size size) {
    final (:field, :close) = RowSearchLayout.placedIn(
      left: sides.left,
      right: size.width - sides.right,
      shown: shown.value,
      swell: swell.value,
      textDirection: textDirection,
    );
    for (final (part, rect) in [(_Part.field, field), (_Part.close, close)]) {
      layoutChild(part, BoxConstraints.tight(rect.size));
      positionChild(part, rect.topLeft);
    }
  }

  @override
  bool shouldRelayout(_RowSearchLayout oldDelegate) =>
      sides != oldDelegate.sides ||
      textDirection != oldDelegate.textDirection ||
      !identical(shown, oldDelegate.shown) ||
      !identical(swell, oldDelegate.swell);
}
