part of 'bar.dart';

/// The live glass pages of a navigator, bottom to top, the order of their
/// overlay entries: the one place that works it out from what the navigator
/// tells and from the app's list of pages.
final class _BarPages(
  /// The navigator, or null for the one page of a bar outside any.
  final NavigatorState? navigator,
) extends Iterable<GlassPageBarLink> {
  final List<GlassPageBarLink> _pages = [];

  @override
  Iterator<GlassPageBarLink> get iterator => _pages.iterator;

  /// The topmost page, one on its way out included.
  GlassPageBarLink? get top => _pages.lastOrNull;

  /// The topmost page that has not been left.
  GlassPageBarLink? get live =>
      _pages.where((page) => !page._leaves).lastOrNull;

  /// The page the bars go to: the topmost, whatever stands over it that is
  /// not a page, as a dialog that pushed another one; none where a page
  /// without the host's bars covers it, or goes off it under another one that
  /// leaves.
  GlassPageBarLink? get heir {
    final live = this.live;
    return live == null || live._coveredByForeign || live._uncoversUnderAnother
        ? null
        : live;
  }

  /// The one page of a bar outside any navigator.
  void add(GlassPageBarLink link) => _pages.add(link);

  bool remove(GlassPageBarLink link) => _pages.remove(link);

  /// The navigator tells of [link]'s page as it comes.
  void put(GlassPageBarLink link) {
    _pages
      ..remove(link)
      ..insert(_placeOf(link), link);
    moved(link);
  }

  /// The navigator tells of [link]'s page as a route next to it changed; tells
  /// whether the pages are in another order.
  bool moved(GlassPageBarLink link) {
    if (_told == null) scheduleMicrotask(() => _told = null);
    _told = link;
    return _sort();
  }

  // The place of [link]'s page, which the navigator now tells of. In the app's
  // list of pages [_sort] finds it.
  int _placeOf(GlassPageBarLink link) {
    if (link.route?.isCurrent ?? true) return _pages.length;
    // The page over it, at most one route that is not a glass page between
    // them.
    final next = link._next;
    final over = next == null
        ? null
        : _pages.where((page) => identical(page.route, next)).firstOrNull ??
              _pages
                  .where((page) => identical(page._previous, next))
                  .firstOrNull;
    if (over != null) return _pages.indexOf(over);
    if (link._previous == null) return 0;
    if (link._below case final below? when _pages.contains(below)) {
      var at = _pages.indexOf(below) + 1;
      // Pages on their way out stay over it.
      while (at < _pages.length && !_pages[at]._stays) {
        at++;
      }
      return at;
    }
    // Under the page told of last, or under the one on top.
    final told = _told;
    if (told != null && _pages.contains(told)) return _pages.indexOf(told);
    final top = _pages.lastIndexWhere((page) => page._stays);
    return top < 0 || !(_pages[top].route?.isCurrent ?? true)
        ? _pages.length
        : top;
  }

  // The page the navigator told of last in the update it is in, which goes
  // through its routes from the top down: a page it tells of next lies under
  // that one, whatever routes that are not glass pages stand between them.
  GlassPageBarLink? _told;

  // Puts the pages in the order of the app's list of them, where it gives one:
  // in another order the navigator tells each page of the routes next to it,
  // from the top down, and says nothing to one whose neighbours stay the same.
  // A page that is not in the list, pushed or on its way out, stays over the
  // one it lies on. Tells whether the order is another one.
  bool _sort() {
    final list = navigator?.widget.pages ?? const [];
    if (list.isEmpty) return false;
    final places = Map<RouteSettings, int>.identity();
    for (final (i, page) in list.indexed) {
      places[page] = i;
    }
    var place = -1;
    final placed = [
      for (final page in _pages)
        (place: place = places[page.route?.settings] ?? place, page: page),
    ];
    mergeSort(placed, compare: (a, b) => a.place.compareTo(b.place));
    final sorted = [for (final (place: _, :page) in placed) page];
    if (listEquals(sorted, _pages)) return false;
    _pages.setAll(0, sorted);
    return true;
  }
}
