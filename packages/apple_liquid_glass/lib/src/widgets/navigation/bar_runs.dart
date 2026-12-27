part of 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';

/// How a bar makes each page's runs, sides and roster of buttons from its
/// declarations.
extension _BarRuns on _Bar {
  /// The runs of [page]'s bar, each a list of capsules with the identities
  /// of their buttons: a navigation bar's leading and trailing sides, a
  /// toolbar's runs between flexible spaces, or its search field and close
  /// button while its search is focused, and the groups at a column's top and
  /// at its foot; a repeated identity is numbered across the whole bar.
  List<List<List<(Object, _Button)>>> runs(GlassPageBarLink page) {
    final made = _made(page);
    return (page._search?.focused ?? false)
        ? made.focused ?? made.runs
        : made.runs;
  }

  _Made _made(GlassPageBarLink page) {
    final below = page._backTo;
    final from = [
      page._declaration,
      page._toolbar,
      page.route,
      below,
      below?._declaration,
      below?._title,
      page._search,
      page._search?.closeLabel ?? closeLabel,
      page._column == null,
      page._leavesColumn,
    ];
    final made = _madeOf[page];
    if (made != null && _identicalAll(made.from, from)) return made;
    final gaps = <Object, double>{};
    final seen = <Object, int>{};
    final sides = switch (kind) {
      GlassBarKind.navigation => _makeSides(page, seen, gaps),
      GlassBarKind.toolbar => null,
      GlassBarKind.column => _columnSides(page, seen, gaps),
    };
    final runs = switch (kind) {
      GlassBarKind.navigation => [
        if (sides != null) ...[
          [...sides.fixed, ...sides.leading],
          if (sides.title.isNotEmpty) sides.title,
          sides.trailing,
        ],
      ],
      GlassBarKind.toolbar => _toolbarRuns(page, seen, gaps),
      GlassBarKind.column => [
        if (sides != null) ...[
          [...sides.fixed, ...sides.leading, ...sides.trailing],
          _columnFoot(page, seen, gaps),
        ],
      ],
    };
    return _madeOf[page] = _Made(
      from,
      sides,
      runs,
      gaps,
      focused: _searchOf(page) == null ? null : _focusedRuns(page, runs),
    );
  }

  // What a column has from its top: the back button or the page's leading
  // items, then its trailing ones.
  //
  // Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
  // controllers").
  _Sides? _columnSides(
    GlassPageBarLink page,
    Map<Object, int> seen,
    Map<Object, double> gaps,
  ) {
    final column = page._column;
    if (column == null || page._leavesColumn) return null;
    final declaration = page._declaration;
    List<List<(Object, _Button)>> groups(List<GlassBarEntry> entries) =>
        _capsules(
          page,
          _entriesIn(column, entries, inColumn: true),
          seen,
          gaps,
          declaredBy: GlassBarKind.navigation,
        );
    return (
      fixed: declaration == null || !_hasBack(declaration)
          ? const []
          : _back(page, declaration),
      leading: groups(declaration?.leading ?? const []),
      title: const [],
      trailing: groups(declaration?.trailing ?? const []),
    );
  }

  // What it has at its foot: every item of the toolbar alone.
  //
  // Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
  // controllers").
  List<List<(Object, _Button)>> _columnFoot(
    GlassPageBarLink page,
    Map<Object, int> seen,
    Map<Object, double> gaps,
  ) => [
    for (final entry in page._toolbar ?? const <GlassBarEntry>[])
      ..._capsules(
        page,
        _entriesIn(page._column, [entry], inColumn: true),
        seen,
        gaps,
        declaredBy: GlassBarKind.toolbar,
        look: page._toolbarLook,
      ),
  ];

  // Whether the back button stands with the page's leading items, or in their
  // place.
  static bool _hasBack(GlassBarDeclaration declaration) =>
      declaration.leading.isEmpty || declaration.leadingSupplementsBack;

  // A toolbar's runs while its search is focused: in each run only the
  // field's capsule, and the close button at the end of the last run, as
  // UIKit's active search shows the field and its close button alone.
  List<List<List<(Object, _Button)>>> _focusedRuns(
    GlassPageBarLink page,
    List<List<List<(Object, _Button)>>> runs,
  ) {
    final label = page._search?.closeLabel ?? closeLabel;
    final close = (
      _closeIdOf(page),
      _Button.item(
        GlassBarButton(
          // As wide as the bar's icons, the cross as the field's own close
          // button draws it: its capsule is as round as theirs.
          icon: GlassCloseIcon(size: Size.square(metrics.iconSize)),
          semanticLabel: label,
          onPressed: () => page._search?.end?.call(),
        ),
        GlassBarButtonKind.icon,
      ),
    );
    // A run left empty would still stand a group's gap from the others.
    final kept = [
      for (final run in runs)
        if (run.where((capsule) => capsule.any((b) => b.$2.field)).toList()
            case final fields when fields.isNotEmpty)
          fields,
    ];
    if (kept.isEmpty) return const [];
    return [
      ...kept.take(kept.length - 1),
      [
        ...kept.last,
        [close],
      ],
    ];
  }

  static bool _identicalAll(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  List<List<List<(Object, _Button)>>> _toolbarRuns(
    GlassPageBarLink page,
    Map<Object, int> seen,
    Map<Object, double> gaps,
  ) {
    final toolbar = page._toolbar;
    if (toolbar == null) return const [];
    final items = _entriesIn(page._column, toolbar, inColumn: false);
    final runs = <List<GlassBarEntry>>[[]];
    for (final entry in items) {
      if (entry is GlassBarSpacer && entry.flexible) {
        runs.add([]);
      } else {
        runs.last.add(entry);
      }
    }
    return [for (final run in runs) _capsules(page, run, seen, gaps)];
  }

  _Sides? _sides(GlassPageBarLink page) => _made(page).sides;

  _Sides? _makeSides(
    GlassPageBarLink page,
    Map<Object, int> seen,
    Map<Object, double> gaps,
  ) {
    final declaration = page._declaration;
    if (declaration == null) return null;
    final column = declaration.column;
    // What a column leaves in the row stands together at its trailing end.
    List<GlassBarEntry> left(List<GlassBarEntry> entries) => column == null
        ? const []
        : _entriesIn(column, entries, inColumn: false);
    return (
      fixed: [
        if (declaration.beforeBack case final item?)
          ..._capsules(page, [item], seen, gaps),
        if (column == null && _hasBack(declaration))
          ..._back(page, declaration),
      ],
      leading: column == null
          ? _capsules(page, declaration.leading, seen, gaps)
          : const [],
      title: [
        for (final capsule in _capsules(
          page,
          [?declaration.titleItem],
          seen,
          gaps,
        ))
          [
            for (final (id, button) in capsule)
              (
                id,
                _Button.item(
                  button.item,
                  button.kind,
                  fills: true,
                  fitted: declaration.titleItemWidth.isFitted,
                ),
              ),
          ],
      ],
      trailing: [
        ..._capsules(page, left(declaration.leading), seen, gaps),
        ..._capsules(
          page,
          _entriesIn(column, declaration.trailing, inColumn: false),
          seen,
          gaps,
        ),
      ],
    );
  }

  List<List<(Object, _Button)>> _back(
    GlassPageBarLink page,
    GlassBarDeclaration declaration,
  ) {
    final back = page.back;
    if (back == null) return const [];
    return [
      [
        (
          _backId,
          _Button.back(
            _Back(
              title: declaration.previousPageTitle,
              below: page._backTo?._name,
              mode: declaration.backButtonDisplayMode,
              tooltip: declaration.backButtonTooltip,
              roomForTitle: declaration.column == null,
              onPressed: back,
            ),
          ),
        ),
      ],
    ];
  }

  // [entries] as capsules, [declaredBy] another bar of the page where a column
  // has them, and drawn in [look] where they are not in the bar's; the room a
  // fixed spacer leaves goes into [gaps] under the first button after it.
  List<List<(Object, _Button)>> _capsules(
    GlassPageBarLink page,
    List<GlassBarEntry> entries,
    Map<Object, int> seen,
    Map<Object, double> gaps, {
    GlassBarKind? declaredBy,
    GlassBarLook? look,
  }) {
    final bar = declaredBy ?? kind;
    final out = <List<(Object, _Button)>>[];
    var run = <(Object, _Button)>[];
    var space = 0.0;
    void close() {
      if (run.isNotEmpty) out.add(run);
      run = [];
    }

    void leave(Object id) {
      if (space <= 0) return;
      gaps[id] = space;
      space = 0;
    }

    for (final entry in entries) {
      switch (entry) {
        case GlassBarSpacer(:final width):
          close();
          space += width;
        case GlassBarItem():
          final identity = _ItemIdentity.of(entry);
          // A search field is its page's own: its search goes with it.
          final base = identity.crossesPages && entry is! GlassBarSearchItem
              ? identity
              : _PageId(page, bar, identity);
          final n = seen[base] = (seen[base] ?? -1) + 1;
          final id = n == 0 ? base : GlassBarItemId(base, n);
          if (entry is GlassBarSearchItem) {
            close();
            leave(id);
            out.add([
              (id, _Button.item(entry, GlassBarButtonKind.field, fills: true)),
            ]);
            continue;
          }
          final (kind, prominent) = switch (entry) {
            GlassBarCustomItem() || GlassBarSearchItem() => (
              GlassBarButtonKind.custom,
              false,
            ),
            GlassBarButton(icon: _?, :final prominent) => (
              GlassBarButtonKind.icon,
              prominent,
            ),
            GlassBarButton(:final prominent) => (
              GlassBarButtonKind.label,
              prominent,
            ),
          };
          if (prominent ||
              kind == GlassBarButtonKind.label ||
              !entry.sharesBackground) {
            close();
            leave(id);
            out.add([(id, _Button.item(entry, kind, look: look))]);
            continue;
          }
          if (run.isEmpty) leave(id);
          run.add((id, _Button.item(entry, kind, look: look)));
      }
    }
    close();
    return out;
  }

  /// The contents of the custom items [page] has, those its focused search
  /// puts away too.
  Iterable<(Object, Widget)> customContents(GlassPageBarLink page) => [
    for (final run in _made(page).runs)
      for (final capsule in run)
        for (final (id, button) in capsule)
          if (button.item case GlassBarCustomItem(:final child)) (id, child),
  ];

  void rememberButtons(GlassPageBarLink page) {
    for (final run in runs(page)) {
      for (final capsule in run) {
        for (final (id, button) in capsule) {
          buttons[id] = button;
          pageOf[id] = page;
        }
      }
    }
    if (_mayOverflow(page)) buttons[_moreIdOf(page)] = _moreButton(page);
  }

  /// Takes a declaration of [page] that changes callbacks alone
  /// ([_Edit.callbacks]) with no build of the view: the page's buttons, and
  /// their callbacks in their inputs, which a build would set. Only while the
  /// page stands alone in the bar with no change waiting and nothing in its
  /// overflow menu, whose rows the view builds from the buttons; false leaves
  /// it to a build.
  bool handOver(GlassPageBarLink page) {
    if (changes.isNotEmpty ||
        _overflows[page] != null ||
        !identical(host._shown, page) ||
        host._measured(this).length != 1) {
      return false;
    }
    rememberButtons(page);
    for (final MapEntry(key: id, value: input) in _inputs.entries) {
      if (buttons[id] case final button?) {
        input.onPressed = _actionOf(button).onPressed;
      }
    }
    return true;
  }

  // Whether the page's bar may need an overflow button: a navigation bar's
  // lone trailing item never overflows on its own (iOS 27.2), the page's
  // leading items do; a toolbar and a column build theirs once their layout
  // folded an item, which rebuilds the bar.
  bool _mayOverflow(GlassPageBarLink page) {
    if (!_navigation) return _overflows[page]?.more ?? false;
    final sides = _sides(page);
    if (sides == null) return false;
    return sides.leading.isNotEmpty ||
        sides.title.isNotEmpty ||
        page._declaration?.titleMenu != null ||
        sides.trailing.fold(0, (n, capsule) => n + capsule.length) >= 2;
  }

  _Button _moreButton(GlassPageBarLink page) {
    final overflow = _overflows[page];
    return _Button.item(
      GlassBarButton(
        icon: const _MoreGlyph(),
        semanticLabel: moreLabel,
        menuChildren: [
          if (overflow != null && overflow.titleFolds)
            if (page._declaration?.titleMenu case final menu?)
              GlassMenuSection(children: menu),
          for (final id in overflow?.items ?? const <Object>[])
            if (_overflowEntryOf(id) case final entry?) entry,
        ],
      ),
      GlassBarButtonKind.icon,
    );
  }

  // Whether the overflow menu has a row for [item]: an app's own content has
  // only the one the app gives it.
  static bool _hasOverflowRow(GlassBarItem item) =>
      item is GlassBarButton || item.menuRepresentation != null;

  // The row of an item in the overflow menu, as UIKit's: its own
  // menuRepresentation; else its title (or semantic label) and icon, its
  // selection as the row's mark, disabled without an action; an item with a
  // menu a submenu of its action and its menu; a custom item none. The
  // row of its action highlights for its statesController.
  GlassMenuEntry? _overflowEntryOf(Object id) {
    final item = buttons[id]?.item;
    if (item == null) return null;
    if (item.menuRepresentation case final entry?) return entry;
    final title = _BandState._labelOf(item) ?? '';
    return switch (item) {
      GlassBarCustomItem() || GlassBarSearchItem() => null,
      GlassBarButton(
        :final icon,
        :final onPressed,
        :final isSelected,
        :final shortcut,
        :final menuChildren?,
      ) =>
        GlassSubmenu(
          title: title,
          icon: icon,
          children: [
            if (onPressed != null)
              GlassMenuItem(
                title: title,
                icon: icon,
                shortcut: shortcut,
                state: isSelected
                    ? GlassMenuItemState.on
                    : GlassMenuItemState.off,
                onPressed: onPressed,
                onHighlightChanged: inputOf(id).highlight,
              ),
            ...menuChildren,
          ],
        ),
      GlassBarButton(
        :final icon,
        :final onPressed,
        :final isSelected,
        :final shortcut,
      ) =>
        GlassMenuItem(
          title: title,
          icon: icon,
          shortcut: shortcut,
          enabled: onPressed != null,
          state: isSelected ? GlassMenuItemState.on : GlassMenuItemState.off,
          onPressed: onPressed,
          onHighlightChanged: inputOf(id).highlight,
        ),
    };
  }

  /// The buttons the view builds: every item a measured page has and every
  /// item the motion still draws.
  Map<Object, _Button> roster() {
    final pages = host._measured(this).toList();
    pages.forEach(standAsControlled);
    // Iterate in reverse so the top/shown page always wins shared identities
    // such as `_backId` during an interactive swipe or transition.
    for (final page in pages.reversed) {
      rememberButtons(page);
    }
    Iterable<Object> idsOf(GlassPageBarLink page) => [
      for (final run in runs(page))
        for (final capsule in run)
          for (final (id, _) in capsule) id,
      if (_mayOverflow(page)) _moreIdOf(page),
    ];
    _pageIds = [for (final page in pages) idsOf(page).toSet()];
    measuredIds = {for (final ids in _pageIds) ...ids};
    // The page whose bar slides without being the one shown is on its way
    // out, or still under a finger: its bar takes no input.
    final slides = _navigation ? host._stand.rule?.shows : null;
    reachableIds = slides == null || identical(slides, host._shown)
        ? measuredIds
        : {
            for (final page in pages)
              if (!identical(page, slides)) ...idsOf(page),
          };
    final ids = {
      ...measuredIds,
      for (final frame in motion.items) frame.id,
      ..._heldItems,
    };
    // A swipe back that is let go of returns the bar aside with the items it
    // had there, which a build in between has forgotten: they are the live
    // pages' still.
    if (!ids.every(buttons.containsKey)) {
      host._pages
          .where((page) => !pages.contains(page))
          .forEach(
            rememberButtons,
          );
      pages.reversed.forEach(rememberButtons);
      ids.retainWhere(buttons.containsKey);
    }
    buttons.removeWhere((id, _) => !ids.contains(id));
    pageOf.removeWhere((id, _) => !ids.contains(id));
    widths.removeWhere((id, _) => !ids.contains(id));
    _fillSizes.removeWhere((id, _) => !ids.contains(id));
    built = ids;
    return {for (final id in ids) id: buttons[id]!};
  }
}
