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
/// (`MatchedZoomScope`). A control leaves the [FocusNode] an app gave it to the
/// first build, which has it already, and keeps to one of its own
/// (`ControlFocus`).
///
/// The controls that build a widget of the app's twice have one around the
/// second build: a tab bar and a segmented control around what their lens
/// shows, a navigation bar around a large title in its row, `GlassContextMenu`
/// around the lifted copy of the held view, and a `MatchedZoomScope` around the
/// look of a zoom's source. A control or a presentation of your own that builds
/// a second one puts it in a copy itself, with [standsIn] where what it draws
/// is where the source is by then, as a card that is lifted.
///
/// A copy that is a picture, drawn for the eye alone, has an [ExcludeFocus]
/// beside its [IgnorePointer] and [ExcludeSemantics]: Tab would stop at a
/// control in it. A [Focus] of Flutter's own that is given a node takes it to
/// the copy, and the first build is without it from then on.
///
/// Flutter: [HeroMode], which leaves out the heroes in it.
class const MotionCopy({
  /// What is built a second time.
  required final Widget child,

  /// Whether [child] is a copy. False keeps the widget in the tree, and with it
  /// the state in [child], where a build turns into the only one; in a copy
  /// around this one [child] stays a copy.
  final bool enabled = true,

  /// Whether the copy has taken the place of what it copies, as a card that is
  /// lifted off its page: what is in [child] says where it is, as anywhere, and
  /// leaves to the first build only what one of the two can have.
  final bool standsIn = false,

  /// How much of a `MotionSource` in [child] shows in the copy while a
  /// presentation leases it, from 0 to 1; null for none, as in its other
  /// places.
  ///
  /// A copy that is lifted off its page goes back under what grows out of the
  /// source in its place, as `GlassContextMenu`'s does.
  final ValueListenable<double>? leasedShown,
  super.key,
}) extends StatelessWidget {
  /// Marks [child] as a copy.
  this;

  /// Whether [context] is in a copy that does not stand in for what it copies:
  /// what a control asks that shows a source in a `MotionSourceView` of its
  /// own, which has no geometry there.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MotionCopyScope>()?.isCopy ??
      false;

  @override
  Widget build(BuildContext context) => _MotionCopyScope(
    isCopy: (enabled && !standsIn) || of(context),
    isBuiltAgain: enabled || isBuiltAgain(context),
    leasedShown: enabled && leasedShown != null
        ? leasedShown
        : leasedShownIn(context),
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'not a copy'))
      ..add(FlagProperty('standsIn', value: standsIn, ifTrue: 'stands in'))
      ..add(
        DiagnosticsProperty<ValueListenable<double>>(
          'leasedShown',
          leasedShown,
          defaultValue: null,
        ),
      );
  }
}

/// Whether [context] is in a second build of what stands elsewhere, one that
/// stands in for it ([MotionCopy.standsIn]) included.
///
/// Without [listen] a state may ask as it is made, and hears of no change.
@internal
bool isBuiltAgain(BuildContext context, {bool listen = true}) =>
    (listen
            ? context.dependOnInheritedWidgetOfExactType<_MotionCopyScope>()
            : context.getInheritedWidgetOfExactType<_MotionCopyScope>())
        ?.isBuiltAgain ??
    false;

/// How much of a leased source shows where [context] is
/// ([MotionCopy.leasedShown]).
@internal
ValueListenable<double>? leasedShownIn(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_MotionCopyScope>()?.leasedShown;

class const _MotionCopyScope({
  required final bool isCopy,
  required final bool isBuiltAgain,
  required final ValueListenable<double>? leasedShown,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_MotionCopyScope oldWidget) =>
      isCopy != oldWidget.isCopy ||
      isBuiltAgain != oldWidget.isBuiltAgain ||
      !identical(leasedShown, oldWidget.leasedShown);
}
