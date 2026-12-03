part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// The focus scope of a tab or of the search. Tab goes on from its last
// control to the sidebar and the bars, as it does from a nested route's.
// A navigator asks its scope for the focus as it adds a page, whatever
// holds it: while a control outside the scope holds it, such as a sidebar
// row the keyboard selects tabs with, the tab built for it leaves it there.
class _TabFocus extends FocusScopeNode {
  _TabFocus(String debugLabel)
    : super(
        debugLabel: debugLabel,
        traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
      );

  @override
  void requestFocus([FocusNode? node]) {
    final held = FocusManager.instance.primaryFocus;
    if (node == null &&
        held != null &&
        held is! FocusScopeNode &&
        !held.ancestors.contains(this)) {
      return;
    }
    super.requestFocus(node);
  }

  void take() => super.requestFocus();
}

// Selects a tab for [GlassSelectTabIntent] while it can be selected.
class _SelectTab extends Action<GlassSelectTabIntent> {
  _SelectTab(this._state);

  final _GlassTabScaffoldState _state;

  @override
  bool isEnabled(GlassSelectTabIntent intent) {
    final tabs = _state.widget.tabs;
    return intent.index >= 0 &&
        intent.index < tabs.length &&
        tabs[intent.index].enabled;
  }

  @override
  void invoke(GlassSelectTabIntent intent) => _state._show(intent.index);
}

/// Selects the tab at [index] of the closest [GlassTabScaffold], as a tap on
/// its bar or its sidebar row does, but a selected tab stays as it is.
///
/// UIKit: none; an app binds command-1 to command-9 itself. Flutter: an
/// [Intent] that [Shortcuts] map keys to.
///
/// The scaffold selects only a tab it has and that is enabled, and closes
/// its search first.
///
/// See also:
///
///  * [GlassToggleSidebarIntent], which shows and hides the sidebar.
///  * [GlassTabController], which holds the selected tab.
class GlassSelectTabIntent extends Intent {
  /// Creates the intent of selecting the tab at [index].
  const GlassSelectTabIntent(this.index);

  /// The position of the tab in [GlassTabScaffold.tabs].
  final int index;

  /// Command-1 to command-9 to the first nine tabs, as a desktop app binds
  /// them, for [GlassTabScaffold.shortcuts].
  static const Map<ShortcutActivator, Intent> numberShortcuts = {
    SingleActivator(LogicalKeyboardKey.digit1, meta: true):
        GlassSelectTabIntent(0),
    SingleActivator(LogicalKeyboardKey.digit2, meta: true):
        GlassSelectTabIntent(1),
    SingleActivator(LogicalKeyboardKey.digit3, meta: true):
        GlassSelectTabIntent(2),
    SingleActivator(LogicalKeyboardKey.digit4, meta: true):
        GlassSelectTabIntent(3),
    SingleActivator(LogicalKeyboardKey.digit5, meta: true):
        GlassSelectTabIntent(4),
    SingleActivator(LogicalKeyboardKey.digit6, meta: true):
        GlassSelectTabIntent(5),
    SingleActivator(LogicalKeyboardKey.digit7, meta: true):
        GlassSelectTabIntent(6),
    SingleActivator(LogicalKeyboardKey.digit8, meta: true):
        GlassSelectTabIntent(7),
    SingleActivator(LogicalKeyboardKey.digit9, meta: true):
        GlassSelectTabIntent(8),
  };
}
