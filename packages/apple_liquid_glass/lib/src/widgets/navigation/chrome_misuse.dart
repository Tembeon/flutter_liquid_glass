import 'package:apple_liquid_glass/src/foundation/misuse.dart';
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
  if (scaffold == null ||
      page is! RenderBox ||
      viewport == null ||
      position.axisDirection != AxisDirection.down) {
    return;
  }
  final (padding, inner) = _paddingsOf(viewport);
  if (padding.top == 0 && padding.horizontal == 0) return;
  final starts = _topIn(page, viewport) + padding.top;
  if (starts + inner >= barEnd - 0.5) return;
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

// The paddings around the first content of [viewport], one in another: what
// its slivers add up to, as one may keep the sides clear and the next the bars,
// and how much the first box adds at its top, as a [SafeArea] in a list does.
(EdgeInsets, double) _paddingsOf(RenderViewportBase viewport) {
  var padding = EdgeInsets.zero;
  var inner = 0.0;
  RenderObject? at = viewport.firstChild;
  while (true) {
    switch (at) {
      case RenderSliverEdgeInsetsPadding(:final resolvedPadding, :final child):
        padding += resolvedPadding ?? EdgeInsets.zero;
        at = child;
      case RenderProxySliver(:final child):
        at = child;
      case RenderSliverMainAxisGroup(:final firstChild):
        at = firstChild;
      case RenderSliverSingleBoxAdapter(:final child):
        at = child;
      case RenderSliverMultiBoxAdaptor(:final firstChild):
        at = firstChild;
      case RenderPadding(
        padding: final own,
        :final textDirection,
        :final child,
      ):
        inner += own.resolve(textDirection).top;
        at = child;
      case RenderProxyBox(:final child):
        at = child;
      default:
        return (padding, inner);
    }
  }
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
