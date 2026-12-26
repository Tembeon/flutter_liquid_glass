import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The message a tooltip names its child with, for a control under it that
/// reads it as its own tooltip: a glass button's semantics node is its own,
/// and a tooltip around it would name a node the screen reader passes by.
///
/// `GlassTooltip` puts one around its child; a tooltip of an app's own does
/// the same for the raw controls under it. A control that mixes in
/// [RawGlassTooltipClaim], such as `RawGlassButton` or `RawGlassSelector`,
/// takes the message and counts itself in [claims] while it stands under the
/// scope; the tooltip names nothing itself while any does.
///
/// See also:
///
///  * `GlassTooltip`, which puts one around its child.
///  * [RawGlassTooltipClaim], what a control mixes in to take the message.
final class const RawGlassTooltipScope({
  /// The tooltip's message.
  required final String message,

  /// How many controls under the scope read [message] as their own.
  required final ValueNotifier<int> claims,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Gives [message] to the controls of [child], counted in [claims].
  this;

  /// The scope around [context], or null.
  static RawGlassTooltipScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RawGlassTooltipScope>();

  @override
  bool updateShouldNotify(RawGlassTooltipScope oldWidget) =>
      message != oldWidget.message || !identical(claims, oldWidget.claims);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('message', message))
      ..add(DiagnosticsProperty<ValueListenable<int>>('claims', claims));
  }
}

/// Takes the message of the [RawGlassTooltipScope] around a control as its own,
/// counted while it stands there.
///
/// A control with a semantics node of its own mixes it in and puts
/// [tooltip] on that node, so a screen reader reads the message on the
/// control it names; the tooltip then names nothing itself. A control
/// whose node is its tooltip's, one that makes none, needs none.
///
/// See also:
///
///  * [RawGlassTooltipScope], whose message it takes.
///  * `RawGlassButton`, `RawGlassListRow`, `RawGlassSelector`,
///    `RawGlassSwitch`, `RawGlassSlider` and `GlassMenuAnchor`, which claim it.
mixin RawGlassTooltipClaim<T extends StatefulWidget> on State<T> {
  ValueNotifier<int>? _claims;
  String? _tooltip;

  /// The message of the tooltip around the control, or null.
  String? get tooltip => _tooltip;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = RawGlassTooltipScope.maybeOf(context);
    _tooltip = scope?.message;
    final claims = scope?.claims;
    if (identical(claims, _claims)) return;
    _claims?.value -= 1;
    _claims = claims;
    claims?.value += 1;
  }

  // As it leaves the tree: what is told of a claim may be gone by the time
  // this is disposed of, where a menu shows its content past its own place.
  @override
  void deactivate() {
    _claims?.value -= 1;
    _claims = null;
    super.deactivate();
  }
}
