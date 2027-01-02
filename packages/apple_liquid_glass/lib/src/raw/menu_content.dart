import 'dart:async';

import 'package:apple_liquid_glass/foundation.dart' show GlassTextRole;
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/menu_entries.dart';
import 'package:apple_liquid_glass/src/raw/menu_layout_delegate.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The entries of an open menu and everything that is not in them: the
/// answers of deferred groups, the measured heights of free-form rows;
/// lays them out and runs their actions.
///
/// The shared menu host keeps one content model, so entries behave the
/// same in a menu button and a context menu.
@internal
class MenuContent({
  /// Called when the content changed outside a rebuild of the entries.
  required final void Function({required bool animate}) onChanged,
}) {
  /// Creates the content; [onChanged] runs when it changes on its own (a
  /// deferred group answered, a free-form row measured), with whether the
  /// change should animate the menu's size.
  this;

  /// The entries, top to bottom.
  List<GlassMenuEntry> entries = const [];

  /// The order of the entries relative to the button.
  GlassMenuOrder order = GlassMenuOrder.automatic;

  /// The value the rows stand for and what a choice reports; null for a
  /// menu of actions.
  GlassMenuSelection<Object?>? selection;

  /// Whether the menu is laid out right to left.
  bool rtl = false;

  /// The title of a loading row whose group gives none.
  String loadingLabel = '';

  /// What lays out the lists, resolved where the menu stands. Its metrics are
  /// what the motion is sized by and what the parts are given.
  GlassMenuLayoutDelegate layout = const GlassMenuRowsLayout();

  /// The body text size of the setting [layout] is resolved at. The rows draw
  /// at that setting, not at a new one the menu is not laid out for yet, or no
  /// more as it closes.
  ///
  /// A size, as the system's `TextScaler` scales by the setting as it stands
  /// when it is asked.
  double bodySize = GlassTextRole.body.size;

  final Map<Object, List<GlassMenuEntry>> _cached = {};
  final Map<Object, List<GlassMenuEntry>> _session = {};
  final Set<Object> _loading = {};
  final Map<Object, double> _heights = {};
  int _sessionId = 0;
  bool _disposed = false;

  /// Starts a new opening: uncached deferred groups load again.
  void beginSession() {
    _sessionId++;
    _session.clear();
  }

  /// Stops reporting changes.
  void dispose() => _disposed = true;

  /// The reading direction the lists are laid out in.
  TextDirection get textDirection =>
      rtl ? TextDirection.rtl : TextDirection.ltr;

  List<MenuSpec> _specsOf(List<GlassMenuEntry> entries) => menuSpecs(
    entries,
    loadingLabel: loadingLabel,
    resolve: _resolve,
    selection: selection,
  );

  /// The root list, reversed for a menu that opens upward unless the
  /// order is fixed.
  MenuLayout root({required bool reversed}) => layout.layOut(
    GlassMenuCard(
      specs: _specsOf(entries),
      isReversed: reversed && order != GlassMenuOrder.fixed,
      textDirection: textDirection,
      heightOf: _heightOf,
    ),
  );

  /// The card of the submenu behind [target], as tall as [tallest] at the most,
  /// or null.
  MenuLayout? submenu(MenuTarget target, {required double tallest}) {
    final entry = target.entry;
    if (entry is! GlassSubmenu) return null;
    return layout.layOut(
      GlassMenuCard(
        specs: _specsOf(entry.children),
        textDirection: textDirection,
        header: menuRowSpec(entry),
        headerLines: target.maxLines,
        tallest: tallest,
        heightOf: _heightOf,
      ),
    );
  }

  /// Runs the action behind [target], or reports the value of the option
  /// behind it through [selection].
  void activate(MenuTarget target) {
    switch (target.entry) {
      case MenuOptionRow(:final option):
        tellApp(() => selection?.report?.call(option.value));
      case GlassMenuItem(:final onPressed):
        if (onPressed != null) tellApp(onPressed);
    }
  }

  /// Whether [now] is the row [was], given anew by a build: an option of the
  /// same value, or an item or a submenu of the same title.
  static bool sameRow(Object? was, Object? now) => switch ((was, now)) {
    (final MenuOptionRow was, final MenuOptionRow now) =>
      was.option.value == now.option.value,
    (final GlassMenuItem was, final GlassMenuItem now) =>
      was.title == now.title,
    (final GlassSubmenu was, final GlassSubmenu now) => was.title == now.title,
    _ => identical(was, now),
  };

  // The item told last that the highlight is on it.
  GlassMenuItem? _lit;

  /// The highlight moved to [to]: tells the item it was on and the one behind
  /// [to].
  void highlight(MenuTarget? to) {
    final left = _lit;
    final entered = switch (to?.entry) {
      final GlassMenuItem item => item,
      _ => null,
    };
    if (identical(left, entered)) return;
    _lit = entered;
    tellApp(() => left?.onHighlightChanged?.call(false));
    tellApp(() => entered?.onHighlightChanged?.call(true));
  }

  /// The highlight stands on [now], where the entries may have changed under
  /// it: tells of another row there as [highlight] does, but not of the
  /// [sameRow].
  void relight(MenuTarget? now) {
    final entry = now?.entry;
    if (entry is GlassMenuItem && sameRow(_lit, entry)) {
      _lit = entry;
    } else {
      highlight(now);
    }
  }

  /// Records the laid out height of the free-form row [key].
  void reportHeight(Object key, double height) {
    final known = _heights[key];
    if (known != null && (known - height).abs() < 0.5) return;
    _heights[key] = height;
    if (!_disposed) onChanged(animate: known != null);
  }

  double? _heightOf(Object key) => _heights[key];

  List<GlassMenuEntry>? _resolve(GlassMenuDeferred deferred) {
    final key = deferred.cacheKey;
    final answer = deferred.cache ? _cached[key] : _session[key];
    if (answer != null) return answer;
    final session = _sessionId;
    final loading = deferred.cache ? key : (key, session);
    if (_loading.contains(loading)) return null;
    _loading.add(loading);
    void store(List<GlassMenuEntry> entries) {
      _loading.remove(loading);
      if (deferred.cache) {
        _cached[key] = entries;
      } else if (session == _sessionId) {
        _session[key] = entries;
      } else {
        return;
      }
      if (!_disposed) onChanged(animate: true);
    }

    unawaited(
      Future<List<GlassMenuEntry>>.sync(deferred.load).then(
        store,
        onError: (Object error, StackTrace stack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'apple_liquid_glass',
              context: ErrorDescription('while loading a deferred menu group'),
            ),
          );
          store(const []);
        },
      ),
    );
    return null;
  }
}

/// The specs the menu's layout reads of [entries]: hidden entries left
/// out, a deferred group spliced in as [resolve] answers it, or a loading
/// row while it answers null, each option a row checked where its value is
/// [selection]'s.
@internal
List<MenuSpec> menuSpecs(
  List<GlassMenuEntry> entries, {
  required String loadingLabel,
  List<GlassMenuEntry>? Function(GlassMenuDeferred deferred)? resolve,
  GlassMenuSelection<Object?>? selection,
}) => [
  for (final entry in entries)
    ...switch (entry) {
      GlassMenuItem(:final hidden) ||
      GlassSubmenu(:final hidden) when hidden => const <MenuSpec>[],
      GlassMenuItem() || GlassSubmenu() || GlassPopUpItem<Object?>() => [
        menuRowSpec(entry, selection: selection),
      ],
      GlassMenuWidget(:final height, :final id) => [
        MenuWidgetSpec(height: height, key: id, entry: entry),
      ],
      GlassMenuDivider() => [MenuDividerSpec(entry: entry)],
      GlassMenuDeferred(:final loadingTitle) => switch (resolve?.call(entry)) {
        final answer? => menuSpecs(
          answer,
          loadingLabel: loadingLabel,
          resolve: resolve,
          selection: selection,
        ),
        null => [MenuLoadingSpec(loadingTitle ?? loadingLabel, entry: entry)],
      },
      GlassMenuSection() => [
        MenuSectionSpec(
          children: menuSpecs(
            entry.children,
            loadingLabel: loadingLabel,
            resolve: resolve,
            selection: selection,
          ),
          title: entry.title,
          singleSelection: entry.singleSelection,
          size: entry.palette
              ? MenuSpecSize.palette
              : menuSpecSize(entry.elementSize),
          maxTitleLines: entry.maxTitleLines,
          entry: entry,
        ),
      ],
    },
];

/// The keys [item] shows: none on a system whose menus show none.
@internal
String? shownShortcutOf(GlassMenuItem item) => switch (defaultTargetPlatform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => item.shortcut?.label,
  TargetPlatform.iOS ||
  TargetPlatform.android ||
  TargetPlatform.fuchsia => null,
};

/// The items of [entries] that keys run ([GlassMenuItem.shortcut]), through
/// sections and submenus, each by its keys.
@internal
Map<ShortcutActivator, Intent> menuShortcuts(List<GlassMenuEntry> entries) => {
  for (final entry in entries)
    ...switch (entry) {
      final GlassMenuItem item &&
          GlassMenuItem(
            :final shortcut?,
            onPressed: != null,
            enabled: true,
            hidden: false,
          ) =>
        {shortcut: MenuItemIntent(item)},
      GlassMenuSection(:final children) => menuShortcuts(children),
      GlassSubmenu(:final children, enabled: true, hidden: false) =>
        menuShortcuts(children),
      _ => const {},
    },
};

/// Asks for what [item] does, by its keys.
@internal
class const MenuItemIntent(final GlassMenuItem item) extends Intent;

/// The spec of an item, an option or a submenu; an option is the row
/// [menuOptionRow] makes of it under [selection].
@internal
MenuRowSpec menuRowSpec(
  GlassMenuEntry entry, {
  GlassMenuSelection<Object?>? selection,
}) => switch (entry) {
  GlassSubmenu() => MenuRowSpec(
    title: entry.title,
    subtitle: entry.subtitle,
    hasIcon: entry.icon != null,
    enabled: entry.enabled,
    submenu: true,
    entry: entry,
  ),
  GlassMenuItem() => MenuRowSpec(
    title: entry.title,
    subtitle: entry.subtitle,
    hasIcon: entry.icon != null,
    enabled: entry.enabled,
    keepsOpen: entry.keepsMenuOpen,
    marked: entry.state != GlassMenuItemState.off,
    trailing: shownShortcutOf(entry),
    entry: entry,
  ),
  GlassPopUpItem<Object?>() => menuRowSpec(menuOptionRow(entry, selection)),
  _ => MenuRowSpec(title: '', enabled: false, entry: entry),
};

/// The row [option] draws as under [selection]: checked where its value is
/// the selection's, disabled with no selection, which asserts.
@internal
MenuOptionRow menuOptionRow(
  GlassPopUpItem<Object?> option,
  GlassMenuSelection<Object?>? selection,
) {
  assert(
    selection != null,
    "A GlassPopUpItem stands for a value of its menu's selection: give "
    'the menu a GlassMenuSelection, as GlassPopUpButton does.',
  );
  return MenuOptionRow(
    option,
    title: option.title,
    subtitle: option.subtitle,
    icon: option.icon,
    enabled: option.enabled && selection != null,
    state: selection != null && option.value == selection.value
        ? GlassMenuItemState.on
        : GlassMenuItemState.off,
  );
}

/// A [GlassPopUpItem] as the [GlassMenuItem] the menu draws, reads to
/// accessibility and finds by type select; choosing it reports the option's
/// value through the menu's selection.
@internal
final class const MenuOptionRow(
  /// The option the row stands for.
  final GlassPopUpItem<Object?> option, {
  required super.title,
  super.subtitle,
  super.icon,
  super.enabled,
  super.state,
}) extends GlassMenuItem {
  /// The row of [option].
  this;
}

/// How the layout places entries of [size].
@internal
MenuSpecSize menuSpecSize(GlassMenuElementSize size) => switch (size) {
  GlassMenuElementSize.small => MenuSpecSize.small,
  GlassMenuElementSize.medium => MenuSpecSize.medium,
  GlassMenuElementSize.large => MenuSpecSize.rows,
};
