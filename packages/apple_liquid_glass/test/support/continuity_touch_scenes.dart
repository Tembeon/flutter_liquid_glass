part of 'continuity_scenes.dart';

/// Rows of every kind a menu holds.
List<GlassMenuEntry> _mixedMenu(Stage s, String of, {VoidCallback? opens}) => [
  if (opens != null) GlassMenuItem(title: 'Open $of', onPressed: opens),
  GlassMenuSection(
    elementSize: GlassMenuElementSize.small,
    children: [
      for (final name in const ['Copy', 'Paste', 'Share'])
        GlassMenuItem(title: name, icon: _icon(name.length), onPressed: () {}),
    ],
  ),
  GlassMenuItem(
    title: 'Rename $of',
    subtitle: s.on('explained') ? 'and tell the others' : null,
    onPressed: () {},
  ),
  GlassMenuItem(
    title: 'Pinned',
    keepsMenuOpen: true,
    state: s.on('pinned') ? GlassMenuItemState.on : GlassMenuItemState.off,
    onPressed: () => s.turn('pinned'),
  ),
  const GlassMenuDivider(),
  GlassSubmenu(
    title: 'Move $of',
    children: [
      for (var i = 0; i < 3 + s['entries'] % 3; i++)
        GlassMenuItem(title: 'Shelf $i', onPressed: () {}),
    ],
  ),
  for (var i = 0; i < s['entries'] % 3; i++)
    GlassMenuItem(title: 'More $i', onPressed: () {}),
];

const _narrowMenu = GlassMenuStyle(metrics: GlassMenuMetrics(width: 220));

Widget _card(int i) => SizedBox(
  height: 110,
  child: ColoredBox(
    color: Color(0xFF305070 + i * 0x080604),
    child: Center(child: Text('card $i')),
  ),
);

void _openCard(Stage s, int i, MotionSource source) {
  s.previews++;
  if (s.navigator.currentState!.canPop()) return;
  s.push(
    source: source,
    () => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text('Card $i'),
        trailing: [_item('Share')],
      ),
      child: _card(i),
    ),
  );
}

GlassBarItem _menuItem(Stage s, String name) => GlassBarItem(
  key: ValueKey(name),
  icon: _icon(name.length),
  semanticLabel: name,
  menuChildren: _mixedMenu(s, name),
);

void _showForm(Stage s) {
  if (s.sheet.isAttached) return;
  unawaited(
    showGlassSheet<void>(
      context: s.context,
      controller: s.sheet,
      sizing: GlassSheetSizing.form,
      detents: _medium,
      source: s.on('zooms') ? s.source : null,
      builder: (context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('New event'),
            leading: [_words('Cancel')],
            trailing: [
              _menuItem(s, 'Options'),
              if (!s.on('swapped')) _words('Add', prominent: true),
            ],
          ),
          child: ListView(
            controller: GlassSheet.scrollControllerOf(context),
            padding: const EdgeInsets.fromLTRB(20, 80, 20, 40),
            children: [
              GlassTextField(controller: s.field, placeholder: 'Name'),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: GlassPopUpButton<int>(
                  value: s['pop up'] % 3,
                  onChanged: (i) => s.change(() => s._values['pop up'] = i),
                  menuChildren: [
                    for (var i = 0; i < 3; i++)
                      GlassPopUpItem<int>(value: i, title: 'Choice $i'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: GlassMenuAnchor(
                  controller: s.menu,
                  menuChildren: _mixedMenu(s, 'event'),
                  builder: (_, menu, _) => GlassButton(
                    onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                    child: const Text('Repeat'),
                  ),
                ),
              ),
              for (var i = 0; i < 20; i++)
                SizedBox(height: 44, child: Text('line $i')),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showPlayer(Stage s) {
  if (s.navigator.currentState!.canPop()) return;
  unawaited(s.navigator.currentState!.push(_player(s)));
}

Route<void> _player(Stage s) => GlassPageRoute<void>(
  source: s.source,
  builder: (_) => ListenableBuilder(
    listenable: s,
    builder: (_, _) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(trailing: [_menuItem(s, 'Song')]),
      child: ColoredBox(
        color: const Color(0xFF503060),
        child: Center(child: Text('Song ${s['song']} plays')),
      ),
    ),
  ),
);

void _openNested(Stage s, MotionSource source) {
  final i = s.nestedSources.length - 1;
  if (i > 3 || !identical(source, s.nestedSources.last)) return;
  final next = MotionSource();
  s.nestedSources.add(next);
  unawaited(
    s.navigator.currentState!
        .push(
          GlassPageRoute<void>(
            source: source,
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: Text('Depth $i'),
                  trailing: [if (s.on('extra')) _item('Extra'), _item('Add')],
                ),
                child: ColoredBox(
                  color: Color(0xFF406030 + i * 0x201008),
                  child: i < 3
                      ? _nestedSource(s, i + 1, next)
                      : const Center(child: Text('the last')),
                ),
              ),
            ),
          ),
        )
        .whenComplete(() => s.nestedSources.remove(next)),
  );
}

Widget _nestedSource(Stage s, int i, MotionSource source) => AnimatedAlign(
  duration: const Duration(milliseconds: 500),
  alignment: s.on('moved')
      ? const Alignment(0.7, 0.5)
      : const Alignment(-0.6, -0.3),
  child: GestureDetector(
    onTap: () => _openNested(s, source),
    child: GlassZoomSource(
      source: source,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 150,
        height: s.on('wide') ? 190 : 100,
        child: ColoredBox(
          color: Color(0xFF406030 + i * 0x201008),
          child: Center(child: Text('into $i')),
        ),
      ),
    ),
  ),
);

/// What a hand does to menus, sheets, zooms and bars: it presses, holds and
/// slides over what answers it, and drags pages back from their edge.
final List<Scene> _touchScenes = [
  Scene(
    'cards and their menus',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Cards'),
      child: ListView(
        controller: s.scroll,
        padding: const EdgeInsets.fromLTRB(20, 130, 20, 40),
        children: [
          for (var i = 0; i < 9; i++)
            if (!s.gone.contains(i))
              Padding(
                key: ValueKey(i),
                padding: const EdgeInsets.only(bottom: 16),
                child: FractionallySizedBox(
                  alignment: i.isEven
                      ? AlignmentDirectional.centerStart
                      : AlignmentDirectional.centerEnd,
                  widthFactor: i % 3 == 0 ? 1 : 0.5,
                  child: GlassContextMenu(
                    controller: i == 1 ? s.menu : null,
                    style: s.on('narrow') ? _narrowMenu : null,
                    onPreviewPressed: (source) => _openCard(s, i, source),
                    previewBuilder: i % 3 == 2
                        ? (_) => SizedBox(
                            width: 300,
                            height: 200,
                            child: ColoredBox(
                              color: Color(0xFF305070 + i * 0x080604),
                              child: Center(child: Text('a look at $i')),
                            ),
                          )
                        : null,
                    menuChildren: _mixedMenu(
                      s,
                      'card $i',
                      opens: () => _openCard(s, i, s.rows[i]),
                    ),
                    child: GlassZoomSource(
                      source: s.rows[i],
                      child: _card(i),
                    ),
                  ),
                ),
              ),
        ],
      ),
    ),
    {
      'open': (s) => s.menu.open(),
      'close': (s) => s.menu.close(),
      '!entries': (s) => s.turn('entries'),
      '!explained': (s) => s.turn('explained'),
      '!narrow': (s) => s.turn('narrow'),
      '!card goes': (s) => s.change(() => s.gone.add(s.gone.length + 2)),
      '!cards back': (s) => s.change(s.gone.clear),
      'pop': (s) => s.pop(),
      ..._scrolls,
    },
    deeds: const [
      Deed.press,
      Deed.press,
      Deed.press,
      Deed.press,
      Deed.press,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.grab,
      Deed.grab,
      Deed.back,
    ],
  ),
  Scene(
    'bars and their menus',
    (s) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Draft'),
        titleMenu: _mixedMenu(s, 'draft'),
        leading: [if (s.on('leading')) _menuItem(s, 'Folder')],
        trailing: [
          if (s.on('extra')) _item('Extra'),
          _menuItem(s, 'More'),
          if (s.on('swapped')) _words('Done', prominent: true),
        ],
      ),
      toolbar: GlassToolbar(
        items: [
          _menuItem(s, 'Format'),
          if (s.on('tool')) _words('Mark all'),
          const GlassBarSpacer.flexible(),
          _item('Compose'),
          _menuItem(s, 'Sort by'),
        ],
      ),
      child: _rows(s, scroll: s.scroll),
    ),
    {
      'extra item': (s) => s.turn('extra'),
      'swapped item': (s) => s.turn('swapped'),
      'leading item': (s) => s.turn('leading'),
      'tool': (s) => s.turn('tool'),
      '!entries': (s) => s.turn('entries'),
      '!explained': (s) => s.turn('explained'),
      ..._scrolls,
      'push': (s) => s.push(
        () => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Letter'),
            trailing: [_menuItem(s, 'More'), _words('Edit')],
          ),
          toolbar: GlassToolbar(items: [_menuItem(s, 'Reply')]),
          child: const Center(child: Text('Dear reader')),
        ),
      ),
      'pop': (s) => s.pop(),
    },
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.press,
      Deed.press,
      Deed.back,
    ],
  ),
  Scene(
    'a form in a sheet',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Calendar'),
      child: Align(
        alignment: const Alignment(0, 0.5),
        child: GlassZoomSource(
          source: s.source,
          child: GlassButton(
            onPressed: () => _showForm(s),
            child: const Text('New event'),
          ),
        ),
      ),
    ),
    {
      'show': _showForm,
      'zooms': (s) => s.turn('zooms'),
      'pop': (s) => s.pop(),
      'large': (s) => _detent(s, GlassSheetDetent.large),
      'medium': (s) => _detent(s, GlassSheetDetent.medium),
      'open': (s) {
        if (s.sheet.isAttached) s.menu.open();
      },
      'close': (s) => s.menu.close(),
      '!entries': (s) => s.turn('entries'),
      'swapped item': (s) => s.turn('swapped'),
      'alert': _alert,
    },
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.press,
      Deed.press,
      Deed.grab,
      Deed.grab,
      Deed.grab,
      Deed.swipe,
      Deed.swipe,
    ],
  ),
  Scene(
    'a form in a resized window',
    (s) => _touchScenes
        .firstWhere((scene) => scene.name == 'a form in a sheet')
        .page(s),
    {
      'show': _showForm,
      'zooms': (s) => s.turn('zooms'),
      'pop': (s) => s.pop(),
      'large': (s) => _detent(s, GlassSheetDetent.large),
      'medium': (s) => _detent(s, GlassSheetDetent.medium),
      'over': (s) => unawaited(
        showGlassSheet<void>(
          context: s.context,
          detents: _medium,
          builder: (_) => const Center(child: Text('second sheet')),
        ),
      ),
    },
    deeds: const [
      Deed.resize,
      Deed.resize,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.grab,
      Deed.grab,
    ],
    window: const Size(1194, 834),
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(375, 834),
      Size(932, 430),
    ],
  ),
  Scene(
    'zooms out of zooms',
    (s) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Rooms')),
      child: _nestedSource(s, 0, s.source),
    ),
    {
      'into': (s) => _openNested(s, s.nestedSources.last),
      'pop': (s) => s.pop(),
      'all back': (s) =>
          s.navigator.currentState!.popUntil((route) => route.isFirst),
      'anchor moves': (s) => s.turn('moved'),
      '!wider': (s) => s.turn('wide'),
      'extra item': (s) => s.turn('extra'),
    },
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.grab,
      Deed.grab,
      Deed.grab,
      Deed.grab,
      Deed.back,
      Deed.back,
    ],
  ),
  Scene(
    'tabs with a player',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      search: GlassTabBarSearch(controller: s.search),
      searchBuilder: (_) => const Center(child: Text('results')),
      bottomAccessory: s.on('no player')
          ? null
          : GlassZoomSource(
              source: s.source,
              borderRadius: BorderRadius.circular(24),
              pullToOpen: AxisDirection.up,
              openRoute: () => _player(s),
              child: SizedBox(
                height: 48,
                child: Center(child: Text('Song ${s['song']}')),
              ),
            ),
      tabs: [
        for (var i = 0; i < 3; i++)
          GlassTab(
            id: 'Tab $i',
            icon: _icon(i),
            label: Text('Tab $i'),
            badge: s.on('badge') && i == 1 ? const Text('3') : null,
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => GlassPageScaffold(
                navigationBar: _bar(s, 'Page $i'),
                child: _rows(s, scroll: i == 0 ? s.scroll : null),
              ),
            ),
          ),
      ],
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      '!song': (s) => s.turn('song'),
      'player': (s) => s.turn('no player'),
      'badge': (s) => s.turn('badge'),
      'open': _showPlayer,
      'pop': (s) => s.pop(),
      ..._scrolls,
      ..._barActions,
    },
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.pull,
      Deed.pull,
      Deed.pull,
      Deed.pull,
      Deed.grab,
      Deed.grab,
      Deed.swipe,
      Deed.swipe,
    ],
  ),
  Scene(
    'tabs in every window',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      minimizeBehavior: s.on('minimizes')
          ? GlassTabBarMinimizeBehavior.never
          : GlassTabBarMinimizeBehavior.onScrollDown,
      search: s.on('no search')
          ? null
          : GlassTabBarSearch(controller: s.search),
      searchBuilder: s.on('no search')
          ? null
          : (_) => const Center(child: Text('results')),
      bottomAccessory: s.on('accessory')
          ? const SizedBox(height: 48, child: Center(child: Text('Song')))
          : null,
      tabs: [
        for (var i = 0; i < 3; i++)
          GlassTab(
            id: 'Tab $i',
            icon: _icon(i),
            label: Text('Tab $i'),
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => GlassPageScaffold(
                navigationBar: _bar(s, 'Page $i'),
                child: _rows(s, scroll: i == 0 ? s.scroll : null),
              ),
            ),
          ),
      ],
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      '!accessory': (s) => s.turn('accessory'),
      '!minimizes': (s) => s.turn('minimizes'),
      '!no search': (s) => s.turn('no search'),
      '!search opens': (s) {
        if (!s.on('no search')) s.search.openView();
      },
      '!search closes': (s) => s.search.closeView(),
      '!sidebar': (s) => s.tabs.sidebarShown = !(s.tabs.sidebarShown ?? true),
      'push': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        final depth = s.tabs.pagesOf(tab).length;
        if (depth > 2) return;
        s.tabs.push(
          tab,
          GlassPage(
            title: 'Deep $depth',
            child: GlassPageScaffold(
              navigationBar: _bar(s, 'Deep $depth'),
              child: _rows(s),
            ),
          ),
        );
      },
      'pop': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        if (s.tabs.pagesOf(tab).isNotEmpty) s.tabs.pop(tab);
      },
      ..._scrolls,
      ..._barActions,
    },
    deeds: const [
      Deed.edge,
      Deed.edge,
      Deed.edge,
      Deed.tap,
      Deed.swipe,
      Deed.swipe,
      Deed.swipe,
    ],
    window: const Size(1194, 834),
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(375, 834),
      Size(932, 430),
    ],
  ),
  Scene(
    'list tabs in every window',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      minimizeBehavior: s.on('minimizes')
          ? GlassTabBarMinimizeBehavior.never
          : GlassTabBarMinimizeBehavior.onScrollDown,
      search: s.on('action') ? null : GlassTabBarSearch(controller: s.search),
      searchBuilder: s.on('action')
          ? null
          : (_) => const Center(child: Text('results')),
      action: s.on('action')
          ? GlassTabBarAction(
              icon: _icon(4),
              semanticLabel: 'Act',
              onPressed: () {},
            )
          : null,
      sidebarHeader: s.on('header')
          ? const SizedBox(height: 40, child: Text('Header'))
          : null,
      sidebarFooter: s.on('footer')
          ? const SizedBox(height: 40, child: Text('Footer'))
          : null,
      bottomAccessory: s.on('accessory')
          ? const SizedBox(height: 48, child: Center(child: Text('Song')))
          : null,
      tabs: [
        for (var i = 0; i < (s.on('five') ? 5 : 3); i++)
          GlassTab(
            id: 'Tab $i',
            icon: _icon(i),
            label: Text('Tab $i'),
            badge: s.on('badge') && i == 1 ? const Text('3') : null,
            detailPlaceholderBuilder: i == 0 && s.on('one stack')
                ? null
                : (_) => const Center(child: Text('Nothing')),
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => GlassPageScaffold(
                navigationBar: _bar(s, 'Page $i'),
                child: _rows(s, scroll: i == 0 ? s.scroll : null),
              ),
            ),
          ),
      ],
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      '!accessory': (s) => s.turn('accessory'),
      '!minimizes': (s) => s.turn('minimizes'),
      '!action': (s) => s.turn('action'),
      '!header': (s) => s.turn('header'),
      '!footer': (s) => s.turn('footer'),
      '!one stack': (s) => s.turn('one stack'),
      '!badge': (s) => s.turn('badge'),
      '!five': (s) {
        if (s.tabs.selectedTab case 'Tab 3' || 'Tab 4') return;
        s.turn('five');
      },
      '!search opens': (s) {
        if (!s.on('action')) s.search.openView();
      },
      '!search closes': (s) => s.search.closeView(),
      '!sidebar': (s) => s.tabs.sidebarShown = !(s.tabs.sidebarShown ?? true),
      '!first': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        final depth = s.tabs.pagesOf(tab).length;
        if (depth > 0) return;
        s.tabs.push(
          tab,
          GlassPage(
            title: 'Deep $depth',
            child: GlassPageScaffold(
              navigationBar: _bar(s, 'Deep $depth'),
              child: _rows(s),
            ),
          ),
        );
      },
      'push': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        final depth = s.tabs.pagesOf(tab).length;
        if (depth < 1 || depth > 3) return;
        s.tabs.push(
          tab,
          GlassPage(
            title: 'Deep $depth',
            child: GlassPageScaffold(
              navigationBar: _bar(s, 'Deep $depth'),
              child: _rows(s),
            ),
          ),
        );
      },
      'pop': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        if (s.tabs.pagesOf(tab).length > 1) s.tabs.pop(tab);
      },
      '!last': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        if (s.tabs.pagesOf(tab).length == 1) s.tabs.pop(tab);
      },
      ..._scrolls,
      ..._barActions,
    },
    deeds: const [
      Deed.edge,
      Deed.edge,
      Deed.edge,
      Deed.tap,
      Deed.swipe,
      Deed.swipe,
      Deed.swipe,
    ],
    window: const Size(1194, 834),
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(375, 834),
      Size(932, 430),
    ],
  ),
  Scene(
    'tabs in a resized window',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      action: s.on('acts')
          ? GlassTabBarAction(
              icon: _icon(5),
              semanticLabel: 'Compose',
              onPressed: () {},
            )
          : null,
      bottomAccessory: s.on('accessory')
          ? const SizedBox(height: 48, child: Center(child: Text('Song')))
          : null,
      tabs: [
        for (var i = 0; i < 3; i++)
          GlassTab(
            id: 'Tab $i',
            icon: _icon(i),
            label: Text('Tab $i'),
            badge: s.on('badge') && i == 1 ? const Text('3') : null,
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => GlassPageScaffold(
                navigationBar: _bar(s, 'Page $i'),
                toolbar: s.on('tools')
                    ? GlassToolbar(items: [_item('Reply'), _words('Send')])
                    : null,
                child: _rows(s, scroll: i == 0 ? s.scroll : null),
              ),
            ),
          ),
      ],
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      '!badge': (s) => s.turn('badge'),
      '!acts': (s) => s.turn('acts'),
      '!accessory': (s) => s.turn('accessory'),
      ..._scrolls,
      ..._barActions,
    },
    deeds: const [
      Deed.resize,
      Deed.resize,
      Deed.resize,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.swipe,
      Deed.swipe,
    ],
    window: const Size(1194, 834),
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(375, 834),
      Size(932, 430),
    ],
  ),
];
