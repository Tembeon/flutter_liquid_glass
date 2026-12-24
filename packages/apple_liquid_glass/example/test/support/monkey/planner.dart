import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

import 'subject.dart';

/// A trip planner: a split view of trips and a trip, whose pages turn beside
/// a page control, with forms of pickers, a list that refreshes and
/// reorders, a search in the bar, full screens and popovers.
final class Planner._(final _PlannerState _state) extends MonkeySubject {
  factory Planner() => Planner._(_PlannerState());

  final _navigator = GlobalKey<NavigatorState>();

  @override
  String get name => 'planner';

  @override
  GlobalKey<NavigatorState> get navigator => _navigator;

  @override
  Widget build(TextDirection direction) => ListenableBuilder(
    listenable: _state,
    builder: (context, _) => monkeyApp(
      navigator: _navigator,
      direction: direction,
      renderer: _state.renderer,
      home: _PlannerHome(_state),
    ),
  );

  @override
  Planner direct() => Planner._(_state.copy());

  @override
  List<(String, void Function())> get code {
    final state = _state;
    final context = _navigator.currentState?.overlay?.context;
    return [
      for (final column in GlassSplitViewColumn.values)
        ('show ${column.name}', () => state.split.show(column)),
      ('hide the list', () => state.split.hide(GlassSplitViewColumn.primary)),
      (
        'open a trip',
        () => state.change(() => state.trip = (state.trip + 1) % 5),
      ),
      (
        'push a day',
        () =>
            state.change(() => state.days = [...state.days, state.days.length]),
      ),
      (
        'pop a day',
        () => state.change(() {
          if (state.days.isNotEmpty) {
            state.days = state.days.sublist(0, state.days.length - 1);
          }
        }),
      ),
      (
        'add a stop',
        () => state.change(() => state.stops.add(state.nextStop++)),
      ),
      (
        'remove a stop',
        () => state.change(() {
          if (state.stops.isNotEmpty) state.stops.removeLast();
        }),
      ),
      (
        'fewer photos',
        () => state.change(() => state.photos = state.photos == 4 ? 2 : 4),
      ),
      (
        'turn a photo',
        () {
          if (state.pages.hasClients) {
            state.pages
                .nextPage(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.ease,
                )
                .ignore();
          }
        },
      ),
      (
        'edit the stops',
        () => state.change(() => state.editing = !state.editing),
      ),
      (
        'refresh, or end it',
        () => state.refresh.isRefreshing
            ? state.refresh.endRefreshing()
            : state.refresh.beginRefreshing(),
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
        ('show the form', () => _form(context, state)),
        ('show a photo', () => _photo(context, null)),
        ('pop a route', () => _navigator.currentState!.maybePop()),
        (
          'pop every route',
          () => _navigator.currentState!.popUntil((route) => route.isFirst),
        ),
      ],
    ];
  }

  @override
  bool get movesOnPurpose => _state.refresh.isRefreshing;

  @override
  void settle() {
    _state.search.closeView();
    _state.refresh.endRefreshing();
  }

  @override
  List<ChangeNotifier> get held => [
    _state.split,
    _state.search,
    _state.note,
    _state.pages,
    _state.refresh,
  ];

  @override
  void dispose() => _state.dispose();
}

class _PlannerState() extends ChangeNotifier {
  int trip = 0;
  List<int> days = [];
  List<int> stops = [0, 1, 2, 3, 4];
  int nextStop = 5;
  int photos = 4;
  bool editing = false;
  int hour = 3;
  int minute = 10;
  DateTime date = DateTime(2026, 6, 15);
  String transport = 'Train';
  double seats = 2;
  String currency = 'Euro';
  MonkeyRenderer renderer = MonkeyRenderer.flat;

  GlassSplitViewController split = GlassSplitViewController();
  final search = GlassSearchController();
  final note = TextEditingController();
  PageController pages = PageController();
  final refresh = GlassRefreshController();

  _PlannerState copy() {
    final copy = _PlannerState()
      ..trip = trip
      ..days = [...days]
      ..stops = [...stops]
      ..nextStop = nextStop
      ..photos = photos
      ..editing = editing
      ..hour = hour
      ..minute = minute
      ..date = date
      ..transport = transport
      ..seats = seats
      ..currency = currency
      ..renderer = renderer;
    copy.pages.dispose();
    copy
      ..pages = PageController(
        initialPage: pages.hasClients ? pages.page!.round() : 0,
      )
      ..split.state = split.state;
    copy.search.value = search.value;
    copy.note.value = note.value;
    return copy;
  }

  void change(void Function() change) {
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    split.dispose();
    search.dispose();
    note.dispose();
    pages.dispose();
    refresh.dispose();
    super.dispose();
  }
}

void _form(BuildContext context, _PlannerState state) => showGlassSheet<void>(
  context: context,
  sizing: GlassSheetSizing.form,
  builder: (context) =>
      ListenableBuilder(listenable: state, builder: (_, _) => _Form(state)),
).ignore();

void _photo(BuildContext context, MotionSource? source) =>
    showGlassFullScreen<void>(
      context: context,
      source: source,
      builder: (context) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Photo'),
          leading: [
            GlassBarItem(
              label: const Text('Close'),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
        child: const Center(child: Text('A photo of the sea')),
      ),
    ).ignore();

class const _PlannerHome(final _PlannerState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassSplitView(
    controller: state.split,
    primary: _Trips(state),
    secondary: _Trip(state),
    secondaryPages: [
      for (final day in state.days)
        GlassPage(
          key: ValueKey(day),
          title: 'Day $day',
          child: _Day(state, day),
        ),
    ],
    onDidRemoveSecondaryPage: (page) {
      if (page.key case ValueKey<int>(:final value)
          when value < state.days.length) {
        state.change(() => state.days = state.days.sublist(0, value));
      }
    },
  );
}

class const _Trips(final _PlannerState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Trips'),
      searchField: GlassSearchField(
        controller: state.search,
        placeholder: 'Search trips',
      ),
      trailing: [
        GlassBarItem(
          icon: const MonkeyIcon(),
          semanticLabel: 'New trip',
          onPressed: () => _form(context, state),
        ),
      ],
    ),
    child: GlassContentScroll(
      child: CustomScrollView(
        slivers: [
          GlassSliverRefreshControl(
            controller: state.refresh,
            onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
          ),
          SliverSafeArea(
            sliver: SliverToBoxAdapter(
              child: GlassListSection(
                children: [
                  for (var i = 0; i < 5; i++)
                    GlassListRow(
                      title: Text('Trip $i'),
                      selected: state.trip == i,
                      onPressed: () {
                        state.change(() => state.trip = i);
                        state.split.show(GlassSplitViewColumn.secondary);
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class const _Trip(final _PlannerState state) extends StatefulWidget {
  @override
  State<_Trip> createState() => _TripState();
}

class _TripState() extends State<_Trip> {
  final _cover = MotionSource();

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text('Trip ${state.trip}'),
        subtitle: Text('${state.stops.length} stops'),
        trailing: [
          GlassBarItem(
            label: Text(state.editing ? 'Done' : 'Edit'),
            onPressed: () => state.change(() => state.editing = !state.editing),
          ),
        ],
      ),
      child: GlassContentScroll(
        child: ListView(
          children: [
            SizedBox(
              height: 160,
              child: GlassPageView.builder(
                controller: state.pages,
                itemCount: state.photos,
                itemBuilder: (context, index) =>
                    Center(child: Text('Photo $index')),
              ),
            ),
            Center(
              child: GlassZoomSource(
                source: _cover,
                child: GlassButton(
                  onPressed: () => _photo(context, _cover),
                  child: const Text('Cover'),
                ),
              ),
            ),
            GlassSegmentedControl(
              segments: const [
                GlassSegment(value: 'Train', label: Text('Train')),
                GlassSegment(value: 'Boat', label: Text('Boat')),
                GlassSegment(value: 'Bus', label: Text('Bus')),
              ],
              groupValue: state.transport,
              onChanged: (to) => state.change(() => state.transport = to),
            ),
            GlassListEditing<int>(
              editing: state.editing,
              child: GlassListSection(
                header: const Text('Stops'),
                ids: [...state.stops],
                onReorderItem: (from, to) => state.change(
                  () => state.stops.insert(to, state.stops.removeAt(from)),
                ),
                children: [
                  for (final stop in state.stops)
                    GlassListRow(
                      key: ValueKey(stop),
                      title: Text('Stop $stop'),
                      accessories: [
                        GlassListAccessory.delete(
                          onPressed: () =>
                              state.change(() => state.stops.remove(stop)),
                        ),
                        const GlassListAccessory.reorder(),
                      ],
                      onPressed: () => state.change(
                        () => state.days = [...state.days, state.days.length],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class const _Day(final _PlannerState state, final int day)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('Day $day')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          GlassListRow(
            title: const Text('Starts'),
            accessories: [
              GlassListAccessory.custom(
                GlassCompactDatePicker(
                  value: state.date,
                  today: DateTime(2026, 6, 15),
                  onChanged: (to) => state.change(() => state.date = to),
                ),
              ),
            ],
          ),
          GlassListRow(
            title: const Text('Pays in'),
            accessories: [
              GlassListAccessory.custom(
                GlassPopUpButton(
                  value: state.currency,
                  onChanged: (to) => state.change(() => state.currency = to),
                  menuChildren: const [
                    GlassPopUpItem(title: 'Euro', value: 'Euro'),
                    GlassPopUpItem(title: 'Pound', value: 'Pound'),
                  ],
                ),
              ),
            ],
          ),
          GlassListRow(
            title: const Text('The day after'),
            onPressed: () => state.change(
              () => state.days = [...state.days, state.days.length],
            ),
          ),
        ],
      ),
    ),
  );
}

class const _Form(final _PlannerState state) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Plan'),
      trailing: [
        GlassBarItem.prominent(
          label: const Text('Done'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    ),
    child: GlassContentScroll(
      keyboardDismissBehavior: GlassKeyboardDismissBehavior.onDrag,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassTextField(controller: state.note, placeholder: 'Note'),
          GlassStepper(
            value: state.seats,
            max: 6,
            onChanged: (to) => state.change(() => state.seats = to),
          ),
          Text('${state.seats.round()} seats'),
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: [for (var i = 0; i < 24; i++) '$i h'],
                value: state.hour,
                onChanged: (to) => state.change(() => state.hour = to),
              ),
              GlassPickerColumn(
                titles: [for (var i = 0; i < 60; i++) '$i min'],
                value: state.minute,
                looping: true,
                onChanged: (to) => state.change(() => state.minute = to),
              ),
            ],
          ),
          GlassButton(
            onPressed: () => _photo(context, null),
            child: const Text('Look at the photo'),
          ),
        ],
      ),
    ),
  );
}
