part of 'sheet.dart';

/// What drags the sheet: a drag of its own, one that came to it from the page
/// above, or one the scroll view inside it hands on.
enum _SheetPull() {
  sheet,
  exterior,
  content,
}

/// What the sheet does with the drags of the scroll view inside it: a drag
/// down on content at its top moves the sheet, and a drag up expands it
/// first when it may; the content scrolls once the sheet has nowhere to go.
/// A form sheet's card does not follow a finger, through its content
/// either: the content scrolls and bounces as in any page, and content too
/// short to scroll leaves a swipe to the card, which it may dismiss.
final class _SheetHandoff(final _SheetViewState sheet) extends ScrollHandoff {
  // 1 where a finger that goes down moves the scroll view by a positive delta,
  // and -1 over a list that grows from the bottom.
  double _down = 1;

  @override
  bool get takesShortContent => sheet._stance is! FormSheetStance;

  @override
  bool takes(ScrollPosition position, double delta, {required bool begins}) {
    if (sheet._stance is FormSheetStance || sheet._heldBeside) return false;
    _down = position.downward(1);
    final down = delta * _down;
    return down > 0 && position.fromTop <= 0 ||
        down < 0 && sheet._spec.scrollingExpandsSheet && sheet._canExpand;
  }

  // A finger that turns back takes the sheet up again to where its pull
  // began, at the largest detent too, before the content scrolls.
  @override
  bool keeps(double delta) {
    final down = delta * _down;
    return !sheet._heldBeside &&
        (down >= 0 || sheet._scrolledTo(down) > 0 || sheet._canExpand);
  }

  @override
  bool dragBy(double delta) {
    sheet._scrollDragBy(delta * _down);
    return sheet._pulledBy(_SheetPull.content);
  }

  @override
  void release(double velocity) => sheet._release(
    _SheetPull.content,
    sheet._stamp,
    -velocity * _down * sheet._pullScale,
  );

  @override
  void cancel() {
    if (!sheet.mounted || !sheet._pulledBy(_SheetPull.content)) return;
    final motion = sheet.widget.sheet.motion;
    motion.dragLost(math.max(sheet._stamp, sheet._frameTime));
    sheet._deliver();
  }
}
