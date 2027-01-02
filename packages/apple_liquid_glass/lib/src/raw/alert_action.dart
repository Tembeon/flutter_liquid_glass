import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One button of an alert or an action sheet, and the [value] it answers
/// with.
///
/// The answer of `showGlassAlert` and `showGlassActionSheet` is the [value]
/// of the action chosen, so all the actions of one alert have one type [T]. A
/// [GlassAlertCancel] and a [GlassAlertCommand] have no value and go beside
/// actions of any type.
///
/// UIKit: `UIAlertAction`. SwiftUI: a `Button` in `alert` or
/// `confirmationDialog`. Flutter: `CupertinoDialogAction`.
///
/// See also:
///
///  * `showGlassAlert` and `showGlassActionSheet`, which take them.
///  * `RawGlassAlertActions`, which gives them the input of an alert's buttons.
///  * [GlassAlertCancel], the way out.
///  * [GlassAlertCommand], a button that only acts.
@immutable
final class GlassAlertAction<T extends Object> {
  /// Creates an action showing [child] that answers with [value].
  const GlassAlertAction({
    required T this.value,
    required this.child,
    this.onPressed,
    this.destructive = false,
    this.isDefaultAction = false,
    this.enabled = true,
    this.enabledListenable,
    this.statesController,
    this.focusNode,
  }) : assert(
         enabledListenable == null || enabled,
         'An alert action with an enabledListenable is on and off as it '
         'says: leave enabled out.',
       );

  const GlassAlertAction._valueless({
    required this.child,
    this.onPressed,
    this.destructive = false,
    this.isDefaultAction = false,
    this.enabled = true,
    this.enabledListenable,
    this.statesController,
    this.focusNode,
  }) : assert(
         enabledListenable == null || enabled,
         'An alert action with an enabledListenable is on and off as it '
         'says: leave enabled out.',
       ),
       value = null;

  /// What the alert answers with when the user chooses this action; null for a
  /// [GlassAlertCancel] and a [GlassAlertCommand], which have no value.
  final T? value;

  /// The button's label.
  ///
  /// An alert of two actions measures a [Text] label, plain or rich, in the
  /// style's `GlassAlertStyle.actionTextStyle` at the text size setting, and
  /// sets the two buttons side by side when both labels fit half the
  /// platter. A label of another widget, or a [Text.rich] that holds a
  /// [WidgetSpan], has no width to measure, so its buttons stand in a
  /// column, as all do at the accessibility text sizes.
  ///
  /// A label too wide for its button shrinks on its one line, to 0.58 of its
  /// size, before it is cut; at the accessibility text sizes it wraps at its
  /// full size instead.
  final Widget child;

  /// Called once the alert has gone after the user chose this action, as
  /// UIKit calls an action's handler after the dismissal.
  ///
  /// The alert has answered with [value] by then: it answers as it starts to
  /// close.
  final VoidCallback? onPressed;

  /// Whether the action destroys data: its label is red.
  final bool destructive;

  /// Whether this is the preferred action: its button is filled with the
  /// accent color, its label semibold, and it takes the focus when the
  /// alert opens, so Return chooses it.
  final bool isDefaultAction;

  /// Whether the button takes taps; a disabled one keeps its fill and draws its
  /// label in tertiary label color, and a disabled default one loses its accent
  /// fill.
  ///
  /// Measured on an iPhone 16 Pro, iOS 27.0.1 (alerts passport, "Disabled
  /// actions").
  final bool enabled;

  /// Whether the button takes taps as it changes while the alert shows, in
  /// place of [enabled]: an OK that waits for a field's text (UIKit
  /// `isEnabled` set from a text field's handler).
  ///
  /// The listenable alone decides, so an action that passes one leaves
  /// [enabled] true.
  final ValueListenable<bool>? enabledListenable;

  /// The button's states as it shows, for the app to follow: pressed while a
  /// finger holds it, hovered, focused while focus shows, and disabled while
  /// it takes no taps.
  ///
  /// The alert writes it only when they change, and never disposes it.
  final WidgetStatesController? statesController;

  /// The node the button takes focus with; null for one of the alert's own.
  ///
  /// The alert never disposes it.
  final FocusNode? focusNode;

  /// Whether the button takes taps now.
  bool get isEnabled => enabledListenable?.value ?? enabled;

  /// Whether this action cancels: it is a [GlassAlertCancel].
  bool get isCancel => this is GlassAlertCancel;
}

/// The way out of an alert or an action sheet, which answers null.
///
/// It goes first in a row of two buttons and last in a column, and Escape,
/// Back and a screen reader's dismiss choose it. It is also the one button of
/// an alert that only tells something, its OK.
///
/// UIKit: a `UIAlertAction` with the cancel style. SwiftUI: a `Button` with
/// the cancel role. Flutter: none.
///
/// See also:
///
///  * [GlassAlertAction], an action with a value.
final class const GlassAlertCancel({
  required super.child,
  super.onPressed,
  super.isDefaultAction,
  super.enabled,
  super.enabledListenable,
  super.statesController,
  super.focusNode,
}) extends GlassAlertAction<Never> {
  /// Creates the action that cancels.
  this : super._valueless();
}

/// A button of an alert or an action sheet that only acts: its [onPressed] runs
/// once the alert has gone, and the alert answers null, as it does when it is
/// cancelled.
///
/// See also:
///
///  * [GlassAlertAction], an action with a value, for code that waits for the
///    answer.
///  * [GlassAlertCancel], the way out.
final class const GlassAlertCommand({
  required VoidCallback super.onPressed,
  required super.child,
  super.destructive,
  super.isDefaultAction,
  super.enabled,
  super.enabledListenable,
  super.statesController,
  super.focusNode,
}) extends GlassAlertAction<Never> {
  /// Creates an action that runs [onPressed].
  this : super._valueless();
}
