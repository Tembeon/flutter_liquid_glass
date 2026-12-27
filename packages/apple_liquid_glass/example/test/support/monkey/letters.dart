import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

import 'subject.dart';

/// A mail app: tabs with pages in each, a list with a letter beside it on a
/// wide window, a search in the tab bar, swipe actions, context menus, a
/// form, sheets over sheets, alerts, popovers and toasts.
final class Letters._(final _LettersState _state) extends MonkeySubject {
  factory Letters() => Letters._(_LettersState());

  final _navigator = GlobalKey<NavigatorState>();

  @override
  String get name => 'letters';

  @override
  GlobalKey<NavigatorState> get navigator => _navigator;

  @override
  Widget build(TextDirection direction) => ListenableBuilder(
    listenable: _state,
    builder: (context, _) => monkeyApp(
      navigator: _navigator,
      direction: direction,
      renderer: _state.renderer,
      home: _LettersHome(_state),
    ),
  );

  @override
  Letters direct() => Letters._(_state.copy());

  @override
  List<(String, void Function())> get code {
    final state = _state;
    final context = _navigator.currentState?.overlay?.context;
    final letter = state.nextLetter;
    return [
      for (final tab in _tabs)
        ('select $tab', () => state.tabs.selectedTab = tab),
      ('open a letter', () => state.open(_inbox, letter % 7)),
      ('open a draft', () => state.open(_drafts, letter % 7)),
      ('pop a letter', () => state.close(_inbox)),
      (
        'pop every page',
        () => state.change(() {
          state.stacks[_inbox] = [];
          state.stacks[_drafts] = [];
        }),
      ),
      ('add a letter', () => state.change(state.add)),
      (
        'remove the first letter',
        () => state.change(() {
          if (state.letters.isNotEmpty) state.letters.removeAt(0);
        }),
      ),
      (
        'shuffle the letters',
        () => state.change(() {
          state.letters.shuffle(math.Random(letter));
        }),
      ),
      (
        'edit the list',
        () => state.change(() => state.editing = !state.editing),
      ),
      ('turn the badge', () => state.change(() => state.badge = !state.badge)),
      (
        'turn the large title',
        () => state.change(() => state.large = !state.large),
      ),
      (
        'turn the toolbar',
        () => state.change(() => state.toolbar = !state.toolbar),
      ),
      (
        'turn the third tab',
        () => state.change(() => state.third = !state.third),
      ),
      (
        'minimize the tab bar on scroll',
        () => state.change(() => state.minimizes = !state.minimizes),
      ),
      ('open the search', state.search.openView),
      ('close the search', state.search.closeView),
      (
        'draw by the next renderer',
        () => state.change(() {
          const all = MonkeyRenderer.values;
          state.renderer = all[(state.renderer.index + 1) % all.length];
        }),
      ),
      if (context != null) ...[
        ('show a toast', () => _toast(context, 'Sent')),
        ('show a sheet', () => _compose(context, state)),
        ('show an alert', () => _ask(context, state)),
        ('pop a route', () => _navigator.currentState!.maybePop()),
        (
          'pop every route',
          () => _navigator.currentState!.popUntil((route) => route.isFirst),
        ),
      ],
    ];
  }

  @override
  void settle() {
    _state.search.closeView();
    // Under a page that hides the bar nothing shows that it is minimized, and
    // no app brought there directly has it so once the page is gone.
    final pages = _state.stacks[_state.tabs.selectedTab];
    if (pages?.lastOrNull?.isOdd ?? false) {
      _state.change(() => _state.minimizes = false);
    }
  }

  @override
  List<ChangeNotifier> get held => [
    _state.tabs,
    _state.search,
    _state.sheet,
    _state.subject,
    _state.body,
    _state.selection,
  ];

  @override
  void dispose() => _state.dispose();
}

const _inbox = 'inbox';
const _drafts = 'drafts';
const _settings = 'settings';
const _tabs = [_inbox, _drafts, _settings];

class _LettersState() extends ChangeNotifier {
  List<int> letters = [for (var i = 0; i < 14; i++) i];
  Map<String, List<int>> stacks = {_inbox: [], _drafts: []};
  int nextLetter = 14;
  bool editing = false;
  bool badge = true;
  bool large = true;
  bool toolbar = false;
  bool third = true;
  bool minimizes = true;
  bool notify = true;
  double volume = 0.4;
  String sort = 'Date';
  MonkeyRenderer renderer = MonkeyRenderer.flat;

  GlassTabController tabs = GlassTabController(initialTab: _inbox);
  final search = GlassSearchController();
  final sheet = GlassSheetController();
  final subject = TextEditingController();
  final body = TextEditingController();
  final selection = GlassListSelectionController<int>();

  _LettersState copy() {
    final copy = _LettersState()
      ..letters = [...letters]
      ..stacks = {
        for (final MapEntry(:key, :value) in stacks.entries) key: [...value],
      }
      ..nextLetter = nextLetter
      ..editing = editing
      ..badge = badge
      ..large = large
      ..toolbar = toolbar
      ..third = third
      ..minimizes = minimizes
      ..notify = notify
      ..volume = volume
      ..sort = sort
      ..renderer = renderer;
    copy.tabs.dispose();
    copy
      ..tabs = (GlassTabController(initialTab: tabs.selectedTab)
        ..layoutState = tabs.layoutState
        ..sidebarShown = tabs.sidebarShown)
      ..selection.value = {...selection.value};
    copy.search.value = search.value;
    copy.subject.value = subject.value;
    copy.body.value = body.value;
    return copy;
  }

  void change(void Function() change) {
    change();
    notifyListeners();
  }

  void add() => letters.insert(0, nextLetter++);

  void open(String tab, int letter) =>
      change(() => stacks[tab] = [...stacks[tab]!, letter]);

  void close(String tab) => change(() {
    final pages = stacks[tab]!;
    if (pages.isNotEmpty) stacks[tab] = pages.sublist(0, pages.length - 1);
  });

  @override
  void dispose() {
    tabs.dispose();
    search.dispose();
    sheet.dispose();
    subject.dispose();
    body.dispose();
    selection.dispose();
    super.dispose();
  }
}

void _toast(BuildContext context, String text) => showGlassToast(
  context: context,
  toast: GlassToast(
    title: Text(text),
    action: GlassToastAction(
      child: Builder(
        builder: (context) => GlassButton(
          onPressed: GlassToastEntry.of(context).dismiss,
          child: const Text('Undo'),
        ),
      ),
    ),
  ),
);

void _ask(BuildContext context, _LettersState state) => showGlassAlert(
  context: context,
  title: const Text('Delete every draft?'),
  message: const Text('They leave this phone and every other one.'),
  textFields: const [GlassAlertTextField(placeholder: 'Reason')],
  actions: [
    const GlassAlertCancel(child: Text('Cancel')),
    GlassAlertCommand(
      onPressed: () => state.change(() => state.stacks[_drafts] = []),
      destructive: true,
      child: const Text('Delete'),
    ),
  ],
).ignore();

void _compose(BuildContext context, _LettersState state) =>
    showGlassSheet<void>(
      context: context,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      largestUndimmedDetent: state.badge ? GlassSheetDetent.medium : null,
      builder: (context) => _Compose(state),
    ).ignore();

class const _LettersHome(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    controller: state.tabs,
    search: GlassTabBarSearch(controller: state.search),
    searchBuilder: (context) => _Search(state),
    minimizeBehavior: state.minimizes
        ? GlassTabBarMinimizeBehavior.onScrollDown
        : GlassTabBarMinimizeBehavior.never,
    tabs: [
      GlassTab(
        id: _inbox,
        icon: const MonkeyIcon(),
        label: const Text('Inbox'),
        badge: state.badge ? Text('${state.letters.length}') : null,
        builder: (context) => _Inbox(state),
        detailPlaceholderBuilder: (context) =>
            const Center(child: Text('No letter open')),
        pages: _pages(_inbox),
        onDidRemovePage: (page) => _removed(_inbox, page),
      ),
      GlassTab(
        id: _drafts,
        icon: const MonkeyIcon(),
        label: const Text('Drafts'),
        builder: (context) => _Drafts(state),
        pages: _pages(_drafts),
        onDidRemovePage: (page) => _removed(_drafts, page),
      ),
      if (state.third)
        GlassTab(
          id: _settings,
          icon: const MonkeyIcon(),
          label: const Text('Settings'),
          builder: (context) => _Settings(state),
        ),
    ],
  );

  List<GlassPage<Object?>> _pages(String tab) => [
    for (final (depth, letter) in state.stacks[tab]!.indexed)
      GlassPage(
        key: ValueKey((tab, depth, letter)),
        title: 'Letter $letter',
        child: _Letter(state, tab, letter),
      ),
  ];

  // The navigator tells of a page it popped, which the state then lets go.
  void _removed(String tab, GlassPage<Object?> page) {
    if (page.key case ValueKey(
      value: (final String _, final int depth, final int _),
    )) {
      final pages = state.stacks[tab]!;
      if (depth < pages.length &&
          ValueKey((tab, depth, pages[depth])) == page.key) {
        state.change(() => state.stacks[tab] = pages.sublist(0, depth));
      }
    }
  }
}

class const _Inbox(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: state.large ? null : const Text('Inbox'),
      largeTitle: state.large ? const Text('Inbox') : null,
      leading: [
        GlassBarItem(
          label: Text(state.editing ? 'Done' : 'Edit'),
          onPressed: () => state.change(() => state.editing = !state.editing),
        ),
      ],
      trailing: [
        GlassBarItem(
          icon: const MonkeyIcon(),
          semanticLabel: 'Sort',
          menuChildren: [
            GlassMenuSection(
              title: 'Sort by',
              singleSelection: true,
              children: [
                for (final sort in const ['Date', 'Sender', 'Size'])
                  GlassMenuItem(
                    title: sort,
                    state: state.sort == sort
                        ? GlassMenuItemState.on
                        : GlassMenuItemState.off,
                    onPressed: () => state.change(() => state.sort = sort),
                  ),
              ],
            ),
            GlassSubmenu(
              title: 'More',
              children: [
                GlassMenuItem(
                  title: 'Badge',
                  keepsMenuOpen: true,
                  onPressed: () =>
                      state.change(() => state.badge = !state.badge),
                ),
                GlassMenuItem(
                  title: 'Delete drafts',
                  destructive: true,
                  onPressed: () => _ask(context, state),
                ),
              ],
            ),
          ],
        ),
        GlassBarItem(
          icon: const MonkeyIcon(),
          semanticLabel: 'Write',
          onPressed: () => _compose(context, state),
        ),
      ],
    ),
    toolbar: state.toolbar || state.editing
        ? GlassToolbar(
            items: [
              GlassBarItem(
                label: const Text('Archive'),
                onPressed: () => _toast(context, 'Archived'),
              ),
              GlassBarItem(
                label: const Text('Add'),
                onPressed: () => state.change(state.add),
              ),
            ],
          )
        : null,
    child: GlassContentScroll(
      child: GlassListEditing<int>(
        editing: state.editing,
        selection: state.selection,
        child: ListView(
          children: [
            GlassListSection(
              header: Text('By ${state.sort}'),
              ids: [...state.letters],
              onReorderItem: (from, to) => state.change(
                () => state.letters.insert(to, state.letters.removeAt(from)),
              ),
              children: [
                for (final letter in state.letters) _row(context, letter),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, int letter) {
    void delete() => state.change(() => state.letters.remove(letter));
    return GlassSwipeActions(
      key: ValueKey(letter),
      leading: [
        GlassSwipeAction(
          title: 'Unread',
          onPressed: () => _toast(context, 'Unread'),
        ),
      ],
      trailing: [
        GlassSwipeAction(title: 'Delete', destructive: true, onPressed: delete),
        GlassSwipeAction(
          title: 'Flag',
          onPressed: () => _toast(context, 'Flagged'),
        ),
      ],
      child: GlassContextMenu(
        menuChildren: [
          GlassMenuItem(
            title: 'Reply',
            onPressed: () => _compose(context, state),
          ),
          GlassMenuItem(title: 'Delete', destructive: true, onPressed: delete),
        ],
        child: GlassListRow(
          id: letter,
          title: Text('Letter $letter'),
          subtitle: letter.isEven ? Text('Regards from number $letter') : null,
          accessories: const [
            GlassListAccessory.multiselect(),
            GlassListAccessory.reorder(),
            GlassListAccessory.disclosureIndicator(),
          ],
          onPressed: () => state.open(_inbox, letter),
        ),
      ),
    );
  }
}

class const _Drafts(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Drafts')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          for (var i = 0; i < 20; i++)
            GlassListRow(
              title: Text('Draft $i'),
              accessories: const [GlassListAccessory.disclosureIndicator()],
              onPressed: () => state.open(_drafts, i),
            ),
        ],
      ),
    ),
  );
}

class const _Letter(
  final _LettersState state,
  final String tab,
  final int letter,
) extends StatefulWidget {
  @override
  State<_Letter> createState() => _LetterState();
}

class _LetterState() extends State<_Letter> {
  final _share = MotionSource();

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    hidesTabBar: widget.letter.isOdd,
    navigationBar: GlassNavigationBar(
      title: Text('Letter ${widget.letter}'),
      trailing: [
        GlassBarItem(
          label: const Text('Next'),
          onPressed: () => widget.state.open(widget.tab, widget.letter + 1),
        ),
      ],
    ),
    toolbar: GlassToolbar(
      items: [
        GlassBarItem(
          label: const Text('Reply'),
          onPressed: () => _compose(context, widget.state),
        ),
        GlassBarItem(
          label: const Text('Bin'),
          onPressed: () => showGlassActionSheet(
            context: context,
            title: const Text('Bin this letter?'),
            actions: [
              GlassAlertCommand(
                onPressed: () => widget.state.close(widget.tab),
                destructive: true,
                child: const Text('Bin'),
              ),
              const GlassAlertCancel(child: Text('Keep')),
            ],
          ).ignore(),
        ),
      ],
    ),
    child: GlassContentScroll(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 6; i++)
            Text(
              'Paragraph $i of the letter, long enough to wrap at any size.',
            ),
          GlassZoomSource(
            source: _share,
            child: GlassButton(
              onPressed: () => showGlassPopover<void>(
                context: context,
                anchor: GlassAnchor.source(_share),
                builder: (context) => const SizedBox(
                  width: 200,
                  height: 120,
                  child: Center(child: Text('Share with whom?')),
                ),
              ).ignore(),
              child: const Text('Share'),
            ),
          ),
        ],
      ),
    ),
  );
}

class const _Settings(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Settings')),
    child: GlassContentScroll(
      keyboardDismissBehavior: GlassKeyboardDismissBehavior.interactive,
      child: ListView(
        children: [
          GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Notify'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassSwitch(
                      value: state.notify,
                      onChanged: (on) => state.change(() => state.notify = on),
                    ),
                  ),
                ],
              ),
              GlassListRow(
                child: GlassSlider(
                  value: state.volume,
                  onChanged: (to) => state.change(() => state.volume = to),
                ),
              ),
              GlassListRow(
                child: GlassTextField(
                  controller: state.subject,
                  placeholder: 'Signature',
                ),
              ),
              GlassListRow(
                child: SizedBox(
                  height: 120,
                  child: GlassTextView(controller: state.body),
                ),
              ),
            ],
          ),
          for (var i = 0; i < 8; i++) GlassListRow(title: Text('Account $i')),
        ],
      ),
    ),
  );
}

class const _Search(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Search')),
    child: GlassContentScroll(
      child: ListenableBuilder(
        listenable: state.search,
        builder: (context, _) => ListView(
          children: [
            for (final letter in state.letters)
              if ('letter $letter'.contains(state.search.text.toLowerCase()))
                GlassListRow(
                  title: Text('Found $letter'),
                  onPressed: () {
                    state.search.closeView();
                    state.tabs.selectedTab = _inbox;
                    state.open(_inbox, letter);
                  },
                ),
          ],
        ),
      ),
    ),
  );
}

class const _Compose(final _LettersState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('New letter'),
      leading: [
        GlassBarItem(
          label: const Text('Cancel'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
      trailing: [
        GlassBarItem.prominent(
          label: const Text('Send'),
          onPressed: () {
            _toast(context, 'Sent');
            Navigator.of(context).maybePop();
          },
        ),
      ],
    ),
    child: GlassContentScroll(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassTextField(controller: state.subject, placeholder: 'Subject'),
          SizedBox(height: 160, child: GlassTextView(controller: state.body)),
          GlassButton(
            onPressed: () => showGlassSheet<void>(
              context: context,
              controller: state.sheet.isAttached ? null : state.sheet,
              detents: const [GlassSheetDetent.fitted],
              builder: (context) => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Attach what?'),
                    GlassButton(
                      onPressed: () => _ask(context, state),
                      child: const Text('A question'),
                    ),
                    GlassButton(
                      onPressed: () => _compose(context, state),
                      child: const Text('Another letter'),
                    ),
                  ],
                ),
              ),
            ).ignore(),
            child: const Text('Attach'),
          ),
          for (var i = 0; i < 10; i++) Text('Quoted line $i'),
        ],
      ),
    ),
  );
}
