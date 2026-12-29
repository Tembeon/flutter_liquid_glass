import 'package:flutter/foundation.dart';

/// Which pages of one navigator lie over which, and so move, dim and fade them:
/// the one record of it.
///
/// A navigator tells a page which one is right under it, and tells it again as
/// that changes; it says nothing of pages on their way out or of those it holds
/// for another to come in over them. What follows from it for the pages in
/// between is worked out here ([put]) and nowhere else, and a page only hears
/// which pages lie over it ([over]).
///
/// More than one may: a page popped as another is pushed, or the one a page
/// list replaces, still has the page below on its way while the next takes it
/// over.
///
/// The pages it knows of are [P]. Another page of the navigator, an [R], is
/// told only what lies over it: nothing tells here of where it lies itself.
@internal
final class PageCovers<P extends R, R extends Object>({
  /// Whether the navigator has a page: false once it was popped or the app took
  /// it out.
  required final bool Function(R page) isActive,

  /// Whether a page is up or comes in: false once it leaves, but true of one
  /// that the app took out and that waits under another.
  required final bool Function(P page) isShown,

  /// Whether a page is on the screen, where its motion moves it.
  required final bool Function(P page) isInSight,
}) {
  /// The record of a navigator with no pages yet.
  this;

  // Who lies over whom, the latest last. A page lies over the one that the
  // navigator told it of last, and over those the app took from there before,
  // which are drawn under it until it has come in.
  List<({P over, R under})> _lies = const [];

  // The page right under each as it was while that one was shown: one popped
  // since still stands there until it has gone.
  final Map<P, P> _under = {};

  final Map<R, ValueNotifier<List<P>>> _told = {};

  /// The pages over [page], the latest last.
  ValueListenable<List<P>> over(R page) =>
      _told[page] ??= ValueNotifier(_over(page));

  List<P> _over(R page) {
    final over = [
      for (final lie in _lies)
        if (identical(lie.under, page)) lie.over,
    ];
    return [
      for (final cover in over)
        if (!over.any((between) => _holds(between, under: cover))) cover,
    ];
  }

  // Whether [page], which the app took from under [under], stays there until
  // that one has come in, and moves what is below both by itself meanwhile.
  bool _holds(P page, {required P under}) =>
      !isActive(page) &&
      isShown(page) &&
      _lies.any(
        (lie) => identical(lie.over, under) && identical(lie.under, page),
      );

  /// The navigator told [page] that [under] is right under it, or that no page
  /// is.
  ///
  /// A page on its way out covers [under] only where no other page on its way
  /// out still shows between the two: after two pops in a row that one covers
  /// [under], and [page] never did. One that a pop to the first page drops
  /// unseen leaves [under] to it.
  void put(P page, R? under) {
    final covers =
        under != null && (isShown(page) || !_leavingBetween(page, under));
    final was = _under[page];
    if (was == null || isShown(was)) {
      under is P ? _under[page] = under : _under.remove(page);
    }
    _write([
      for (final lie in _lies)
        if (!identical(lie.over, page) || !isActive(lie.under)) lie,
      if (covers) (over: page, under: under),
    ]);
  }

  /// [page] is the next page over [gone]. Where the app put it in the place of
  /// that one, which waits under it until it has come in, [page] comes over it
  /// as over a page that stays; one that [leaves] by a pop goes its own way.
  ///
  /// The navigator tells only [gone] of it, not [page].
  void replace(R gone, P page, {required bool leaves}) {
    if (leaves || isActive(gone)) return;
    final lie = (over: page, under: gone);
    if (!_lies.contains(lie)) _write([..._lies, lie]);
  }

  bool _leavingBetween(P page, R under) {
    for (
      var between = _under[page];
      between != null && !identical(between, under);
      between = _under[between]
    ) {
      if (!isShown(between) && isInSight(between)) return true;
    }
    return false;
  }

  /// The way of [page] out is over: it lies over no page any more.
  ///
  /// It still stands between its neighbours until it is disposed of, so that a
  /// page over it that is on its way out does not take over the one below.
  void lift(P page) => _write([
    for (final lie in _lies)
      if (!identical(lie.over, page)) lie,
  ]);

  /// [page] is disposed of: nothing here names it any more.
  void forget(P page) {
    lift(page);
    final below = _under.remove(page);
    for (final MapEntry(key: above, value: under) in _under.entries.toList()) {
      if (!identical(under, page)) continue;
      below == null ? _under.remove(above) : _under[above] = below;
    }
    _told.remove(page)?.dispose();
    _lies = [
      for (final lie in _lies)
        if (!identical(lie.under, page)) lie,
    ];
  }

  void _write(List<({P over, R under})> lies) {
    _lies = lies;
    for (final MapEntry(key: page, value: told) in _told.entries.toList()) {
      final over = _over(page);
      if (!listEquals(over, told.value)) told.value = over;
      // Nothing tells of the end of a page that is no [P].
      if (page is! P && over.isEmpty) _told.remove(page);
    }
  }
}
