part of 'list.dart';

/// A row of an inset grouped list that turns something on and off.
///
/// UIKit: a cell with a `UISwitch` as its accessory view. SwiftUI: a `Toggle`
/// in a `Form`. Flutter: `SwitchListTile`.
///
/// ```dart
/// GlassListSection(
///   children: [
///     GlassSwitchRow(
///       title: const Text('Wi-Fi'),
///       value: wifi,
///       onChanged: (on) => setState(() => wifi = on),
///     ),
///   ],
/// )
/// ```
///
/// The row is a [GlassListRow] with a [GlassSwitch] among its accessories.
/// Assistive technologies read the two as one, a switch named by the [title]
/// and the [subtitle], and a tap of theirs anywhere on the row turns it. A
/// finger turns the switch alone, as in iOS's Settings and unlike
/// `SwitchListTile`: a tap on the title does nothing. With [onChanged] null the
/// title dims with the switch.
///
/// For more in the row, such as a detail or a tap of its own, write the
/// [GlassListRow] with a [GlassListAccessory.custom].
///
/// Fidelity. The row's and the switch's measures are [GlassListRow]'s and
/// [GlassSwitch]'s.
///
/// See also:
///
///  * [GlassSwitch], the switch in it.
///  * [GlassTextFieldRow], a row with a text field.
class const GlassSwitchRow({
  /// What the switch turns on, usually a [Text].
  required final Widget title,

  /// Whether the switch is on.
  required final bool value,

  /// Called with the new value when the user turns the switch; null disables
  /// the row.
  required final ValueChanged<bool>? onChanged,

  /// A second line below [title], or null for none.
  final Widget? subtitle,

  /// A symbol before the title, or null for none.
  final Widget? leading,

  /// Whether the row draws its separator, or null for its section's rule.
  final bool? showsSeparator,

  /// The row's look over its section's; the switch takes the theme's.
  final GlassListStyle? style,

  /// Where the switch writes its states, or null for its own.
  final WidgetStatesController? statesController,

  /// The switch's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the switch takes focus when it first appears.
  final bool autofocus = false,
  super.key,
}) extends StatelessWidget {
  /// Creates a row showing [value].
  this;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: GlassListRow(
      title: title,
      subtitle: subtitle,
      leading: leading,
      showsSeparator: showsSeparator,
      style: style,
      enabled: onChanged != null,
      accessories: [
        GlassListAccessory.custom(
          GlassSwitch(
            value: value,
            onChanged: onChanged,
            statesController: statesController,
            focusNode: focusNode,
            autofocus: autofocus,
          ),
        ),
      ],
    ),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<bool>('value', value))
      ..add(ObjectFlagProperty<ValueChanged<bool>>.has('onChanged', onChanged))
      ..add(
        DiagnosticsProperty<bool>(
          'showsSeparator',
          showsSeparator,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassListStyle>('style', style, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      );
  }
}
