import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The edit menu of a field: which one it is, with what, and whether it is up.
@internal
final class TextMenu() {
  /// The menu of one field.
  this;

  // One goes from the tree as another comes in its place.
  int _built = 0;

  /// Whether the menu is up.
  bool get isUp => _built > 0;

  ({EditableTextContextMenuBuilder? given, bool readOnly, bool obscured})?
  _shows;
  late EditableTextContextMenuBuilder _builder;

  /// What `EditableText` builds its menu with in [context]: [given], or the
  /// platform's own where that is null; null where none can show.
  ///
  /// It is the same until the field takes other items: Flutter builds a menu
  /// that is up anew for another builder alone, and one that opened before the
  /// field turned read-only or [obscured] would go on offering Cut.
  EditableTextContextMenuBuilder? builderOf(
    BuildContext context, {
    required EditableTextContextMenuBuilder? given,
    required bool readOnly,
    required bool obscured,
  }) {
    // The menu stands in an overlay.
    if (Overlay.maybeOf(context) == null ||
        given == null && !PlatformEditMenu.isSupported(context)) {
      return null;
    }
    final shows = (given: given, readOnly: readOnly, obscured: obscured);
    if (shows == _shows) return _builder;
    _shows = shows;
    return _builder = (context, state) => _Menu(this, state, given);
  }
}

class const _Menu(
  final TextMenu owner,
  final EditableTextState text,
  final EditableTextContextMenuBuilder? given,
) extends StatefulWidget {
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState() extends State<_Menu> {
  late final TextMenu _owner = widget.owner;
  // Where the text stood as the menu was placed, and at the last frame.
  late Offset? _placed = _place();
  late Offset? _last = _placed;

  @override
  void initState() {
    super.initState();
    _owner._built++;
    _follow();
  }

  @override
  void dispose() {
    _owner._built--;
    super.dispose();
  }

  // The menu of a field without the focus would act on what nobody sees
  // selected, and UIKit's stands over an input alone. The focus may go while a
  // finger selects, and Flutter shows the menu as that finger lifts all the
  // same.
  bool get _isEdited => widget.text.widget.focusNode.hasFocus;

  Offset? _place() {
    final render = widget.text.mounted ? widget.text.renderEditable : null;
    if (render == null || !render.attached || !render.hasSize) return null;
    final place = render.localToGlobal(Offset.zero);
    return place.isFinite ? place : null;
  }

  // The menu lies in an overlay, or is the platform's: a field that a sheet,
  // the keyboard or a page moves leaves it behind, and it goes after the field
  // once that rests, as iOS shows its menu anew for each place.
  void _follow() {
    // After the frame: the field is laid out where it stands then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final place = _place();
      if (place == null || !_isEdited) {
        // A list keeps a field that is edited and scrolled away.
        if (widget.text.mounted) widget.text.hideToolbar(false);
      } else if (place != _placed) {
        if (place == _last) {
          setState(() => _placed = place);
        } else {
          WidgetsBinding.instance.scheduleFrame();
        }
      }
      _last = place;
      _follow();
    });
  }

  @override
  Widget build(BuildContext context) => _isEdited
      ? widget.given?.call(context, widget.text) ??
            PlatformEditMenu.editableText(editableTextState: widget.text)
      : const SizedBox.shrink();
}
