part of 'bar.dart';

// What a page's new declaration changes in its bar, the least first: the bar
// does what the most of it asks.
enum _Edit() {
  none,

  // What its buttons call, which their inputs take with no build.
  callbacks,

  // What its items show: capsules that take another width for it go there as
  // they do for items that come and go.
  content,

  // How its items are drawn.
  drawing,

  // The capsules' places or their glass, which the bar shows at once, as it
  // does a new width.
  glass,

  // The room its column leaves it: the toolbar's groups stand there at once.
  room,

  // Which items it has: the bar changes to them.
  items,
}

// What [declaration] changes in a navigation bar's row that had [previous],
// whose title's menu stands in the overflow menu where it [titleFolds].
_Edit _editOf(
  GlassBarDeclaration? previous,
  GlassBarDeclaration declaration, {
  required bool titleFolds,
}) {
  if (previous == null) return _Edit.items;
  if ((previous.column == null) != (declaration.column == null)) {
    return _Edit.glass;
  }
  if (previous.title != declaration.title ||
      previous.titled != declaration.titled ||
      previous.titleItemWidth != declaration.titleItemWidth ||
      (previous.titleMenu == null) != (declaration.titleMenu == null) ||
      declaration.column == null && _backDiffers(previous, declaration)) {
    return _Edit.items;
  }
  final edit = _editOfItems(
    [
      ([?previous.beforeBack], [?declaration.beforeBack]),
      ([?previous.titleItem], [?declaration.titleItem]),
      ..._itemsOf(previous, declaration, inColumn: false),
    ],
    previous.look,
    declaration.look,
  );
  return switch (edit) {
    _Edit.items => edit,
    // A window of another width class lays the bar out anew at once, as one of
    // another width does.
    _ when previous.regularWidth != declaration.regularWidth => _Edit.glass,
    // The items make room for a search field as they do for one another.
    _ when previous.searchRoom != declaration.searchRoom => _Edit.items,
    _Edit.none || _Edit.callbacks
        when previous.backButtonTooltip != declaration.backButtonTooltip ||
            titleFolds &&
                !identical(previous.titleMenu, declaration.titleMenu) =>
      _Edit.drawing,
    _ => edit,
  };
}

// What [declaration] changes in the window's column, which had what [previous]
// gave it.
_Edit _columnEditOf(
  GlassBarDeclaration? previous,
  GlassBarDeclaration declaration,
) {
  if (previous == null) return _Edit.items;
  final place = _placeEditOf(previous.column, declaration.column);
  if (place != _Edit.none) return place;
  if (_backDiffers(previous, declaration)) return _Edit.items;
  return _editOfItems(
    _itemsOf(previous, declaration, inColumn: true),
    previous.column?.look,
    declaration.column!.look,
  );
}

// What it changes in the column's groups that it stands [now] where it [was]:
// another window has them all at once, and what comes and goes at the column's
// foot the toolbar's.
_Edit _placeEditOf(GlassBarColumnPart? was, GlassBarColumnPart? now) =>
    switch ((was?.place, now?.place)) {
      (final a, final b) when a == b => _Edit.none,
      (
        (:final side, :final width, :final height, room: _, foot: _),
        final now?,
      )
          when side == now.side && width == now.width && height == now.height =>
        _Edit.room,
      _ => _Edit.glass,
    };

// Whether [declaration] may have another back button than [previous].
bool _backDiffers(
  GlassBarDeclaration previous,
  GlassBarDeclaration declaration,
) =>
    previous.automaticallyImplyLeading !=
        declaration.automaticallyImplyLeading ||
    previous.leadingSupplementsBack != declaration.leadingSupplementsBack ||
    previous.previousPageTitle != declaration.previousPageTitle ||
    previous.backButtonDisplayMode != declaration.backButtonDisplayMode ||
    previous.back != declaration.back ||
    previous.leading.isEmpty != declaration.leading.isEmpty;

// The items of [previous] and of [declaration] in the row or [inColumn].
List<(List<GlassBarEntry>, List<GlassBarEntry>)> _itemsOf(
  GlassBarDeclaration previous,
  GlassBarDeclaration declaration, {
  required bool inColumn,
}) {
  List<GlassBarEntry> of(
    GlassBarDeclaration declaration,
    List<GlassBarEntry> entries,
  ) => _entriesIn(declaration.column, entries, inColumn: inColumn);
  return [
    (of(previous, previous.leading), of(declaration, declaration.leading)),
    (of(previous, previous.trailing), of(declaration, declaration.trailing)),
  ];
}

// What a page's toolbar is, as its last declaration said.
typedef _Toolbar = ({
  List<GlassBarEntry>? items,
  GlassBarLook? look,
  GlassBarColumnPart? column,
});

// What a toolbar that had [was] changes in its row or [inColumn] as it has
// [now].
_Edit _toolbarEditOf(_Toolbar was, _Toolbar now, {required bool inColumn}) {
  if (was.items == null || now.items == null) {
    return identical(was.items, now.items) ? _Edit.none : _Edit.items;
  }
  if ((was.column == null) != (now.column == null)) return _Edit.glass;
  if (inColumn) {
    final place = _placeEditOf(was.column, now.column);
    if (place != _Edit.none) return place;
  }
  List<GlassBarEntry> of(_Toolbar toolbar) =>
      _entriesIn(toolbar.column, toolbar.items!, inColumn: inColumn);
  return _editOfItems([(of(was), of(now))], was.look, now.look!);
}

// Those of [entries] that stand in the window's [column]
// ([glassBarEntryGoesInColumn]) or in the bar's row; without a column all of
// them are in the row. Where items between two of them went elsewhere, one
// space parts the two if any stood there, one that stretches before one that
// does not.
List<GlassBarEntry> _entriesIn(
  GlassBarColumnPart? column,
  List<GlassBarEntry> entries, {
  required bool inColumn,
}) {
  if (column == null) return inColumn ? const [] : entries;
  final out = <GlassBarEntry>[];
  var spaces = <GlassBarSpacer>[];
  var went = false;
  for (final entry in entries) {
    if (entry is GlassBarSpacer) {
      spaces.add(entry);
    } else if (glassBarEntryGoesInColumn(entry) == inColumn) {
      out
        ..addAll(
          !went
              ? spaces
              : [
                  if (out.isNotEmpty)
                    ?spaces.where((space) => space.flexible).firstOrNull ??
                        spaces.firstOrNull,
                ],
        )
        ..add(entry);
      spaces = [];
      went = false;
    } else {
      went = true;
    }
  }
  return out;
}

// What changes from each of [groups]' first items to its second, null for a bar
// that has none, and from the look [before] to [after].
_Edit _editOfItems(
  List<(List<GlassBarEntry>?, List<GlassBarEntry>?)> groups,
  GlassBarLook? before,
  GlassBarLook after,
) {
  var edit = switch (before) {
    null => _Edit.none,
    final before when _movesGlass(before, after) => _Edit.glass,
    final before
        when before.itemStyle != after.itemStyle ||
            before.capsuleBuilder != after.capsuleBuilder ||
            before.theme != after.theme ||
            before.renderer != after.renderer =>
      _Edit.drawing,
    _ => _Edit.none,
  };
  for (final (was, now) in groups) {
    if (was == null && now == null) continue;
    if (was == null || now == null || !_sameEntries(was, now)) {
      return _Edit.items;
    }
    if (_BarRuns._identicalAll(was, now)) continue;
    final edited = _drawnAlike(was, now) ? _Edit.callbacks : _Edit.content;
    if (edited.index > edit.index) edit = edited;
  }
  return edit;
}

// Whether a page's new look moves its capsules or changes their glass,
// which the bar shows at once, as it does a new width.
bool _movesGlass(GlassBarLook before, GlassBarLook after) =>
    before.metrics != after.metrics ||
    before.traits != after.traits ||
    before.tint != after.tint ||
    before.disabledTint != after.disabledTint ||
    before.glass != after.glass;

// Whether entries the same in structure ([_sameEntries]) also draw alike:
// they differ at most in the callbacks of buttons with no menu, which the
// bar hands to their inputs with no build ([_BarRuns.handOver]).
bool _drawnAlike(List<GlassBarEntry> x, List<GlassBarEntry> y) {
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    final alike = switch ((x[i], y[i])) {
      (final p, final q) when identical(p, q) => true,
      (final GlassBarSpacer p, final GlassBarSpacer q) =>
        p.flexible == q.flexible && p.width == q.width,
      (final GlassBarButton p, final GlassBarButton q) =>
        p.key == q.key &&
            identical(p.icon, q.icon) &&
            identical(p.label, q.label) &&
            p.semanticLabel == q.semanticLabel &&
            p.tooltip == q.tooltip &&
            p.shortcut?.label == q.shortcut?.label &&
            identical(p.menuChildren, q.menuChildren) &&
            (p.menuChildren == null || identical(p.onPressed, q.onPressed)) &&
            (p.onPressed == null) == (q.onPressed == null) &&
            p.menuOrder == q.menuOrder &&
            p.isSelected == q.isSelected &&
            identical(p.badge, q.badge) &&
            p.tint == q.tint &&
            identical(p.zoomSource, q.zoomSource) &&
            identical(p.statesController, q.statesController) &&
            identical(p.focusNode, q.focusNode) &&
            p.sharesBackground == q.sharesBackground &&
            p.removesPadding == q.removesPadding &&
            p.visibilityPriority == q.visibilityPriority &&
            identical(p.menuRepresentation, q.menuRepresentation),
      _ => false,
    };
    if (!alike) return false;
  }
  return true;
}

bool _sameEntries(List<GlassBarEntry> x, List<GlassBarEntry> y) {
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    final same = switch ((x[i], y[i])) {
      (final GlassBarSpacer p, final GlassBarSpacer q) =>
        p.flexible == q.flexible && p.width == q.width,
      (final GlassBarButton p, final GlassBarButton q) =>
        _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
            (p.menuChildren == null) == (q.menuChildren == null) &&
            (p.onPressed == null) == (q.onPressed == null) &&
            p.prominent == q.prominent &&
            p.sharesBackground == q.sharesBackground &&
            p.removesPadding == q.removesPadding,
      (final GlassBarCustomItem p, final GlassBarCustomItem q) =>
        _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
            Widget.canUpdate(p.child, q.child) &&
            p.sharesBackground == q.sharesBackground &&
            p.removesPadding == q.removesPadding,
      (final GlassBarSearchItem p, final GlassBarSearchItem q) =>
        _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
            identical(p.controller, q.controller),
      _ => false,
    };
    if (!same) return false;
  }
  return true;
}
