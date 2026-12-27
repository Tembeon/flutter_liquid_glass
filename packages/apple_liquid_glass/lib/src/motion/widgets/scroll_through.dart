import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show internal;

/// Lays [overlay] over [child], and lets the scroll wheel and two fingers on a
/// trackpad through it to the scroll views in [child].
///
/// In a [Stack] a button over a list stops both: with the mouse pointer on
/// the button, the list does not scroll. Here the button keeps what is its
/// own, touches, clicks and hovering, and the list scrolls under it as it does
/// beside it.
///
/// ```dart
/// ScrollThrough(
///   overlay: Align(
///     alignment: Alignment.bottomRight,
///     child: JumpToLatest(onPressed: _jump),
///   ),
///   child: messages,
/// )
/// ```
///
/// It is as large as [child], and [overlay] fills it. Where [overlay] is not
/// hit, [child] hears everything.
///
/// See also:
///
///  * `GlassSectionIndex`, whose strip lies over its list so.
///  * `InputKind.wheel`, for a control that turns with the wheel itself: leave
///    that one in a [Stack], or the list scrolls along.
class const ScrollThrough({
  super.key,

  /// What lies on top, as a button in an [Align].
  required final Widget overlay,

  /// What lies under it and scrolls.
  required final Widget child,
}) extends StatelessWidget {
  /// Lays [overlay] over [child].
  this;

  @override
  Widget build(BuildContext context) => _ThroughStack(
    children: [
      child,
      Positioned.fill(child: overlay),
    ],
  );
}

class const _ThroughStack({super.children}) extends Stack {
  this : super(alignment: Alignment.topLeft, fit: StackFit.passthrough);

  @override
  RenderStack createRenderObject(BuildContext context) =>
      _RenderThroughStack(alignment: alignment, fit: fit);
}

class _RenderThroughStack({super.alignment, super.fit}) extends RenderStack {
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool hits(RenderBox child, BoxHitTestResult result) =>
        result.addWithPaintOffset(
          offset: (child.parentData! as StackParentData).offset,
          position: position,
          hitTest: (result, at) => child.hitTest(result, position: at),
        );
    if (!hits(lastChild!, result)) return hits(firstChild!, result);
    final under = BoxHitTestResult();
    hits(firstChild!, under);
    for (final entry in under.path) {
      result.add(HitTestEntry(ScrollThroughTarget(entry)));
    }
    return true;
  }
}

/// What a [ScrollThrough] was hit over, which hears only what scrolls.
@internal
final class ScrollThroughTarget(final HitTestEntry _under)
    implements HitTestTarget {
  /// What hears two fingers on a trackpad there.
  HitTestTarget get scrolled => switch (_under.target) {
    final ScrollThroughTarget through => through.scrolled,
    final target => target,
  };

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    switch (event) {
      case PointerSignalEvent() ||
          PointerPanZoomStartEvent() ||
          PointerPanZoomUpdateEvent() ||
          PointerPanZoomEndEvent():
        _under.target.handleEvent(
          event.transformed(_under.transform!.multiplied(event.transform!)),
          _under,
        );
      default:
    }
  }
}
