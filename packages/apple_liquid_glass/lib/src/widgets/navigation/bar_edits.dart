part of 'bar.dart';

// What a page's new declaration changes in its bar, the least first: the bar
// does what the most of it asks.
enum _Edit() {
  none,

  // What its buttons call, which their inputs take with no build.
  callbacks,

  // How its items are drawn.
  drawing,

  // The capsules' places or their glass, which the bar shows at once, as it
  // does a new width.
  glass,

  // Which items it has: the bar changes to them.
  items,
}

// What [declaration] changes in a navigation bar that had [previous], whose
// title's menu stands in the overflow menu where it [titleFolds].
_Edit _editOf(
  GlassBarDeclaration? previous,
  GlassBarDeclaration declaration, {
  required bool titleFolds,
}) {
  if (previous == null ||
      previous.automaticallyImplyLeading !=
          declaration.automaticallyImplyLeading ||
      previous.leadingSupplementsBack != declaration.leadingSupplementsBack ||
      previous.previousPageTitle != declaration.previousPageTitle ||
      previous.backButtonDisplayMode != declaration.backButtonDisplayMode ||
      previous.title != declaration.title ||
      previous.titled != declaration.titled ||
      previous.titleItemWidth != declaration.titleItemWidth ||
      (previous.titleMenu == null) != (declaration.titleMenu == null) ||
      previous.back != declaration.back) {
    return _Edit.items;
  }
  final edit = _editOfItems(
    [
      ([?previous.beforeBack], [?declaration.beforeBack]),
      ([?previous.titleItem], [?declaration.titleItem]),
      ([?previous.leadingSupplement], [?declaration.leadingSupplement]),
      (previous.leading, declaration.leading),
      (previous.trailing, declaration.trailing),
    ],
    previous.look,
    declaration.look,
  );
  return switch (edit) {
    _Edit.items => edit,
    // A window of another width class lays the bar out anew at once, as one of
    // another width does.
    _ when previous.regularWidth != declaration.regularWidth => _Edit.glass,
    _Edit.none || _Edit.callbacks
        when previous.backButtonTooltip != declaration.backButtonTooltip ||
            titleFolds &&
                !identical(previous.titleMenu, declaration.titleMenu) =>
      _Edit.drawing,
    _ => edit,
  };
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
            !identical(before.itemBuilder, after.itemBuilder) =>
      _Edit.drawing,
    _ => _Edit.none,
  };
  for (final (was, now) in groups) {
    if (was == null && now == null) continue;
    if (was == null || now == null || !_sameEntries(was, now)) {
      return _Edit.items;
    }
    if (_BarRuns._identicalAll(was, now)) continue;
    final edited = _drawnAlike(was, now) ? _Edit.callbacks : _Edit.drawing;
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
            p.sharesBackground == q.sharesBackground,
      (final GlassBarCustomItem p, final GlassBarCustomItem q) =>
        _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
            Widget.canUpdate(p.child, q.child) &&
            p.sharesBackground == q.sharesBackground,
      (final GlassBarSearchItem p, final GlassBarSearchItem q) =>
        _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
            identical(p.controller, q.controller),
      _ => false,
    };
    if (!same) return false;
  }
  return true;
}
