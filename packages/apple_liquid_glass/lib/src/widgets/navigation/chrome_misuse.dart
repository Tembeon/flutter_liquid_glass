import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// What a page's bars say in a debug build about a scroll view that does not
// work with them: it looks nearly right, and nothing else tells.

// The pages named so far, each kind of page once for each mistake.
final _told = <(String, String)>{};

void _tell(BuildContext context, String mistake, String message) {
  final page = debugBuiltBy(context);
  if (!_told.add((mistake, page))) return;
  debugPrint('apple_liquid_glass: $message The page is in $page.');
}

/// Makes the messages about scroll views come again.
@visibleForTesting
void debugForgetBarMistakes() => _told.clear();

/// Prints, once for a page, that the scroll view of [position] starts under
/// the bar that ends at [barEnd] down the page, because a `padding` of its own
/// replaced the one that keeps it clear.
///
/// No padding at all, or one above the content only, may be a page whose
/// picture runs up under the bar, and is not named.
@internal
void debugTellPaddedUnderBar(ScrollPosition position, double barEnd) {
  final context = position.context.notificationContext;
  if (context == null || !context.mounted) return;
  final scaffold = _scaffoldOf(context);
  final page = scaffold?.findRenderObject();
  final viewport = _viewportIn(context.findRenderObject());
  final content = viewport?.firstChild;
  if (scaffold == null ||
      page is! RenderBox ||
      viewport == null ||
      position.axisDirection != AxisDirection.down ||
      content is! RenderSliverEdgeInsetsPadding) {
    return;
  }
  final padding = content.resolvedPadding;
  if (padding == null || (padding.top == 0 && padding.horizontal == 0)) return;
  final starts = _topIn(page, viewport) + padding.top;
  if (starts >= barEnd - 0.5) return;
  _tell(
    scaffold,
    'padding',
    'a scroll view starts ${(barEnd - starts).round()} points up under the bar '
        'of its page, because its own padding, ${_plain(padding)}, replaces '
        'the one that keeps it clear of the bars and the keyboard. Add '
        "MediaQuery.paddingOf(context) to it, with the context of a Builder "
        'right around the scroll view.',
  );
}

/// Prints, once for a page, that the scroll view of [notification] scrolls
/// under the bar of [scaffold], which ends at [barEnd] down the page, and that
/// the bar does not follow it.
@internal
void debugTellUnfollowed(
  BuildContext scaffold,
  ScrollNotification notification,
  double barEnd,
) {
  final context = notification.context;
  if (notification.depth != 0 ||
      notification.metrics.axis != Axis.vertical ||
      context == null ||
      !context.mounted ||
      context.findAncestorWidgetOfExactType<GlassContentScroll>() != null) {
    return;
  }
  final page = scaffold.findRenderObject();
  final viewport = _viewportIn(context.findRenderObject());
  if (page is! RenderBox ||
      viewport == null ||
      _topIn(page, viewport) >= barEnd - 0.5) {
    return;
  }
  _tell(
    scaffold,
    'unfollowed',
    'a scroll view moves under the navigation bar of a GlassPageScaffold, and '
        'the bar does not follow it: a large title stays large, and nothing '
        'keeps the bar readable. Put the scroll view in a '
        'GlassContentScroll.',
  );
}

BuildContext? _scaffoldOf(BuildContext context) {
  BuildContext? scaffold;
  context.visitAncestorElements((element) {
    if (element.widget is! GlassPageScaffold) return true;
    scaffold = element;
    return false;
  });
  return scaffold;
}

double _topIn(RenderBox page, RenderBox box) =>
    box.localToGlobal(Offset.zero, ancestor: page).dy;

RenderViewportBase? _viewportIn(RenderObject? object) {
  if (object is RenderViewportBase?) return object;
  RenderViewportBase? found;
  object.visitChildren((child) => found ??= _viewportIn(child));
  return found;
}

String _plain(EdgeInsets padding) {
  final sides = [padding.left, padding.top, padding.right, padding.bottom];
  return 'EdgeInsets.fromLTRB(${sides.map(debugFormatDouble).join(', ')})';
}
