---
title: Split view
words: two panes, master detail
names: GlassColumnDivider, GlassColumnDividerBuilder, GlassColumnDividerDetails, GlassColumnDividerStyle, GlassSidebarButtonBuilder, GlassSidebarButtonDetails, GlassSplitView, GlassSplitViewColumn, GlassSplitViewController, GlassSplitViewMode, GlassSplitViewState, GlassSplitViewStyle, GlassToggleSidebarIntent, GlassWidthRange
---

# Split view

A sidebar beside its content, each with bars of its own, that turns into one stack of pages where the window gets narrow.

*Recording: A travel guide 1000 points wide: a list of places beside a photo of the chosen one. A tap chooses another place, the sidebar button slides the list away and back.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const TravelGuide({super.key}) extends StatefulWidget {
  @override
  State<TravelGuide> createState() => _TravelGuideState();
}

class _TravelGuideState() extends State<TravelGuide> {
  static const _places = {
    'Erg Chebbi': Photo.dunes,
    'Big Sur': Photo.coast,
    'Dolomites': Photo.alpine,
    'Osaka': Photo.city,
    'Tromso': Photo.aurora,
  };

  final _columns = GlassSplitViewController();
  var _place = 'Erg Chebbi';

  void _open(String place) {
    setState(() => _place = place);
    _columns.show(GlassSplitViewColumn.secondary);
  }

  @override
  void dispose() {
    _columns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSplitView(
    controller: _columns,
    primary: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(largeTitle: Text('Places')),
      child: ListView(
        children: [
          GlassListSection(
            children: [
              for (final place in _places.keys)
                GlassListRow(
                  leading: const Icon(CupertinoIcons.map_pin_ellipse),
                  title: Text(place),
                  isSelected: place == _place,
                  onPressed: () => _open(place),
                ),
            ],
          ),
        ],
      ),
    ),
    secondary: PlacePage(_place, _places[_place]!),
  );
}

class const PlacePage(final String place, final Photo photo, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(place),
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.heart),
            semanticLabel: 'Save',
            onPressed: () {},
          ),
          GlassBarItem(
            icon: const Icon(CupertinoIcons.share),
            semanticLabel: 'Share',
            onPressed: () {},
          ),
        ],
      ),
      child: SizedBox.expand(
        child: Image(image: photo.image, fit: BoxFit.cover),
      ),
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

`GlassSplitView` takes two widgets: `primary` is the sidebar at the leading side, `secondary` the
content it opens. Put a `GlassPageScaffold` with a `GlassNavigationBar` in each, and each bar stands
over its own column. The sidebar button appears in those bars by itself: in the sidebar's while it
shows, in the content's while it is hidden. A content page without a bar leaves no button to bring
the sidebar back. The sidebar's scaffold takes the sidebar's tint, unless you give it a
`backgroundColor`, and the cells of a grouped list there a shade of it. The rows of a plain list stand on
the sidebar's own color, and so do those of `GlassListLayout.sidebar`, which marks the chosen place with a
gray capsule: see [Choose a layout](widgets/list#choose-a-layout).

Show the secondary column when the user picks something: `controller.show(GlassSplitViewColumn.secondary)`.
Side by side that does nothing, because the column is there. In a narrow window it pushes the page,
so one line of code covers both.

## One view for every width

This is the same widget in a window the user resizes. As it gets narrow the columns become one stack:
the list at the bottom, the place pushed on it, with a back button and the back swipe.

*Recording: A finger drags the corner of an iPad window. At 920 points the list stands beside the photo, below 728 the list is gone, and at 480 the photo fills the window, with a back button.*

You write no breakpoint. The view picks a `GlassSplitViewMode` by the width. On a tablet or a
desktop these are the widths measured in iPad windows:

| Width | What you see | Mode |
| --- | --- | --- |
| under 668 | one stack, sidebar at the bottom | `GlassSplitViewMode.stacked` |
| under 728 | the content, and a button that shows the sidebar | `GlassSplitViewMode.secondaryOnly` |
| 728 or more | both columns | `GlassSplitViewMode.beside` |

The first line is the window's [size class](guide/environment): the view stacks where the class is
compact. A phone is compact in portrait, and regular in landscape only from about 900 points across,
so most phones stack the columns whichever way you hold them.

The second is the view's own width. 728 is the sidebar's least width, 280 points, and the 448 the
content keeps. Change either and the line moves with it. When the button shows the sidebar in a view
too narrow for both, they share the width in the same proportion.

`mode` sets a mode by hand, and `GlassSplitViewMode.automatic` is the rule as a function, for a layout
that wants the usual answer in all cases but one.

Both columns keep their state as the window crosses a line: a list stays where it was scrolled and
an open page stays open. The change happens in the frame the window reaches the width, as it does on
an iPad.

A stack that forms opens on the secondary column. Set `topColumnWhenCollapsed` to
`GlassSplitViewColumn.primary` where a phone should start on the list.

## Navigate inside a column

Give the secondary column a `Navigator` and pages pushed there share a bar over that column, with a
back button. Collapsed, its first page has one too, back to the primary column, beside the page's own
`leading`. This is the way when each page opens the next:

```dart
GlassSplitView(
  primary: const Mailboxes(),
  secondary: Navigator(
    onGenerateRoute: (settings) =>
        GlassPageRoute<void>(builder: (context) => const Letters()),
  ),
)
```

Where your app already knows which pages are open, pass them as `secondaryPages`. You own the list.
`secondary` is then what shows while it is empty.

*Recording: A music library: a tap on an album swaps the songs beside the list, a tap on a song pushes its page in that column, and the back button returns.*

```dart
String? _album;
String? _song;

Widget _columns() => GlassSplitView(
  primary: AlbumsPage(
    _albums.keys,
    selected: _album,
    onOpen: (album) => setState(() {
      _album = album;
      _song = null;
    }),
  ),
  secondary: const EmptyPage('Choose an album'),
  secondaryPages: [
    if (_album case final album?) ...[
      GlassPage(
        key: ValueKey(album),
        title: album,
        child: SongsPage(
          album,
          _albums[album]!.$2,
          onOpen: (song) => setState(() => _song = song),
        ),
      ),
      if (_song case final song?)
        GlassPage(
          key: ValueKey('$album/$song'),
          title: song,
          child: SongPage(song, _albums[album]!.$1),
        ),
    ],
  ],
  onDidRemoveSecondaryPage: (page) => setState(() {
    if (page.key == ValueKey(_album)) {
      _album = null;
    } else {
      _song = null;
    }
  }),
);
```

The whole demo: [`split_view/pages.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/pages.dart).

The first page is replaced in place, so choosing another album swaps the column without a slide.
Further pages slide in. In a narrow window all of them stand on the sidebar in one stack.

`onDidRemoveSecondaryPage` is required with them. It runs for each page the user or the controller
takes off, top first: take it out of your list there. Your own changes to the list don't call it.
Give each page a `key` that names what it shows, so it keeps its state from one mode to the other.

A page that opens beside the list leaves the focus in the list when it is there, so the arrow keys go on from row
to row. A field in the page with `autofocus` still takes it, and so does a page with `requestFocus` set to true.

To open a page, add it to the list. `controller.show(GlassSplitViewColumn.secondary)` pushes nothing
in such a view, since it has no page to push.

## Let a hand resize the sidebar

The line between the columns can be dragged, unless `resizable` is false.

*Recording: A finger drags the divider and the sidebar widens to its limit, then drags it far to the left and the sidebar folds away. The sidebar button brings it back.*

```dart
Widget build(BuildContext context) => const GlassSplitView(
  primaryWidth: GlassWidthRange(min: 240, preferred: 320, max: 480),
  primary: NotesPage(),
  secondary: NotePage(),
);
```

The whole demo: [`split_view/resize.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/resize.dart).

- The sidebar stops at its `min`. Pull 50 points further and it folds away. Come back in the same
  drag and it returns at the width it had. Without a sidebar button it stops at the minimum and
  never folds.
- A double tap on the line returns the sidebar to its preferred width.
- A mouse gets the column resize cursor and sees a grabber.

`primaryWidth` is a `GlassWidthRange`: where the sidebar starts and how far a hand takes it.
`GlassWidthRange.fraction` starts it at a share of the view, such as half, and `preferredIn` is the
width that comes to. `minSecondaryWidth` is what the content keeps beside it: the sidebar stops
there even short of its `max`.

The slide of the sidebar, its fold and the divider are this package's own; iOS was not measured for
them.

## Keep what the user chose

`GlassSplitViewController` holds the sidebar's width and whether it shows. A hand writes there too, so
listen to it and store its `state`:

```dart
columns.state = GlassSplitViewState.fromJson(saved);
columns.addListener(() => store(columns.state.toJson()));
```

A null in the state means nobody chose, and the view decides. `resetPrimaryWidth` puts the width
back to that.

- `show` and `hide` move a column from code, on the same spring as the button.
- `isShowing` says whether a column is on screen, in a stack as well as side by side.
- `mode` is the mode of the last layout. Listeners hear a change after the frame it happened in.

A page can ask where it stands: `GlassSplitView.maybeColumnOf` is its column, and
`GlassSplitView.besideOf` whether the other column shows next to it, for a Close button that makes
sense only without the list.

## Three columns

A split view has two. For a third, put another one in the `secondary`:

```dart {2,5}
const GlassSplitView(
  minSecondaryWidth: GlassEnvironment.regularWidthFrom,
  primary: Mailboxes(),
  secondary: GlassSplitView(
    showsSidebarButton: false,
    shortcuts: {},
    primary: Letters(),
    secondary: MailPage(),
  ),
)
```

The inner view reads the size class of its own column, and under `GlassEnvironment.regularWidthFrom`,
668 points, it is one stack. `minSecondaryWidth` keeps that much for it. So on an upright iPad, 834
points wide, the letters and the mail stand side by side and the mailboxes wait behind the sidebar
button. From 948 all three stand.

Without it the outer view keeps only 448. The mailboxes then stand beside a stack in views between 728
and 988 points wide, and an open mail covers the letters.

The empty `shortcuts` leave the sidebar key to the outer view. For an inspector at the trailing side,
which has a fixed width and no button, use an [arrangement](widgets/arrangement).

Tabs that stand a list beside their pages are `GlassTabScaffold`'s own:
[Tab scaffold](widgets/tab-scaffold). Its tab sidebar can cover the leading side of a split view in
one of the tabs. `leadingInset` is how much it covers: the primary column runs under it and is that
much wider.

## On the iPhone Duo

Half open, the fold runs down the middle of the window. The columns then meet on it, each keeps clear
of its half of the band, and nobody can drag the line.

*Recording: The travel guide on a half open iPhone Duo: the list left of the fold, the photo right of it.*

```dart
Widget build(BuildContext context) => MediaQuery(
  data: MediaQuery.of(context).copyWith(
    displayFeatures: const [
      DisplayFeature(
        bounds: _crease,
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ],
  ),
  child: Stack(
    children: [
      const TravelGuide(),
      Positioned.fromRect(rect: _crease, child: const Crease()),
    ],
  ),
);
```

The whole demo: [`split_view/hinge.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/hinge.dart).

[`TravelGuide`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/basic.dart#L7) is in a file beside this one.

The view reads the fold from `MediaQuery.displayFeatures`. On a device `GlassScope` puts it there, so
you write nothing; the demo sets one to show it here. A fold that crosses the view from side to
side, as when the phone stands like a laptop, splits nothing.

The buttons of the content stand in [the bar column](guide/environment#the-iphone-duos-bar-column).
Those of the list stay in a row at the top of the list. With the list hidden the sidebar button starts
the row of the content, before its title. The column keeps to its side of the screen in every language:
right to left the list runs on under it and keeps its rows clear of it. On the folded phone the view is
one stack, and the page on top has the column.

## Make it yours

`GlassSplitViewStyle` colors the sidebar, the glyph of its button and the grabber of the divider.
What you leave null comes from the theme.

*Recording: The notes with a sand colored sidebar, an amber sidebar button and an amber grabber on the divider.*

```dart
Widget build(BuildContext context) => const GlassSplitView(
  style: GlassSplitViewStyle(
    primaryBackgroundColor: GlassDynamicColor.withBrightness(
      color: Color(0xFFFBEFDC),
      darkColor: Color(0xFF2E2416),
    ),
    sidebarButtonStyle: GlassBarItemStyle(
      foregroundColor: WidgetStatePropertyAll(_amber),
    ),
    dividerStyle: GlassColumnDividerStyle(
      grabberColor: WidgetStatePropertyAll(_amber),
      grabberSize: Size(6, 56),
    ),
  ),
  primary: NotesPage(),
  secondary: NotePage(),
);
```

The whole demo: [`split_view/style.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/style.dart).

[`NotesPage`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/resize.dart#L18) and [`NotePage`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/resize.dart#L48) are in a file beside this one.

Fields of `GlassSplitViewStyle`:

- `primaryBackgroundColor`: `Color?`. The background of the primary column's pages; by default a blue gray, 0xEAEFF2 in light and 0x181D20 in dark, on which a grouped list draws its cells 0xDBE0E3 and 0x272C2F.
- `sidebarButtonStyle`: `GlassBarItemStyle?`. The look of the sidebar button over the bar's items' style: its glyph takes `GlassBarItemStyle.foregroundColor` (the button always has an action); null leaves it to the bar's.
- `dividerStyle`: `GlassColumnDividerStyle?`. The look of the divider between the columns over the theme's `GlassColumnDividerStyle`.

Fields of `GlassColumnDividerStyle`:

- `grabberColor`: `WidgetStateProperty<Color?>?`. The color of the grabber a mouse over the divider shows, resolved for [`WidgetState.hovered`](https://api.flutter.dev/flutter/widgets/WidgetState.html#hovered); `GlassColors.tertiaryLabel` by default, and a transparent color shows none.
- `grabberSize`: `Size?`. The size of the grabber: 5 points wide and 36 long by default, the package's own.
- `builder`: `GlassColumnDividerBuilder?`. Builds what the divider draws in place of the grabber, which it may keep: a line along the columns' edge, or a handle that always shows.

The divider is empty until a mouse is over it. With a `builder` in its style you draw what stands there,
in the 16 points a hand can grab. The drag, the keys and the cursor stay. `child` is the stock grabber:

```dart
GlassSplitViewStyle(
  dividerStyle: GlassColumnDividerStyle(
    builder: (context, details) => Stack(
      alignment: Alignment.center,
      children: [
        const SizedBox(width: 1, child: ColoredBox(color: brand)),
        details.child,
      ],
    ),
  ),
)
```

Put a `GlassColumnDividerStyle` in the theme and the edge of a tab scaffold's sidebar takes it too.

Fields of `GlassColumnDividerDetails`:

- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The divider's states as they change: hovered, dragged, and focused while focus shows.
- `child`: `Widget`. The grabber the divider draws by default, in the middle of the zone.

`sidebarButtonBuilder` replaces the button. Your widget gets `GlassSidebarButtonDetails`:

*Recording: A teal drawer icon in place of the sidebar button. Its front narrows as the sidebar slides away.*

```dart
Widget build(BuildContext context) => GlassSplitView(
  sidebarButtonBuilder: (context, details) => Semantics(
    button: true,
    label: details.semanticLabel,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: details.toggle,
      child: SizedBox(
        width: 56,
        height: 44,
        child: Center(child: DrawerIcon(open: details.shown)),
      ),
    ),
  ),
  primary: const NotesPage(),
  secondary: const NotePage(),
);
```

The whole demo: [`split_view/parts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/parts.dart).

[`NotesPage`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/resize.dart#L18) and [`NotePage`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/split_view/resize.dart#L48) are in a file beside this one.

Fields of `GlassSidebarButtonDetails`:

- `shown`: `bool`. Whether the primary column shows side by side, so the button hides it.
- `toggle`: `VoidCallback`. Shows the primary column where it is hidden and hides it where it shows, as the default button does.
- `semanticLabel`: `String`. What a screen reader reads for the button: Hide Sidebar while the primary column shows, Show Sidebar while it is hidden, from the app's `GlassLocalizations`.

Keep `semanticLabel` on the button. Screen readers read it, and the test helper finds the button by
it.

`showsSidebarButton: false` leaves the button out. The view then doesn't hide the sidebar by itself,
because nothing on screen would bring it back: a regular window shows both columns at any width, and
the sidebar keys do nothing. `controller.hide` still works.

### The divider by itself

`GlassColumnDivider` is the line a hand drags, without the columns. It moves nothing: it reports the
travel, and you set the width. Stand it centered on the edge of your column, as tall as the column:

```dart
Widget divider(BuildContext context) {
  final step = GlassColumnDivider.keyStepOf(width);
  String points(double width) => '${width.round()} points';

  return GlassColumnDivider(
    range: AdjustRange.of(columnWidth.value, min: 200, max: 480),
    value: points(columnWidth.value),
    increasedValue: points(columnWidth.value + step),
    decreasedValue: points(columnWidth.value - step),
    onDragStart: () => dragStart = columnWidth.value,
    onDragUpdate: (travel) =>
        columnWidth.value = (dragStart + travel).clamp(200, 480),
    onDragEnd: () {},
    onStep: (command) {
      final by = GlassColumnDivider.stepOf(
        command,
        width: width,
        from: columnWidth.value,
        min: 200,
        max: 480,
      );
      columnWidth.value = (columnWidth.value + by).clamp(200, 480);
    },
    onReset: () => columnWidth.value = 320,
  );
}
```

Here `width` is the whole view's and `columnWidth` the column's. `range` tells a screen reader and the
keys whether the column can still grow and shrink. A key or a screen reader arrives in `onStep` as a
`ValueCommand`, and `stepOf` turns it into points. It doesn't stop at your limits, so clamp the
result. `keyStepOf` is one arrow key's worth, a twentieth of the view, and Page Up and Page Down are
worth five.

The line is `GlassColumnDivider.width` wide to a hand, 16 points, and draws nothing until a mouse is
over it or the keyboard's focus is on it.

Parameters of `GlassColumnDivider`:

- `range`: `AdjustRange`, required. The column's width and its limits, as a screen reader's slider.
- `value`: `String`, required. What a screen reader reads as the slider's value, and what it reads after a step up and down.
- `increasedValue`: `String`, required. What a screen reader reads after a step up.
- `decreasedValue`: `String`, required. What a screen reader reads after a step down.
- `onDragStart`: `VoidCallback`, required. Called when a hand starts dragging the divider.
- `onDragUpdate`: `ValueChanged<double>`, required. Called with the hand's travel since the start, toward the trailing side.
- `onDragEnd`: `VoidCallback`, required. Called when the hand lets go or the drag is cancelled.
- `onStep`: `ValueChanged<ValueCommand>`, required. Called with a step of the keyboard or a screen reader.
- `onReset`: `VoidCallback`, required. Called on a double tap: the column returns to its preferred width.
- `style`: `GlassColumnDividerStyle?`. The divider's look over the theme's (`GlassColumnDividerStyle`), or null for the theme's, then the default.
- `statesController`: `WidgetStatesController?`. Where the divider publishes its states (hovered, focused, dragged), or null for its own.
- `focusNode`: `FocusNode?`. The divider's focus node, or null for its own.

## Accessibility

- **Keys.** Control-Command-S shows and hides the sidebar on iOS and macOS while the focus is in the
  view. Other platforms have no key for it. `shortcuts` replaces them: map your own keys to
  `GlassToggleSidebarIntent`. `GlassToggleSidebarIntent.defaultShortcutsFor` gives a platform's own.
  Pressed with the keyboard, the sidebar's button takes the focus along to the bar it moves to.
- **Divider.** It is a Tab stop. Left and Right move it a twentieth of the view, Page Up and Page
  Down five times that, and Home and End go to its limits. One more step down from the least width
  hides the sidebar. A screen reader reads it as a slider; `semanticFormatterCallback` words its
  value, the sidebar's share of the view.
- **Screen reader.** The button reads Hide Sidebar or Show Sidebar, from `GlassLocalizations`.
- **Right to left.** The sidebar is on the right, and the drag and its keys turn with it.
- **Focus.** When the sidebar hides with the focus in it, the focus moves to the content.

## Test it

`apple_liquid_glass_test` finds the sidebar button and waits until the columns rest. Give the test a
window first, since the default one may be too narrow for two columns:

```dart
testWidgets('the sidebar makes room', (tester) async {
  GlassTestWindows.iPadPro11.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: MailPage()));
  await tester.toggleGlassSidebar();
  expect(find.byType(Mailboxes).hitTestable(), findsNothing);
});
```

## Reference

Parameters of `GlassSplitView`:

- `primary`: `Widget`, required. The sidebar at the leading side.
- `secondary`: `Widget`, required. The content beside the sidebar; with `secondaryPages`, what the secondary column shows while there are none, as UIKit's split shows a placeholder before a list's first selection.
- `secondaryPages`: `List<GlassPage<Object?>>?`. The pages of the secondary column, bottom first, which the app owns, or null for `secondary` alone.
- `onDidRemoveSecondaryPage`: `ValueChanged<GlassPage<Object?>>?`. Called with each page of `secondaryPages` the user or the `controller` takes off, top first: back, the back button, an edge swipe, and a pop to the primary column. The app removes the page from its list. A change of the list by the app itself calls nothing, as with [`Navigator.onDidRemovePage`](https://api.flutter.dev/flutter/widgets/Navigator/onDidRemovePage.html).
- `restorationScopeId`: `String?`. The restoration scope of the view's navigators, or null to restore none: stacked the stack's, side by side `<id>:primary` and `<id>:secondary` for the navigators of a view with `secondaryPages`. The primary column's page restores under `primary`.
- `controller`: `GlassSplitViewController?`. Which columns show and how wide the primary is, or null for the view's own.
- `mode`: `GlassSplitViewMode?`. How the view shows its columns, or null for UIKit's mode at its width past `leadingInset` (`GlassSplitViewMode.automatic`).
- `primaryWidth`: `GlassWidthRange`, by default `defaultPrimaryWidth`. The primary column's widths: where it starts while no hand or code gave it a width, a fixed width or a share of the view past `leadingInset`, and the narrowest and widest a hand makes it.
- `minSecondaryWidth`: `double`, by default `defaultMinSecondaryWidth`. The width the secondary column keeps however wide the primary is asked to be.
- `resizable`: `bool`, by default `true`. Whether a divider between the columns resizes them.
- `showsSidebarButton`: `bool`, by default `true`. Whether the sidebar button shows (UIKit `displayModeButtonVisibility`).
- `style`: `GlassSplitViewStyle?`. The view's look over the theme's (`GlassSplitViewStyle`), or null for the theme's, then the default.
- `sidebarButtonBuilder`: `GlassSidebarButtonBuilder?`. Builds the sidebar button in place of the default one, a glass bar button with the sidebar glyph; null for the default.
- `semanticFormatterCallback`: `String Function(double share)?`. What a screen reader reads as the divider's value for the primary column's share of the view, 0 to 1, or null for a percentage.
- `topColumnWhenCollapsed`: `GlassSplitViewColumn`, by default `GlassSplitViewColumn.secondary`. The column on top of the stack each time the view collapses (UIKit `topColumnForCollapsingToProposedTopColumn`, which proposes the secondary).
- `leadingInset`: `double`, by default `0`. How much of the view's leading side something drawn over it covers, such as a tab sidebar standing beside the content; 0 by default.
- `shortcuts`: `Map<ShortcutActivator, Intent>?`. The keys the view binds while the focus is in it, or null for the platform's (`GlassToggleSidebarIntent.defaultShortcutsFor` `defaultTargetPlatform`): control-command-S to `GlassToggleSidebarIntent` on iOS and macOS, none elsewhere.

Values of `GlassSplitViewMode`:

- `stacked`: One stack of glass pages: the primary column at the bottom and the secondary pushed on it.
- `secondaryOnly`: Side by side, the primary column hidden until the sidebar button shows it.
- `beside`: Side by side, the primary column showing.

- GlassColumnDivider: The divider at the trailing edge of a column that a hand resizes: a split view's between its columns, a tab scaffold's at its sidebar's edge.
- GlassColumnDividerBuilder: Builds what a `GlassColumnDivider` draws in its zone; it runs again only when the divider's look does, not as a mouse or a hand comes over it.
- GlassColumnDividerDetails: What a `GlassColumnDividerBuilder` builds a divider from.
- GlassColumnDividerStyle: The look of a `GlassColumnDivider`; a null field leaves it to the theme's style, then the default.
- GlassSidebarButtonBuilder: Builds the sidebar button of a `GlassSplitView` from `details`.
- GlassSidebarButtonDetails: What a `GlassSplitView.sidebarButtonBuilder` builds the sidebar button from.
- GlassSplitView: Two columns side by side: a sidebar, the primary column, at the leading side, and the content it opens, the secondary column, beside it.
- GlassSplitViewColumn: A column of a `GlassSplitView`.
- GlassSplitViewController: Which columns of a `GlassSplitView` show and how wide its primary column is.
- GlassSplitViewMode: How a `GlassSplitView` shows its columns until a hand or code shows or hides the primary column.
- GlassSplitViewState: What a hand or code chose of a `GlassSplitView`'s primary column, as `GlassSplitViewController.state` keeps it across launches.
- GlassSplitViewStyle: The look of a `GlassSplitView`; a null field leaves it to the theme's style, then the default.
- GlassToggleSidebarIntent: Shows or hides the sidebar closest to the focus: the primary column of a `GlassSplitView`, or the tab sidebar of a `GlassTabScaffold`.
- GlassWidthRange: A width a hand drags between `min` and `max`, starting at a preferred width in points or at a fraction of what holds it until it does (`preferredIn`).
