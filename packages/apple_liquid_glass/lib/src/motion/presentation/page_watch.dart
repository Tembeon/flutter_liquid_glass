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
final class PageWatch(ModalRoute<Object?> page) {
  /// Watches [page] from now on.
  ///
  /// One that goes already is left out: what stands in it by then is there for
  /// the page that comes, as a bar they share is.
  this {
    _add(page);
    var navigator = page.navigator;
    while (navigator != null) {
      final inside = navigator.context;
      navigator = inside.findAncestorStateOfType<NavigatorState>();
      // A page behind a dialog is not found, and what stands in it goes once
      // it is covered.
      final top = navigator == null ? null : topRouteOf(navigator);
      if (top is ModalRoute<Object?> && _holds(top, inside)) _add(top);
    }
  }

  final List<ModalRoute<Object?>> _pages = [];

  /// Whether one of the pages goes, or has gone.
  bool get leaves => _pages.any(_goes);

  void _add(ModalRoute<Object?> page) {
    if (!_goes(page)) _pages.add(page);
  }

  static bool _goes(ModalRoute<Object?> page) {
    final navigator = page.navigator;
    if (navigator == null || !page.isActive) return true;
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
