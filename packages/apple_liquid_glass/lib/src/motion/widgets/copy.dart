import 'package:flutter/foundation.dart';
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
/// The controls that build a widget of the app's twice have one around the
/// second build: a tab bar and a segmented control around what their lens
/// shows, a navigation bar around a large title in its row, `GlassContextMenu`
/// around the copy of the held view under a preview of the app's own, and a
/// page or a sheet that zooms out of a source around that one's look. A control
/// or a presentation of your own that does so puts one there itself, unless
/// what it draws is where the source is by then, as a card that is lifted.
///
/// Flutter: [HeroMode], which leaves out the heroes in it.
class const MotionCopy({
  /// What is built a second time.
  required final Widget child,

  /// Whether [child] is a copy. False keeps the widget in the tree, and with it
  /// the state in [child], where a build turns into the only one; in a copy
  /// around this one [child] stays a copy.
  final bool enabled = true,
  super.key,
}) extends StatelessWidget {
  /// Marks [child] as a copy.
  this;

  /// Whether [context] is in a copy: what a control asks that shows a source in
  /// a `MotionSourceView` of its own, which has no geometry there.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MotionCopyScope>()?.isCopy ??
      false;

  @override
  Widget build(BuildContext context) =>
      _MotionCopyScope(isCopy: enabled || of(context), child: child);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      FlagProperty('enabled', value: enabled, ifFalse: 'not a copy'),
    );
  }
}

class const _MotionCopyScope({required final bool isCopy, required super.child})
    extends InheritedWidget {
  @override
  bool updateShouldNotify(_MotionCopyScope oldWidget) =>
      isCopy != oldWidget.isCopy;
}
