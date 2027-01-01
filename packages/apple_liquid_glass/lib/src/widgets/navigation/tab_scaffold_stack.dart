part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

/// A tab of a [GlassTabScaffold]: what its bar and sidebar show and the
/// page it starts from.
///
/// UIKit: `UITab`. SwiftUI: `Tab`. Flutter: `NavigationDestination` with
/// the page it selects.
///
/// [builder] builds the tab's root page, the bottom of its stack. With a
/// [detailPlaceholderBuilder], the tab is a list and the pages it opens: on a
/// regular width the root stands in a column beside the page pushed on it,
/// and the placeholder fills that place while nothing is pushed; on a
/// compact width the pages cover the list as any stack does.
///
/// It is the destination its bar and sidebar show, with its [id] required:
/// what the tab holds goes by it, so the tabs can be reordered, added and
/// removed and each keeps its pages, its list and its state.
///
/// The pages above the root are the [GlassTabController]'s, which
/// [GlassTabStack.push] and the controller's `push` write, or, given
/// [pages], the app's own list, as a [Navigator]'s `pages` are: an app that
/// keeps its pages in its own store, to build them again from its state or
/// to restore them, passes them here with [onDidRemovePage]. Neither is a
/// router.
///
/// See also:
///
///  * [GlassTabScaffold], which shows its tabs.
///  * [GlassTabDestination], a destination of a bar alone.
///  * [GlassTabController], which holds each tab's stack.
final class const GlassTab({
  /// What tells the tab apart: its selection, its pages, its list, what
  /// restoration brings back and the saved layout go by it, as UIKit's
  /// `UITab.identifier`. The ids of a scaffold's tabs differ.
  required String super.id,

  /// The tab's glyph, 24 points by default.
  ///
  /// NEAR, ours: the 24, not measured.
  required super.icon,

  /// The tab's title.
  required super.label,

  /// Builds the tab's root page, the first time the tab is selected and
  /// again with each new widget the app gives the scaffold.
  ///
  /// A change of tab or the search does not build it again: a page that
  /// shows either listens to the [GlassTabController] or reads
  /// [GlassSearchController.of].
  required final WidgetBuilder builder,

  /// Builds what the detail column shows while nothing is pushed on the root,
  /// or null for a tab that is one stack at every width.
  ///
  /// It stands on a page with an empty navigation bar, which holds the split
  /// view's sidebar button while the root's column is hidden. A tab with one
  /// is a [GlassSplitView] at every width, its root the primary column and its
  /// pages the secondary column's ([GlassSplitView.secondaryPages]), so a
  /// page keeps its state as the tab stacks them and stands them side by side.
  final WidgetBuilder? detailPlaceholderBuilder,

  /// Whether the list column beside the pages has its button, the split view's
  /// sidebar button, which hides and shows it
  /// ([GlassSplitView.showsSidebarButton]).
  ///
  /// Without it the column always shows, and a drag of its edge stops at its
  /// minimum.
  final bool showsListButton = true,

  /// Called when the user selects the tab already selected, from its bar
  /// or its sidebar row, as an app scrolls the tab's page to its top; null
  /// pops the tab's stack to its root page, as UIKit does.
  final VoidCallback? onReselected,

  /// The pages above the tab's root, bottom first, which the app owns, or
  /// null for the pages the [GlassTabController] holds.
  ///
  /// The scaffold shows them as given and keeps no copy: a page goes when
  /// the app's list no longer has it, and every page the user or the
  /// scaffold takes off reaches [onDidRemovePage]. A page without a key is
  /// matched by its place, as a [Navigator] matches its pages: a list built
  /// again with new keyless pages keeps their state, and a keyless page put
  /// where another stood takes over that page's state. Give a page that is a
  /// thing of its own a key, and put no page in the list twice.
  /// [GlassTabStack.push] does not add to them; the app adds a page to its
  /// list.
  final List<GlassPage<Object?>>? pages,

  /// Called with each page of [pages] the user or the scaffold takes off,
  /// top first: a back swipe or the back button, [GlassTabStack.pop] and
  /// [GlassTabStack.popToRoot], and a selection of the selected tab without
  /// [onReselected]. The app removes the page from its list. A change of the
  /// list by the app itself calls nothing, as with [Navigator.onDidRemovePage].
  ///
  /// Given exactly when [pages] is.
  final ValueChanged<GlassPage<Object?>>? onDidRemovePage,
  super.selectedIcon,
  super.badge,
  super.enabled,
  super.semanticLabel,
  super.atSidebarEnd,
  super.sidebarOnly,
  super.prominent,
  super.drop,
  super.group,
  super.menuChildren,
}) extends GlassTabDestination {
  /// Creates a tab called [id] showing [icon] and [label] whose root page
  /// [builder] builds.
  this
    : assert(
        (pages == null) == (onDidRemovePage == null),
        'A GlassTab takes pages and onDidRemovePage together, or neither.',
      );

  @override
  String get id => super.id!;
}

/// The selected tab and the stack of pages on each tab of a
/// [GlassTabScaffold].
///
/// UIKit: `UITabBarController.selectedTab` with each tab's
/// `UINavigationController.viewControllers`. Flutter: `TabController`.
///
/// The scaffold makes one when it is given none. An app that opens a tab
/// and its pages from outside, from a link or a notification, or keeps
/// them across launches gives its own and sets [selectedTab] and
/// [setPages]. The scaffold writes here too: a tap on the bar selects, a
/// back swipe pops, so listeners hear what the hand did.
///
/// Everything here goes by the tabs' ids ([GlassTab.id]): reordering the
/// scaffold's tabs moves nothing and tells the listeners nothing, and a tab
/// the scaffold no longer has takes its pages and its list along, without
/// a word to the listeners, as the app removed it.
///
/// See also:
///
///  * [GlassTabScaffold], which it controls.
///  * [GlassTabStack], a stack as a page on it sees it.
///  * [GlassTabLayoutState], what it keeps of the layout.
base class GlassTabController({String? initialTab}) extends ChangeNotifier {
  /// Creates a controller with the tab [initialTab] selected, or the
  /// scaffold's first enabled tab when it is null.
  this : _selectedTab = initialTab;

  String? _selectedTab;
  final Map<String, List<GlassPage<Object?>>> _stacks = {};
  bool? _showsSidebar;
  double? _sidebarWidth;
  bool _showsSidebarAsRail = false;
  bool _remembersSidebar = false;
  Set<String> _collapsedGroups = const {};
  // The tabs whose app owns their pages, of the scaffold this controls.
  Set<String> _appOwned = const {};
  bool _restoring = false;
  final Map<String, GlassSplitViewController> _splits = {};

  /// The id of the selected tab, or null for the scaffold's first enabled
  /// tab.
  ///
  /// A tab the scaffold does not have, as one the app removed, shows the
  /// scaffold's first enabled tab too and stays as it is here: the scaffold
  /// writes back only what a hand does, so a tap on the tab shown then
  /// selects it. Where this is null, a tap on that tab is a tap on the
  /// selected tab ([GlassTab.onReselected]).
  String? get selectedTab => _selectedTab;
  set selectedTab(String? value) {
    if (value == _selectedTab) return;
    _selectedTab = value;
    notifyListeners();
  }

  /// Whether the tab sidebar shows, as a sidebar or as [showsSidebarAsRail] has
  /// it, or null for what the layout shows by itself: the rail, the sidebar
  /// where it stands beside the content, its button alone where the sidebar
  /// would cover the content.
  ///
  /// A layout whose sidebar cannot hide shows it whatever this says.
  ///
  /// The sidebar buttons, a tap on the content the sidebar dims and a drag
  /// of the sidebar's edge write here. Unless the scaffold's
  /// [GlassTabLayoutPolicy.remembersSidebar], a change between those two
  /// layouts, such as a rotation, sets it back to null without telling the
  /// listeners, as UIKit shows the sidebar by itself on a rotation to
  /// landscape; a rail stays as it is, as it looks the same in both.
  bool? get showsSidebar => _showsSidebar;
  set showsSidebar(bool? value) {
    if (value == _showsSidebar) return;
    _showsSidebar = value;
    notifyListeners();
  }

  /// The width a hand gave the tab sidebar, or null for the layout's
  /// preferred width ([GlassTabLayout.sidebarWidth]).
  ///
  /// The scaffold draws it within the layout's limits, leaving the content
  /// [GlassTabLayout.minContentWidth]: a narrower window draws the
  /// sidebar narrower and keeps this width. A drag of the sidebar's edge
  /// writes here when the hand lets go, its arrow keys at once, and a
  /// double tap on it sets it back to null.
  double? get sidebarWidth => _sidebarWidth;
  set sidebarWidth(double? value) {
    if (value == _sidebarWidth) return;
    _sidebarWidth = value;
    notifyListeners();
  }

  /// Whether the tab sidebar shows as a rail of its tabs' icons,
  /// [GlassTabLayout.railWidth] wide and beside the content in either
  /// layout, where [showsSidebar] shows it and the layout folds the
  /// sidebar ([GlassTabLayout.sidebarFolds]).
  ///
  /// A drag of the sidebar's edge past its minimum folds it into the rail,
  /// and past the rail hides it; a drag back out of the rail unfolds it,
  /// as do the arrow keys on its edge. The sidebar's button shows the
  /// sidebar in the form chosen last, and a double tap on the edge sets
  /// this back to false.
  bool get showsSidebarAsRail => _showsSidebarAsRail;
  set showsSidebarAsRail(bool value) {
    if (value == _showsSidebarAsRail) return;
    _showsSidebarAsRail = value;
    notifyListeners();
  }

  /// The ids of the groups whose rows the tab sidebar hides under their headers
  /// ([GlassTabGroup.id]); none by default.
  ///
  /// A tap on a header writes here. A group stays collapsed while a tab of it
  /// is selected, by the app or a key too: no row shows the selection then. A
  /// change moves the rows as the sidebar's own does, or puts them at once
  /// inside `withoutAnimation`. An id without a group, as one whose tabs are
  /// gone, is kept until the group is back.
  ///
  /// The set cannot be changed in place: give another.
  Set<String> get collapsedGroups => _collapsedGroups;
  set collapsedGroups(Set<String> value) {
    if (setEquals(value, _collapsedGroups)) return;
    _collapsedGroups = Set.unmodifiable(value);
    notifyListeners();
  }

  void _forgetSidebar() {
    if (!_showsSidebarAsRail) _showsSidebar = null;
  }

  // Shows the sidebar in the form [rail] says, as a hand folding it into
  // the rail or out of it does.
  void _showSidebar({required bool rail}) {
    if ((_showsSidebar ?? false) && _showsSidebarAsRail == rail) return;
    _showsSidebar = true;
    _showsSidebarAsRail = rail;
    notifyListeners();
  }

  void _resetSidebar() {
    if (_sidebarWidth == null && !_showsSidebarAsRail) return;
    _sidebarWidth = null;
    _showsSidebarAsRail = false;
    notifyListeners();
  }

  /// The split view controller of the tab [tab] where it shows its list
  /// column beside its pages ([GlassTab.detailPlaceholderBuilder]): the width
  /// a hand gave the column and whether it shows, kept across a change of tab
  /// and of width as the tab's pages are.
  ///
  /// This controller makes it the first time it is asked, its listeners hear
  /// its changes, and it goes with the tab.
  GlassSplitViewController splitOf(String tab) =>
      _splits[tab] ??= GlassSplitViewController()..addListener(_splitChanged);

  void _splitChanged() {
    if (!_restoring) notifyListeners();
  }

  /// What the user chose of the layout, to keep across launches: the
  /// sidebar's width and form, its collapsed groups, each list's width and
  /// whether it shows, and whether the sidebar shows where the scaffold's
  /// policy remembers it ([GlassTabLayoutPolicy.remembersSidebar]).
  ///
  /// ```dart
  /// controller.layoutState = GlassTabLayoutState.fromJson(saved);
  /// controller.addListener(() => store(controller.layoutState.toJson()));
  /// ```
  ///
  /// Setting it replaces every choice and tells the listeners once.
  GlassTabLayoutState get layoutState => GlassTabLayoutState(
    showsSidebar: _remembersSidebar ? _showsSidebar : null,
    sidebarWidth: _sidebarWidth,
    showsSidebarAsRail: _showsSidebarAsRail,
    collapsedGroups: _collapsedGroups,
    lists: {
      for (final MapEntry(key: tab, value: split) in _splits.entries)
        if (split.state case final state when !state.isEmpty) tab: state,
    },
  );
  set layoutState(GlassTabLayoutState state) {
    _restoring = true;
    for (final tab in {..._splits.keys, ...state.lists.keys}) {
      splitOf(tab).state = state.lists[tab] ?? const GlassSplitViewState();
    }
    _restoring = false;
    _showsSidebar = state.showsSidebar;
    _sidebarWidth = state.sidebarWidth;
    _showsSidebarAsRail = state.showsSidebarAsRail;
    _collapsedGroups = Set.unmodifiable(state.collapsedGroups);
    notifyListeners();
  }

  /// The pages pushed on the root of the tab [tab], bottom first; none for
  /// a tab whose app owns its pages ([GlassTab.pages]).
  List<GlassPage<Object?>> pagesOf(String tab) =>
      List.unmodifiable(_stacks[tab] ?? const <GlassPage<Object?>>[]);

  /// Puts [pages] on the root of the tab [tab], in place of what it had;
  /// an empty list leaves the root alone.
  ///
  /// It is an error to put pages on a tab whose app owns its pages
  /// ([GlassTab.pages]), with this or with [push]: the app changes its list.
  ///
  /// Each page is a page of its own, as each push is: a page put where
  /// another stood starts afresh unless the two share a key, and a page of
  /// an equal key in a later list takes over the state of the one before,
  /// so an app that builds its pages again keeps them alive by their keys.
  /// The keys of one tab's pages differ.
  void setPages(String tab, List<GlassPage<Object?>> pages) {
    final old = _stacks[tab] ?? const <GlassPage<Object?>>[];
    if (listEquals(old, pages)) return;
    assert(
      !_appOwned.contains(tab),
      "GlassTabController.setPages or push on the tab '$tab', whose app owns "
      'its pages: change the GlassTab.pages of that tab instead.',
    );
    assert(
      pages.map((page) => page.key).nonNulls.toSet().length ==
          pages.where((page) => page.key != null).length,
      "Two pages of the tab '$tab' have one key: give each a key that "
      'names what it shows.',
    );
    if (pages.isEmpty) {
      _stacks.remove(tab);
    } else {
      _stacks[tab] = List.of(pages);
    }
    notifyListeners();
  }

  /// Pushes [page] on top of the tab [tab].
  void push(String tab, GlassPage<Object?> page) =>
      setPages(tab, [...pagesOf(tab), page]);

  /// Takes the top page off the tab [tab]; the root stays. A tab whose app
  /// owns its pages ([GlassTab.pages]) has none here: its stack pops through
  /// [GlassTabStack.pop] or the app's list.
  void pop(String tab) {
    final pages = pagesOf(tab);
    if (pages.isEmpty) return;
    setPages(tab, pages.sublist(0, pages.length - 1));
  }

  /// Takes every page off the tab [tab], down to its root; as [pop], none
  /// of a tab whose app owns its pages.
  void popToRoot(String tab) => setPages(tab, const []);

  /// Keeps the pages of the tab [tab] up to [depth], the root being 0, and
  /// puts [page] above them.
  void _pushAbove(String tab, int depth, GlassPage<Object?> page) {
    final pages = pagesOf(tab);
    setPages(tab, [...pages.take(depth), page]);
  }

  // Lets go of what the tabs [gone] held, which the scaffold no longer
  // has, telling no listener: the app removed them, and no tab shown reads
  // them.
  void _drop(Iterable<String> gone) {
    final splits = [
      for (final tab in gone) ?_splits.remove(tab),
    ];
    for (final tab in gone) {
      _stacks.remove(tab);
    }
    if (splits.isEmpty) return;
    // After the frame: the split views of the removed tabs listen to their
    // controllers until they unmount in it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final split in splits) {
        split.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final split in _splits.values) {
      split.dispose();
    }
    super.dispose();
  }
}

/// The stack of a tab of a [GlassTabScaffold] as a page on it sees it.
///
/// ```dart
/// onTap: () => GlassTabStack.of(context).push(
///   GlassPage(key: ValueKey(message), child: MessagePage(message)),
/// ),
/// ```
///
/// [push] puts a page right above the page that calls it, dropping what was
/// above: a row of the root list opens its page in the detail column on a
/// regular width, in place of the one open there, and a page pushes the
/// next one on top. A compact width shows the same stack as pages covering
/// each other, so the app makes the same call at every width.
///
/// See also:
///
///  * [GlassTabController], which reaches every stack from outside.
///  * [GlassTabs], all tabs of the scaffold.
///  * [GlassPage], what it pushes.
@immutable
final class const GlassTabStack._(
  final _GlassTabScaffoldState _scaffold,

  /// The id of the tab whose stack this is.
  final String tab,

  /// Where the page stands on the stack: 0 for the tab's root page, 1 for
  /// the first page pushed on it.
  final int depth,
) {
  /// The stack the page at [context] stands on.
  ///
  /// It is an error to call this outside a tab of a [GlassTabScaffold], as on
  /// the page of its search ([GlassTabScaffold.searchBuilder]).
  static GlassTabStack of(BuildContext context) {
    final stack = maybeOf(context);
    if (stack == null) {
      throw debugNoneAbove(
        context,
        caller: 'GlassTabStack.of',
        needs: 'tab of a GlassTabScaffold',
        hint:
            'Give it the context of a widget on a page of a tab. A sheet or an '
            'alert stands over the tabs, not in one: take the stack before '
            "showing it. The page of the scaffold's search stands in no tab "
            'either: from there, and in an app without tabs, push with '
            'Navigator.push(context, GlassPageRoute(builder: ...)).',
      );
    }
    return stack;
  }

  /// The stack the page at [context] stands on, or null outside a tab of a
  /// [GlassTabScaffold].
  static GlassTabStack? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GlassTabStackScope>()?.stack;

  /// The page at [depth], with what it was pushed with, or null for the
  /// tab's root page.
  GlassPage<Object?>? get page {
    if (depth == 0) return null;
    final pages = _scaffold._pagesOf(tab);
    return depth <= pages.length ? pages[depth - 1] : null;
  }

  /// Shows [page] right above this page, in place of the pages that were
  /// above it.
  ///
  /// The page is a page of its own, even where it takes the place of a page
  /// without a key. It is an error to push on a tab whose app owns its pages
  /// ([GlassTab.pages]): the app adds the page to its list.
  void push(GlassPage<Object?> page) => _scaffold._pushAbove(tab, depth, page);

  /// Takes this page off the stack with the pages above it; the root page
  /// stays.
  void pop() {
    if (depth > 0) _scaffold._popTo(tab, depth - 1);
  }

  /// Takes every page off the stack, down to the root page, and every route
  /// pushed with `Navigator.push`.
  void popToRoot() => _scaffold._popToRoot(tab);

  @override
  bool operator ==(Object other) =>
      other is GlassTabStack &&
      identical(other._scaffold, _scaffold) &&
      other.tab == tab &&
      other.depth == depth;

  @override
  int get hashCode => Object.hash(_scaffold, tab, depth);

  @override
  String toString() =>
      'GlassTabStack(${describeIdentity(_scaffold)}, $tab, $depth)';
}

/// The tabs of a [GlassTabScaffold] as a widget in it sees them.
///
/// UIKit: `UIViewController.tabBarController`, with its `tabs` and its
/// `selectedTab`. Flutter: `DefaultTabController.of`, which knows no more than
/// how many tabs there are.
///
/// ```dart
/// Widget albums(BuildContext context) {
///   final tabs = GlassTabs.of(context);
///   return GlassListSection(
///     header: const Text('Albums'),
///     children: [
///       for (final tab in tabs.all)
///         if (tab.group?.id == 'albums')
///           GlassListRow(
///             leading: tab.icon,
///             title: tab.label,
///             onPressed: () => tabs.select(tab.id),
///           ),
///     ],
///   );
/// }
/// ```
///
/// A widget on a page of a tab finds them, on a page pushed on it and on the
/// page of the search too, and so does one in the scaffold's bar or sidebar,
/// such as its [GlassTabScaffold.sidebarHeader].
///
/// See also:
///
///  * [GlassTabStack], the pages of one tab.
///  * [GlassTabController], which selects a tab from outside the scaffold.
///  * [GlassSelectTabIntent], which selects one by a key.
@immutable
final class const GlassTabs._(
  final _GlassTabScaffoldState _scaffold,

  /// Every tab of the scaffold in the order of [GlassTabScaffold.tabs]: those
  /// the sidebar alone shows ([GlassTabDestination.sidebarOnly]) too, each
  /// with its [GlassTabDestination.group].
  final List<GlassTab> all,

  /// The tab whose page shows, or null while the search's page does and where
  /// the scaffold has no tabs.
  final GlassTab? selected,
) {
  /// The tabs of the closest [GlassTabScaffold] around [context], whose widget
  /// builds again as they change or another is selected.
  ///
  /// It is an error to call this outside a [GlassTabScaffold].
  static GlassTabs of(BuildContext context) {
    final tabs = maybeOf(context);
    if (tabs == null) {
      throw debugNoneAbove(
        context,
        caller: 'GlassTabs.of',
        needs: 'GlassTabScaffold',
        hint:
            'Give it the context of a widget in the scaffold, such as one on a '
            'page of a tab. A sheet or an alert stands over the scaffold, not '
            'in it: take the tabs before showing it.',
      );
    }
    return tabs;
  }

  /// The tabs of the closest [GlassTabScaffold] around [context], or null
  /// outside one.
  static GlassTabs? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GlassTabsScope>()?.tabs;

  /// What selects the tabs and holds their pages and the sidebar's state, such
  /// as its [GlassTabController.collapsedGroups]: the app's
  /// [GlassTabScaffold.controller], or the scaffold's own.
  ///
  /// Listen to it for a change of what is not the selected tab.
  GlassTabController get controller => _scaffold._controller;

  /// Selects the tab [id] as a tap on its row in the sidebar does: it closes
  /// the scaffold's search, and a tab selected already goes back to its root
  /// page or calls its [GlassTab.onReselected].
  ///
  /// A tab that is disabled or gone stays as it is.
  void select(String id) {
    final index = _scaffold.widget.tabs.indexWhere((tab) => tab.id == id);
    if (index < 0 || !_scaffold.widget.tabs[index].enabled) return;
    _scaffold._selectListed(index);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassTabs &&
      identical(other._scaffold, _scaffold) &&
      identical(other.selected, selected) &&
      listEquals(other.all, all);

  @override
  int get hashCode => Object.hash(_scaffold, selected, Object.hashAll(all));

  @override
  String toString() =>
      'GlassTabs(${describeIdentity(_scaffold)}, '
      '${[for (final tab in all) tab.id].join(', ')}; '
      'selected: ${selected?.id})';
}

class const _GlassTabsScope({
  required final GlassTabs tabs,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlassTabsScope oldWidget) => tabs != oldWidget.tabs;
}

class const _GlassTabStackScope({
  required final GlassTabStack stack,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlassTabStackScope oldWidget) =>
      stack != oldWidget.stack;
}
