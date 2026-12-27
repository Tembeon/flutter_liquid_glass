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
/// The pages [P] lie over one another and over other routes [R] of the
/// navigator, which they move alike.
@internal
final class PageCovers<P extends R, R extends Object>({
  /// Whether the navigator has a route: false once it was popped or the app
  /// took it out.
  required final bool Function(R route) isActive,

  /// Whether a route is up or comes in: false once it leaves, but true of one
  /// that the app took out and that waits under another.
  required final bool Function(R route) isShown,

  /// Whether a route is on the screen, where its motion moves it.
  required final bool Function(R route) isInSight,
}) {
  /// The record of a navigator with no pages yet.
  this;

  // Who lies over whom, the latest last. A page lies over the one that the
  // navigator told it of last, and over those the app took from there before,
  // which are drawn under it until it has come in.
  List<({P over, R under})> _lies = const [];

  // What is right under each as it was while that one was shown: one popped
  // since still stands there until it has gone.
  final Map<P, R> _under = {};

  final _told = Expando<ValueNotifier<List<P>>>();

  /// The pages over [route], the latest last.
  ValueListenable<List<P>> over(R route) =>
      _told[route] ??= ValueNotifier(_over(route));

  List<P> _over(R route) => [
    for (final lie in _lies)
      if (identical(lie.under, route)) lie.over,
  ];

  /// The navigator told [page] that [under] is right under it, or that no page
  /// known here is.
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
      under == null ? _under.remove(page) : _under[page] = under;
    }
    _write([
      for (final lie in _lies)
        if (!identical(lie.over, page) || !isActive(lie.under)) lie,
      if (covers) (over: page, under: under),
    ]);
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
    _told[page]?.dispose();
    _told[page] = null;
    _lies = [
      for (final lie in _lies)
        if (!identical(lie.under, page)) lie,
    ];
  }

  void _write(List<({P over, R under})> lies) {
    final unders = {
      for (final lie in _lies) lie.under,
      for (final lie in lies) lie.under,
    };
    _lies = lies;
    for (final under in unders) {
      final over = _over(under);
      final told = _told[under];
      if (told != null && !listEquals(over, told.value)) told.value = over;
    }
  }
}
