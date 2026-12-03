import 'package:flutter/widgets.dart';

/// The edit menu of a text input: UIKit's own, which Flutter shows on iOS
/// (`SystemContextMenu`), so Paste asks nothing and the system's actions
/// come with it.
///
/// UIKit: `UIEditMenuInteraction`, the menu a text input shows. Flutter:
/// `SystemContextMenu`, given to a `contextMenuBuilder`.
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
/// show (off iOS, before iOS 16, or on a read-only input) nothing does.
///
/// See also:
///
///  * `GlassTextField`, which takes it as its context menu.
///  * [SystemContextMenu], Flutter's menu it shows.
class GlassEditMenu extends StatelessWidget {
  /// The edit menu of [editableTextState], with [buttonItems] or, when
  /// null, the input's own items.
  const GlassEditMenu.editableText({
    required this.editableTextState,
    this.buttonItems,
    super.key,
  });

  /// The input whose selection the menu points at.
  final EditableTextState editableTextState;

  /// The actions, in order: Cut, Copy, Paste, Select All, Look Up, Search Web,
  /// Share and Live Text as the system's own, any other with a label as an item
  /// of the app's; one without an action is left out, as the system menu shows
  /// no disabled item.
  ///
  /// Null shows the input's own items.
  final List<ContextMenuButtonItem>? buttonItems;

  /// Whether the system's edit menu can show for [editableTextState].
  static bool isShownFor(EditableTextState editableTextState) =>
      SystemContextMenu.isSupportedByField(editableTextState);

  @override
  Widget build(BuildContext context) {
    if (!isShownFor(editableTextState)) return const SizedBox.shrink();
    final items = buttonItems;
    return SystemContextMenu.editableText(
      editableTextState: editableTextState,
      items: items == null
          ? null
          : [
              for (final item in items)
                if (_systemItemOf(item) case final system?) system,
            ],
    );
  }

  static IOSSystemContextMenuItem? _systemItemOf(ContextMenuButtonItem item) {
    final pressed = item.onPressed;
    if (pressed == null) return null;
    return switch (item.type) {
      ContextMenuButtonType.cut => const IOSSystemContextMenuItemCut(),
      ContextMenuButtonType.copy => const IOSSystemContextMenuItemCopy(),
      ContextMenuButtonType.paste => const IOSSystemContextMenuItemPaste(),
      ContextMenuButtonType.selectAll =>
        const IOSSystemContextMenuItemSelectAll(),
      ContextMenuButtonType.lookUp => const IOSSystemContextMenuItemLookUp(),
      ContextMenuButtonType.searchWeb =>
        const IOSSystemContextMenuItemSearchWeb(),
      ContextMenuButtonType.share => const IOSSystemContextMenuItemShare(),
      ContextMenuButtonType.liveTextInput =>
        const IOSSystemContextMenuItemLiveText(),
      _ => switch (item.label) {
        final label? => IOSSystemContextMenuItemCustom(
          title: label,
          onPressed: pressed,
        ),
        null => null,
      },
    };
  }
}
