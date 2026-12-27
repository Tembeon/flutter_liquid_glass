import 'package:flutter/widgets.dart';

/// Marks [child] as a copy: a second build of what stands elsewhere, as a
/// presentation draws its source once more while that fades into something
/// else.
///
/// What is in it draws as anywhere, but says nothing of where it is. A
/// `MotionSourceBox` leaves that to the other views of its source, and hides
/// with them while a presentation leases it. A `Matched` takes no identity and
/// stays where it is laid out, but in a zoom, which places it
/// (`MatchedZoomScope`).
///
/// `GlassContextMenu` has one around the copy of the held view under a preview
/// of the app's own, and a page or a sheet that zooms out of a source around
/// that one's look. A presentation of your own that builds its source again
/// puts one there itself, unless what it draws is where the source is by then,
/// as a card that is lifted.
///
/// Flutter: [HeroMode], which leaves out the heroes in it.
class const MotionCopy({required super.child, super.key})
    extends InheritedWidget {
  /// Marks [child] as a copy.
  this;

  /// Whether [context] is in a copy: what a control asks that shows a source in
  /// a `MotionSourceView` of its own, which has no geometry there.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionCopy>() != null;

  @override
  bool updateShouldNotify(MotionCopy oldWidget) => false;
}
