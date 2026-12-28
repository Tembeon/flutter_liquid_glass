part of 'continuity_scenes.dart';

/// Letters in folders, as a mail app keeps them, and which are chosen.
class _Mail(final Stage _stage) {
  static const folders = ['Inbox', 'Garden', 'Bills'];

  late final Map<String, List<String>> letters = {
    for (final (i, folder) in folders.indexed)
      folder: [for (var n = 0; n < 18 - 2 * i; n++) 'letter $i.$n'],
  };
  final chosen = GlassListSelectionController<String>();
  String open = 'Inbox';

  void drop(String folder, MotionDrop<String> drop) => _stage.change(() {
    for (final name in folders) {
      letters[name] = name == folder
          ? drop.into(letters[name]!)
          : drop.outOf(letters[name]!);
    }
  });

  void move(Iterable<String> moved, String folder) => _sprung(_stage, () {
    final all = {...moved};
    for (final name in folders) {
      letters[name] = [
        if (name == folder) ...all,
        for (final letter in letters[name]!)
          if (!all.contains(letter)) letter,
      ];
    }
    chosen.clear();
  });
}

Widget _letterRow(String letter) =>
    GlassListRow(title: Text(letter), subtitle: Text('about $letter'));

/// A folder whose letters a finger puts in another order, or takes elsewhere.
Widget _folder(Stage s, String folder) => CustomScrollView(
  slivers: [
    SliverSafeArea(
      sliver: GlassSliverListSection(
        ids: s.mail.letters[folder],
        itemCount: s.mail.letters[folder]!.length,
        itemBuilder: (_, i) => _letterRow(s.mail.letters[folder]![i]),
        drag: GlassListDrag<String>(
          semanticLabel: folder,
          onDrop: (drop) => s.mail.drop(folder, drop),
        ),
      ),
    ),
  ],
);

final Map<String, void Function(Stage)> _mailChanges = {
  'a letter comes': (s) => _sprung(
    s,
    () => s.mail.letters['Inbox'] = [
      'letter new ${s.toasts++}',
      ...s.mail.letters['Inbox']!,
    ],
  ),
  'a letter goes': (s) => _sprung(
    s,
    () => s.mail.letters['Inbox'] = [...s.mail.letters['Inbox']!.skip(1)],
  ),
};

final List<Scene> _appScenes = [
  Scene(
    'letters dragged to tabs',
    (s) => MotionSpringLoading<String>(
      child: GlassTabScaffold(
        controller: s.tabs,
        tabs: [
          for (final (i, folder) in _Mail.folders.indexed)
            GlassTab(
              id: folder,
              icon: _icon(i),
              label: Text(folder),
              drop: GlassTabDrop<String>(
                onDrop: (drop) => s.mail.drop(folder, drop),
              ),
              builder: (_) => ListenableBuilder(
                listenable: s,
                builder: (_, _) => GlassPageScaffold(
                  navigationBar: GlassNavigationBar(title: Text('In $folder')),
                  child: _folder(s, folder),
                ),
              ),
            ),
        ],
      ),
    ),
    {
      ..._mailChanges,
      for (final folder in _Mail.folders)
        '!tab $folder': (s) => s.tabs.selectedTab = folder,
    },
    deeds: const [Deed.carry, Deed.carry, Deed.carry, Deed.carry, Deed.swipe],
  ),
  Scene(
    'letters dragged between lists',
    (s) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Board')),
      child: Row(
        children: [
          // The edges of the bars follow each list over its own width.
          for (final folder in _Mail.folders)
            Expanded(child: GlassContentScroll(child: _folder(s, folder))),
        ],
      ),
    ),
    _mailChanges,
    deeds: const [Deed.carry, Deed.carry, Deed.carry, Deed.carry],
    window: const Size(1194, 834),
  ),
  Scene(
    'letters chosen by mouse and keys',
    (s) => GlassSplitView(
      controller: s.split,
      primary: GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Mail')),
        child: ListView(
          children: [
            for (final folder in _Mail.folders)
              MotionDropTarget<String>(
                semanticLabel: folder,
                onDrop: (drop) => s.mail.move(drop.items, folder),
                child: GlassListRow(
                  title: Text(folder),
                  detail: Text('$folder ${s.mail.letters[folder]!.length}'),
                  isSelected: folder == s.mail.open,
                  onPressed: () => s.change(() {
                    s.mail
                      ..open = folder
                      ..chosen.clear();
                  }),
                ),
              ),
          ],
        ),
      ),
      secondary: ValueListenableBuilder(
        valueListenable: s.mail.chosen,
        builder: (_, chosen, _) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: Text(
              chosen.length > 1 ? '${chosen.length} chosen' : s.mail.open,
            ),
            trailing: [
              GlassBarItem(
                key: const ValueKey('to Garden'),
                icon: _icon(1),
                semanticLabel: 'Move to Garden',
                onPressed: chosen.isEmpty
                    ? null
                    : () => s.mail.move(chosen, 'Garden'),
              ),
              if (chosen.isNotEmpty)
                GlassBarItem(
                  key: const ValueKey('to Bills'),
                  icon: _icon(2),
                  semanticLabel: 'Move to Bills',
                  onPressed: () => s.mail.move(chosen, 'Bills'),
                ),
            ],
          ),
          child: GlassListContextMenu<String>(
            menuBuilder: (_, chosen) => [
              GlassMenuItem(
                title: 'File ${chosen.length}',
                onPressed: () => s.mail.move(chosen, 'Bills'),
              ),
              GlassSubmenu(
                title: 'Move to',
                children: [
                  for (final folder in _Mail.folders)
                    GlassMenuItem(
                      title: 'To $folder',
                      onPressed: () => s.mail.move(chosen, folder),
                    ),
                ],
              ),
            ],
            child: GlassListSelection<String>(
              controller: s.mail.chosen,
              ids: s.mail.letters[s.mail.open]!,
              labelOf: (letter) => letter,
              child: CustomScrollView(
                slivers: [
                  SliverSafeArea(
                    sliver: GlassSliverListSection(
                      layout: GlassListLayout.plain,
                      ids: s.mail.letters[s.mail.open],
                      itemCount: s.mail.letters[s.mail.open]!.length,
                      itemBuilder: (_, i) =>
                          _letterRow(s.mail.letters[s.mail.open]![i]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    {
      ..._mailChanges,
      'file chosen': (s) => s.mail.move(s.mail.chosen.value, 'Bills'),
      'choose none': (s) => s.mail.chosen.clear(),
    },
    deeds: const [
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.keys,
      Deed.keys,
      Deed.keys,
    ],
    window: const Size(1194, 834),
    platform: TargetPlatform.macOS,
  ),
  Scene(
    'submenus under a mouse',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'File'),
      child: Align(
        alignment: s.on('moved') ? Alignment.centerRight : Alignment.center,
        child: GlassMenuAnchor(
          controller: s.menu,
          menuChildren: [
            ..._menu(s),
            for (final name in const ['Open with', 'Share'])
              GlassSubmenu(
                title: name,
                children: [
                  for (var i = 0; i < 3 + s['entries'] % 2; i++)
                    GlassMenuItem(title: '$name $i', onPressed: () {}),
                  if (name == 'Share')
                    GlassSubmenu(
                      title: 'People',
                      children: [
                        for (var i = 0; i < 3; i++)
                          GlassMenuItem(title: 'Person $i', onPressed: () {}),
                      ],
                    ),
                ],
              ),
          ],
          builder: (_, menu, _) => GlassButton(
            onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            child: const Text('Menu'),
          ),
        ),
      ),
    ),
    {
      'open': (s) => s.menu.open(),
      'close': (s) => s.menu.close(),
      '!entries': (s) => s.turn('entries'),
      '!anchor moves': (s) => s.turn('moved'),
    },
    deeds: const [
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.mouse,
      Deed.keys,
    ],
    window: const Size(1194, 834),
    platform: TargetPlatform.macOS,
  ),
  Scene(
    'an editor and its inspector',
    (s) => GlassArrangement(
      layout: const GlassArrangementLayout.split(
        secondary: GlassSplitProperties(
          width: GlassDimensionRange(preferred: GlassDimension.absolute(320)),
        ),
      ),
      primary: GlassPageScaffold(
        navigationBar: _bar(s, 'Canvas'),
        toolbar: GlassToolbar(items: [_item('Brush'), _words('Layers')]),
        child: const Center(child: Text('a drawing')),
      ),
      secondary: GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Adjust'),
          trailing: [_words('Done', prominent: true)],
        ),
        child: ListView(
          children: [
            GlassListSection(
              header: const Text('Light'),
              children: [
                GlassListRow(
                  child: GlassSlider(
                    value: 0.2 + 0.1 * (s['warmth'] % 7),
                    semanticLabel: 'Warmth',
                    onChanged: (_) {},
                  ),
                ),
                const GlassListRow(title: Text('Lens'), detail: Text('24 mm')),
              ],
            ),
          ],
        ),
      ),
    ),
    {
      ..._barActions,
      '!warmer': (s) => s.turn('warmth'),
    },
    deeds: const [Deed.resize, Deed.resize, Deed.resize],
    window: const Size(1194, 834),
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(375, 834),
      Size(932, 430),
      Size(430, 932),
    ],
  ),
  Scene(
    'reactions in shapes of their own',
    (s) => GlassPageScaffold(
      child: Center(
        child: GlassContainer(
          spacing: 24,
          child: SizedBox(
            width: 320,
            height: 160,
            child: Stack(
              children: [
                for (final (i, name) in ['a', 'b', 'c'].indexed)
                  if (!s.on('no $name'))
                    AnimatedAlign(
                      key: ValueKey(name),
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeInOut,
                      alignment: Alignment(
                        s.on('together') ? -0.3 + 0.3 * i : i - 1.0,
                        s.on('raised') && i == 1 ? -1 : 0.4,
                      ),
                      child: GlassIsland(
                        id: name,
                        interactive: true,
                        shape: LiquidPathShape(
                          i == 2 ? _oval : _heart,
                        ),
                        child: SizedBox.square(
                          dimension: 72,
                          child: Center(child: Text(name)),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    ),
    {
      for (final name in const ['no a', 'no b', 'no c'])
        name: (s) => withGlassContainerAnimation(() => s.turn(name)),
      'together': (s) => s.turn('together'),
      'raised': (s) => s.turn('raised'),
    },
  ),
  Scene(
    'a map under a sheet',
    _Map.new,
    {
      for (final (name, detent) in const [
        ('low', _low),
        ('half', _half),
        ('large', GlassSheetDetent.large),
      ])
        name: (s) => _detent(s, detent),
      'show': (s) {
        if (s.sheet.isAttached) return;
        unawaited(
          showGlassSheet<void>(
            context: s.context,
            controller: s.sheet,
            detents: const [_low, _half, GlassSheetDetent.large],
            largestUndimmedDetent: _half,
            scalesOnTouch: false,
            pageDragsMoveSheet: false,
            builder: (context) => ListenableBuilder(
              listenable: s,
              builder: (context, _) => _places(s, context),
            ),
          ),
        );
      },
      'fewer places': (s) => _sprung(s, () => s.turn('fewer')),
      'pop': (s) => s.pop(),
    },
    deeds: const [Deed.swipe, Deed.swipe, Deed.swipe, Deed.swipe],
  ),
  Scene(
    'a letter written in a bar',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Hut weekend'),
      resizeToAvoidBottomInset: false,
      child: GlassKeyboardBar(
        bar: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GlassButton(onPressed: () {}, child: const Text('Add')),
              const SizedBox(width: 8),
              Expanded(
                child: GlassSurface(
                  role: GlassRole.panel,
                  shape: const LiquidRoundedSuperellipse(radius: 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.on('photo'))
                        const SizedBox(
                          height: 80,
                          child: Center(child: Text('a photo')),
                        ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 44,
                          maxHeight: 150,
                        ),
                        child: GlassTextView(
                          controller: s.notes,
                          focusNode: s.focus,
                          placeholder: 'Message',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        child: _rows(s, scroll: s.scroll),
      ),
    ),
    {
      ..._scrolls,
      'focus': (s) =>
          s.focus.hasFocus ? s.focus.unfocus() : s.focus.requestFocus(),
      '!word': (s) => s.notes.text += s.notes.text.isEmpty ? 'words' : ' words',
      '!line': (s) => s.notes.text += '\nand a line',
      '!sent': (s) => s.notes.clear(),
      '!photo': (s) => s.turn('photo'),
    },
    deeds: const [Deed.swipe, Deed.hold],
  ),
  Scene(
    'a photo caught by a finger',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Album'),
      child: GridView.count(
        controller: s.scroll,
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: [
          for (var i = 0; i < 24; i++)
            GestureDetector(
              onTap: () => _openPhoto(s, i),
              child: GlassZoomSource(source: s.rows[i], child: _photo(i)),
            ),
        ],
      ),
    ),
    {
      for (final i in const [0, 4, 8]) 'open $i': (s) => _openPhoto(s, i),
      'pop': (s) => s.pop(),
      ..._scrolls,
    },
    deeds: const [Deed.grab, Deed.grab, Deed.grab, Deed.grab, Deed.grab],
  ),
];

Widget _photo(int i) => ColoredBox(
  color: Color(0xFF204060 + i * 0x050301),
  child: Center(child: Text('photo $i')),
);

void _openPhoto(Stage s, int i) {
  if (s.navigator.currentState!.canPop()) return;
  s.push(
    source: s.rows[i],
    () => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text('Photo $i'),
        trailing: [_item('Share')],
      ),
      toolbar: GlassToolbar(items: [_item('Heart'), _item('Delete')]),
      child: _photo(i),
    ),
  );
}

Path _oval(Size size) => Path()..addOval(Offset.zero & size);

Path _heart(Size size) {
  final Size(:width, :height) = size;
  return Path()
    ..moveTo(width / 2, height)
    ..cubicTo(
      -width / 3,
      height / 2,
      width / 8,
      -height / 4,
      width / 2,
      0.2 * height,
    )
    ..cubicTo(
      width * 7 / 8,
      -height / 4,
      width * 4 / 3,
      height / 2,
      width / 2,
      height,
    )
    ..close();
}

const _low = GlassSheetDetent.height(72);
const _half = GlassSheetDetent.height(330);

// The field lies over the list: at its lowest in a wide window the sheet is
// shorter than the two.
Widget _places(Stage s, BuildContext context) => Stack(
  children: [
    const Positioned(
      top: 12,
      left: 12,
      right: 12,
      child: GlassSearchField(placeholder: 'Search the town'),
    ),
    Positioned.fill(
      top: 56,
      child: ListView(
        controller: GlassSheet.scrollControllerOf(context),
        children: [
          GlassListSection(
            header: const Text('Within a walk'),
            ids: [for (var i = 0; i < (s.on('fewer') ? 4 : 12); i++) i],
            children: [
              for (var i = 0; i < (s.on('fewer') ? 4 : 12); i++)
                GlassListRow(
                  id: i,
                  title: Text('Place $i'),
                  subtitle: Text('$i min'),
                  onPressed: () => _detent(s, _half),
                ),
            ],
          ),
        ],
      ),
    ),
  ],
);

/// How much shows of the buttons of [_Map] over a sheet that reaches [reach]
/// points up.
double mapButtonsShown(double reach) =>
    1 - ((reach - 370) / 240).clamp(0.0, 1.0);

/// A map whose buttons ride on the edge of the sheet over it, and fade as it
/// goes on past its middle height.
class const _Map(final Stage stage) extends StatefulWidget {
  @override
  State<_Map> createState() => _MapState();
}

class _MapState() extends State<_Map> {
  late final _reach = MotionSelection<double>(() {
    final sheet = widget.stage.sheet.rect.value;
    final page = context.findRenderObject();
    if (sheet == null || page is! RenderBox) return 0;
    return page.size.height - page.globalToLocal(sheet.topLeft).dy;
  });
  late final _ride = MotionSelection(() => -_reach.value);
  late final _shown = MotionSelection(() => mapButtonsShown(_reach.value));

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(
        color: Color(0xFFDDE8D8),
        child: Center(child: Text('the town')),
      ),
      Positioned(
        right: 14,
        bottom: 14,
        child: MotionTransition(
          translateY: _ride,
          opacity: _shown,
          child: GlassGroup(
            spacing: 16,
            child: Column(
              spacing: 10,
              children: [
                GlassButton(onPressed: () {}, child: const Text('Layers')),
                GlassButton(onPressed: () {}, child: const Text('Here')),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
