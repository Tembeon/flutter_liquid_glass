import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/widgets.dart' show debugGlassBarItemOf;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether [node] is an entry of a menu, as a screen reader hears one.
bool isGlassMenuItem(SemanticsNode node) => const {
  SemanticsRole.menuItem,
  SemanticsRole.menuItemCheckbox,
  SemanticsRole.menuItemRadio,
}.contains(node.role);

// The text of [label], built under [owner]: what a widget of the app's own
// says shows only in what it builds. An icon builds its glyph, which is no
// text.
String? _textIn(Element owner, Widget? label) {
  if (label == null) return null;
  if (glassLabelTextOf(label) case final text?) return text;
  String? textFrom(Element element) {
    var found = glassLabelTextOf(element.widget);
    if (element.widget is Icon) return found;
    element.visitChildren((child) => found ??= textFrom(child));
    return found;
  }

  String? textAt(Element element) {
    if (identical(element.widget, label)) return textFrom(element);
    String? found;
    element.visitChildren((child) => found ??= textAt(child));
    return found;
  }

  return textAt(owner);
}

String? _readingOf(GlassTabDestination destination) =>
    destination.semanticLabel ?? glassLabelTextOf(destination.label);

bool _isTabOf(GlassTabDestination destination, String tab) =>
    destination.id == tab || _readingOf(destination) == tab;

bool _isGroupOf(GlassTabGroup group, String name) =>
    group.id == name ||
    (group.semanticLabel ?? glassLabelTextOf(group.label)) == name;

/// The group that hides the row of [tab] in a sidebar on screen, or null.
GlassTabGroup? glassGroupHiding(String tab) {
  for (final sidebar in find.byType(GlassTabSidebar).evaluate()) {
    final GlassTabSidebar(:destinations, :collapsedGroups) =
        sidebar.widget as GlassTabSidebar;
    for (final destination in destinations) {
      if (destination.group case final group?
          when group.collapsible &&
              collapsedGroups.contains(group.id) &&
              _isTabOf(destination, tab)) {
        return group;
      }
    }
  }
  return null;
}

/// The groups [GlassFinders.glassTabGroup] finds now, for a failure that looked
/// for another.
Set<String> glassTabGroupsShown() => {
  for (final row
      in find.byType(GlassTabSidebarRow).evaluate().map((e) => e.widget))
    if (row case GlassTabSidebarRow(
      details: GlassTabSidebarRowDetails(:final group?),
    ))
      ?_named(
        "'${group.id}'",
        group.semanticLabel ?? glassLabelTextOf(group.label),
      ),
};

// The tabs [element] shows: one, or each of several that share a label.
Iterable<GlassTabDestination> _tabsAt(Element element) sync* {
  final widget = element.widget;
  if (widget is GlassTabSidebarRow) {
    if (widget.details.group == null) yield widget.details.destination;
    return;
  }
  final bar = element.findAncestorWidgetOfExactType<GlassTabBar>();
  final column = bar == null ? _tabColumnAround(element) : null;
  final destinations =
      bar?.destinations ??
      column?.findAncestorWidgetOfExactType<GlassTabScaffold>()?.tabs;
  if (destinations == null) return;
  var slot = -1;
  for (final destination in destinations) {
    if (destination.sidebarOnly) continue;
    if (!destination.prominent) slot++;
    if (identical(destination.label, widget)) {
      yield destination;
      continue;
    }
    // A title too wide for its room is set again, its glyphs closer.
    if ((widget, destination.label) case (final Text title, final Text label)
        when title.data != null &&
            title.data == label.data &&
            element.findAncestorWidgetOfExactType<RawGlassSelector>() != null) {
      yield destination;
      continue;
    }
    // A prominent tab's circle draws its glyph alone, read as the tab.
    if (destination.prominent &&
        element is RenderObjectElement &&
        element.renderObject.debugSemantics?.label == _readingOf(destination)) {
      yield destination;
    }
    // iPhone Duo's column draws a tab's glyph alone.
    if (column != null &&
        !destination.prominent &&
        (identical(destination.icon, widget) ||
            identical(destination.selectedIcon, widget)) &&
        _tabColumnIndexOf(element, column) == slot) {
      yield destination;
    }
  }
}

/// Whether [widget] is the tabs of a `GlassTabScaffold` in iPhone Duo's column
/// of bars, which are no `GlassTabBar`.
bool isGlassTabColumn(Widget widget) =>
    widget is RawGlassSelector && widget.layout is TabColumnSelectorLayout;

/// Whether a search tab may stand in [element]: a tab bar, or a scaffold whose
/// tabs are iPhone Duo's column, which draws its search tab apart from them.
bool hasGlassSearchTab(Element element) => switch (element.widget) {
  GlassTabBar() => true,
  GlassTabScaffold(search: _?) => _hasTabColumn(element),
  _ => false,
};

bool _hasTabColumn(Element element) {
  var found = false;
  void look(Element child) {
    if (found) return;
    found = isGlassTabColumn(child.widget);
    child.visitChildren(look);
  }

  look(element);
  return found;
}

Element? _tabColumnAround(Element element) {
  Element? found;
  element.visitAncestorElements((ancestor) {
    if (isGlassTabColumn(ancestor.widget)) found = ancestor;
    return found == null;
  });
  return found;
}

// Which tab of [column] stands where [element] does: tabs may share one glyph.
int _tabColumnIndexOf(Element element, Element column) {
  final selector = column.widget as RawGlassSelector;
  final box = column.renderObject! as RenderBox;
  final glyph = element.renderObject! as RenderBox;
  final at = box.globalToLocal(
    glyph.localToGlobal(glyph.size.center(Offset.zero)),
  );
  return selector.layout
      .geometry(
        box.size.width,
        (_) => box.size,
        List.filled(selector.itemCount, 0),
      )
      .slots
      .indexWhere((slot) => slot.contains(at));
}

/// The tabs [GlassFinders.glassTab] finds now, each as it takes it, by its id
/// and by what it reads, for a failure that looked for another.
Set<String> glassTabsShown() => {
  for (final element
      in find
          .byElementPredicate((element) => _tabsAt(element).isNotEmpty)
          .evaluate())
    for (final tab in _tabsAt(element))
      ?_named(switch (tab.id) {
        final id? => "'$id'",
        null => null,
      }, _readingOf(tab)),
};

/// The bar items [GlassFinders.glassBarItem] finds now, each as it takes it,
/// by its key and by what it reads, for a failure that looked for another.
Set<String> glassBarItemsShown() => {
  for (final element
      in find
          .byWidgetPredicate((widget) => debugGlassBarItemOf(widget) != null)
          .evaluate())
    if (debugGlassBarItemOf(element.widget) case (:final key, :final title)?)
      ?_named(key?.toString(), title),
};

String? _named(String? identity, String? reading) => switch (reading) {
  null => identity,
  _ when identity == null => '"$reading"',
  _ => '$identity ("$reading")',
};

/// Finders for the widgets of `apple_liquid_glass`.
extension GlassFinders on CommonFinders {
  /// Finds [item] of a navigation bar or toolbar, as the bar draws it: its
  /// `GlassBarItem.key`, or the title a screen reader reads for it, its
  /// `semanticLabel` or else the text of its label.
  ///
  /// An item the bar has no room for is not found: it is a row in the menu of
  /// the bar's overflow button, titled More in English.
  /// `tester.pickGlassMenuItem(find.glassBarItem('More'), 'Delete')` picks it
  /// there.
  Finder glassBarItem(Object item, {bool skipOffstage = true}) =>
      byWidgetPredicate(
        (widget) => switch (debugGlassBarItemOf(widget)) {
          (:final key, title: _)? when item is LocalKey => key == item,
          (key: _, :final title)? => title == item,
          null => false,
        },
        description: 'the bar item $item',
        skipOffstage: skipOffstage,
      );

  /// Finds the tab of [tab] where it shows: the title a tab bar draws for
  /// it, the circle of a prominent tab, its row in a tab sidebar, a
  /// `GlassTabSidebarRow`, or its glyph in an iPhone Duo's column of bars,
  /// which shows no titles.
  ///
  /// [tab] is a `GlassTabDestination.id` (`GlassTab.id`), or what the tab
  /// reads: its `semanticLabel`, or the text of its label. Unlike
  /// `find.text`, it does not find the same title elsewhere, such as the
  /// navigation bar of the tab's page. A sidebar's rows of an app's own
  /// `rowBuilder` are not found. An id equal to another tab's reading finds
  /// both tabs.
  Finder glassTab(String tab, {bool skipOffstage = true}) => byElementPredicate(
    (element) => _tabsAt(element).any((shown) => _isTabOf(shown, tab)),
    description: 'the tab $tab',
    skipOffstage: skipOffstage,
  );

  /// Finds the header of [group] in a tab sidebar, a `GlassTabSidebarRow`.
  ///
  /// [group] is a `GlassTabGroup.id`, or what the header reads: its
  /// `semanticLabel`, or the text of its label. A header an app's own
  /// `rowBuilder` draws is not found.
  Finder glassTabGroup(String group, {bool skipOffstage = true}) =>
      byWidgetPredicate(
        (widget) => switch (widget) {
          GlassTabSidebarRow(
            details: GlassTabSidebarRowDetails(group: final shown?),
          ) =>
            _isGroupOf(shown, group),
          _ => false,
        },
        description: 'the header of the tab group $group',
        skipOffstage: skipOffstage,
      );

  /// Finds the button that shows or hides a sidebar: the tab sidebar's of a
  /// `GlassTabScaffold` or a `GlassTabSidebar`, or the list column's of a
  /// `GlassSplitView`.
  ///
  /// It finds the button by what a screen reader reads for it, Show Sidebar
  /// or Hide Sidebar in the app's `GlassLocalizations`, so like
  /// `find.bySemanticsLabel` it needs semantics on
  /// (`tester.ensureSemantics()`) and finds a button only while it is in the
  /// semantics tree. Where several shells show one, scope it:
  /// `find.descendant(of: shell, matching: find.glassSidebarButton())`.
  Finder glassSidebarButton({bool skipOffstage = true}) {
    if (!SemanticsBinding.instance.semanticsEnabled) {
      throw StateError(
        'Semantics are not enabled: call tester.ensureSemantics() before '
        'find.glassSidebarButton, and dispose its handle after.',
      );
    }
    return byElementPredicate(
      (element) {
        if (element is! RenderObjectElement) return false;
        final label = element.renderObject.debugSemantics?.label;
        if (label == null || label.isEmpty) return false;
        final strings = GlassLocalizations.of(element);
        return label == strings.showSidebarLabel ||
            label == strings.hideSidebarLabel;
      },
      description: 'the sidebar button',
      skipOffstage: skipOffstage,
    );
  }

  /// Finds the list row of [row]: its id (its section's, else its own
  /// `GlassListRow.id`), or the text of its title (of its child for a row
  /// without one), which is the first text the widget there shows. An id equal
  /// to another row's title finds both rows.
  Finder glassListRow(Object row, {bool skipOffstage = true}) =>
      byElementPredicate(
        (element) => switch (element.widget) {
          final GlassListRow widget =>
            (RawGlassList.maybeIdOf(element) ?? widget.id) == row ||
                _textIn(element, widget.title ?? widget.child) == row,
          _ => false,
        },
        description: 'the list row $row',
        skipOffstage: skipOffstage,
      );
}

/// Finders for what the widgets of `apple_liquid_glass` read to assistive
/// technology, for what is not one widget of its own.
extension GlassSemanticsFinders on CommonSemanticsFinders {
  /// Finds the entry titled [title] of a menu on screen, a `GlassMenuItem`
  /// or a `GlassSubmenu`, as a screen reader hears it: a menu item.
  ///
  /// Unlike `find.text`, it does not find the anchor, the page or a context
  /// menu's preview that show the same title. A menu's entries are drawn
  /// together and read one by one, so it finds them in the semantics tree:
  /// `tester.semantics.tap` acts on one, and the actions of `GlassTester`
  /// tap where one shows.
  FinderBase<SemanticsNode> glassMenuItem(String title, {FlutterView? view}) =>
      byPredicate(
        (node) => isGlassMenuItem(node) && node.label == title,
        describeMatch: (plurality) => switch (plurality) {
          Plurality.one => 'the menu entry $title',
          Plurality.zero || Plurality.many => 'menu entries $title',
        },
        view: view,
      );
}
