---
title: Navigation bar
words: AppBar, SliverAppBar, CupertinoNavigationBar, large title, header, BackButton, CupertinoNavigationBarBackButton, SliverNavigationBar, CupertinoSliverNavigationBar, previousPageTitle
names: GlassBackChevron, GlassBarBackground, GlassBarBackgroundBuilder, GlassBarBackgroundDetails, GlassBarCapsule, GlassBarCapsuleBuilder, GlassBarCapsuleDetails, GlassBarMetrics, GlassNavigationBar, GlassNavigationBarStyle, GlassNavigationSearchPlacement, debugGlassBarItemOf
---

# Navigation bar

The bar at the top of a page. Its title can be large and fold as the page scrolls, and its buttons share capsules of glass that change shape from page to page.

*Recording: A large title folds into the bar as an album scrolls. A tap on Select turns two buttons into one tinted Done, and another tap turns them back.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const AlbumPage({super.key}) extends StatefulWidget {
  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState() extends State<AlbumPage> {
  var _selecting = false;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('June'),
      trailing: _selecting
          ? [
              GlassBarItem.prominent(
                label: const Text('Done'),
                onPressed: () => setState(() => _selecting = false),
              ),
            ]
          : [
              GlassBarItem(
                icon: const Icon(CupertinoIcons.line_horizontal_3_decrease),
                semanticLabel: 'Filter',
                onPressed: () {},
              ),
              GlassBarItem(
                label: const Text('Select'),
                onPressed: () => setState(() => _selecting = true),
              ),
            ],
    ),
    child: ListView(
      children: [
        for (final photo in [Photo.bloom, Photo.coast, Photo.alpine])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Image(image: photo.image, height: 320, fit: BoxFit.cover),
          ),
      ],
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

Pass a `GlassNavigationBar` to the `navigationBar` of a `GlassPageScaffold`. The bar has a title in
the middle and items on both sides:

- `title` stands in the row. `largeTitle` stands below it and folds into it.
- `leading` and `trailing` take [bar items](widgets/bar-items): buttons, menus and spacers.

Icons next to each other share one capsule of glass, and a text button has one of its own. When the
list changes, the capsules change with it: they split, merge and stretch, and an item that stays moves
to its new place. You rebuild with the new list and the bar works out the rest.

The bar has no background unless you [give it one](#draw-the-capsules-and-the-background). Its page scrolls
under it, and the page draws an edge effect there that keeps the title readable, and folds the large title
as the content scrolls.

## Pick a title

*Recording: A list switches a notebook's bar between a title in the row, a title with a line under it, a large title, a large title with a line under it and a large title in the row.*

```dart
static const _title = Text('Field notes');
static const _note = Text('31 pages, 4 drawings');

GlassNavigationBar get _bar => switch (_picked) {
  BarTitle.inline => const GlassNavigationBar(title: _title),
  BarTitle.subtitle => const GlassNavigationBar(
    title: _title,
    subtitle: _note,
  ),
  BarTitle.large => const GlassNavigationBar(largeTitle: _title),
  BarTitle.largeSubtitle => const GlassNavigationBar(
    largeTitle: _title,
    largeSubtitle: _note,
  ),
  BarTitle.inBar => const GlassNavigationBar(
    largeTitle: _title,
    largeTitleInBar: true,
  ),
};
```

The whole demo: [`navigation_bar/titles.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/titles.dart).

A large title is 34 point bold and makes the bar 52 points taller, and both grow with the system's
text size. As the page scrolls it slides under the bar, and a small copy rises into the row. If `title` is null the copy shows the same
words. Pass both when the row needs a shorter name.

A phone held sideways has no height to spare, so its bar shows the title in the row and no large one, as
on iOS. An iPad's keeps it.

- `subtitle` sets a second line under the title in the row. The title shrinks to 15 points to make
  room. Under a large title it shows once that has folded.
- `largeSubtitle` sets one under the large title and makes the bar 19 points taller again.
- `largeTitleInBar` puts the large title in the row, at the leading side, where it takes no extra
  height and does not fold. Use it where height is short. `largeSubtitle` and `titleMenu` don't show
  with it.

The title is centered in the bar while it fits there. On an iPhone Duo it stands at the leading side
instead when the phone is folded, and beside [its column](#in-the-column-of-an-iphone-duo). When the items on one
side reach into the middle, it moves to the room that is left and truncates. With less than 75
points left a long title goes away, and only then do [items move into a
menu](widgets/bar-items#when-the-room-runs-out). A page with many items is better off with a large
title.

## Move between pages

*Recording: A tap on a message pushes a page. Edit becomes a back button and a flag joins the pencil's capsule. A finger swipes back and the first capsules return.*

```dart
navigationBar: GlassNavigationBar(
  largeTitle: const Text('Inbox'),
  leading: [GlassBarItem(label: const Text('Edit'), onPressed: () {})],
  trailing: [
    GlassBarItem(
      icon: const Icon(CupertinoIcons.square_pencil),
      semanticLabel: 'New message',
      onPressed: () {},
    ),
  ],
),
```

The whole demo: [`navigation_bar/push.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/push.dart).

Pages pushed as a `GlassPageRoute` on one navigator share one bar. During a push the pages slide and
the bar stays: capsules turn into the next page's capsules and an item both pages have keeps its
place. During a swipe back they lean toward the page below as the finger moves, and finish when it
lets go.

iOS slides the bar away in 0.2 seconds when a page hides it, and can shrink it as the content scrolls
(`navigationBarMinimization`). Neither is here: a scaffold that loses its `navigationBar` shows without
it at once.

A page without a navigation bar slides the shared bar away with the page that has it. On any other
route a bar belongs to its page and slides with it.

A `GlassPageRoute` has one bar to give. Two scaffolds on it fill the same one, and the items of one
of them vanish: [Page scaffold](widgets/page-scaffold#use-it) says what to use instead.

### The back button

The bar adds a back button when the page right below is a `GlassPageRoute` too. Set
`automaticallyImplyLeading` to false to leave it out, or pass your own `leading`, which replaces it.
To show both, set `leadingSupplementsBackButton`.

Over any other page there is no back button, and that includes the `home` of a `MaterialApp` or a
`CupertinoApp`, which is a route of theirs. A swipe from the edge still goes back. Put the button in
yourself, with the stock chevron, until the page below has moved to `GlassPageRoute`:

```dart
GlassNavigationBar(
  title: const Text('Playback'),
  leading: [
    GlassBarItem(
      icon: const GlassBackChevron(),
      semanticLabel: GlassLocalizations.of(context).backButtonLabel,
      onPressed: () => Navigator.maybePop(context),
    ),
  ],
)
```

The automatic button is a chevron, and a screen reader hears the title of the page below: its bar's
title if that is a plain `Text`, or the `title` of its route. Pass `previousPageTitle` to name it
yourself and show the words beside the chevron; a title wider than 250 points leaves the chevron alone.

A page below one that a deep link opens is not laid out until it shows. If it builds its bar in a
`LayoutBuilder`, there is no title to read yet and the button says "Back": give its route a `title`.

`backButtonDisplayMode` changes the name and the words:

- `GlassBackButtonDisplayMode.title`, the default, works as above.
- `GlassBackButtonDisplayMode.minimal` shows the chevron alone and reads as "Back". Use it when the
  page below has a title that helps nobody, such as a file name.

`backButtonTooltip` is the hint a mouse gets when it rests on the button, as the
[`tooltip` of an item](widgets/bar-items#say-its-name-and-its-keys) is. Without one there is no hint.

## Open a menu from the title

*Recording: A tap on a document's title opens a menu with Rename, Move and Print.*

```dart
Widget build(BuildContext context) => GlassPageScaffold(
  backgroundColor: GlassColors.systemGroupedBackground,
  navigationBar: GlassNavigationBar(
    title: const Text('Lease 2027'),
    titleMenu: [
      GlassMenuItem(
        title: 'Rename',
        icon: const Icon(CupertinoIcons.pencil),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Move',
        icon: const Icon(CupertinoIcons.folder),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Print',
        icon: const Icon(CupertinoIcons.printer),
        onPressed: () {},
      ),
    ],
    trailing: [
      GlassBarItem(
        icon: const Icon(CupertinoIcons.share),
        semanticLabel: 'Share',
        onPressed: () {},
      ),
    ],
  ),
  child: const Paper(),
);
```

The whole demo: [`navigation_bar/title_menu.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/title_menu.dart).

`titleMenu` puts a small chevron after the title and opens a menu from both. Use it for what concerns
the whole document: rename, move, duplicate. When the bar has no room left for the title, the entries
move to the top of the overflow menu. Under a large title the menu opens once that has folded, from
the title in the row.

## Put a control in the middle

*Recording: A chat's bar has a capsule in the middle with a portrait and a name.*

```dart
navigationBar: GlassNavigationBar(
  title: const Text('Mira'),
  titleItem: GlassBarItem.custom(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        ClipOval(
          child: Image(
            image: Photo.bloom.image,
            width: 32,
            height: 32,
            fit: BoxFit.cover,
          ),
        ),
        Flexible(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: const Text('Mira', maxLines: 1),
          ),
        ),
      ],
    ),
  ),
  leading: [
    GlassBarItem(
      icon: const GlassBackChevron(),
      semanticLabel: 'Back',
      onPressed: () {},
    ),
  ],
  trailing: [
    GlassBarItem(
      icon: const Icon(CupertinoIcons.video_camera),
      semanticLabel: 'Call',
      onPressed: () {},
    ),
  ],
),
```

The whole demo: [`navigation_bar/title_item.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/title_item.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`titleItem` takes a bar item in place of the title and gives it the room between the sides, at least
75 points: when that gets short, the items beside it move into a menu first. Pass `title` too, since
the back button of the next page is named after it. The bar asserts if you combine it with
`titleMenu` or `largeTitleInBar`.

`titleItemWidth` says how much of that room the capsule takes. By default it takes all of it, which
suits a field. A name or a status looks better in a capsule of its own width:

```dart
GlassNavigationBar(
  title: const Text('Mira'),
  titleItem: GlassBarItem.custom(
    child: const Text('Mira', maxLines: 1, overflow: TextOverflow.ellipsis),
  ),
  titleItemWidth: const GlassTitleItemWidth.fitted(),
)
```

`GlassTitleItemWidth.fitted` follows the content as it changes. The capsule stands in the middle of the
bar, or beside the buttons that reach past its place there. `GlassTitleItemWidth.fill` and
`GlassTitleItemWidth.fitted` both take a `max`, so a search field that fills a phone's bar doesn't
cross a whole iPad.

Give the items of two pages one `key` and a push turns the first capsule into the second: the glass
takes the new width and the content dissolves.

## Search in the bar

*Recording: A tap on the search field under a large title moves the field to the top of the page. Typing filters the list, and the close button brings the title back.*

```dart
final _query = TextEditingController();

@override
void dispose() {
  _query.dispose();
  super.dispose();
}

@override
Widget build(BuildContext context) => GlassPageScaffold(
  backgroundColor: GlassColors.systemGroupedBackground,
  navigationBar: GlassNavigationBar(
    largeTitle: const Text('Plants'),
    searchField: GlassSearchField(
      controller: _query,
      placeholder: 'Search plants',
    ),
    trailing: [
      GlassBarItem(
        icon: const Icon(CupertinoIcons.plus),
        semanticLabel: 'Add a plant',
        onPressed: () {},
      ),
    ],
  ),
  child: ListenableBuilder(
    listenable: _query,
    builder: (context, _) => SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        children: [
          for (final (name, water) in _plants)
            if (name.toLowerCase().contains(_query.text.toLowerCase()))
              GlassListRow(title: Text(name), subtitle: Text(water)),
        ],
      ),
    ),
  ),
);
```

The whole demo: [`navigation_bar/search.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/search.dart).

`searchField` places a `GlassSearchField` under the title. On scroll the field folds first, then the
large title. When the field takes focus, the page rises, the field takes the bar's place and a close
button slides in beside it. The close button and Escape clear the field and end the search. A tap
elsewhere doesn't.

Give the field a `GlassSearchController` in place of a plain controller to open and close the search
from code, with `GlassSearchController.openView` and `GlassSearchController.closeView`.

For search at the bottom of the page, use the [toolbar's](widgets/toolbar#search-from-the-bottom).

## Fly a page's glass into the bar

*Recording: A card with a timer at the bottom of a recipe flies up into the bar and becomes a small button. A tap sends it back.*

```dart
Widget build(BuildContext context) => GlassPageScaffold(
  backgroundColor: GlassColors.systemGroupedBackground,
  navigationBar: GlassNavigationBar(
    title: const Text('Cacio e pepe'),
    trailing: [
      if (_docked)
        GlassBarItem(
          key: const ValueKey(#timer),
          label: const Text('8:40'),
          semanticLabel: 'Pasta timer, 8 minutes 40',
          onPressed: () => setState(() => _docked = false),
        ),
    ],
  ),
  child: Builder(
    builder: (context) => Stack(
      fit: StackFit.expand,
      children: [
        const Steps(_steps),
        if (!_docked)
          Align(
            alignment: const Alignment(0, 0.8),
            child: GlassIsland(
              id: #timer,
              namespace: GlassNavigationBar.maybeNamespaceOf(context),
              shape: const LiquidRoundedSuperellipse(radius: 34),
              child: TimerCard(onDock: () => setState(() => _docked = true)),
            ),
          ),
      ],
    ),
  ),
);
```

The whole demo: [`navigation_bar/island.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/island.dart).

A `GlassIsland` on the page can turn into a bar item. Give the island an `id` and the bar's namespace
from `GlassNavigationBar.maybeNamespaceOf`, and give the item a `ValueKey` of the same `id`. In the
build where one leaves and the other arrives, the glass travels between them.

The item has to stand alone in its capsule. A `titleItem` works too. The page has to be a
`GlassPageRoute`: on any other route the namespace is null and nothing travels.

## Make it yours

As iOS draws it:

```dart
navigationBar: GlassNavigationBar(
  largeTitle: const Text('Concerts'),
  trailing: [
    GlassBarItem(
      icon: const Icon(CupertinoIcons.search),
      semanticLabel: 'Search',
      onPressed: () {},
    ),
    GlassBarItem.prominent(
      icon: const Icon(CupertinoIcons.ticket),
      semanticLabel: 'My tickets',
      onPressed: () {},
    ),
  ],
),
```

Style:

```dart
navigationBar: GlassNavigationBar(
  style: GlassNavigationBar.styleFrom(
    foregroundColor: const GlassDynamicColor.withBrightness(
      color: Color(0xFF7A1E3A),
      darkColor: Color(0xFFFFC2D1),
    ),
    largeTitleTextStyle: const TextStyle(
      fontSize: 38,
      fontWeight: FontWeight.w300,
      letterSpacing: -1,
    ),
    glass: const Glass.regular(tint: Color(0x40E0446E)),
    prominentColor: const Color(0xFFC2185B),
  ),
  largeTitle: const Text('Concerts'),
  trailing: [
    GlassBarItem(
      icon: const Icon(CupertinoIcons.search),
      semanticLabel: 'Search',
      onPressed: () {},
    ),
    GlassBarItem.prominent(
      icon: const Icon(CupertinoIcons.ticket),
      semanticLabel: 'My tickets',
      onPressed: () {},
    ),
  ],
),
```

Your parts:

```dart
static const _picked = GlassDynamicColor.withBrightness(
  color: Color(0xFFC92A00),
  darkColor: Color(0xFFFFB340),
);

static Widget _dotted(BuildContext context, GlassBarItemDetails details) {
  final accent = GlassDynamicColor.resolve(_picked, context);
  final on = details.item.isSelected;
  final pressed = details.states.contains(WidgetState.pressed);
  return SizedBox(
    width: 46,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 4,
      children: [
        AnimatedSlide(
          offset: Offset(0, pressed ? 0.12 : 0),
          duration: const Duration(milliseconds: 140),
          child: IconTheme.merge(
            data: IconThemeData(
              size: 22,
              color: on ? accent : details.foregroundColor,
            ),
            child: details.item.icon!,
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          width: on ? 16 : 0,
          height: 3,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    ),
  );
}

@override
Widget build(BuildContext context) => GlassPageScaffold(
  toolbar: GlassToolbar(
    style: GlassToolbar.styleFrom(itemBuilder: _dotted),
    items: [
      const GlassBarSpacer.flexible(),
      for (final (index, (icon, label)) in const [
        (CupertinoIcons.map, 'Paths'),
        (CupertinoIcons.drop, 'Water'),
        (CupertinoIcons.wind, 'Wind'),
        (CupertinoIcons.sun_max, 'Sun'),
      ].indexed)
        GlassBarItem(
          icon: Icon(icon),
          semanticLabel: label,
          isSelected: index == _layer,
          onPressed: () => setState(() => _layer = index),
        ),
      const GlassBarSpacer.flexible(),
    ],
  ),
  child: Image(image: Photo.alpine.image, fit: BoxFit.cover),
);
```

`GlassNavigationBar.styleFrom` builds a `GlassNavigationBarStyle` from plain colors. Fields you leave
out come from the theme. Set the style in `GlassThemeData.styles` to change every bar of an app.

The titles take their color from `foregroundColor`, like the items. A color inside
`titleTextStyle` or `largeTitleTextStyle` does nothing. For a title in another color than the items,
color the `Text` you pass.

Fields of `GlassNavigationBarStyle`:

- `brightness`: `Brightness?`. Whether the bar draws as it does in light or in dark, whatever its page does: its titles, its items and their glass, its search field and its menus (SwiftUI `toolbarColorScheme`); the page's by default.
- `backgroundColor`: `Color?`. A fill behind the bar (UIKit `backgroundColor` of the bar's appearance), which in a `GlassPageScaffold` reaches the top of the page, under the status bar; none by default, as iOS 27's bar shows the content under it through its edge effect.
- `backgroundBuilder`: `GlassBarBackgroundBuilder?`. Draws the background of the bar, over the content and under the capsules and the titles; null draws `backgroundColor`, a `GlassBarBackground`.
- `foregroundColor`: `Color?`. The color of the titles; the label of `GlassTheme.colorsOf` by default.
- `titleTextStyle`: `TextStyle?`. The inline title's style: 17 points semibold by default.
- `largeTitleTextStyle`: `TextStyle?`. The large title's style: 34 points bold by default.
- `itemStyle`: `GlassBarItemStyle?`. The look of the bar's items.
- `metrics`: `GlassBarMetrics?`. The geometry of the bar's capsules and buttons; null for the window's, `GlassBarMetrics.navigation` or iPhone Duo's `GlassBarMetrics.tallNavigation` (`GlassNavigationBar.metricsOf`).
- `glass`: `Glass?`. The glass of the bar's capsules; regular by default. Its tint fills every capsule; a prominent item's capsule keeps its own tint on the same glass.
- `capsuleBuilder`: `GlassBarCapsuleBuilder?`. Draws the body of each capsule in the place of its glass; null draws `glass`, a `GlassBarCapsule`.

`brightness` draws the bar dark or light on its own, for a page whose top is a dark photo. If the
page under it is light, give it a `backgroundColor` too, which reaches up under the status bar. The
clock and the battery beside it stay as your app set them: change those with Flutter's
`SystemUiOverlayStyle`.

The `builder` of the `itemStyle` draws the inside of each button. The bar keeps the capsule, the touch,
the keys and the morph. [Bar items](widgets/bar-items#draw-them-yourself) shows how. The back button goes through it as
well, with `GlassBarItemDetails.isBackButton` set, and its capsule takes the width of what you build:

```dart
GlassNavigationBar(
  title: const Text('Trip'),
  style: GlassNavigationBar.styleFrom(
    itemBuilder: (context, details) => details.isBackButton
        ? Icon(CupertinoIcons.arrow_left, color: details.foregroundColor)
        : details.child,
  ),
)
```

To draw the items of every bar your way, give the builder to the `GlassBarItemStyle` in the theme's bar
styles. A bar's own style wins over it.

For a bar with nothing in common with this one, pass any `PreferredSizeWidget` to the scaffold's
`navigationBar`.

### Draw the capsules and the background

*Recording: Seed packets under a bar on cream paper, whose buttons lie on paper plates with an ink edge and a hard shadow. As the list scrolls, an ink line grows under the bar. A tap on Beetroot pushes its page: the plates turn into the back button and a heart, and a finger swipes back while they lean toward the plates they were.*

```dart
const _paper = Color(0xFFF7F0E1);
const _ink = Color(0xFF21302A);
const _clay = Color(0xFFE0603A);

Widget _plate(BuildContext context, GlassBarCapsuleDetails details) =>
    CustomPaint(painter: _Plate(details.frame, details.glass.tint));

class _Plate(final ValueListenable<GlassFrame> frame, final Color? tint)
    extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    final fill = Color.alphaBlend(
      frame.tint ?? tint ?? _paper.withValues(alpha: 0),
      _paper,
    );
    canvas
      ..saveLayer(
        edge.getBounds().inflate(6),
        Paint()..color = _paper.withValues(alpha: frame.opacity),
      )
      ..drawPath(edge.shift(const Offset(2, 3)), Paint()..color = _ink)
      ..drawPath(edge, Paint()..color = fill)
      ..drawPath(
        edge,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Plate oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.tint != tint;
}

Widget _strip(BuildContext context, GlassBarBackgroundDetails details) =>
    CustomPaint(painter: _Strip(details.scrolledUnder, details.edge));

class _Strip(
  final ValueListenable<double> scrolledUnder,
  final AxisDirection edge,
) extends CustomPainter {
  this : super(repaint: scrolledUnder.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final under = scrolledUnder.value;
    final y = edge == AxisDirection.up ? size.height - 1 : 1.0;
    final inset = lerpDouble(size.width / 2, 0, under)!;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _paper)
      ..drawLine(
        Offset(inset, y),
        Offset(size.width - inset, y),
        Paint()
          ..color = _ink
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Strip oldDelegate) =>
      oldDelegate.scrolledUnder != scrolledUnder || oldDelegate.edge != edge;
}

final _print = GlassThemeData(
  styles: [
    GlassNavigationBar.styleFrom(
      foregroundColor: _ink,
      prominentColor: _clay,
      capsuleBuilder: _plate,
      backgroundBuilder: _strip,
      metrics: GlassBarMetrics.navigation.copyWith(capsuleCornerRadius: 10),
    ),
    GlassToolbar.styleFrom(
      foregroundColor: _ink,
      prominentColor: _clay,
      capsuleBuilder: _plate,
      backgroundBuilder: _strip,
      metrics: GlassBarMetrics.toolbar.copyWith(capsuleCornerRadius: 10),
    ),
  ],
);
```

The whole demo: [`navigation_bar/plates.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/navigation_bar/plates.dart).

`capsuleBuilder` draws what lies under the items that stand together, in place of the glass.
`backgroundBuilder` draws what lies under the whole bar. Both are fields of the style, and the
[toolbar's](widgets/toolbar#make-it-yours) has them too, so one theme redraws the bars of an app.

The bar still does all it does with the glass. The capsules lean with a swipe back, merge, split and change
their width from page to page, go into the menu of what has no room, open into a menu, a page or a sheet
and come back from it. A search, the column of an iPhone Duo, the focus ring, right to left and Reduce
Motion need nothing from you.

The builder runs when a capsule comes or changes what it holds. What moves is `frame`, a listenable of the
capsule's body: draw the path of `GlassBody.of(frame, size)`, from `foundation.dart`, as present as
`GlassFrame.opacity` says, or cut a widget to it with `GlassClip.live`, from `surfaces.dart`. The box you
draw in holds the whole bar, so nothing of yours may fill it.

- The color of a prominent capsule is the `tint` of the frame, and that of the `glass` where the frame has
  none. It mixes as a prominent capsule turns into a plain one, where `isProminent` changes at once.
- `capsuleCornerRadius` of the [metrics](#sizes) gives the plates their corners, and with them the focus
  ring, the light under a pointer and the menu that grows out of one. The stock bar has round ends.
- Two pieces of glass run together where they come close. Two plates lie over each other there.

To draw something over the glass instead of replacing it, build a `GlassBarCapsule` and put yours on top.
Each capsule is then glass of its own, and stays apart from its neighbor.

Fields of `GlassBarCapsuleDetails`:

- `frame`: `ValueListenable<GlassFrame>`. The body now, in the box the builder's widget is laid out in: its place, its shape, the glow under a finger and how much of it shows.
- `glass`: `Glass`. The glass the bar draws the capsule of: the style's, tinted in the prominent color under a prominent item, and in the disabled one while that item is disabled.
- `isProminent`: `bool`. Whether the capsule holds a prominent item, which stands alone in it.
- `isSearchField`: `bool`. Whether the capsule is the search field of a toolbar.

The background is a box as wide as the page, from its edge to the far side of the bar. Under a large title
it is as tall as the title makes it and gets lower as that scrolls away, and it slides with its page on a push
and a swipe back. The page draws no edge effect under a bar with a builder: `scrolledUnder` goes from 0 to 1
as the content comes under the bar, for a line or a shadow of yours. `backgroundColor` alone fills the same
box with a color, and `GlassBarBackground` is that fill, as a part to keep.

Fields of `GlassBarBackgroundDetails`:

- `edge`: `AxisDirection`. The edge of the page the bar stands at: [`AxisDirection.up`](https://api.flutter.dev/flutter/painting/AxisDirection.html#up) for a navigation bar and [`AxisDirection.down`](https://api.flutter.dev/flutter/painting/AxisDirection.html#down) for a toolbar.
- `color`: `Color?`. The style's background color, resolved in the bar's look, or null where it has none.
- `scrolledUnder`: `ValueListenable<double>`. How far the page's content is under the bar, from 0, where it ends short of it, to 1: it moves on a short fade as the content passes the bar's far side, as the scroll edge effect does.

### Sizes

*Recording: A navigation bar and a toolbar with their sizes drawn on: capsules, gaps, side insets and distances from the edges.*

`GlassBarMetrics` holds the sizes of capsules and items. The bar picks a set for the device:
`GlassBarMetrics.navigation`, or `GlassBarMetrics.tallNavigation` on iPhone Duo. Pass changed ones in
the style, starting from a stock set:

```dart
GlassNavigationBar.styleFrom(
  metrics: GlassBarMetrics.navigation.copyWith(iconSize: 20, buttonGap: 20),
)
```

Fields of `GlassBarMetrics`:

- `capsuleHeight`: `double`. The height of a capsule; no capsule is narrower.
- `buttonHeight`: `double`. The height of a button inside its capsule.
- `capsulePadding`: `double`. The space between a capsule's edge and its first and last buttons.
- `buttonGap`: `double`. The space between two buttons of one capsule.
- `labelPadding`: `double`. The space on each side of a button's label.
- `iconPadding`: `double`. The space on each side of a button's icon.
- `iconSize`: `double`. The box icons are laid out in: a lone icon's capsule is round, the button `iconSize` plus twice `iconPadding` wide.
- `capsuleCornerRadius`: `double?`. The corner radius of a capsule of items, or null for a capsule, round by half its height.
- `groupGap`: `double`. The space between two capsules of one run.
- `backChevronInset`: `double`. The space between a back button's leading edge and its chevron.
- `backChevronWidth`: `double`. The width of the back chevron.
- `backChevronGap`: `double`. The space between the back chevron and its label.
- `backTrailingPadding`: `double`. The space after the back button's label.
- `loneIconHugsGlyph`: `bool`. Whether a lone icon's capsule stays round while its glyph fits its button, and a wider glyph widens it unpadded: true for navigation bars.
- `selectedIndicatorOutset`: `double`. How far a selected item's capsule stands past its glyph at each side.
- `selectedIndicatorHeight`: `double`. The height of a selected item's capsule.
- `badgeOffset`: `Offset`. Where a badge's center stands from its glyph's trailing top corner: [`Offset.dx`](https://api.flutter.dev/flutter/dart-ui/Offset/dx.html) past the trailing edge, [`Offset.dy`](https://api.flutter.dev/flutter/dart-ui/Offset/dy.html) above the top.
- `titleItemMinWidth`: `double`. The narrowest a navigation bar's title item gets before the bar's buttons have all folded into its overflow menu.
- `minButtonWidth`: `double`. The narrowest a button gets: as wide as a lone icon's.

`capsuleHeight` changes the glass, and the row keeps its height. To line up a control of your own
with the bar, ask the bar for its measures instead of copying numbers:

- `GlassNavigationBar.heightOf` gives the height of the row: 54 points, 58 on iPhone Duo.
- `GlassNavigationBar.sideInsetOf` gives the distance from the side of the page: 16 points, 20 on
  iPhone Duo and on phones at least 414 points wide in portrait, 10 in an iPad or desktop window
  [wide enough to be regular](guide/environment).
- `GlassNavigationBar.itemPaddingOf` gives the insets of the items, for a widget that should stand
  where they do.
- `GlassNavigationBar.metricsOf` gives the metrics in use.

## In the column of an iPhone Duo

Beside [its column](guide/environment#the-iphone-duos-bar-column) the items with an icon leave the row
and stand down the side of the screen, under the clock: the back button, then `leading` and `trailing`,
each in a capsule of its own. The title takes the leading side of the row, and a large one
stands in it too, 28 points tall. A `title` that is more than text, such as a picture or a control,
stands in the middle of the row, with its subtitle under it. Items with a label and no icon, and controls
of your own, stay in the row, before the column. In a [sheet](widgets/sheet#on-the-iphone-duo) those of
`leading` stand at the leading side instead, where Cancel is on any iPhone.

Buttons that find no room in the column wait behind an ellipsis at the end of the `trailing` capsule. The
[toolbar's](widgets/toolbar) go there first, as many as have to, and then those of `trailing` by their
[`visibilityPriority`](widgets/bar-items#when-the-room-runs-out). On a page with nothing in `trailing`
the ellipsis stands under the toolbar's buttons. The menu of a button in the column opens over the
column.

The row scrolls away with the content, all of it, and comes back as soon as you scroll back, wherever in
the content you are. The column stays.

On the inner display the [`searchField`](#search-in-the-bar) stands in the row too, at its end, and
grows a little as the search starts. The title gets smaller for as long as it lasts. To keep the field
under the title there, as on the outer display, set `searchPlacement` to
`GlassNavigationSearchPlacement.stacked`. A search that is open when the phone folds or unfolds goes
on, with its text and the keyboard.

## Accessibility

- **Screen reader.** The title is a heading. Each item is one node over its 44 point target, and the
  bar reads before the page.
- **Keys.** Tab stops at each item in reading order and the arrow keys move between neighbors. Space
  and Enter press it. Command-[ goes back on iOS and macOS, Alt-Left elsewhere, also where your own
  `leading` stands in for the back button. With `automaticallyImplyLeading` false, or over a page
  that isn't a `GlassPageRoute`, the key does nothing.
- **Larger text.** The title and the labels are 17 points at the default text size and below it, grow
  with the system's text size to 21 and stop there, so the row keeps its height. A large title grows on,
  to 60 points at the largest accessibility size, and the bar gets up to 21 points taller with it. One
  in the row grows from 34 points to 38 at most. At the accessibility sizes a held item [shows
  large](guide/accessibility#what-stays-small) in the middle of the window, and the finger can slide
  on to another. The menu of an item then opens after a hold of 1.5 seconds.
- **Right to left.** Leading is on the right, the chevron points right and the back swipe starts at
  the right edge.
- **Reduce Motion.** Titles swap at once.

## Test it

Find an item by its key, and drive the page's own back swipe:

```dart
testWidgets('a swipe goes back to the inbox', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: InboxPage()));
  await tester.tap(find.text('Mira'));
  await tester.settleMotion();
  await tester.swipeGlassPageBack();
  expect(find.text('Library'), findsOneWidget);
});
```

`popGlassPage` presses the back button, and `startGlassPageBackSwipe` stops a swipe halfway, for a
golden of two bars in between.

## Reference

Parameters of `GlassNavigationBar`:

- `leading`: `List<GlassBarEntry>`, by default `const []`. The capsules at the leading edge; when not empty they replace the back button (UIKit `leftBarButtonItems`).
- `title`: `Widget?`. The inline title; `largeTitle` when null.
- `subtitle`: `Widget?`. The line under the inline title, or null for none (UIKit `UINavigationItem.subtitle`): the title turns 15 points semibold over the subtitle in 12 points regular secondary label, the two lines touching and centered as one block where the title alone stands.
- `titleMenu`: `List<GlassMenuEntry>?`. The menu the inline title opens, or null for none (UIKit `titleMenuProvider`, SwiftUI `toolbarTitleMenu`).
- `titleItem`: `GlassBarItem?`. A capsule in the row in place of the inline title, or null for none: a `GlassBarItem.custom` for content of the app's own, such as a portrait beside a name or a field, or a button with a label, a tap and a menu, whose press lifts the capsule.
- `titleItemWidth`: `GlassTitleItemWidth`, by default `const GlassTitleItemWidth.fill()`. How wide the capsule of the `titleItem` stands: the room between the bar's other capsules by default, or what its content needs, each up to a width of the app's.
- `largeTitle`: `Widget?`. The large title under the row, or null for an inline title only.
- `largeTitleInBar`: `bool`, by default `false`. Whether the `largeTitle` stands in the row itself, as UIKit's `largeTitleDisplayMode = .inline` draws it: 34 points bold from the leading side, past the leading items, its top 11.67 below the row's, with no large title area under the row and nothing that scrolls away; at the accessibility text sizes it grows to 38 points at most.
- `largeSubtitle`: `Widget?`. The line under the `largeTitle`, or null for none (UIKit `UINavigationItem.largeSubtitle`): 11 points medium in the secondary label color, its top 38.33 below the large title's; the bar grows by 19.33 points more. Approximate at another text size: the two lines grow and keep their gaps.
- `trailing`: `List<GlassBarEntry>`, by default `const []`. The capsules at the trailing edge (UIKit `rightBarButtonItems`).
- `automaticallyImplyLeading`: `bool`, by default `true`. Whether the page gets a back button when `leading` is empty and a glass page lies below (UIKit `hidesBackButton` false).
- `leadingSupplementsBackButton`: `bool`, by default `false`. Whether `leading` stands after the back button, in capsules of its own, rather than in its place (UIKit `leftItemsSupplementBackButton`, false by default).
- `previousPageTitle`: `String?`. The back button's name for the page below, shown beside its chevron in the `GlassBackButtonDisplayMode.title` mode, where it is at most 250 points wide; without it the chevron shows alone and assistive technology reads the page below's title.
- `backButtonDisplayMode`: `GlassBackButtonDisplayMode`, by default `GlassBackButtonDisplayMode.title`. How the back button names the page below.
- `backButtonTooltip`: `String?`. What the hint under the back button says while a mouse rests on it, as `GlassBarButton.tooltip` is an item's; null for no hint. Assistive technology reads it after the button's name.
- `searchField`: `Widget?`. A `GlassSearchField` stacked under the titles, or in the row where `searchPlacement` has it there; null for none.
- `searchPlacement`: `GlassNavigationSearchPlacement`, by default `GlassNavigationSearchPlacement.automatic`. Where `searchField` stands beside iPhone Duo's column of bars.
- `style`: `GlassNavigationBarStyle?`. The look, over the theme's.

- GlassBackChevron: The chevron of a back button as a bar item's icon, in the icon theme's color and pointing to the leading edge, for an item that goes back where the bar gives no back button, such as the first page of a column's navigator:
- GlassBarBackground: The background of a bar, the default one and a part a `GlassBarBackgroundBuilder` may keep: `GlassBarBackgroundDetails.color` over its box, or nothing where there is none.
- GlassBarBackgroundBuilder: Builds the background of a bar from `details`; it runs when the bar builds, not as the page scrolls.
- GlassBarBackgroundDetails: What a `GlassBarBackgroundBuilder` builds the background of a navigation bar or a toolbar from: what lies under the whole bar, over the page's content.
- GlassBarCapsule: The body of a bar's capsule, the default one and a part a `GlassBarCapsuleBuilder` may keep: glass at `GlassBarCapsuleDetails.frame`.
- GlassBarCapsuleBuilder: Builds the body of a capsule of a bar from `details`; it runs when the capsule comes or changes what it is, not as it moves.
- GlassBarCapsuleDetails: What a `GlassBarCapsuleBuilder` builds the body of a capsule from: what a navigation bar or a toolbar draws under the items that stand together.
- GlassBarMetrics: The geometry of a bar's glass buttons, in points.
- GlassNavigationBar: An iOS 27 navigation bar: a title and glass capsules of buttons at the top of a page, with an optional large title.
- GlassNavigationBarStyle: The look of a `GlassNavigationBar`.
- GlassNavigationSearchPlacement: Where a `GlassNavigationBar` has its `GlassNavigationBar.searchField`.
- debugGlassBarItemOf: The key and the title of the bar item that `widget` draws, or null for a widget that draws none: how a test finds a bar item, as `find.glassBarItem` of `apple_liquid_glass_test` does. An item the bar has no room for is none.
