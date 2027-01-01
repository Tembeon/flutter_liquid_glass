import 'package:apple_liquid_glass/src/motion/presentation/shell.dart'
    show topRouteOf;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Tells whether a page has started to go since, popped or under another page
/// that came over it, or one of the pages around the navigators it stands in.
///
/// It is asked, as nothing tells what stands in a page of a page that comes
/// over it: the page below hears of one that takes it along only
/// (`ModalRoute.secondaryAnimation`), and not of a `PresentationPageRoute`.
@internal
final class PageWatch._() {
  /// Watches [page] from now on.
  ///
  /// One that goes already is left out: what stands in it by then is there for
  /// the page that comes, as a bar they share is.
  factory PageWatch(ModalRoute<Object?> page) {
    final watch = PageWatch._().._add(page);
    if (page.navigator case final navigator?) {
      watch._addAround(navigator.context);
    }
    return watch;
  }

  /// Watches the page [place] stands in from now on, which is on top of its
  /// navigator.
  factory PageWatch.around(BuildContext place) =>
      PageWatch._().._addAround(place);

  final List<ModalRoute<Object?>> _pages = [];

  // Whether what comes over each of the pages comes below an overlay, as it was
  // found with the place in the page.
  final Map<ModalRoute<Object?>, bool> _below = {};

  /// Whether one of the pages goes, or has gone.
  bool get leaves => _pages.any(_goes);

  /// Whether a page has come over one of the pages in a navigator below
  /// [overlay], so that what shows there from [place] shows over it.
  ///
  /// Not where [place] is not drawn in the page, as that of a bar over all
  /// pages.
  bool comesUnder(RenderObject overlay, {required RenderObject? place}) =>
      _pages.any(
        (page) =>
            (_below[page] ??= _isBelow(page, overlay, place)) &&
            _isCovered(page),
      );

  static bool _isBelow(
    ModalRoute<Object?> page,
    RenderObject overlay,
    RenderObject? place,
  ) {
    var at = place;
    bool rises(RenderObject? to) {
      while (at != null && !identical(at, to)) {
        at = at!.parent;
      }
      return at != null;
    }

    return rises(page.subtreeContext?.findRenderObject()) &&
        rises(page.navigator?.overlay?.context.findRenderObject()) &&
        !identical(at, overlay) &&
        rises(overlay);
  }

  static bool _isCovered(ModalRoute<Object?> page) {
    final navigator = page.navigator;
    if (navigator == null || page.isCurrent) return false;
    final top = topRouteOf(navigator);
    if (top == null || !isPushed(top)) return false;
    // Where the page was popped, the one it uncovers is on top.
    return switch (page.animation?.status) {
      AnimationStatus.reverse || AnimationStatus.dismissed =>
        top is ModalRoute && top.animation?.status == AnimationStatus.forward,
      _ => true,
    };
  }

  void _add(ModalRoute<Object?> page) {
    if (!_goes(page)) _pages.add(page);
  }

  void _addAround(BuildContext place) {
    var inside = place;
    var navigator = inside.findAncestorStateOfType<NavigatorState>();
    while (navigator != null) {
      // A page behind a dialog is not found, and what stands in it goes once
      // it is covered.
      final top = topRouteOf(navigator);
      if (top is ModalRoute<Object?> && _holds(top, inside)) _add(top);
      inside = navigator.context;
      navigator = inside.findAncestorStateOfType<NavigatorState>();
    }
  }

  static bool _goes(ModalRoute<Object?> page) {
    final navigator = page.navigator;
    if (navigator == null || !page.isActive) return true;
    // Dismissed under what shows from it, where nothing pops it.
    if (page.animation?.status == AnimationStatus.reverse) return true;
    return !page.isCurrent && topRouteOf(navigator) is PageRoute;
  }

  static bool _holds(ModalRoute<Object?> page, BuildContext inside) {
    final content = page.subtreeContext;
    var holds = false;
    inside.visitAncestorElements((element) {
      holds = identical(element, content);
      return !holds;
    });
    return holds;
  }
}

/// Whether [route] is the next page of its navigator, as one that slides in
/// from the side, and not a route presented over the page: a sheet, an alert, a
/// page the one below shows through or one that fills the screen for a while
/// ([PageRoute.fullscreenDialog]).
@internal
bool isPushed(Route<Object?> route) =>
    route is PageRoute<Object?> && route.opaque && !route.fullscreenDialog;

/// Asks, after each frame that is drawn while something shows, whether the
/// place it shows from goes.
@internal
final class PlaceFollower({
  /// Whether it still shows.
  required final ValueGetter<bool> _shows,

  /// Whether its place goes, or whatever else is waited for has come.
  required final ValueGetter<bool> _goes,

  /// Called once, as its place goes.
  required final VoidCallback _leaves,
}) {
  bool _asks = false;

  /// Asks from the next frame on.
  void follow() {
    if (_asks) return;
    _asks = true;
    // After the frame: the one a page starts to go in shows it still in place,
    // and both move from the next on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asks = false;
      if (!_shows()) return;
      _goes() ? _leaves() : follow();
    });
  }
}
