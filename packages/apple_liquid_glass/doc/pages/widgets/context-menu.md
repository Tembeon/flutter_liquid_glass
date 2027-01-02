---
title: Context menu
words: CupertinoContextMenu, long press menu, right click, ContextMenuAction, CupertinoContextMenuAction
names: GlassContextMenu, GlassMenuAccessoryAlignment, GlassMenuOrder, RawGlassContextMenu, RawGlassContextMenuHeldBuilder, RawGlassContextMenuHeldDetails, RawGlassContextMenuSourceBuilder, RawGlassContextMenuSourceDetails
---

# Context menu

A menu for something on the page, opened by holding it. The held view lifts, the page dims, and the menu grows beside it.

*Recording: A finger holds one photo of a grid. It lifts, the page dims, a menu grows under it over the other photos, and the finger slides on to Favorite and lifts. A heart appears on the photo.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const Album({super.key}) extends StatefulWidget {
  @override
  State<Album> createState() => _AlbumState();
}

class _AlbumState() extends State<Album> {
  final _photos = [
    Photo.dunes,
    Photo.coast,
    Photo.alpine,
    Photo.aurora,
    Photo.bloom,
    Photo.city,
  ];
  final _favorites = <Photo>{};

  @override
  Widget build(BuildContext context) => GridView.extent(
    maxCrossAxisExtent: 170,
    childAspectRatio: 1.2,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    children: [
      for (final photo in _photos)
        GlassContextMenu(
          key: ValueKey(photo),
          menuChildren: [
            GlassMenuItem(
              title: _favorites.contains(photo) ? 'Unfavorite' : 'Favorite',
              icon: const Icon(CupertinoIcons.heart),
              onPressed: () => setState(() {
                if (!_favorites.remove(photo)) _favorites.add(photo);
              }),
            ),
            GlassMenuItem(
              title: 'Share',
              icon: const Icon(CupertinoIcons.share),
              onPressed: () {},
            ),
            GlassMenuItem(
              title: 'Delete',
              icon: const Icon(CupertinoIcons.trash),
              destructive: true,
              onPressed: () => setState(() => _photos.remove(photo)),
            ),
          ],
          child: PhotoCard(photo, favorite: _favorites.contains(photo)),
        ),
    ],
  );
}

class const PhotoCard(
  final Photo photo, {
  required final bool favorite,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image(
          image: photo.image,
          semanticLabel: photo.name,
          fit: BoxFit.cover,
        ),
        if (favorite)
          const Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Padding(
              padding: EdgeInsets.all(10),
              child: Icon(
                CupertinoIcons.heart_fill,
                size: 20,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
      ],
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

Wrap a widget in `GlassContextMenu` and list the actions in `menuChildren`. The entries are those of
a [menu](widgets/menu): items, sections, submenus, palettes and the rest. Only `GlassPopUpItem` has no
place here, because a context menu keeps no value.

The child keeps its own tap. A photo that opens on a tap goes on doing so, and a hold brings up the
menu instead.

Nothing on the screen says that a context menu is there. Use it for shortcuts, and keep every action
in it reachable some other way.

## What a hold does

1. For the first 0.18 seconds nothing moves, so a tap and a scroll look as they always did.
2. The view starts to grow under the finger. Lift or move now and it settles back.
3. At 0.42 seconds the hold counts: a heavy tick, and the child's own tap no longer runs. Lift from now
   on and the menu opens at once.
4. At 0.78 seconds the page dims, the view lifts to 1.15 times its size, though never by more than 26
   points, and the menu grows out from behind it.

The finger can go on from there: slide onto a row and lift to choose it. Lift on the view and
everything stays open. Pull the open view and it follows a few points. A tap outside, a tap on the
view, Escape or Back closes.

Once the finger has been on the menu, the view stays where it is. Drag past the edge of the menu and the glass
stretches after the finger, as a button's menu does. iOS 27 moves the view there instead, and the menu stands still.
This package differs on purpose: by then the finger has hold of the menu.

If the view can be [dragged](motion/drag-and-drop), as an item of a `SliverMotionDragList` can, a finger that
goes anywhere but to the menu takes it along, and the menu closes.

The menu stands 16 points below the view, or above it where there is no room below. A view near an
edge moves in until all of it fits. The timing and the lift are measured on an iPhone 16 Pro.

An open menu closes when the window changes its size or its safe area, as in a rotation.

## Show a different preview

The lifted view is a second copy of the child, built while the first one is hidden. A stateful child
starts there with a fresh state, and a `GlobalKey` inside the child would be in the tree twice. Keep
such state outside the child, or draw the copy yourself with `previewBuilder`.

What `previewBuilder` returns fades in as the view lifts: the same photo with its caption, or the first
lines of a message. It keeps the size it takes by itself, 300 by 200 points say, centered on the child and shrunk only
where the window is too small. Its corners are rounded by 32 points, and
come from those of the child, which `borderRadius` gives.

A widget that takes all the room it gets, such as a whole page, fills the width of the window and shrinks with it: 370 by
528 points on an iPhone 402 points wide. One that takes no room of its own, such as a bare `ColoredBox`, stands at the
size of the lifted child.

*Recording: A card with a photo of a mountain lake is held. As it lifts, its caption gains a second line with the height and the water nearby.*

```dart
Widget build(BuildContext context) => GlassContextMenu(
  menuChildren: [
    GlassMenuItem(
      title: 'Directions',
      icon: const Icon(CupertinoIcons.map),
      onPressed: () {},
    ),
    GlassMenuItem(
      title: 'Save for later',
      icon: const Icon(CupertinoIcons.bookmark),
      onPressed: () {},
    ),
  ],
  previewBuilder: (context) => const CampPhoto(
    caption: 'Lake camp\n1,840 m, water nearby',
  ),
  child: const CampPhoto(caption: 'Lake camp'),
);
```

The whole demo: [`context_menu/preview.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/context_menu/preview.dart).

## Put reactions above it

`accessoryBuilder` puts a widget of yours above the lifted view, such as a row of reactions to a message:

*Recording: A message is held. It lifts, a glass capsule of four reactions grows out of its corner above it, and the menu opens below. A tap on the heart closes both, and the heart stays on the message.*

```dart
Widget build(BuildContext context) => GlassContextMenu(
  controller: _menu,
  accessoryBuilder: (context) => GlassSurface(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (name, icon, color) in _reactions)
          GlassButton.plain(
            semanticLabel: name,
            onPressed: () {
              setState(() => _reaction = (icon, color));
              _menu.close();
            },
            child: Icon(icon, color: color),
          ),
      ],
    ),
  ),
  menuChildren: [
    GlassMenuItem(
      title: 'Reply',
      icon: const Icon(CupertinoIcons.arrowshape_turn_up_left),
      onPressed: () {},
    ),
    GlassMenuItem(
      title: 'Copy',
      icon: const Icon(CupertinoIcons.doc_on_doc),
      onPressed: () {},
    ),
  ],
  child: MessageBubble('See you at the lake at six?', reaction: _reaction),
);
```

The whole demo: [`context_menu/accessory.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/context_menu/accessory.dart).

It keeps its own size while the view under it scales, 16 points above the view, and comes and goes with the
menu. `accessoryAlignment` picks the edge of the view it shares: `start`, `center` or `end`. Where that takes
it off the screen, it moves in. It gets the width of the safe area at most, and half of its height.

With an accessory the menu always stands below the view. Low on the screen all three move up together,
where a menu without one opens above. A right click lifts the view and shows the accessory too.

Its controls take their own touches, and a tap on it leaves the menu open. The finger that held the menu
open can slide onto a row, but not onto the accessory: lift it first. To close the menu from there, call
`close()` on the `GlassMenuController` you gave it, as the demo does.

The distance and the way it comes in are this package's own, not a measurement of iOS.

## Open the preview

Give `onPreviewPressed`, and a tap on the lifted view opens what it stands for. Pass the `preview` it
hands you to a `GlassPageRoute` as its `source`:

*Recording: On a phone, a photo in a grid is held and its menu opens. A tap on the photo makes it grow into a full page. The back button sends the page back into its place in the grid.*

```dart
static const _corners = BorderRadius.all(Radius.circular(22));

@override
Widget build(BuildContext context) => GlassContextMenu(
  borderRadius: _corners,
  onPreviewPressed: (preview) => Navigator.of(context).push(
    GlassPageRoute<void>(
      source: preview,
      builder: (context) => PlacePage(photo),
    ),
  ),
  menuChildren: [
    GlassMenuItem(
      title: 'Add to a trip',
      icon: const Icon(CupertinoIcons.plus),
      onPressed: () {},
    ),
    GlassMenuItem(
      title: 'Share',
      icon: const Icon(CupertinoIcons.share),
      onPressed: () {},
    ),
  ],
  child: ClipRSuperellipse(
    borderRadius: _corners,
    child: Image(
      image: photo.image,
      semanticLabel: photo.name,
      fit: BoxFit.cover,
    ),
  ),
);
```

The whole demo: [`context_menu/commit.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/context_menu/commit.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

The menu and the dimming go at once, and the photo grows into the page. Going back zooms the page into
the child where it stands in the grid. If the callback pushes nothing, the menu closes as usual.

Give the corners of the child as `borderRadius`, or the page goes back into it with square ones. The focus ring and the
hover have them too. Where the page shows the same photo as the child, mark it there with a
[`GlassZoomTarget`](widgets/page-route#keep-the-photo-in-its-place), so that a single photo goes back.

### Open a page from an item

An item can open a page or a sheet that grows out of the same view. Put a `GlassZoomSource` in the child and hand its
`source` to the route:

```dart
GlassContextMenu(
  previewBuilder: (context) => const LakePreview(),
  menuChildren: [
    GlassMenuItem(
      title: 'Show Lake',
      onPressed: () => Navigator.of(context).push(
        GlassPageRoute<void>(source: source, builder: (_) => const LakePage()),
      ),
    ),
  ],
  child: GlassZoomSource(source: source, child: const LakeRow()),
)
```

As on iOS, the page grows out of the child in its place on the page, while the lifted view or the preview goes back
there under it. For one that grows out of the preview, put a `GlassZoomSource` with the same `source` around what
`previewBuilder` returns too.

## Give a whole list one menu

`GlassListContextMenu` goes around a list instead of a row. `menuBuilder` gets the ids of the rows
the menu is for: the held row, or every selected row when the held one is among them.

```dart
GlassListContextMenu<String>(
  menuBuilder: (context, ids) => [
    GlassMenuItem(
      title: ids.length == 1 ? 'Delete' : 'Delete ${ids.length} errands',
      destructive: true,
      onPressed: () => remove(ids),
    ),
  ],
  child: errandList,
)
```

The rows' menus take the theme's `GlassMenuStyle`, or the `style` you give here.

A held row lifts with its piece of the card. As soon as it grows it lies in front of the rows around it, and a
shadow darkens under it. Its corners round as the menu opens. A row that has a `GlassContextMenu` of its own
lifts the same way, as long as the menu is around the whole row. A menu around a part of the row, such as a
photo in it, lifts that part alone.

## Order of the items

By default the items keep the order you give, below the view or above it. With
`GlassMenuOrder.priority` the first item is always the one nearest the view.

## Mouse and keyboard

A right click opens the menu at once, without lifting the view or dimming the page. The menu stands 16
points below the pointer, or above it where there is no room below. That distance is this package's
own, not a measurement of iPadOS. A click beside the open menu closes it, with either button. A menu with
an `accessoryBuilder` lifts the view instead, as a hold does.

*Recording: A right click on a photo of a coast opens a small menu at the pointer. A click elsewhere closes it, and a second right click opens it there.*

```dart
Widget build(BuildContext context) => GlassContextMenu(
  menuChildren: [
    GlassMenuItem(
      title: 'Drop a pin',
      icon: const Icon(CupertinoIcons.map_pin),
      onPressed: () {},
    ),
    GlassMenuItem(
      title: 'Route from here',
      icon: const Icon(CupertinoIcons.arrow_branch),
      onPressed: () {},
    ),
  ],
  child: SizedBox.expand(
    child: Image(
      image: Photo.coast.image,
      semanticLabel: 'The coast from above',
      fit: BoxFit.cover,
    ),
  ),
);
```

The whole demo: [`context_menu/secondary_click.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/context_menu/secondary_click.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

From the keyboard, the context menu key or Shift+F10 opens the menu of the focused view. A view with
no control inside gets a Tab stop of its own. If there is a control inside, its stop is the only one,
and Space and Enter stay with it. Around [a tab of a bar](widgets/tab-bar#open-a-menu-from-a-held-tab) or a row of a
sidebar the focused tab is that stop. In the open menu the keys are those of a [menu](widgets/menu#accessibility).

`statesController` receives `focused`, `hovered` and `pressed`, for a view that wants to show them.

## Accessibility

- **Screen reader.** Every enabled item with an `onPressed` is offered as a custom action on the view,
  without opening the menu. Items of a submenu read with its name, as in "Sort by, Name". Rows of a
  `GlassMenuDeferred` are not known until the menu opens, so they are left out.
- **Reduce Motion.** The view doesn't grow under the finger, and the menu doesn't stretch after it. The view still
  lifts as the menu opens, and the menu closes by fading as it slides a little toward the view.
- **Large text and right to left.** As in a [menu](widgets/menu#accessibility).

`semanticLabel` names the menu for a screen reader.

## Make it yours

`style` takes the same `GlassMenuStyle` as a button's menu, with the same builders, and the theme's
style reaches both. The hold keeps its timing: `holdDelay` in `GlassMenuMotionStyle` is only for menus
that open from a button.

For a menu with no glass at all take `RawGlassContextMenu` from `package:apple_liquid_glass/raw.dart`. It is the
hold, the lift and the menu's behavior, and asks for the same builders and `layout` as
[`RawGlassMenuAnchor`](widgets/menu#a-menu-of-your-own). The lifted view is your `child` either way. Here
`Sticker` is a painter of your own that follows the menu's shape:

```dart
RawGlassContextMenu(
  menuChildren: [
    GlassMenuItem(title: 'Move to the porch', onPressed: () {}),
    GlassMenuItem(title: 'Give away', onPressed: () {}),
  ],
  dimmingColor: const Color(0x661F1B2E),
  rowBuilder: (context, details) => switch (details.entry) {
    GlassMenuItem(:final title) => Center(child: Text(title)),
    _ => const SizedBox.shrink(),
  },
  backgroundBuilder: (context, details) =>
      CustomPaint(painter: Sticker(details.frame)),
  child: const PlantCard(),
)
```

It dims nothing until you give it a `dimmingColor`, and shows no focus and no hover on the view until
`heldBuilder` draws them from its `states`. To let a page zoom out of the preview, return a `GlassZoomSource` from
`previewSourceBuilder`.

To open and close from code, pass a `GlassMenuController`. `onOpen` runs as the menu starts to show
and `onClose` when it has gone.

## Test it

```dart
testWidgets('a held photo can be deleted', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: AlbumPage()));
  await tester.pickGlassContextMenuItem(find.bySemanticsLabel('Dunes'), 'Delete');
  expect(find.bySemanticsLabel('Dunes'), findsNothing);
});
```

`openGlassContextMenu` holds until the menu is open and stops there.

## Reference

Parameters of `GlassContextMenu`:

- `menuChildren`: `List<GlassMenuEntry>`, required. The menu's entries.
- `child`: `Widget`, required. What is held.
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The corners of `child`, as `GlassZoomSource.borderRadius` gives a source's: a page that `onPreviewPressed` opens grows out of them and goes back into them, an app's own preview (`previewBuilder`) turns its corners from them, and the ring of the keyboard focus and the hover's wash have them.
- `previewBuilder`: `WidgetBuilder?`. Builds the preview shown while the menu is open, or null for a copy of `child` at 1.15 times its size.
- `accessoryBuilder`: `WidgetBuilder?`. Builds a view shown above the open preview while the menu is, such as a row of reactions to a message, or null for none.
- `accessoryAlignment`: `GlassMenuAccessoryAlignment`, by default `GlassMenuAccessoryAlignment.start`. Which edge of the open preview the accessory stands on.
- `controller`: `GlassMenuController?`. Opens and closes the menu from code.
- `onOpen`: `VoidCallback?`. Called when the menu starts to show.
- `onClose`: `VoidCallback?`. Called when the menu has gone.
- `enabled`: `bool`, by default `true`. Whether a hold opens the menu.
- `semanticLabel`: `String?`. What accessibility reads for the menu.
- `menuOrder`: `GlassMenuOrder`, by default `GlassMenuOrder.automatic`. How the rows order in a menu that opens above the preview: in their own order by default, as UIKit's context menus keep them.
- `style`: `GlassMenuStyle?`. The look of the menu's rows, over the theme's.
- `onPreviewPressed`: `ValueChanged<MotionSource>?`. Called with the open preview as a source when a tap lands on it, as UIKit calls `willPerformPreviewActionForMenuWith`; null leaves a tap there closing the menu.
- `statesController`: `WidgetStatesController?`. Receives the states of the held view's region: hovered, focused and pressed as input sets them, and any an app sets itself, such as selected, which input leaves; null for the menu's own.
- `focusNode`: `FocusNode?`. The held view's focus: a Tab stop where the context menu key opens the menu; null for the menu's own, which steps aside from traversal while `child` holds a stop of its own.

### RawGlassContextMenu

Parameters of `RawGlassContextMenu`:

- `menuChildren`: `List<GlassMenuEntry>`, required. The menu's entries.
- `child`: `Widget`, required. What is held.
- `rowBuilder`: `RawGlassMenuRowBuilder`, required. Builds a row or a cell: an item, one of the app's own or a submenu.
- `backgroundBuilder`: `RawGlassMenuBackgroundBuilder`, required. Builds what the menu and the cards of its submenus lie on.
- `headerBuilder`: `RawGlassMenuHeaderBuilder?`. Builds the header of a section with a title; null leaves its place empty.
- `submenuHeaderBuilder`: `RawGlassMenuSubmenuHeaderBuilder?`. Builds the header of a submenu's card, which a tap on goes back; null leaves its place empty.
- `separatorBuilder`: `RawGlassMenuElementBuilder?`. Builds what stands between two groups of rows; null leaves it empty.
- `loadingBuilder`: `RawGlassMenuElementBuilder?`. Builds the row that stands for a `GlassMenuDeferred` that loads; null leaves it empty.
- `highlightBuilder`: `RawGlassMenuHighlightBuilder?`. Builds what marks the row under a finger, the keys or the pointer, under the rows; null marks none.
- `scrollbarBuilder`: `RawGlassMenuScrollbarBuilder?`. Builds the scroll indicator of a card with no room for all of its rows, around them; null shows none.
- `layout`: `GlassMenuLayoutDelegate`, by default `const GlassMenuRowsLayout()`. Where the entries stand and how large the menu is.
- `motion`: `GlassMenuMotionStyle?`. The springs the menu moves on in place of the measured ones.
- `textStyle`: `TextStyle?`. What the texts of the rows and the headers inherit, grown with the text size; null for the body of the theme in its label color.
- `layerBuilder`: `RawGlassMenuLayerBuilder?`. Wraps all that the menu shows on the overlay, the preview and the accessory too, for what its parts inherit there; null adds nothing.
- `dimmingColor`: `Color?`. What the page is dimmed with under the open menu, alpha included; null dims nothing.
- `heldBuilder`: `RawGlassContextMenuHeldBuilder?`. Builds the held view around `child`, for what shows it hovered and with the keyboard focus; null shows `child` alone.
- `previewSourceBuilder`: `RawGlassContextMenuSourceBuilder?`. Builds what a page that `onPreviewPressed` opens grows out of, around the preview and around the held view, such as a `GlassZoomSource`; null puts the source on the box of each by itself (`MotionSourceBox`).
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The corners of `child`, as `GlassContextMenu.borderRadius` gives them.
- `previewBuilder`: `WidgetBuilder?`. Builds the preview shown while the menu is open, or null for a copy of `child` at 1.15 times its size, as `GlassContextMenu.previewBuilder`.
- `previewBorderRadius`: `BorderRadius`, by default `const BorderRadius.all(Radius.circular(32))`. The corners of `previewBuilder`'s preview at its own size, which shrink with it as it is fitted.
- `accessoryBuilder`: `WidgetBuilder?`. Builds a view shown above the open preview while the menu is, or null for none, as `GlassContextMenu.accessoryBuilder`.
- `accessoryAlignment`: `GlassMenuAccessoryAlignment`, by default `GlassMenuAccessoryAlignment.start`. Which edge of the open preview the accessory stands on.
- `controller`: `GlassMenuController?`. Opens and closes the menu from code.
- `onOpen`: `VoidCallback?`. Called when the menu starts to show.
- `onClose`: `VoidCallback?`. Called when the menu has gone.
- `enabled`: `bool`, by default `true`. Whether a hold opens the menu.
- `semanticLabel`: `String?`. What accessibility reads for the menu.
- `menuOrder`: `GlassMenuOrder`, by default `GlassMenuOrder.automatic`. How the rows order in a menu that opens above the preview: in their own order by default.
- `onPreviewPressed`: `ValueChanged<MotionSource>?`. Called with the open preview as a source when a tap lands on it; null leaves a tap there closing the menu, as `GlassContextMenu` tells.
- `statesController`: `WidgetStatesController?`. Receives the states of the held view's region: hovered, focused and pressed as input sets them, and any an app sets itself; null for the menu's own.
- `focusNode`: `FocusNode?`. The held view's focus: a Tab stop where the context menu key opens the menu; null for the menu's own, which steps aside from traversal while `child` holds a stop of its own.

- GlassContextMenu: Shows a menu beside a lifted preview of `child` when it is held, as an iOS 27 context menu does.
- GlassMenuAccessoryAlignment: The edge of a context menu's preview its accessory stands on (`GlassContextMenu.accessoryBuilder`).
- GlassMenuOrder: The order of a menu's entries relative to its button or preview: `preferredMenuElementOrder`.
- RawGlassContextMenu: The behaviour of a menu beside a lifted preview of `child`, without a look: the hold, the lift, its motion, its input, keys and semantics, around the rows `rowBuilder` draws and the background `backgroundBuilder` draws, where `layout` puts them.
- RawGlassContextMenuHeldBuilder: Builds the held view of a context menu from `details`.
- RawGlassContextMenuHeldDetails: What a `RawGlassContextMenuHeldBuilder` builds the held view from.
- RawGlassContextMenuSourceBuilder: Builds what a page grows out of from `details`.
- RawGlassContextMenuSourceDetails: What a `RawGlassContextMenuSourceBuilder` builds the source of a page from.
