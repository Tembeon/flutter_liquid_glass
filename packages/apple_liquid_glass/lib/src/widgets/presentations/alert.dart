import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_field.dart'
    show GlassTextFieldBorderStyle;
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/popover.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/alert.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/alert_look.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/alert_view.dart';

enum _Role { normal, cancel, destructive }

/// The look of alerts and action sheets; a null field leaves it to the theme's
/// style, then the default.
///
/// Fidelity. Measured on an iPhone 16 Pro, iOS 27: the defaults (alerts
/// passport, "Alert").
///
/// See also:
///
///  * [showGlassAlert] and [showGlassActionSheet], which wear it.
@immutable
class GlassAlertStyle extends GlassStyle<GlassAlertStyle>
    with _$GlassAlertStyle {
  /// Creates a style.
  const GlassAlertStyle({
    this.titleTextStyle,
    this.messageTextStyle,
    this.actionTextStyle,
    this.actionColor,
    this.destructiveActionColor,
    this.defaultActionColor,
    this.actionFillColor,
    this.defaultActionFillColor,
  });

  /// The theme's [GlassAlertStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassAlertStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassAlertStyle>(context);

  /// The title, over the default 17 points in label, semibold above a
  /// message.
  final TextStyle? titleTextStyle;

  /// The message, over the default 15 points in secondaryLabel under a
  /// title, or the title's default (17 points in label) without one.
  final TextStyle? messageTextStyle;

  /// The action labels, over the default 17 points, medium; an alert
  /// measures [Text] labels in it to choose a row of two buttons over a
  /// column.
  final TextStyle? actionTextStyle;

  /// The label of an action; label by default.
  final Color? actionColor;

  /// The label of a destructive action; systemRed by default.
  final Color? destructiveActionColor;

  /// The label of the default action; by default the color that reads on
  /// [defaultActionFillColor], as a prominent glass button's label
  /// ([GlassThemeData.primaryContrastingColor], not measured on an
  /// alert).
  final Color? defaultActionColor;

  /// The capsule behind an action; tertiarySystemFill by default.
  final Color? actionFillColor;

  /// The capsule behind the default action; the theme's primary color,
  /// then systemBlue, by default.
  final Color? defaultActionFillColor;
}

/// One button of an alert or an action sheet.
///
/// UIKit: `UIAlertAction`. SwiftUI: a `Button` in `alert` or
/// `confirmationDialog`. Flutter: `CupertinoDialogAction`.
///
/// See also:
///
///  * [showGlassAlert] and [showGlassActionSheet], which take them.
@immutable
class GlassAlertAction {
  /// Creates an action showing [child].
  const GlassAlertAction({
    required this.child,
    this.onPressed,
    this.isDefaultAction = false,
    this.enabled = true,
    this.enabledListenable,
  }) : _role = _Role.normal;

  /// Creates the action that cancels: it goes first in a row of two buttons
  /// and last in a column, and Escape, Back and a screen reader's dismiss
  /// choose it.
  const GlassAlertAction.cancel({
    required this.child,
    this.onPressed,
    this.isDefaultAction = false,
    this.enabled = true,
    this.enabledListenable,
  }) : _role = _Role.cancel;

  /// Creates an action that destroys data: its label is red.
  const GlassAlertAction.destructive({
    required this.child,
    this.onPressed,
    this.isDefaultAction = false,
    this.enabled = true,
    this.enabledListenable,
  }) : _role = _Role.destructive;

  /// The button's label.
  final Widget child;

  /// Called once the alert has gone after the user chose this action, as
  /// UIKit calls an action's handler after the dismissal.
  final VoidCallback? onPressed;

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
  final ValueListenable<bool>? enabledListenable;

  /// Whether the button takes taps now.
  bool get isEnabled => enabledListenable?.value ?? enabled;

  final _Role _role;

  /// Whether this action cancels.
  bool get isCancel => _role == _Role.cancel;

  /// Whether this action destroys data.
  bool get isDestructive => _role == _Role.destructive;
}

/// A text field of an alert: one row of the group of fields under the
/// message.
///
/// UIKit: `UIAlertController.addTextField(configurationHandler:)`.
/// SwiftUI: a `TextField` or `SecureField` in `alert`. Flutter: none.
///
/// See also:
///
///  * [showGlassAlert], which shows the fields.
///  * `GlassTextField`, a text field outside an alert.
@immutable
class GlassAlertTextField {
  /// Creates a field.
  const GlassAlertTextField({
    this.controller,
    this.placeholder,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.semanticLabel,
  });

  /// The text, or null for the field's own.
  final TextEditingController? controller;

  /// What the empty field shows, and what accessibility reads after its
  /// value; null for nothing.
  final String? placeholder;

  /// Whether the text shows as dots, as a password does.
  final bool obscureText;

  /// The keyboard, or null for text.
  final TextInputType? keyboardType;

  /// The keyboard's action key, or null for the platform's default.
  final TextInputAction? textInputAction;

  /// How the keyboard capitalizes what the user types.
  final TextCapitalization textCapitalization;

  /// Whether the keyboard corrects what the user types.
  final bool autocorrect;

  /// Whether the keyboard suggests words.
  final bool enableSuggestions;

  /// What the platform's autofill may fill the field with, or null.
  final Iterable<String>? autofillHints;

  /// What the field passes its text through as the user edits it.
  final List<TextInputFormatter>? inputFormatters;

  /// Called with the text as the user edits it.
  final ValueChanged<String>? onChanged;

  /// Called with the text when the user submits it from the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// What accessibility reads for the field, or null for its placeholder.
  final String? semanticLabel;
}

/// Shows an iOS 27 alert and completes with the action chosen, or null
/// when it was closed without one.
///
/// UIKit: `UIAlertController` with the alert style. SwiftUI: `alert`.
/// Flutter: `showCupertinoDialog` with a `CupertinoAlertDialog`.
///
/// Pass a [title], an optional [message] and the [actions]: a
/// [GlassAlertAction] for each button, [GlassAlertAction.cancel] for the
/// one that cancels and [GlassAlertAction.destructive] for one that
/// destroys data. Each action's `onPressed` runs once the alert has gone.
/// [style] changes its colors. The [context] needs a [Navigator] above it,
/// as any `WidgetsApp` gives; with [level] at its default the alert covers
/// the whole app, bars and tabs included.
///
/// ```dart
/// Future<void> confirmDelete(BuildContext context) async {
///   await showGlassAlert(
///     context,
///     title: const Text('Delete the note?'),
///     message: const Text('This cannot be undone.'),
///     actions: [
///       const GlassAlertAction.cancel(child: Text('Cancel')),
///       GlassAlertAction.destructive(
///         child: const Text('Delete'),
///         onPressed: () => debugPrint('deleted'),
///       ),
///     ],
///   );
/// }
/// ```
///
/// The platter is a `GlassSurface`: liquid glass on the liquid renderer,
/// blurred and lit glass on the fake renderer, and a translucent fill with
/// a hairline rim and a soft shadow on the flat renderer. The alert sits
/// on the outermost navigator, so it draws with the renderer of a
/// `GlassScope` above that navigator, such as one in `WidgetsApp.builder`,
/// and flat with none.
///
/// A platter 320 points wide with corners of 34 holds the [title], the
/// [message] and the [actions], two side by side when their labels fit
/// and a column otherwise, over a black dimming at 20 percent. It presents
/// by fading in with the dimming while it shrinks from 1.199 times its
/// size, and leaves by fading, on one critically damped spring of response
/// 0.275 s; under Reduce Motion it presents at its size. A finger slides
/// between the buttons and chooses the one it lifts from, lifting the
/// whole platter as a glass button lifts. Each button is a focus stop:
/// the default action has the focus when the alert opens, Tab and the
/// arrows move between the buttons, and Return and Space choose the
/// focused one.
/// Escape, Back (Android's predictive back fading the alert with the
/// gesture) and a screen reader's dismiss choose the cancel action;
/// without one they do nothing, and neither does a tap outside. Screen
/// readers hear an alert dialog named by the title, or the message
/// without one, or [GlassLocalizations.alertLabel]. `routeSettings` names
/// the alert's route, as `showDialog`'s does. `onDismissed` runs once the
/// alert has gone, after the chosen action's `onPressed`, as the completion
/// of UIKit's dismissal does, also when the app closed it with
/// `Navigator.pop`. [glassAlertRoute] is the route it pushes.
///
/// On a view that a hinge or fold splits, the alert stands on the part
/// closest to [anchorPoint], in global coordinates, or on the part at the
/// start of the reading direction without it, as `showCupertinoDialog`
/// places a dialog.
///
/// While the alert is up, the tint of everything under it is grey: the
/// grey of its luminance at 0.8 of its alpha, switched in as the alert is
/// halfway in and out as it is halfway out, as iOS dims a window's tint
/// under an alert; the alert's own colors stay.
///
/// Fidelity. From UIKit's code, checked on an iPhone 16 Pro: the presenting
/// spring and the 1.199 scale (alerts passport, "Alert"). Measured: the
/// platter's size, layout and dimming (alerts passport, "Alert") and, on the
/// iOS 27.2 simulator, the grey tint under the alert (colors passport, "Tint
/// dimming"). NEAR: the default action's label on a light accent takes the
/// prominent glass button's white or black, not measured on an alert.
///
/// See also:
///
///  * [showGlassActionSheet], for a choice that comes from a control.
///  * [glassAlertRoute], the route it pushes.
///  * [GlassAlertAction], its buttons.
///  * `showCupertinoDialog`, Flutter's way to the same.
Future<GlassAlertAction?> showGlassAlert(
  BuildContext context, {
  Widget? title,
  Widget? message,
  List<GlassAlertTextField> textFields = const [],
  List<GlassAlertAction> actions = const [],
  GlassAlertStyle? style,
  Offset? anchorPoint,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  PresentationLevel level = PresentationLevel.window,
}) => showPresentation(
  context,
  glassAlertRoute(
    context,
    title: title,
    message: message,
    textFields: textFields,
    actions: actions,
    style: style,
    anchorPoint: anchorPoint,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  ),
  level: level,
);

/// The route [showGlassAlert] pushes, for a navigator that restores it:
/// build it in the static builder `Navigator.restorablePush` takes, and the
/// alert comes back after the app is restarted.
///
/// ```dart
/// @pragma('vm:entry-point')
/// static Route<GlassAlertAction> _confirm(
///   BuildContext context,
///   Object? arguments,
/// ) => glassAlertRoute(
///   context,
///   title: const Text('Delete the note?'),
///   actions: const [
///     GlassAlertAction.cancel(child: Text('Cancel')),
///     GlassAlertAction.destructive(child: Text('Delete')),
///   ],
/// );
///
/// Navigator.restorablePush(context, _confirm);
/// ```
///
/// Its parameters are [showGlassAlert]'s, and the alert is presented from
/// the navigator it is pushed on; the actions' handlers and the text fields'
/// controllers given in the static builder come back with it, not what was
/// typed into a field before the restart.
///
/// See also:
///
///  * [showGlassAlert], which pushes it.
///  * [glassActionSheetRoute], the route of an action sheet.
PresentationRoute<GlassAlertAction> glassAlertRoute(
  BuildContext context, {
  Widget? title,
  Widget? message,
  List<GlassAlertTextField> textFields = const [],
  List<GlassAlertAction> actions = const [],
  GlassAlertStyle? style,
  Offset? anchorPoint,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) => PresentationRoute(
  settings: routeSettings,
  presentation: _alert(
    title: title,
    message: message,
    textFields: textFields,
    actions: actions,
    style: style,
    actionSheet: false,
    strings: GlassLocalizations.of(context),
    dimming: GlassColors.dimmingOpacityOf(
      GlassTraits.of(context).brightness,
    ),
    anchorPoint: anchorPoint,
    onDismissed: onDismissed,
  ),
);

/// Shows an iOS 27 action sheet and completes with the action chosen, or
/// null when it was closed without one.
///
/// UIKit: `UIAlertController` with the action sheet style. SwiftUI:
/// `confirmationDialog`. Flutter: `showCupertinoModalPopup` with a
/// `CupertinoActionSheet`.
///
/// With a source, [anchor] (a context inside the control that summoned
/// it, laid out) or [anchorRect] (in global coordinates), the action sheet
/// is a glass popover 240 points wide next to the source, as iOS 27
/// presents one on an iPhone: it grows out of its arrow's tip and shrinks
/// back into it (see [showGlassPopover]), does not lift under a finger and
/// leaves the cancel action out, which a tap outside chooses. Without a
/// source an action sheet is an alert whose actions stand in a column with
/// the cancel action last; a tap outside chooses the cancel action, or
/// closes it without one, and screen readers find the dimming as
/// [GlassLocalizations.actionSheetDismissLabel]. The keys and screen
/// readers reach its buttons as an alert's. On a view that a hinge or fold
/// splits, it stands on the part of its source, or without one, of
/// [anchorPoint] as [showGlassAlert] places an alert. `routeSettings` names
/// its route, as `showDialog`'s does.
/// `onDismissed` runs once it has gone, after the chosen action's
/// `onPressed`, as [showGlassAlert]'s does. [glassActionSheetRoute] is the
/// route it pushes.
///
/// Fidelity. Measured on iOS 27: the popover's 240 points (alerts passport,
/// "Action sheet popover").
///
/// See also:
///
///  * [showGlassAlert], for a message the user answers.
///  * [glassActionSheetRoute], the route it pushes.
///  * [showGlassPopover], a popover of any content.
Future<GlassAlertAction?> showGlassActionSheet(
  BuildContext context, {
  Widget? title,
  Widget? message,
  List<GlassAlertAction> actions = const [],
  BuildContext? anchor,
  Rect? anchorRect,
  GlassAlertStyle? style,
  Offset? anchorPoint,
  Set<PopoverArrowDirection> permittedArrowDirections =
      PopoverArrowDirection.any,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  PresentationLevel level = PresentationLevel.window,
}) => showPresentation(
  context,
  glassActionSheetRoute(
    context,
    title: title,
    message: message,
    actions: actions,
    anchor: anchor,
    anchorRect: anchorRect,
    style: style,
    anchorPoint: anchorPoint,
    permittedArrowDirections: permittedArrowDirections,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  ),
  level: level,
);

/// The route [showGlassActionSheet] pushes, for a navigator that restores
/// it: build it in the static builder `Navigator.restorablePush` takes, as
/// [glassAlertRoute] is built, and the action sheet comes back after the app
/// is restarted.
///
/// Its parameters are [showGlassActionSheet]'s, and the action sheet is
/// presented from the navigator it is pushed on. The static builder has only
/// the navigator's context, so a restored action sheet with a source points
/// at an [anchorRect] passed in its arguments rather than at an [anchor], as
/// [glassPopoverRoute] shows.
///
/// See also:
///
///  * [showGlassActionSheet], which pushes it.
///  * [glassAlertRoute], the route of an alert.
PresentationRoute<GlassAlertAction> glassActionSheetRoute(
  BuildContext context, {
  Widget? title,
  Widget? message,
  List<GlassAlertAction> actions = const [],
  BuildContext? anchor,
  Rect? anchorRect,
  GlassAlertStyle? style,
  Offset? anchorPoint,
  Set<PopoverArrowDirection> permittedArrowDirections =
      PopoverArrowDirection.any,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) => PresentationRoute(
  settings: routeSettings,
  presentation: _alert(
    title: title,
    message: message,
    actions: actions,
    style: style,
    actionSheet: true,
    strings: GlassLocalizations.of(context),
    dimming: GlassColors.dimmingOpacityOf(
      GlassTraits.of(context).brightness,
    ),
    anchorRect: anchor == null && anchorRect == null
        ? null
        : popoverSource(
            anchor: anchor,
            anchorRect: anchorRect,
            caller: 'showGlassActionSheet',
          ),
    anchorPoint: anchorPoint,
    permitted: permittedArrowDirections,
    onDismissed: onDismissed,
  ),
);

Presentation<GlassAlertAction, PresentedProgress> _alert({
  required Widget? title,
  required Widget? message,
  required List<GlassAlertAction> actions,
  required GlassAlertStyle? style,
  required bool actionSheet,
  required GlassLocalizations strings,
  required double dimming,
  List<GlassAlertTextField> textFields = const [],
  Rect? anchorRect,
  Offset? anchorPoint,
  Set<PopoverArrowDirection> permitted = PopoverArrowDirection.any,
  VoidCallback? onDismissed,
}) {
  final cancel = _cancelOf(actions);
  // An alert without a cancel action waits for one of its buttons, and one
  // whose cancel action is disabled waits until it is enabled (its view
  // holds the pop back); an action sheet always closes on Escape, Back and
  // a screen reader's dismiss, with its cancel action or none.
  final closable = actionSheet || cancel != null;
  return Presentation(
    motion: (environment) => anchorRect == null
        ? AlertMotion(clock: environment.clock)
        : PopoverMotion(clock: environment.clock),
    builder: (context, motion) => GlassTheme.unoccluded(
      child: _AlertView(
        motion: motion,
        title: title,
        message: message,
        textFields: textFields,
        actions: actions,
        style: style,
        actionSheet: actionSheet,
        anchorRect: anchorRect,
        anchorPoint: anchorPoint,
        permitted: permitted,
      ),
    ),
    dismiss: DismissPolicy({
      if (actionSheet) DismissTrigger.outsideTap,
      ...closable ? DismissPolicy.modal.triggers : {DismissTrigger.interaction},
    }),
    dim: anchorRect == null
        ? (motion) => dimming * (motion as AlertMotion).dimming
        : null,
    dismissResult: cancel,
    onDismissed: (action) {
      if (action == null || action.isEnabled) action?.onPressed?.call();
      onDismissed?.call();
    },
    semanticsLabel:
        glassLabelTextOf(title) ??
        glassLabelTextOf(message) ??
        strings.alertLabel,
    // As Flutter's CupertinoActionSheet: a sheet of choices is a dialog,
    // only an alert interrupts.
    semanticsRole: actionSheet
        ? SemanticsRole.dialog
        : SemanticsRole.alertDialog,
    barrierLabel: actionSheet ? strings.actionSheetDismissLabel : null,
  );
}

GlassAlertAction? _cancelOf(List<GlassAlertAction> actions) {
  for (final action in actions) {
    if (action.isCancel) return action;
  }
  return null;
}

List<GlassAlertAction> _ordered(
  List<GlassAlertAction> actions, {
  required bool row,
  required bool popover,
}) {
  final cancel = [
    for (final a in actions)
      if (a.isCancel) a,
  ];
  final rest = [
    for (final a in actions)
      if (!a.isCancel) a,
  ];
  if (popover) return rest;
  return row ? [...cancel, ...rest] : [...rest, ...cancel];
}

extension on TextStyle {
  TextStyle resolvedColor(BuildContext context) => switch (color) {
    final color? => copyWith(color: GlassDynamicColor.resolve(color, context)),
    null => this,
  };
}

class _AlertView extends StatefulWidget {
  const _AlertView({
    required this.motion,
    required this.title,
    required this.message,
    required this.textFields,
    required this.actions,
    required this.style,
    required this.actionSheet,
    required this.anchorRect,
    required this.anchorPoint,
    this.permitted = PopoverArrowDirection.any,
  });

  // An AlertMotion, or a PopoverMotion for an action sheet with a source.
  final PresentedProgress motion;
  final Widget? title;
  final Widget? message;
  final List<GlassAlertTextField> textFields;
  final List<GlassAlertAction> actions;
  final GlassAlertStyle? style;
  final bool actionSheet;
  final Rect? anchorRect;
  final Offset? anchorPoint;
  final Set<PopoverArrowDirection> permitted;

  @override
  State<_AlertView> createState() => _AlertViewState();
}
