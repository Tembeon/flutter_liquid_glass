part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// What Tab from the field reaches in results that hold nothing to focus, as a
// tab's page does.
class _ResultsFocus() extends FocusNode {
  this : super(debugLabel: 'GlassTabScaffold search page');

  @override
  bool get skipTraversal =>
      super.skipTraversal ||
      descendants.any(
        (node) =>
            node is! FocusScopeNode &&
            node.canRequestFocus &&
            !node.skipTraversal,
      );
}

// The focus scope of a tab or of the search. Tab goes on from its last
// control to the sidebar and the bars, as it does from a nested route's.
// A navigator asks its scope for the focus as it adds a page, whatever
// holds it: while a control outside the scope holds it, such as a sidebar
// row the keyboard selects tabs with, the tab built for it leaves it there.
class _TabFocus(
  String debugLabel,

  /// Called when what is in it takes the focus while the tab is hidden.
  final VoidCallback onTakenHidden,
) extends FocusScopeNode {
  this
    : super(
        debugLabel: debugLabel,
        traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
      ) {
    addListener(_changed);
  }

  @override
  void requestFocus([FocusNode? node]) {
    // A scope that takes no focus itself still hands it on to what is in it.
    if (node == null && (!canRequestFocus || _heldOutside != null)) return;
    super.requestFocus(node);
  }

  // The route of a page added marks itself, and this scope with it, as what
  // the scopes around it go on from: Tab would leave the control that holds
  // the focus for what comes after the whole tab.
  @override
  void setFirstFocus(FocusScopeNode scope) {
    final held = _heldOutside;
    super.setFirstFocus(scope);
    if (held != null && !_movesOn(held)) held.requestFocus();
  }

  // Whether the tab that [held] is in goes on from something else by now: a
  // page put over it in this frame has asked for the focus, and hears of it
  // after the frame.
  static bool _movesOn(FocusNode held) {
    var node = held;
    var moves = false;
    while (node is! _TabFocus) {
      final scope = node.enclosingScope;
      // Outside the tabs, as a sidebar's row is.
      if (scope == null) return false;
      moves = moves || !identical(scope.focusedChild, node);
      node = scope;
    }
    return moves;
  }

  // The control outside this scope that holds the focus.
  FocusNode? get _heldOutside {
    final held = FocusManager.instance.primaryFocus;
    return held == null ||
            held is FocusScopeNode ||
            held.ancestors.contains(this)
        ? null
        : held;
  }

  // After the scopes in it have handed the focus on, which they do as they
  // hear of it.
  void _changed() {
    if (canRequestFocus || !hasFocus) return;
    scheduleMicrotask(() {
      if (!canRequestFocus && hasFocus) onTakenHidden();
    });
  }

  void take() => super.requestFocus();

  // What lets go of the focus in a tab leaves it there, as it does in a page,
  // whose scope hands it on to the page: a second `unfocus` would take it out
  // to the page around the tabs, where Tab starts over from the sidebar.
  @override
  void unfocus({UnfocusDisposition disposition = UnfocusDisposition.scope}) {
    if (hasPrimaryFocus &&
        canRequestFocus &&
        disposition == UnfocusDisposition.scope) {
      return;
    }
    super.unfocus(disposition: disposition);
  }

  // The tab [shows], or is hidden. A hidden one takes no focus and Tab passes
  // over it: its pages put themselves first in the scopes over them as they
  // are built anew, where the window grows and they move beside their list,
  // and the next focus asked of those scopes went to them. What is in it
  // stays focusable, as a control tells semantics so for as long as it
  // stands.
  void turn({required bool shows}) {
    canRequestFocus = shows;
    descendantsAreTraversable = shows;
  }

  @override
  bool get descendantsAreFocusable => true;
}

// Selects a tab for [GlassSelectTabIntent] while it can be selected.
class _SelectTab(final _GlassTabScaffoldState _state)
    extends Action<GlassSelectTabIntent> {
  @override
  bool isEnabled(GlassSelectTabIntent intent) =>
      _state._tabFor(intent)?.enabled ?? false;

  @override
  void invoke(GlassSelectTabIntent intent) {
    if (_state._tabFor(intent) case final tab?) _state._show(tab.id);
  }
}

/// Selects a tab of the closest [GlassTabScaffold], as a tap on its bar or
/// its sidebar row does, but a selected tab stays as it is: the tab [tab],
/// or with [GlassSelectTabIntent.at] the tab at a position.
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
final class const GlassSelectTabIntent._({
  /// The id ([GlassTab.id]) of the tab a [GlassSelectTabIntent.new] selects;
  /// null in a [GlassSelectTabIntent.at].
  final String? tab,

  /// The position in [GlassTabScaffold.tabs] of the tab a
  /// [GlassSelectTabIntent.at] selects; null in a [GlassSelectTabIntent.new].
  final int? position,
}) extends Intent {
  /// Creates the intent of selecting the tab [tab].
  const GlassSelectTabIntent(String tab) : this._(tab: tab);

  /// Creates the intent of selecting the tab at [position] of the
  /// scaffold's tabs, as the number keys do.
  const GlassSelectTabIntent.at(int position) : this._(position: position);

  /// The number keys to the first nine tabs as an app on [platform] binds
  /// them, for [GlassTabScaffold.shortcuts]: command-1 to command-9 on iOS
  /// and macOS, control-1 to control-9 elsewhere, as browsers bind their
  /// tabs on Windows and Linux.
  ///
  /// Flutter: as `DefaultTextEditingShortcuts` binds its keys by
  /// [defaultTargetPlatform].
  static Map<ShortcutActivator, Intent> numberShortcutsFor(
    TargetPlatform platform,
  ) => switch (platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => _commandNumbers,
    _ => _controlNumbers,
  };

  static final _commandNumbers = _numbers(command: true);
  static final _controlNumbers = _numbers(command: false);

  static Map<ShortcutActivator, Intent> _numbers({required bool command}) => {
    for (final (i, key) in const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ].indexed)
      SingleActivator(key, meta: command, control: !command):
          GlassSelectTabIntent.at(i),
  };
}
