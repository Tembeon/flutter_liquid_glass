import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:flutter/widgets.dart';

/// The edit menu of a text input, drawn by the platform: UIKit's own, which
/// Flutter shows on iOS (`SystemContextMenu`), so Paste asks nothing and the
/// system's actions come with it; on Android the floating text toolbar a
/// `TextView` shows, which names Cut, Copy, Paste and Select All in the
/// system's words.
///
/// UIKit: `UIEditMenuInteraction`, the menu a text input shows. Android:
/// `ActionMode.TYPE_FLOATING`. Flutter: `SystemContextMenu`, given to a
/// `contextMenuBuilder`.
///
/// ```dart
/// GlassTextField(
///   contextMenuBuilder: (context, editableTextState) =>
///       GlassEditMenu.editableText(
///         editableTextState: editableTextState,
///         buttonItems: [
///           ...editableTextState.contextMenuButtonItems,
///           ContextMenuButtonItem(label: 'Define', onPressed: define),
///         ],
///       ),
/// )
/// ```
///
/// The package draws no edit menu of its own: where the system's cannot
/// show (on iOS before 16 or on a read-only input, on the web and desktops)
/// nothing does.
///
/// See also:
///
///  * `GlassTextField`, which takes it as its context menu.
///  * [SystemContextMenu], Flutter's menu it shows.
class const GlassEditMenu.editableText({
  /// The input whose selection the menu points at.
  required final EditableTextState editableTextState,

  /// The actions, in order: on iOS Cut, Copy, Paste, Select All, Look Up,
  /// Search Web, Share and Live Text as the system's own, on Android the first
  /// four in the system's words and the others by their labels, and any other
  /// with a label as an item of the app's; one without an action is left out,
  /// as the system menus show no disabled item.
  ///
  /// Null shows the input's own items.
  final List<ContextMenuButtonItem>? buttonItems,
  super.key,
}) extends StatelessWidget {
  /// The edit menu of [editableTextState], with [buttonItems] or, when
  /// null, the input's own items.
  this;

  /// Whether the system's edit menu can show for [editableTextState].
  static bool isShownFor(EditableTextState editableTextState) =>
      PlatformEditMenu.isShownFor(editableTextState);

  @override
  Widget build(BuildContext context) => PlatformEditMenu.editableText(
    editableTextState: editableTextState,
    buttonItems: buttonItems,
  );
}
