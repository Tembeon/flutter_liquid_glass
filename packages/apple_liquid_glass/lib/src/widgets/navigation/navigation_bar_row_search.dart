import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motion_laws/row_search_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The search field a tab scaffold gives its search page, in the navigation row
/// beside iPhone Duo's column of bars ([RowSearchPlace]).
///
/// Its close button and Escape end the search, and the page stays. It takes the
/// focus as the container asks for its search again, and one that shows only
/// while the search is active takes it as the search opens too.
@internal
class const RowSearch({
  required final Widget field,

  /// Asks for the search, or null.
  required final GlassSearchAsks? asks,
  required final RowSearchPlace place,

  /// Whether the search is active, as [turn] had it last.
  required final bool active,

  /// How far in from the sides of its box the row's items stand.
  required final BarSides sides,

  /// The fade of the row's title and items, which this search drives.
  required final MotionValue<double> fade,

  /// How far the search is active, 0 to 1, which it writes.
  required final ValueNotifier<double> shown,

  /// Has the bar make the search active or not: its build that follows starts
  /// the motion, in the frame in which the row's items start theirs.
  required final ValueChanged<bool> turn,

  /// Runs what a build turns in the resolve phase of its frame, or the fade it
  /// snaps would show in the next.
  required final void Function(VoidCallback turn) inResolve,
  super.key,
}) extends StatefulWidget {
  @override
  State<RowSearch> createState() => _RowSearchState();
}

class _RowSearchState() extends State<RowSearch> with SearchLaw {
  late final MotionClock _clock;
  late final _motion = RowSearchMotion(barFade: widget.fade, clock: _clock);
  late final _shown = _motion.select((motion) => motion.shown);
  late final _presence = _motion.select(
    (motion) => motion.shown.clamp(0.0, 1.0),
  );
  late final _closeScale = _motion.select((motion) => motion.closeScale);
  late final _there = _motion.select((motion) => motion.shown > _gone);

  // How much of a search is none: its spring runs past its end by less than a
  // fiftieth, and past that by less than this.
  static const double _gone = 0.001;

  final _group = FocusNode(debugLabel: 'GlassNavigationBar row search');
  VoidCallback? _cancelFocus;
  // Whether the field is about to take the focus.
  bool _sought = false;

  // Whether the field is in the tree: one that shows only in a search is out of
  // it at rest, where no Tab, touch or screen reader is to find it.
  bool get _built =>
      widget.place == RowSearchPlace.trailing ||
      widget.active ||
      _sought ||
      _there.value;

  double get _now => _clock.now;

  @override
  bool get followsKeyboard => false;

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _shown.addListener(_told);
    _there.addListener(_turned);
    widget.asks?.addListener(_asked);
    _read();
  }

  @override
  void didUpdateWidget(RowSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.asks, oldWidget.asks)) {
      oldWidget.asks?.removeListener(_asked);
      widget.asks?.addListener(_asked);
    }
    if (widget.place != oldWidget.place) {
      widget.inResolve(() {
        if (!mounted) return;
        _motion.moveTo(_now, widget.place, active: widget.active);
      });
    } else if (widget.active != oldWidget.active) {
      _motion.turn(_now, widget.place, active: widget.active);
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
    _cancelFocus?.call();
    widget.asks?.removeListener(_asked);
    _shown.removeListener(_told);
    _there.removeListener(_turned);
    widget.fade.snap(_now, 1);
    _group.dispose();
    super.dispose();
  }

  void _told() => widget.shown.value = _shown.value;

  void _turned() => setState(() {});

  void _asked() {
    if (_read()) setState(() {});
  }

  // Reads what the container asks for: the field takes the focus for it, or
  // lets go of one on its way. Tells whether that changed.
  bool _read() {
    _cancelFocus?.call();
    _cancelFocus = null;
    final sought = _sought;
    final ask = widget.asks?.fresh;
    _sought = switch (ask) {
      GlassSearchAsk.open => widget.place == RowSearchPlace.filling,
      GlassSearchAsk.again => true,
      null => false,
    };
    if (!_sought) return sought;
    // NEAR: on the cover the reading is of the search page with its field and
    // without. A search tab's own field takes the focus so.
    final delay = ask == GlassSearchAsk.open
        ? SearchTuning.tabActivationDelay
        : 0.0;
    _cancelFocus = _clock.schedule(_now + delay, (_) {
      _cancelFocus = null;
      // After the frame: it builds the field, and the focus draws nothing.
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
    });
    return !sought;
  }

  void _focus() {
    if (!mounted || !_sought || _group.hasFocus) return;
    _group.traversalDescendants.firstOrNull?.requestFocus();
  }

  @override
  void begin(double t, {required double keyboard}) {
    _sought = false;
    widget.turn(true);
  }

  @override
  void end(double t) {
    _sought = false;
    widget.turn(false);
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final fills = place == RowSearchPlace.filling;
    return MotionScope(
      motion: _motion,
      child: SearchHost(
        law: this,
        field: _built ? widget.field : const SizedBox.shrink(),
        fieldGroup: _group,
        fieldHeight: place.height,
        closedBy: GlassSearchController.maybeOf(context),
        builder: (context, parts) => CustomMultiChildLayout(
          delegate: _RowSearchLayout(
            place: place,
            sides: widget.sides,
            shown: _shown,
            textDirection: Directionality.of(context),
          ),
          children: [
            LayoutId(
              id: _Part.field,
              child: MotionTransition(
                opacity: fills ? _presence : null,
                child: MotionVisibility(
                  visible: fills ? _there : const AlwaysStoppedAnimation(true),
                  child: parts.field,
                ),
              ),
            ),
            LayoutId(
              id: _Part.close,
              child: MotionTransition(
                opacity: _presence,
                scale: fills ? null : _closeScale,
                child: MotionVisibility(visible: _there, child: parts.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Part() {
  field,
  close,
}

class _RowSearchLayout({
  required final RowSearchPlace place,
  required final BarSides sides,
  required final ValueListenable<double> shown,
  required final TextDirection textDirection,
}) extends MultiChildLayoutDelegate {
  this : super(relayout: shown.inFrame);

  @override
  void performLayout(Size size) {
    final (:field, :close) = place.placedIn(
      left: sides.left,
      right: size.width - sides.right,
      shown: shown.value,
      textDirection: textDirection,
    );
    for (final (part, rect) in [(_Part.field, field), (_Part.close, close)]) {
      layoutChild(part, BoxConstraints.tight(rect.size));
      positionChild(part, rect.topLeft);
    }
  }

  @override
  bool shouldRelayout(_RowSearchLayout oldDelegate) =>
      place != oldDelegate.place ||
      sides != oldDelegate.sides ||
      textDirection != oldDelegate.textDirection ||
      !identical(shown, oldDelegate.shown);
}
