part of 'sheet.dart';

class _SheetScrollController(final _SheetViewState sheet)
    extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    sheet: sheet,
    // A form sheet's card hands nothing to the card: content too short to
    // scroll leaves a swipe to the card, which it may dismiss.
    physics: physics is NeverScrollableScrollPhysics || sheet._placement.form
        ? physics
        : physics.applyTo(const AlwaysScrollableScrollPhysics()),
    context: context,
    oldPosition: oldPosition,
  );
}

/// A scroll position that hands its drags to the sheet: a drag down on
/// content at its top moves the sheet, and a drag up expands it first when
/// it may; the content scrolls once the sheet has nowhere to go.
class _SheetScrollPosition({
  required final _SheetViewState sheet,
  required super.physics,
  required super.context,
  super.oldPosition,
}) extends ScrollPositionWithSingleContext {
  bool _owns = false;

  @override
  void applyUserOffset(double delta) {
    // A form sheet's card does not follow a finger, through its content
    // either: the content scrolls and bounces as in any page.
    if (sheet._placement.form && !_owns) {
      super.applyUserOffset(delta);
      return;
    }
    if (_owns && delta < 0 && !sheet._canExpand) {
      _owns = false;
      sheet._release(sheet._stamp, 0);
      super.applyUserOffset(delta);
      return;
    }
    final atTop = pixels <= minScrollExtent;
    if (_owns ||
        (delta > 0 && atTop) ||
        (delta < 0 && sheet._spec.scrollingExpandsSheet && sheet._canExpand)) {
      _owns = true;
      sheet._scrollDragBy(delta);
      if (!sheet._scrollDragging) _owns = false;
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (_owns) {
      _owns = false;
      sheet._release(sheet._stamp, -velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }

  @override
  void dispose() {
    if (_owns) sheet._release(sheet._stamp, 0);
    super.dispose();
  }
}
