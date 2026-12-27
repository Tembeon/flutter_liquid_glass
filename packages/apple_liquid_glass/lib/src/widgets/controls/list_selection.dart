part of 'list.dart';

/// Selects the list rows below it as a list on a desktop does: by click, by
/// the arrow keys and by typing, one or many.
///
/// UIKit: `UICollectionView.allowsMultipleSelection` with
/// `selectionFollowsFocus`. SwiftUI: `List(selection:)` with a pointer and a
/// keyboard. Flutter: none.
///
/// Every [GlassListRow] below it whose id is one of [ids] selects as it is
/// tapped, in place of its own `onPressed`, and fills while [controller] holds
/// its id; a row that is not to be selected stays out of [ids]:
///
///  * A click selects the row alone. With Command (Control outside of Apple's
///    platforms) it adds the row or takes it out, with Shift it selects from
///    the row clicked last to this one, and with both it adds that range.
///  * The arrows, Home, End, Page Up and Page Down move the selection and
///    scroll to it; with Shift they stretch it. Command-A (Control-A) selects
///    all, and Escape goes from several rows back to one. Outside of Apple's
///    platforms Control with one of the keys that move leaves the selection
///    and moves the ring alone, and Control-Space selects or deselects the row
///    it stands on, as lists do there.
///  * Letters go to the next row whose [labelOf] starts with them, a space
///    inside of a name included.
///  * Return, a double click and a screen reader's action "Open"
///    ([GlassLocalizations.openLabel]) call [onPrimaryAction].
///  * Space picks up the row the ring stands on where a `MotionDragSource`
///    holds it, or a `SliverMotionDragList`, to carry it by keys.
///
/// The list is one Tab stop, however many rows it has: the focus is the
/// list's, and the ring stands on the row the keys move from. A control
/// inside a row, such as a switch, keeps a stop of its own.
///
/// With a [GlassListContextMenu] around it a menu opened on a selected
/// row acts on the whole selection, and one opened on another row on that row,
/// which a secondary click selects first outside of Apple's platforms. The
/// context menu key and Shift+F10 open the menu of the row the ring stands on,
/// or its swipe actions (`GlassSwipeActions`) where it has no menu, and the
/// keys of the menu's items (`GlassMenuItem.shortcut`) run them for the
/// selection while the list has the focus, before those of the list: an item
/// that shows Return or Space has it.
///
/// Only the rows whose look changes are built as the selection does. Rows in
/// a [GlassListEditing] that is editing follow the editing instead.
///
/// ```dart
/// static const _plants = ['Fern', 'Fig', 'Jade'];
///
/// final selection = GlassListSelectionController<String>();
///
/// @override
/// Widget build(BuildContext context) => GlassListSelection<String>(
///   controller: selection,
///   ids: _plants,
///   labelOf: (plant) => plant,
///   onPrimaryAction: (chosen) => debugPrint('open $chosen'),
///   child: CustomScrollView(
///     slivers: [
///       GlassSliverListSection(
///         layout: GlassListLayout.plain,
///         ids: _plants,
///         itemCount: _plants.length,
///         itemBuilder: (context, index) =>
///             GlassListRow(title: Text(_plants[index])),
///       ),
///     ],
///   ),
/// );
/// ```
///
/// Fidelity. Not measured: the keys and the clicks are those of each
/// platform's own lists, and what Escape does is this package's.
///
/// See also:
///
///  * [GlassListEditing], which selects by a ring in front of each row, for a
///    finger.
///  * [GlassListContextMenu], whose menus act on the selection.
class const GlassListSelection<T extends Object>({
  /// The ids of the selected rows.
  ///
  /// The controller is the app's: this never disposes it. An id the app takes
  /// out of [ids] stays selected until the app deselects it.
  required final GlassListSelectionController<T> controller,

  /// The ids of all rows that can be selected, in the order they show, those
  /// scrolled out of view and those of every section included.
  required final List<T> ids,

  /// The list, with its scroll view.
  required final Widget child,

  /// What typed letters are matched with, usually the title of the row of an
  /// id; null for a list that does not answer letters.
  final String Function(T id)? labelOf,

  /// Called with the selection on Return, on a double click and by the action
  /// "Open" of a screen reader; null leaves them alone.
  final ValueChanged<Set<T>>? onPrimaryAction,

  /// Whether more than one row can be selected at a time.
  final bool multiple = true,

  /// The list's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the list takes the focus when it first appears.
  final bool autofocus = false,
  super.key,
}) extends StatefulWidget {
  /// Selects the rows of [ids] below it in [controller].
  this;

  @override
  State<GlassListSelection<T>> createState() => _GlassListSelectionState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<GlassListSelectionController<T>>(
          'controller',
          controller,
        ),
      )
      ..add(IntProperty('ids', ids.length))
      ..add(ObjectFlagProperty<Object>.has('labelOf', labelOf))
      ..add(
        ObjectFlagProperty<ValueChanged<Set<T>>>.has(
          'onPrimaryAction',
          onPrimaryAction,
        ),
      )
      ..add(FlagProperty('multiple', value: multiple, ifFalse: 'single'))
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('autofocus', value: autofocus, ifTrue: 'autofocus'));
  }
}

// How a row looks to a selection around it: what a change is told by.
typedef _RowPick = ({bool selected, bool ringed, Set<Object?>? chosen});

class _GlassListSelectionState<T extends Object>()
    extends State<GlassListSelection<T>>
    with ControlFocus<GlassListSelection<T>> {
  @override
  FocusNode? get givenFocusNode => widget.focusNode;

  @override
  FocusNode createFocusNode() => FocusNode(debugLabel: 'GlassListSelection');

  bool _autofocused = false;

  final Set<_GlassListRowState> _rows = {};

  // The row the keys move from, and the one a range starts at.
  T? _lead;
  T? _anchor;

  // Where the lead stood last: the keys go on from there once its row has
  // left the list, as after a delete.
  int _leadIndex = -1;

  // Whether the selection that changes is this state's own word, not the app's.
  bool _writes = false;

  // The click a second one makes a double click of.
  T? _clicked;
  double _clickedAt = double.negativeInfinity;

  // The row to scroll to, and how often it was looked for: a row out of view
  // has no place until the list has scrolled near it.
  T? _sought;
  int _seeks = 0;

  static bool get _apple => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    _places.take(widget.ids);
    widget.controller
      .._list = this
      ..addListener(_changed);
    KeyboardUse.changes.addListener(_tellRows);
    _follow();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_autofocused && widget.autofocus) {
      FocusScope.of(context).autofocus(focusNode);
    }
    _autofocused = true;
  }

  @override
  void didUpdateWidget(GlassListSelection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _places.take(widget.ids);
    if (oldWidget.controller != widget.controller) {
      _letGo(oldWidget.controller);
      widget.controller
        .._list = this
        ..addListener(_changed);
      _follow();
      _tellRows();
    }
    if (_lead case final lead? when _indexOf(lead) < 0) _lead = null;
    if (_anchor case final anchor? when _indexOf(anchor) < 0) {
      _anchor = null;
    }
    // The rows of a list that loads come after what is selected in it.
    final chosen = widget.controller.value;
    if (_lead == null && chosen.any((id) => _indexOf(id) >= 0)) _follow();
  }

  @override
  void dispose() {
    _letGo(widget.controller);
    KeyboardUse.changes.removeListener(_tellRows);
    super.dispose();
  }

  void _letGo(GlassListSelectionController<T> controller) {
    controller.removeListener(_changed);
    if (identical(controller._list, this)) controller._list = null;
  }

  // The app selected: the keys go on from a row it selected alone.
  void _follow() {
    final chosen = widget.controller.value;
    if (_writes || chosen.length != 1) return;
    _leadTo(chosen.first);
    _anchor = chosen.first;
  }

  void _changed() {
    _follow();
    _tellRows();
    if (_MenuScope.standsOver(context)) setState(() {});
  }

  Map<ShortcutActivator, Intent> _menuKeys(BuildContext context) {
    final menus = _MenuScope.maybeOf(context)?.menu;
    final chosen = widget.controller.value;
    return menus == null || chosen.isEmpty
        ? const {}
        : menuShortcuts(menus._entries(context, chosen));
  }

  void _tellRows() {
    for (final row in _rows.toList()) {
      row._selectionChanged(this);
    }
  }

  void _write(Set<T> chosen) {
    final selection = widget.controller;
    if (setEquals(selection.value, chosen)) return _tellRows();
    _writes = true;
    selection.value = chosen;
    _writes = false;
  }

  // The ids, and where each of them stands.
  final ListOrder<T> _places = ListOrder();

  int _indexOf(T id) => _places[id] ?? -1;

  bool takes(Object? id) => id is T && _indexOf(id) >= 0;

  // Whether [id] could be one of the ids, and what those are.
  bool canHave(Object id) => id is T;
  Type get idType => T;

  _RowPick pickOf(Object? id, {required bool menu}) {
    final selected = widget.controller.value.contains(id);
    return (
      selected: selected,
      ringed: id == _lead && focusNode.hasPrimaryFocus && KeyboardUse.inUse,
      chosen: menu && selected ? widget.controller.value : null,
    );
  }

  // A row's tap: a click, a finger's, or a screen reader's.
  void tapped(Object id, double t) {
    if (id is! T) return;
    focusNode.requestFocus();
    final again =
        id == _clicked &&
        t - _clickedAt <= kDoubleTapTimeout.inMicroseconds / 1e6;
    final shift = KeyboardUse.extendsSelection;
    final command = KeyboardUse.togglesSelection;
    if (again && !shift && !command) {
      _clicked = null;
      return _act();
    }
    _clicked = id;
    _clickedAt = t;
    if (shift && widget.multiple) {
      _stretch(id, adds: command);
    } else if (command) {
      _toggle(id);
    } else {
      _only(id);
    }
  }

  /// Whether a row can be opened, which a screen reader does by an action: it
  /// has no second click.
  bool get opens => widget.onPrimaryAction != null;

  // A screen reader opens a row.
  void opened(Object id) {
    if (id is! T) return;
    if (!widget.controller.value.contains(id)) _only(id);
    _act();
  }

  // The menu of a row has opened on it.
  void menuOpened(Object id) {
    if (_apple || id is! T) return;
    // The menu gives the keys back to what had them as it opened.
    focusNode.requestFocus();
    if (!widget.controller.value.contains(id)) _only(id);
  }

  void _act() {
    final chosen = widget.controller.value;
    if (chosen.isEmpty) return;
    tellApp(() => widget.onPrimaryAction?.call(chosen));
  }

  void _leadTo(T id) {
    _lead = id;
    _leadIndex = _indexOf(id);
  }

  void _only(T id) {
    _leadTo(id);
    _anchor = id;
    _write({id});
  }

  void _toggle(T id) {
    final chosen = widget.controller.value;
    _leadTo(id);
    _anchor = id;
    _write(
      chosen.contains(id)
          ? ({...chosen}..remove(id))
          : {if (widget.multiple) ...chosen, id},
    );
  }

  void _stretch(T id, {bool adds = false}) {
    final from = switch (_anchor) {
      null => -1,
      final anchor => _indexOf(anchor),
    };
    final to = _indexOf(id);
    if (from < 0 || to < 0) return _only(id);
    _leadTo(id);
    _write({
      if (adds) ...widget.controller.value,
      ...widget.ids.getRange(math.min(from, to), math.max(from, to) + 1),
    });
  }

  // Where a key that moves takes the lead, by its place among the ids.
  int _placeAfter(_ListKey key) {
    final last = widget.ids.length - 1;
    final at = switch (_lead) {
      null => -1,
      final lead => _indexOf(lead),
    };
    // The row after one that has left is the one in its place.
    final gone = at < 0 && _leadIndex >= 0;
    final from = gone ? _leadIndex : at;
    final to = switch (key) {
      _ListKey.next => gone ? from : from + 1,
      _ListKey.previous => from < 0 ? last : from - 1,
      _ListKey.pageDown => math.max(from, 0) + _page(),
      _ListKey.pageUp => math.max(from, 0) - _page(),
      _ListKey.last => last,
      _ => 0,
    };
    return to.clamp(0, last);
  }

  bool _answers(_ListKeyIntent intent) {
    if (!focusNode.hasPrimaryFocus || widget.ids.isEmpty) return false;
    return switch (intent.key) {
      _ListKey.act => widget.onPrimaryAction != null,
      _ListKey.toggle => _lead != null,
      _ListKey.all => widget.multiple,
      _ListKey.one => widget.controller.value.length > 1,
      _ => true,
    };
  }

  void _answer(_ListKeyIntent intent) {
    switch (intent.key) {
      case _ListKey.act:
        _act();
      case _ListKey.toggle:
        _toggle(_lead!);
      case _ListKey.all:
        _write(widget.ids.toSet());
      case _ListKey.one:
        // All may be selected with no row the keys were at: the first is, then.
        final chosen = widget.controller.value;
        _only(
          _lead ??
              widget.ids.firstWhere(
                chosen.contains,
                orElse: () => widget.ids.first,
              ),
        );
      case _ListKey.next ||
          _ListKey.previous ||
          _ListKey.first ||
          _ListKey.last ||
          _ListKey.pageDown ||
          _ListKey.pageUp:
        if (intent.moves) return _step(intent.key, extend: intent.extend);
        final id = widget.ids[_placeAfter(intent.key)];
        _leadTo(id);
        _tellRows();
        _seek(id);
    }
  }

  // Moves the selection where [key] goes, and the list to it.
  void _step(_ListKey key, {required bool extend}) {
    if (widget.ids.isEmpty) return;
    final id = widget.ids[_placeAfter(key)];
    extend && widget.multiple ? _stretch(id) : _only(id);
    _seek(id);
  }

  late final TypeSelection _typing = TypeSelection(
    count: () => widget.ids.length,
    nameOf: (index) => widget.labelOf!(widget.ids[index]),
  );

  bool _type(String character, double time) {
    if (widget.labelOf == null || widget.ids.isEmpty) return false;
    final from = switch (_lead) {
      null => -1,
      final lead => _indexOf(lead),
    };
    if (_typing.type(character, time, from: from) case final to?) {
      final id = widget.ids[to];
      _only(id);
      _seek(id);
    }
    return true;
  }

  // Before a space is the key that picks a row up or that of an item of the
  // menu.
  bool _typesSpace(double time) =>
      widget.labelOf != null && _typing.takesSpace(time);

  // The rows that are laid out, each with its place in the viewport of the
  // list and that viewport.
  Iterable<({T id, RenderBox box})> get _laidOut sync* {
    for (final row in _rows) {
      final id = row._pickedId;
      if (id is! T) continue;
      if (row.context.findRenderObject() case final RenderBox box
          when box.attached && box.hasSize) {
        yield (id: id, box: box);
      }
    }
  }

  // How many rows Page Up and Page Down go: those that fit between the bars,
  // less one that stays in sight.
  int _page() {
    var count = 0;
    var height = 0.0;
    double? room;
    for (final (id: _, :box) in _laidOut) {
      count++;
      height += box.size.height;
      room ??= switch (RenderAbstractViewport.maybeOf(box)) {
        final RenderBox viewport => viewport.size.height,
        _ => null,
      };
    }
    if (count == 0 || room == null || height <= 0) return 1;
    final covered = RevealInsets.of(_rows.first.context);
    return math.max(
      1,
      ((room - covered.vertical) / (height / count)).floor() - 1,
    );
  }

  void _seek(T id) {
    _sought = id;
    _seeks = 0;
    _reveal();
  }

  // Scrolls the row that is sought clear of the bars, by as little as that
  // takes. One the list has not laid out is sought by how many rows lie between
  // the nearest it has and the end of the content, a frame at a time: the
  // headers and the footers of sections between them count.
  void _reveal() {
    final id = _sought;
    if (id == null || !mounted) return;
    final rows = _laidOut.toList();
    final row = rows.where((row) => row.id == id).firstOrNull;
    if (row != null) {
      _sought = null;
      return _show(row.box, _indexOf(id));
    }
    final to = _indexOf(id);
    if (to < 0 || rows.isEmpty || _seeks++ > 8) {
      _sought = null;
      return;
    }
    ({int index, RenderBox box})? nearest;
    for (final (:id, :box) in rows) {
      final index = _indexOf(id);
      if (nearest == null || (index - to).abs() < (nearest.index - to).abs()) {
        nearest = (index: index, box: box);
      }
    }
    final viewport = RenderAbstractViewport.maybeOf(nearest!.box);
    final position = Scrollable.maybeOf(_rows.first.context)?.position;
    if (viewport == null || position == null) {
      _sought = null;
      return;
    }
    final last = widget.ids.length - 1;
    final from = viewport.getOffsetToReveal(nearest.box, 0).offset;
    final (rowsLeft, left) = to > nearest.index
        ? (
            last + 1 - nearest.index,
            position.maxScrollExtent + position.viewportDimension - from,
          )
        : (nearest.index, from - position.minScrollExtent);
    final offset = from + (to - nearest.index) * left / rowsLeft;
    position.jumpTo(
      to == last
          ? position.maxScrollExtent
          : clampDouble(
              offset,
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
    );
    WidgetsBinding.instance.ensureVisualUpdate();
    // After the frame: the scroll already stands at the row, by the room
    // a row takes, and only what that is off is corrected.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _reveal(),
      debugLabel: 'GlassListSelection.reveal',
    );
  }

  void _show(RenderBox box, int index) {
    final position = Scrollable.maybeOf(_rows.first.context)?.position;
    if (position == null) return;
    final covered = RevealInsets.of(_rows.first.context);
    double nearest(double from) =>
        revealOffsetOf(position, box, covered: covered, from: from);
    final ScrollPosition(minScrollExtent: start, maxScrollExtent: end) =
        position;
    final to = switch (index) {
      // The ends of the list bring what stands before and after the rows, such
      // as a large title, where the row still shows.
      0 when nearest(start) == start => start,
      final at when at == widget.ids.length - 1 && nearest(end) == end => end,
      _ => nearest(position.pixels),
    };
    if (to != position.pixels) position.jumpTo(to);
  }

  _GlassListRowState? get _leadRow => _lead == null
      ? null
      : _rows.where((row) => row._pickedId == _lead).firstOrNull;

  @override
  Widget build(BuildContext context) {
    assert(
      debugCheckDistinct(
        widget.ids,
        owner: 'GlassListSelection',
        whose: 'rows',
        called: 'id',
        because: 'The keys go from row to row by their ids.',
      ),
      'the ids of the rows differ',
    );
    return _build(context);
  }

  Widget _build(BuildContext context) => _SelectionScope(
    selection: this,
    ids: widget.ids,
    opens: opens,
    child: InputCommands(
      // The keys of the menu's items are of what is selected now, and come
      // before the list's own: a key does what the menu says beside it.
      shortcuts: {
        ..._menuKeys(context),
        ..._apple ? _appleKeys : _otherKeys,
      },
      actions: {
        MenuItemIntent: _MenuItemAction(this),
        _ListKeyIntent: _ListKeyAction(this),
        MotionPickUpIntent: _PickUpLead(this),
        ContextMenuIntent: CallbackAction<ContextMenuIntent>(
          onInvoke: (_) {
            final row = _leadRow;
            final menu = row?._pickMenu?..open();
            if (row != null && !(menu?.isOpen ?? false)) {
              openSwipedRow(row.context);
            }
            return null;
          },
        ),
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (_) => _tellRows(),
        child: TypeSelectFocus(
          focusNode: focusNode,
          onType: _type,
          takesSpace: _typesSpace,
          child: MotionDragScope(
            look: MotionDragScope.of(context),
            takesFocus: false,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

// What a key asks of the list: to move the row the keys are at, or to change
// the selection there.
enum const _ListKey([
  // The key that moves so; null for what does not move.
  final LogicalKeyboardKey? key,
]) {
  next(LogicalKeyboardKey.arrowDown),
  previous(LogicalKeyboardKey.arrowUp),
  first(LogicalKeyboardKey.home),
  last(LogicalKeyboardKey.end),
  pageDown(LogicalKeyboardKey.pageDown),
  pageUp(LogicalKeyboardKey.pageUp),
  act,
  toggle,
  all,
  one,
}

class const _ListKeyIntent(
  final _ListKey key, {

  // Whether the selection stretches to where the key goes.
  final bool extend = false,

  // Whether the selection moves along.
  final bool moves = true,
}) extends Intent;

class _ListKeyAction(final _GlassListSelectionState<Object> _list)
    extends Action<_ListKeyIntent> {
  @override
  bool isEnabled(_ListKeyIntent intent) => _list._answers(intent);

  @override
  void invoke(_ListKeyIntent intent) => _list._answer(intent);
}

// The keys of an item of the rows' menu, for the rows that are selected.
class _MenuItemAction(final _GlassListSelectionState<Object> _list)
    extends Action<MenuItemIntent> {
  @override
  bool isEnabled(MenuItemIntent intent) => _list.focusNode.hasPrimaryFocus;

  @override
  void invoke(MenuItemIntent intent) {
    if (intent.item.onPressed case final onPressed?) tellApp(onPressed);
  }
}

// Space picks up the row the keys are at, which its drag source carries with
// the rest of the selection, or not.
class _PickUpLead(final _GlassListSelectionState<Object> _list)
    extends Action<MotionPickUpIntent> {
  static const _lift = MotionPickUpIntent(fromWithin: true);

  BuildContext? get _source {
    if (!_list.focusNode.hasPrimaryFocus) return null;
    final row = _list._leadRow;
    if (row == null) return null;
    final own = Actions.maybeFind<MotionPickUpIntent>(row.context);
    final lifts = switch (own) {
      null => false,
      ContextAction<MotionPickUpIntent>() => own.isEnabled(_lift, row.context),
      _ => !identical(own, this) && own.isEnabled(_lift),
    };
    return lifts ? row.context : null;
  }

  @override
  bool isEnabled(MotionPickUpIntent intent) => _source != null;

  @override
  void invoke(MotionPickUpIntent intent) {
    if (_source case final source?) Actions.maybeInvoke(source, _lift);
  }
}

Map<ShortcutActivator, Intent> _listKeys({required bool apple}) => {
  ...ContextMenuIntent.defaultShortcuts,
  ...MotionPickUpIntent.defaultShortcuts,
  for (final way in _ListKey.values)
    if (way.key case final key?) ...{
      SingleActivator(key): _ListKeyIntent(way),
      SingleActivator(key, shift: true): _ListKeyIntent(way, extend: true),
      if (!apple)
        SingleActivator(key, control: true): _ListKeyIntent(way, moves: false),
    },
  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter])
    SingleActivator(key, includeRepeats: false): const _ListKeyIntent(.act),
  if (!apple)
    const SingleActivator(
      LogicalKeyboardKey.space,
      control: true,
      includeRepeats: false,
    ): const _ListKeyIntent(
      .toggle,
    ),
  SingleActivator(LogicalKeyboardKey.keyA, meta: apple, control: !apple):
      const _ListKeyIntent(.all),
  const SingleActivator(LogicalKeyboardKey.escape): const _ListKeyIntent(.one),
};

final _appleKeys = _listKeys(apple: true);
final _otherKeys = _listKeys(apple: false);

class const _SelectionScope({
  required final _GlassListSelectionState<Object> selection,
  required final List<Object> ids,
  required final bool opens,
  required super.child,
}) extends InheritedWidget {
  static _GlassListSelectionState<Object>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SelectionScope>()?.selection;

  // The rows hear of the selection one by one, from its state; which of them it
  // takes they ask as they build.
  @override
  bool updateShouldNotify(_SelectionScope oldWidget) =>
      selection != oldWidget.selection ||
      opens != oldWidget.opens ||
      !listEquals(ids, oldWidget.ids);
}
