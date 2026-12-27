part of 'continuity_scenes.dart';

const _padWindows = [
  Size(1194, 834),
  Size(834, 1194),
  Size(678, 834),
  Size(375, 834),
];

const _poses = [duoCover, duoInner, duoCoverCameraLeft];

void _delete(Stage s, int stop) => _sprung(s, () {
  s
    ..order = [
      for (final i in s.order)
        if (i != stop) i,
    ]
    ..picked.value = {
      for (final i in s.picked.value)
        if (i != stop) i,
    };
});

final Map<String, void Function(Stage)> _columnItems = {
  'extra item': (s) => s.turn('extra'),
  'swapped item': (s) => s.turn('swapped'),
  'leading item': (s) => s.turn('leading'),
  'tool': (s) => s.turn('tool'),
  '!entries': (s) => s.turn('entries'),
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
};

GlassPage<void> _letter(Stage s, String title) => GlassPage(
  child: ListenableBuilder(
    listenable: s,
    builder: (_, _) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
        trailing: [_words('Edit'), if (s.on('extra')) _item('Extra')],
      ),
      toolbar: GlassToolbar(items: [_item('Reply'), _words('Send')]),
      child: Center(child: Text('$title says')),
    ),
  ),
);

void _openLetter(Stage s, int i) => s
  ..tabs.setPages('Mail', [_letter(s, 'Letter $i')])
  ..turn('letters');

Widget _columnPage(Stage s, String title, {ScrollController? scroll}) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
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
          if (s.on('tool')) _item('Archive'),
          const GlassBarSpacer.flexible(),
          _item('Compose'),
        ],
      ),
      child: _rows(s, scroll: scroll),
    );

/// What a hand puts in another order, chooses out of a text, and makes wider,
/// and the bars it finds beside the content of an iPhone Duo.
final List<Scene> _handScenes = [
  Scene(
    'a list put in order by hand',
    (s) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Trip'),
        trailing: [
          GlassBarItem(
            key: const ValueKey('Edit'),
            label: Text(s.on('done') ? 'Edit' : 'Done'),
            onPressed: () => _sprung(s, () => s.turn('done')),
          ),
        ],
      ),
      child: GlassListEditing<int>(
        editing: !s.on('done'),
        selection: s.on('chooses') ? s.picked : null,
        child: ListView(
          key: ValueKey(s.renewed),
          controller: s.scroll,
          padding: const EdgeInsets.only(top: 120),
          children: [
            GlassListSection(
              header: const Text('Stops'),
              footer: const Text('In this order'),
              ids: s.order,
              onReorderItem: (from, to) => s.change(
                () => s.order = [...s.order]
                  ..removeAt(from)
                  ..insert(to, s.order[from]),
              ),
              children: [
                for (final i in s.order)
                  GlassListRow(
                    key: ValueKey(i),
                    id: i,
                    title: Text('Stop $i'),
                    subtitle: i % 3 == 0 ? Text('far from $i') : null,
                    detail: i.isOdd ? Text('$i km') : null,
                    onPressed: () {},
                    accessories: [
                      if (i.isEven)
                        GlassListAccessory.delete(
                          onPressed: () => _delete(s, i),
                        ),
                      GlassListAccessory.reorder(hidden: i == 3),
                    ],
                  ),
              ],
            ),
            GlassListSection(
              ids: [
                100,
                if (s.on('open'))
                  for (var i = 0; i < 3; i++) 101 + i,
                104,
              ],
              children: [
                GlassListRow(
                  key: const ValueKey('what to take'),
                  title: const Text('What to take'),
                  expanded: s.on('open'),
                  accessories: [
                    GlassListAccessory.outlineDisclosure(
                      onPressed: () => _sprung(s, () => s.turn('open')),
                    ),
                  ],
                ),
                if (s.on('open'))
                  for (final thing in const ['a map', 'a lamp', 'a rope'])
                    GlassListRow(
                      key: ValueKey(thing),
                      indentationLevel: 1,
                      title: Text(thing),
                    ),
                GlassListRow(
                  key: const ValueKey('who comes'),
                  title: const Text('Who comes'),
                  onPressed: () {},
                ),
              ],
            ),
            for (var i = 0; i < 8; i++)
              SizedBox(height: 60, child: Text('note $i')),
          ],
        ),
      ),
    ),
    {
      'editing': (s) => _sprung(s, () => s.turn('done')),
      'chooses': (s) {
        if (s.on('done')) s.turn('chooses');
      },
      'outline': (s) => _sprung(s, () => s.turn('open')),
      'delete last': (s) {
        if (s.order.length > 1) _delete(s, s.order.last);
      },
      'undo': (s) => _sprung(
        s,
        () => s.order = [
          for (var i = 0; i < 9; i++)
            if (!s.order.contains(i)) i,
          ...s.order,
        ],
      ),
      'sorted': (s) => _sprung(s, () => s.order = [...s.order]..sort()),
      ..._scrolls,
    },
    deeds: const [
      Deed.reorder,
      Deed.reorder,
      Deed.reorder,
      Deed.reorder,
      Deed.reorder,
      Deed.reorder,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.swipe,
      Deed.swipe,
      Deed.grab,
    ],
  ),
  Scene(
    'words chosen by hand',
    (s) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Draft'),
        trailing: [if (s.on('extra')) _item('Extra'), _words('Send')],
      ),
      child: ListView(
        controller: s.scroll,
        padding: const EdgeInsets.fromLTRB(20, 130, 20, 420),
        children: [
          GlassTextField(
            controller: s.subject,
            placeholder: 'Subject',
            clearButtonMode: GlassClearButtonMode.whileEditing,
            errorText: s.on('wrong') ? 'Say what it is about' : null,
          ),
          const SizedBox(height: 16),
          GlassTextField(
            controller: s.letter,
            placeholder: 'Letter',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 16),
          GlassSearchField(controller: s.field, placeholder: 'Find'),
          for (var i = 0; i < 6; i++)
            SizedBox(height: 60, child: Text('note $i')),
        ],
      ),
    ),
    {
      'extra item': (s) => s.turn('extra'),
      '!wrong': (s) => s.turn('wrong'),
      '!subject': (s) => s.subject.text = switch (s.subject.text) {
        '' => 'To the mill',
        'To the mill' => 'To the old mill by the river at noon on Sunday',
        _ => '',
      },
      '!letter': (s) => s.letter.text = s.letter.text.length > 60
          ? 'Dear reader'
          : Stage.words,
      'all': (s) => s.letter.selection = TextSelection(
        baseOffset: 0,
        extentOffset: s.letter.text.length,
      ),
      'over': (s) => unawaited(
        showGlassSheet<void>(
          context: s.context,
          detents: _medium,
          builder: (_) => const Center(child: Text('to whom')),
        ),
      ),
      'pop': (s) => s.pop(),
      ..._scrolls,
    },
    deeds: const [
      Deed.choose,
      Deed.choose,
      Deed.choose,
      Deed.choose,
      Deed.choose,
      Deed.knob,
      Deed.knob,
      Deed.knob,
      Deed.knob,
      Deed.hold,
      Deed.hold,
      Deed.tap,
      Deed.swipe,
      Deed.swipe,
    ],
    types: true,
  ),
  Scene(
    'columns made wider by hand',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      tabs: [
        GlassTab(
          id: 'Mail',
          icon: _icon(0),
          label: const Text('Mail'),
          builder: (_) => ListenableBuilder(
            listenable: s,
            builder: (_, _) => GlassPageScaffold(
              navigationBar: _bar(s, 'Boxes'),
              child: _rows(
                s,
                scroll: s.scroll,
                onPressed: (i) => _openLetter(s, i),
              ),
            ),
          ),
          detailPlaceholderBuilder: (_) =>
              const Center(child: Text('no letter')),
        ),
        GlassTab(
          id: 'Notes',
          icon: _icon(1),
          label: const Text('Notes'),
          builder: (_) => ListenableBuilder(
            listenable: s,
            builder: (_, _) => GlassPageScaffold(
              navigationBar: _bar(s, 'Notes'),
              child: _rows(s),
            ),
          ),
        ),
      ],
    ),
    {
      for (final tab in const ['Mail', 'Notes'])
        '!tab $tab': (s) => s.tabs.selectedTab = tab,
      ..._barActions,
      ..._scrolls,
      'letter': (s) => _openLetter(s, s['letters']),
      'answer': (s) => s.tabs.push('Mail', _letter(s, 'Answer')),
      'back': (s) => s.tabs.pop('Mail'),
      'primary': (s) =>
          s.tabs.splitOf('Mail').show(GlassSplitViewColumn.primary),
      'hide primary': (s) =>
          s.tabs.splitOf('Mail').hide(GlassSplitViewColumn.primary),
    },
    deeds: const [
      Deed.divide,
      Deed.divide,
      Deed.divide,
      Deed.divide,
      Deed.divide,
      Deed.divide,
      Deed.resize,
      Deed.resize,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.swipe,
    ],
    window: const Size(1194, 834),
    sizes: _padWindows,
  ),
  Scene(
    'bars in a column',
    (s) => _columnPage(s, 'Draft', scroll: s.scroll),
    {..._columnItems, ..._scrolls},
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.press,
      Deed.press,
      Deed.back,
      Deed.back,
      Deed.resize,
      Deed.resize,
    ],
    poses: _poses,
  ),
  Scene(
    'tabs in a column',
    (s) => GlassTabScaffold(
      controller: s.tabs,
      tabs: [
        for (var i = 0; i < (s.on('fewer') ? 3 : 4); i++)
          GlassTab(
            id: 'Tab $i',
            icon: _icon(i),
            label: Text('Tab $i'),
            badge: s.on('badge') && i == 1 ? const Text('3') : null,
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) =>
                  _columnPage(s, 'Page $i', scroll: i == 0 ? s.scroll : null),
            ),
          ),
      ],
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      'badge': (s) => s.turn('badge'),
      '!fewer': (s) => s.turn('fewer'),
      ..._columnItems,
      ..._scrolls,
    },
    deeds: const [
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.tap,
      Deed.press,
      Deed.press,
      Deed.press,
      Deed.back,
      Deed.back,
      Deed.resize,
      Deed.resize,
    ],
    poses: _poses,
  ),
];
