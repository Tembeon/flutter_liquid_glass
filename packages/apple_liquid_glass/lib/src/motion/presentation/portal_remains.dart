import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

// NEAR: how UIKit fades out what it shows over a view that is gone is not
// measured; this is the measured fade of a context menu that closes in place
// under Reduce Motion.
const _fade = Spring.response(0.35);

/// Takes what the element of [key] shows, which its place in the tree has just
/// let go of, onto [overlay], which is in the tree, as it stands, and fades it
/// out there on [clock]; false where it cannot, and it goes with its place.
///
/// Call it outside a build, in the frame it went in: later its elements are
/// gone.
///
/// What it holds is not built again: the scopes of its old place are not there
/// to read, and what an app put in may ask for one. A layout builder in it
/// builds as it is laid out, so content with one does not stay.
@internal
bool showPortalRemains({
  required OverlayState overlay,
  required GlobalKey key,
  required MotionClock clock,
}) {
  final shown = key.currentContext as Element?;
  if (shown == null) return false;
  // Of the element as it is now: any other widget would build it again.
  final content = shown.widget;
  final scope = shown.buildScope;
  var still = true;
  void look(Element element) {
    if (!identical(element.buildScope, scope)) still = false;
    if (still) element.visitChildren(look);
  }

  shown.visitChildren(look);
  if (!still) return false;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _Remains(
      clock: clock,
      onGone: () => entry
        ..remove()
        ..dispose(),
      child: content,
    ),
  );
  // The frame has built, so the overlay builds here, as a layout builder does.
  final element = overlay.context as Element;
  element.owner!.buildScope(element, () => overlay.insert(entry));
  // Nothing reads it here, so nothing would unlink its semantics from the node
  // of its old place, which it would be measured in.
  key.currentContext?.findRenderObject()?.clearSemantics();
  return true;
}

class const _Remains({
  required final MotionClock clock,
  required final VoidCallback onGone,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Remains> createState() => _RemainsState();
}

class _RemainsState() extends State<_Remains> {
  late final _opacity = MotionValue<double>(1, clock: widget.clock);
  late final VoidCallback _cancel;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final clock = widget.clock;
    _opacity.retarget(clock.now, 0, spring: _fade);
    _cancel = clock.schedule(_opacity.restTime()!, (_) {
      _gone = true;
      widget.onGone();
    });
  }

  @override
  void dispose() {
    _cancel();
    // The overlay it fades out in has gone first.
    if (!_gone) tellAppThrough(widget.onGone);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: MotionTransition(
        opacity: _opacity,
        child: _Still(child: widget.child),
      ),
    ),
  );
}

/// Shows its child as it was last built: nothing below it builds again.
class const _Still({required final Widget child}) extends StatelessWidget {
  @override
  StatelessElement createElement() => _StillElement(this);

  @override
  Widget build(BuildContext context) => child;
}

class _StillElement(super.widget) extends StatelessElement {
  // The scope of what is dirty below, which no one ever builds.
  final BuildScope _never = BuildScope();

  @override
  BuildScope get buildScope => _never;

  // It builds as its widget changes, and stands in that scope itself: marked by
  // a hot reload, it would wait there and be marked once more by the next.
  @override
  void markNeedsBuild() {}
}
