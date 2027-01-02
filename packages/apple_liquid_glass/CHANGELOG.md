## 1.0.0-beta.1

> Note: This release has breaking changes.

The first release of the widgets: iOS 27 Liquid Glass controls, bars and
presentations, moving by motion measured on iOS, on iOS, Android, macOS,
Windows and Linux, and in flat glass on the web.

### Breaking changes

`1.0.0-dev.3` was one line: an export of `liquid_glass_renderer`.

- `package:apple_liquid_glass/apple_liquid_glass.dart` now has the widgets, and
  only those names of the renderer its own API takes, such as the shapes. For
  the renderer's widgets, depend on `liquid_glass_renderer` and import
  `package:liquid_glass_renderer/liquid_glass_renderer.dart`, or build glass
  with `GlassSurface`, which follows the app's renderer.
- The renderer has breaking changes of its own:
  [Upgrading](https://tembeon.github.io/flutter_liquid_glass/renderer/upgrading/)
  says what to do about each.
- Built on the `liquid_glass_renderer` beta; requires Flutter 3.47 and
  Dart 3.13.

### If you took the package from Git before

- Islands with equal `union`s in one `GlassContainer` are one glass body, also
  where their `id`s have a `namespace` of another container. They were one body
  to a namespace: to keep them apart, give them unions of their own.
- An app stays at the display's full rate on a device whose frames take longer
  than its vsync gap. It went down to 60 frames a second for half a minute
  there, longer each time. To have motion spare a device, set
  `GlassScope.maxMotionFrameRate`: it holds the package's motion alone, at any
  rate, while scrolls and an app's own animations keep the frames they had.
- `AdaptiveGlassRenderer`, and with it a `GlassScope` that names no renderer,
  falls back on `FlatGlassRenderer`, no longer on fake glass: on the web, on
  Android without Vulkan, before the A13 and in the iOS Simulator, without
  Flutter GPU, and while iOS asks apps to save resources. Fake glass reads and
  blurs the page and usually costs more than liquid glass, so nothing picks it by
  itself. For the look you had, name it:
  `AdaptiveGlassRenderer(fallback: FakeGlassRenderer())`. A
  `LiquidGlassRenderer` draws flat, too, until liquid glass has loaded and where
  it cannot. If you put a `LiquidGlassTheme` with `LiquidGlassFallback.always`
  over glass of the renderer's own, add `standIn: LiquidGlassStandIn.fake` to
  keep it blurred.
- A page that slides or zooms in a window whose corners nobody tells, as a
  desktop's and Android's before 12, leaves its place square and rounds as it
  goes, where it had an iPhone's corners from the first frame, and is cut to
  plain arcs: the continuous corners are iOS's. If you know your window's, give
  them to `GlassEnvironmentOverride.windowCornerRadius`, and a page has those
  all the way.
- A glass island that only moves slides to its place without overshoot, as on
  iOS, and so does what `withGlassContainerAnimation` takes along. In a
  container with a `GlassContainerVariant` of your own it moves on the variant's
  `spring` as before, or on its `moveSpring`.
- A popover with `modal: false` stays up as the page scrolls, as on iOS with
  `passthroughViews`. Where a scroll has to close it, close it from the scroll
  view's notifications.
- Under Reduce Motion a sheet with a `source` stands in its place at once and
  fades out there, as on iOS, where it slid, and a finger that drags it down
  shrinks it into its source as without the setting.
- A popover on a large phone held sideways is a sheet over the whole window, as
  on iOS. To keep the popover there, pass
  `GlassPopoverAdaptation(compactHeight: GlassPopoverAdaptsTo.popover)`. For a
  popover on every screen pass `GlassPopoverAdaptation.none`:
  `compactWidth: GlassPopoverAdaptsTo.popover` alone leaves the sheet on a phone
  held sideways.
- `SwitchMotion.pointerDown` and `PageControlMotion.pointerDown` take a
  `contact`. A control of yours that feeds one gives it
  `PointerDownInput.contactTime`, so that in a scroll view the motion counts
  the finger's rest from the touch.
- A `GlassRenderer` of yours that draws scroll edges itself reads
  `GlassScrollEdgeDetails.strength`, how strong the effect under a bar a finger
  brings back is, and a `reach` below 0, by which its band falls short of the
  bar. `RenderGlassScrollEdge` does both.
- A `Spring.settling` moves as UIKit's spring for that duration and damping
  ratio does: below a ratio of 1 it is softer than it was, by 10 % in stiffness
  at 0.7 and 19 % at 0.5, and above 1 it is critically damped. To keep a motion
  you tuned by eye, write the `Spring.response` it had. `Spring.keyboard` stands
  after half a second, where it crept on for three. `settlingDuration`, and a
  `MotionAnimator` with it, is up to 5 % longer for a spring that swings past,
  and as long as the motion takes for one with a bounce below 0.
- A sheet that rests clear of the screen's edges comes out of a card as on iOS:
  round while it is small, and swinging a little past the size it rests at. It
  grew as a zoomed page does, which one at full height still does.
- `GlassContextMenu.previewBuilder`: the preview keeps the size it takes by
  itself, as on iOS, instead of the lifted child's. One that takes all the
  room, as in a `SizedBox.expand`, is now a card as wide as the window
  allows: give it a `SizedBox` of the size it had.
- `PresentationOutline` is gone. What a menu or a portal of yours shows is no
  longer cut along a page that is pushed in a tab: it fades out above the page,
  as on iOS. Delete the class from the render object that draws your page.
  `motion/presentation.dart` no longer exports `SourceGeometry`, which
  `motion/animation.dart` has.
- Classes say what an app can do with them: values and styles are `final`,
  controllers, renderers, transitions and interactions are `base`. A class of
  yours that extends one is `final` or `base` too, and a motion takes a finger
  `with PointerFollower`.
- The main import holds what an app's pages name with the types those names
  take, and no longer the `Raw*` cores and their builders' types (`raw.dart`),
  what a renderer of your own takes (`surfaces.dart`, `liquid.dart`) and the
  values under a body of glass (`foundation.dart`). `dart fix` adds the import
  a name moved to.
- Nine names have their family's first word: `RawGlassSwipeGroup`,
  `RawGlassTooltipScope`, `RawGlassTooltipClaim`, `FlatGlassMagnifier`,
  `GlassScrollEdgeBand`, `GlassScrollEdgeMasked`, `RenderGlassScrollEdge`,
  `RenderGlassScrollEdgeMasked` and `LiquidGlassLensContent`. `dart fix` renames
  them.
- The content of a popover stands on its glass, as on iOS: the cards of a list
  let the glass through, and a page in a popover has no background. To keep both
  solid, put a `GlassMaterialScope.opaque` around the content.
- `GlassTooltipDetails` has where the child lies from the panel, `anchor`, and the
  look of the tooltip, `style`. Code that makes one itself, as a test of a panel
  does, gives both.
- `GlassSurface.live` takes any `ValueListenable` of frames, as `GlassClip.live`
  does, and `GlassSurface.written` is gone. `dart fix` makes the change.
- The `detail` of a `GlassListRow` goes under the texts as soon as the subtitle
  does not fit beside it on one line, as on iOS, where a long subtitle used to
  wrap or be cut there. For a text that stays at the side, the time of a message
  for one, use the new `GlassListAccessory.label`.
- A `GlassTextView` takes the color of its text from its style's
  `foregroundColor`, as a `GlassTextField` and a `GlassSearchField` do. A color
  in its `textStyle` does nothing: move it.
- `GlassAlertAction` and `GlassAlertCommand` take `destructive: true`, as a menu
  item, a swipe action and a list row do, in place of their constructors
  `.destructive`, and `isDestructive` is `destructive`. `dart fix` changes most
  of it; a `GlassAlertAction.destructive(...)` written in full it leaves to you.
- `MotionReaction.effect` takes a `DiscreteSymbolEffect`: a bounce, a wiggle or
  a turn. The effects that last, which threw as the widget was built, belong to
  a `MotionSymbol`.
- The render object of a `GlassScrollIndicator` is the package's own, as every
  other widget's is. A bar of your own moves by a `ScrollIndicatorMotion`, from
  `motion_laws.dart`: `dart fix` adds the import.
- A mouse drags the wheels of every picker, the pages of a `GlassPageView` and
  the scroll indicator, which shows as the mouse points at it, and a notch of
  its wheel turns a picker by one row. An app that put a mouse into
  `ScrollBehavior.dragDevices` for their sake can take it out. In a scroll view
  that a mouse does not drag, a press of it answers at once:
  `PointerDownInput.scrollAxes` is empty there.
- A `DragInteraction` with an `axis` starts on no scroll view inside its region
  that scrolls along that axis: the list goes first, and a
  `ScrollHandoffRegion` hands the finger back.
- A page that zoomed out of its source goes back under a swipe down from the top
  of any scroll view in it, and under a swipe back from the start of one that
  scrolls sideways: a list with a `controller` of its own, a `GlassTextView` and
  a `PageView` kept that swipe before. Answer `zoomDismissShouldBegin` with
  false where such a swipe has a use of its own.
- A page with a `GlassZoomTarget` goes back as on iOS: beside its photo it fades
  out on the last quarter of the way, where it hid all that lies below until it
  landed. Give the `GlassZoomSource` a `backgroundColor` where the screen below
  should not show through there. A page whose source is gone as it goes back
  shrinks to the middle of the screen, no longer to where the source was.
- A sheet goes along with the drags of every vertical scroll view in it, as on
  iOS: a list with a `controller` of its own, one of a `Navigator` in the sheet
  and any list on a desktop only scrolled before, without
  `GlassSheet.scrollControllerOf`. A list with a `GlassSliverRefreshControl`
  keeps its drags, that controller or not, and one with another refresh
  indicator needs a `ScrollHandoffRegion` with `ScrollHandoff.none` around it.
- `ScrollHandoffController` is gone: a `ScrollHandoffRegion` around the scroll
  view does what it did. Give the region the same handoff,
  `ScrollHandoffRegion(handoff: ScrollHandoff.drag(drag), child: list)`, and the
  list a controller of Flutter's or none. Where the list may be short, keep an
  `InputRegion` with the same drag around it. `GlassSheet.scrollControllerOf` is
  a plain `ScrollController`: a list that fits and has it leaves the finger to
  the sheet, and bounces only with `AlwaysScrollableScrollPhysics`. A
  `ScrollHandoff` of your own has no `takesShortContent` to answer.
- A finger on a scroll bar's thumb scrolls the list wherever it stands: in a
  sheet, with the sheet's controller, it moved the sheet.
- `ScrollHandoff.takes` and `keeps` answer how much of a move the container
  takes, no longer whether it takes it: the content scrolls by the rest. For
  true return `delta`, for false 0, and a part where the content comes to its
  start, or the container to its end, within the move.
- On the cover display of iPhone Duo held sideways a sheet stands 8 points in
  from the sides, as it does upright, and rests at its small detents too; it
  covered the window. `GlassSheetDetent.medium` is inactive there: give a sheet
  that has no other detent than it room for its full height.
- `TapInteraction.onTap` hears where the tap was beside its time, as
  `SecondaryClickInteraction.onClick` does: `onTap: (t)` is `onTap: (t, _)`. An
  `ActivateInput` has a `position` too, which a test that makes one has to give.
- `GlassSwipeActionDetails` has a `shown`, which a test that makes one has to
  give.
- `GlassTabBarMetrics.circleBadgeOverhang` is in place of `circleBadgeInset`: the
  badge on a minimized bar stands by the circle's trailing edge, as on iOS, not
  by the glyph's, so a wider one grows over the glyph. Metrics of your own say
  how far past the circle it reaches, 4 by default.
- `GlassSheetDragHandleDetails` and `RawGlassSheetDragHandleDetails` have a
  `statesListenable`, which a test that makes one has to give. A drag handle of
  your own shows with it that the keyboard is there, in a `GlassHighlightPaint`
  for one.
- The actions of a swiped row come in whole, scaled about their middles, as on
  iOS: a look of your own is laid out at its full width from the start.
  `SwipeActionsMotion.buttons` places them, each with a `center`, a `width`, a
  `scale` and an `opacity`, in place of `buttonWidth`, `gapAt`, `appear` and
  `appearOf`.
- `SliverMotionList` takes the type of its `ids`, and `itemBuilder` gets an id of
  it: drop the cast. An empty list written in place names the type,
  `<Task>[]`, and a test finds the list as `SliverMotionList<Task>`.
- The rows of a list in the `grouped` and `plain` layouts run to the edges of
  the screen, as on iOS, also beside a notch, under a tab sidebar and under a
  `GlassSectionIndex`. A `GlassListRow` keeps what it holds in the safe area;
  put a `SafeArea` inside a row of your own.
- A `GlassSliverListSection`, a `SliverMotionList`, a `RawGlassList` and a
  `SliverJumpList` that is out of view holds no row, where it kept its first or
  its last: a `GlobalKey` in that row has no context until the list is scrolled
  to, and a test does not find it with `skipOffstage: false`.
- Whole sections, and other slivers with a key, that come or go above the view
  leave what shows where it is, as rows of a list do: the scroll offset takes
  the change, where the page jumped by their height. An app that moved the
  scroll itself to make up for it drops that.
- `GlassLocalizations` has an `openLabel`, "Open", for a screen reader's action
  on a selectable row. Strings of yours that extend `DefaultGlassLocalizations`
  have the English word until they override it; ones that extend
  `GlassLocalizations` itself have to give it.
- `debugIsGlassBarItem(widget, item)` is `debugGlassBarItemOf(widget)` of
  `package:apple_liquid_glass/widgets.dart`, which answers the key and the title
  of the bar item a widget draws. In a test, `find.glassBarItem` of
  `apple_liquid_glass_test` does it for you.
- Rows that come or go in a list on the glass of a sheet fade in their places,
  as in SwiftUI, where they slid under rows one sees through. So do rows of any
  card with a color one sees through, and the tabs of a `GlassTabSidebar`.
  `GlassListRowAnimation.bottom` and `top` slide as before. A `ListRowPlanner`
  of yours has `isSeeThrough` for it.
- `MotionDrop.items` has the things of a list in the list's order, whichever of
  them was picked up: the one in the hand no longer comes first.
- `PointerDownInput.contestedAxes`, the axes along which gestures around may
  still take the touch, is in place of `contested`, and answers for the touch as
  it goes on: `contestedAxes != null` where you read `contested`, and where you
  make one `contestedAxes: () => {}` in place of `contested: true`, for a hold,
  and `() => {Axis.vertical}` for a sheet.
- A gesture of your own that has `contendsWithControls` and gives its touch up on
  a move says for which in `Interaction.contendsAt`, or a control inside waits
  until it has. It leaves a control inside the drags along an axis that is not
  among its `Interaction.contestedAxes`, by default its `dragAxes`: one that
  takes a dragging finger from the controls inside names its axes there.
- A source under a `Transform` gives a zoom or a `Matched` flight the corners it
  shows, scaled with it, where it gave them as they were laid out. If you scale
  the corners of a `SourceGeometry` by hand before `transformed`, stop doing so.
- `MatchedZoomScope` is no longer an `InheritedWidget`: what you draw of a zoom's
  source as its `MatchedZoomPart.look` is a `MotionCopy` by that, with no need of
  one of your own around it.
- A swipe of a row with `GlassSwipeActions` begins on a button in it too, also
  after the finger rested there, and so it does on a stepper, on a momentary
  segmented control, which calls its segment first, and on a switch that the
  finger did not hold before. A control of your own in such a row keeps the
  finger that drags it where its interaction names the axis in
  `Interaction.dragAxes`.
- `showGlassToast` takes the toast itself: `toast: GlassToast(...)` in place of
  `builder: (context, toast) => GlassToast(...)`. A toast of your own dismisses
  itself with `GlassToastEntry.of(context).dismiss()`, and one that changes
  while it is up is a widget that rebuilds.
- Toasts stand under the navigation bar of the page or sheet in sight, and at the
  bottom over its toolbar or tab bar, where they covered its buttons: a toaster
  of yours that made room for a bar no longer has to.
- `showGlassAlert`, `showGlassActionSheet` and their routes answer with the
  `value` of the action chosen, and with null when cancelled, in place of the
  action: give each `GlassAlertAction` a `value` and compare the answer with it,
  or make a button that only acts a `GlassAlertCommand`. `dart fix` turns
  `GlassAlertAction.cancel` into `GlassAlertCancel`, except where `const` stands
  right before it: write `const GlassAlertCancel` there.
- One thing has one name: `menuOrder`, `isSelected`, `min` and `max`,
  `cornerRadius`, `itemCount`, `statesListenable` and others. `dart fix` renames
  them, but not in a pattern: `GlassBarButton(:final selected)` is
  `GlassBarButton(:final isSelected)`.
- `GlassSegmentedControl.value` was `groupValue`, `GlassZoomSource.openRoute`,
  which makes a route, was `onOpen`, and `MotionDropTarget.onSpringLoad`, which
  is told of a thing held over the place, was `opens`. `dart fix` renames them,
  and with them `isSelected` of a list row, its mark, a day of a calendar and a
  sidebar's row, `isPreview` of a `GlassZoomSource`, `previewBuilder` of a
  `MotionDragSource`, the `semanticLabel` of a `Presentation`, a `MotionText` and
  a `MotionNumericText`, `Presentation.onDismissAttempt`, which was `onVeto`, and
  `min` and `max` of a `GlassDimensionRange`. The name a screen reader has for
  a place to drop is a `semanticLabel` too: `GlassListDrag`, `GlassTabDrop`,
  `SliverMotionDragList`, `MotionDragLayout` and `MotionDropTarget` called it
  `label`.
- The columns of a `GlassSplitView` are `resizable` unless told otherwise, as
  the sidebar of a `GlassTabScaffold` is: pass `resizable: false` for a line that
  stays where it is.
- Collapsed, the button back to the primary column on the first page of a
  `Navigator` in the secondary one is that page's back button, with its name and
  its hint, and `automaticallyImplyLeading: false` hides it. It still stands
  beside the page's own `leading`.
- The back button a split view, an arrangement or a tab scaffold gives a page is
  read as the title of the page it goes back to, as every other one is, and no
  longer as "Back". `previousPageTitle` still names it otherwise.
- `WiggleSymbolEffect` takes a `direction`, a `WiggleDirection`, in place of
  `horizontal`, which `dart fix` turns into one where it is `true` or `false`.
- A `GlassSectionIndex` with no `layout` follows the list sections in it, where
  it stood beside plain ones. Around slivers of your own alone give it
  `layout: GlassListLayout.plain`.
- `showsSeparators` of a `GlassListSection` and a `GlassSliverListSection` is a
  `bool?`, null by default: its layout says then. Code that only sets it stays as
  it is.
- `FlatGlassRenderer` lights its bodies under a finger (`GlassFrame.glow`), a
  control, a panel or a bar of an app's own too: the spot brightens their fill,
  not what shows through it.
- `FlatGlassRenderer` fuses the islands of a `GlassContainer` that lie closer
  than its spacing, as the other renderers do, where it kept them apart. Give
  islands that should rest as separate pieces more room than the spacing.
- `WheelScrollPhysics.stopFor` takes `nearest` as a function of the offset: a
  `nearest: stop` you worked out from `position.pixels` is
  `nearest: (offset) => ...`, worked out from what it is given.
- `SheetStance` has one more kind, `InsetSheetStance`, for the card a sheet is
  on an iPhone Duo: a `switch` over the stances needs a case for it.
- `SheetStance.of` takes the size of a form sheet's `card` in place of `form`,
  `screen` and `cardSize`: `form: true, screen: side` is
  `card: SheetStance.formSize(side)`. `dart fix` renames `cardSize`; take the
  `form` beside it away.
- The corners of a sheet are a `borderRadius` with one radius each, in a
  `SheetMotion` and a `SheetZoom`, in place of `topRadius` and `bottomRadius`:
  on an iPhone Duo the left ones differ from the right ones.
  `SheetMotion.floatingRadius` and `dockedRadius` are gone, as `borderRadius`
  has them where the sheet floats and where it docks. `glassCornerRadii` answers
  a `BorderRadius` too, in place of a `GlassCornerRadii`: its `top` is
  `topLeft.x`.
- `SheetMotion.relayout` is gone: tell the motion the new `SheetLayout`, as its
  host does.
- On an iPhone Duo an app has the column at the side of the screen, with the
  buttons and the tabs of its bars in it, where it had the status bar on top:
  what an app drew in the column itself goes, and a `GlassTabLayout.bottom` from
  a policy of its own keeps the tabs at the bottom. For the layout from before
  give the `GlassScope` or the `GlassApp`
  `barColumnBehavior: GlassBarColumnBehavior.disabled`.
  `GlassTabPlacement` has a `column`, which a `switch` over it needs a case for.
- `GlassTabPlacement` has a `none` too, for tabs with a bar or a sidebar of the
  app's own around them: a `switch` over it needs a case for that as well.
- A `SelectorLayout` answers how tall a control is with `heightOf(count)`, where
  it had a `height`: tabs one under another are as tall as they are many.
- `SheetMotion` and `MenuMotion` tell their events to an `onEvent`, as every
  other law does, and `drainEvents` and `hasEvents` are gone. `onEvent` runs
  inside the command that raises the event: collect them in a list and act on
  them where you drained them.
- `MenuLayout.build` asks for the size of each text of a menu, a row's title, its
  subtitle or a card's header, with one `measure`, in place of `titleLines`,
  `textHeight` and `headerText`, and takes how tall the card may be as `tallest`:
  the header leaves room for a row by itself.
- `MenuMotion.releaseBeforeOpen` is `releaseEarlyTouch`: it takes the release of a
  touch from before the opening whenever it comes. `dart fix` renames it.
- `GlassMenuIconVisibility` is gone: a `GlassMenuItem` shows the `icon` it is
  given, so leave out the one you hid. A small cell without one shows its title,
  and a medium cell centers it.
- `GlassMenuElementSize.automatic` was `large` by another name: write `large`.
- `GlassMenuSelection` has the type of its values, which its `onChanged` is
  called with: write `GlassMenuSelection<SortOrder>(...)`.
- `SheetMotion.topRadiusFor` is gone: `borderRadius` has the corners of a sheet
  and does not have to be told iOS's own. A base you gave it is the motion's
  `preferredRadius`, and `SheetLayout.attachedTopRadius` is the 38 of a sheet at
  the window's bottom edge.
- What `withSpring` and `withAnimation` call at the end is `onComplete`, as a
  symbol effect's is, and no longer `completion`. `dart fix` renames it.
- iOS's own sizes are `ios` of every metrics: `GlassMenuMetrics.standard` is
  `GlassMenuMetrics.ios`. `dart fix` renames it.
- The look and the sizes of a `GlassSegmentedControl` are its
  `GlassSegmentedControlStyle` and `GlassSegmentedControlMetrics`, not
  `GlassSegmentedStyle` and `GlassSegmentedMetrics`. `dart fix` renames them,
  but for one after a written `const`, as `const GlassSegmentedStyle(...)`: take
  the `const` away first.
- A `GlassGroup` fuses its members within its `spacing`, as a `GlassContainer`
  does, and `GlassMerge` is gone: `merge: GlassMerge.spacing(16)` is
  `spacing: 16`, which `dart fix` writes, and `GlassMerge.none()` is no
  `spacing`. A `merge` that is anything but one of those two, such as a choice
  between them, `dart fix` takes away: write its `spacing` first. A renderer
  reads `GlassGroupDetails.spacing`.
- A `RawGlassWheel` ends at its last row unless `looping` says otherwise, as a
  `GlassPickerColumn` does: pass `looping: true` to a wheel that went round
  without saying so. Its `count` is `itemCount`, which `dart fix` renames.
- A picker or a `RawGlassWheel` that loses its `onChanged` while a finger turns it
  goes on with the finger and calls the `onChanged` it had with the row it rests
  on, as on iOS. Before, it jumped back to its `value` and called nothing.
- A time on a `Glass…` name is a `Duration`, not a number of seconds:
  `GlassPageControlTimer.duration`, `GlassMenuMotionStyle.holdDelay`,
  `GlassListRowAnimation.stagger`, `GlassKeyboardReading.period` and
  `GlassContainerChange.delay`. On a motion and in the motion laws it stays
  seconds.
- `GlassPopoverStyle.margin`, `GlassTooltipMetrics.padding` and
  `GlassTabSidebarStyle.padding` are an `EdgeInsetsGeometry`, and the
  `borderRadius` of `GlassZoomSource`, `Matched`, `MotionSourceBox` and
  `MotionTransition` a `BorderRadiusGeometry`. What you pass stays as it is; code
  that reads one back resolves it: `padding.resolve(Directionality.of(context))`.
- The motion laws show their values as numbers: `TabSidebarMotion.side`,
  `ListEditMotion.progress` and the like are a `double` in place of a
  `MotionValue`. Read them without `.value`, and follow one with
  `motion.select((m) => m.side)`.
- `GlassTabScaffold` names what is its tab bar's: `tabBarStyle`,
  `tabBarStatesController`, `tabBarFocusNode` and `tabBarSemanticLabel`, in
  place of `style`, `statesController`, `focusNode` and `semanticLabel`. Its
  controller's `sidebarShown` and `sidebarRail` are `showsSidebar` and
  `showsSidebarAsRail`, as a split view's `showsPrimary` is. `dart fix` renames
  them. A layout you stored reads as before.
- The builder of a bar's items is in its style alone: write
  `style: GlassToolbar.styleFrom(itemBuilder: ...)` in place of the `itemBuilder`
  of a `GlassToolbar` or a `GlassNavigationBar`. `dart fix` moves it where the
  bar has no `style` yet; a `const` before such a bar goes by hand.
  `GlassToolbar.styleFrom` takes the text of the items as `itemTextStyle`, as
  the navigation bar's does; `dart fix` renames it.
- `GlassBarEdge` is `GlassBarScrollEdge`, and `GlassScaffoldBar.edge` is
  `scrollEdge`. `dart fix` renames them but for the getter of a bar of your own.
- `GlassBarScrollEdge` has a `filled`, for a bar that draws a background of its
  own: a `switch` over it needs a case for that.
- The `backgroundColor` of a `GlassNavigationBarStyle` ends with the bar as a
  large title or a search field scrolls away, where it stayed as tall as with
  them and covered the content under the row.
- `GlassTabBarMinimizeBehavior.automatic` and `GlassBackButtonDisplayMode.generic`
  are gone, as each did what the value beside it does: write `never` and
  `minimal`.
- `GlassTabBar.selectedIndex` can be null, for a bar with no tab marked. What you
  pass stays as it is; code that reads it off a bar has to take the null.
- The tab sidebar slides in from the side of the window and back past it, where
  its glass grew out of its button and shrank back into it. The scaffold's
  button is one on the sidebar and alone, outside the `GlassTabSidebar`: a test
  of yours that looks for it there finds it under the `GlassTabScaffold`.
  In a desktop's window without a title bar it stands 8 points lower, on the
  line of the content's bar (`GlassWindowControls.rowCenterOf`).
- A finger on a row of a sidebar, a `GlassTabSidebar` or a list with
  `GlassListLayout.sidebar`, dims what the row holds to 0.4, as on iOS, where it
  turned the row gray. For the gray, give the style an `overlayColor` of
  `GlassColors.quaternarySystemFill`.
- The label of a glass button and the glyph of a bar item dim under a finger, as
  on iOS. On a prominent and on a selected one they stay as they are, and so
  does what a `builder` of your own draws on a button.
- `GlassListRowDetails` and `GlassListRowBodyDetails` have a `pressed`, how
  strongly a touch shows, the part of `highlight` that is no selection. Code that
  makes one itself has to pass it: `dart fix` gives it the `highlight`.
- `TabSidebarMotion` slides that sidebar: `show` is in place of `morph`, and its
  `reveal` in place of `across` and `down`. `show` and `jump` take `shown`, which
  was `toSidebar`, and `beside`, whether the sidebar stands beside the content,
  in place of a `makeRoom` or a `jumpRoom` after them. `dart fix` renames the
  calls. If you drew a shape that turns into another by `across` and `down`, give
  it a `Motion` with two `MotionValue`s: `across` went on
  `Spring.response(0.2)`, and `down` on `Spring.response(0.4, dampingRatio: 0.9)`
  0.105 seconds later.
- `GlassListRowAnimation` is a class with the same constants, no longer an enum:
  a `switch` over it needs a default, and its `values`, `name` and `index` are
  gone.
- A screen reader hears which row a control of a `GlassListRow` acts on:
  "Delete, Note", "Reorder, Note", "More info, Network", "Expand, Garden". A
  test of yours that finds one by "Delete" alone names the row too, or uses
  `apple_liquid_glass_test`, whose actions do. A `semanticLabel` you gave stays,
  and `GlassLocalizations.rowControlLabel` is how a language joins the two.
- What scrolls in a `GlassSurface`, a `GlassIsland` or a popover over a page no
  longer moves the page's bars, and none of them lies over it: the rim cuts the
  rows of a list there, as on iOS, a header pinned at it has the edge effect
  behind it, and a `GlassSafeAreaBar` there stands at the edge of its glass. For
  a while a `GlassContentScroll` there dissolved the rows toward the rim:
  `GlassScrollEdgeMasked` has no `above` and `below` any more, which `dart fix`
  takes out.
- `GlassBarCapsuleSpec` asserts that only a flexible capsule has a `maxWidth`: a
  capsule of a fixed width never read it, so leave it out there.
- `GlassScrollIndicatorStyle` is now the look of an indicator, a class. The enum
  of that name is `GlassScrollIndicatorShade`: `dart fix` renames its values, and
  you rename the type where you wrote it out, and `style:` to `shade:` on
  `GlassScrollIndicator`.
- The `itemBuilder` of `GlassNavigationBar.styleFrom` builds the back button
  too: a builder that reads `details.item` meets one the bar made, and gives
  back `details.child` where `details.isBackButton` to keep it.
- Each child of a `GlassArrangement` that has a navigation bar draws it over
  itself; before, the page's one bar took the items of all. Where only one child
  shows, its bar is the page's, as before. A `Navigator` you put around a child
  for that alone can go.
- On glass that nothing reads, under the flat renderer or Reduce Transparency, a
  `GlassVibrantFill` with a `vibrancy` lays black or white over the glass at the
  share of its shift, where it filled with its `color`: the cards of a
  `GlassListSection` no longer vanish on a sheet of their own color. A renderer
  of yours gets that color as the `fallback` of a `GlassBackdropFillDetails`:
  drop a veil it made of the matrix itself. A `GlassPageScaffold` or a
  `GlassListBackground` on glass is opaque under Reduce Transparency as before,
  and now `GlassMaterialContext.of` says so to what it holds.
- What no app could need is gone from the motion laws:
  `PageControlMotion.isTiming`, `ActivityMotion.isTurning`,
  `ListRowHighlightMotion.fadeCurve`, the `hiddenScale` a `PopoverMotion`
  took and `StackedSearchMotion.barFade`, the value your code gave it. So are
  the numbers inside a law that only the law reads, such as
  `SwitchMotion.flipDistance`, which its dartdoc says, `SheetMotion.inset`, the
  `delay` of `DatePickerMotion.close` and the `limit` of
  `SearchMotion.focusAfterKeyboard`.
- The default colors and text styles of a page control and a segmented control,
  such as `GlassPageControl.defaultPlatterColor`, the margins
  `GlassEnvironment.phoneLayoutMargin` answers with, `GlassPicker.defaultWidth`
  and `TimingCurve.uikitSharpEaseInOut` are gone. A look that keeps a part of iOS's
  leaves its value null, and the curve is `Cubic(0.66, 0, 0.33, 1)`.
- `PresentationHandle.endInteraction`, and a presentation route's, says that the
  finger let go: what is below shows on until the content is back at rest, so
  call it last as the finger lifts, no longer as the way back ends. A route that
  overrode it to hear the end overrides `didEndInteraction`.
  `PageSlideMotion.onReturned` and `ZoomPageMotion.onReturned` are gone with it.
- What a law's step answers, `SheetEvent`, `SliderEvent`, `SwitchEvent`,
  `MenuEvent`, `LensEvent` and `PageControlEvent`, is no longer sealed: a
  `switch` over one needs a default.
- `ScopeCommands` answer over a focused text field too, with the keys the field
  has no use for, such as Command-K. Give them `answersInText: false` to leave
  it every key. Of several in one page the nearest to the focus answers, not the
  one laid last.
- A selection lens with no tint, such as a `GlassSelectorLens` with no `color`,
  rests in dark as the translucent gray of UIKit's, where it was white: give it
  white for the look it had. The quiet selected row of a `GlassTabSidebar` is
  `GlassColors.quaternarySystemFill`, which shows in dark and under Increase
  Contrast too.
- The content of a `GlassNavigationBar.titleItem` that fills its capsule is laid
  out in every frame while the capsule changes its width, no longer once at the
  width it comes to: what stands at an end of it stays there. It has to fit
  every width on the way: give a row an `Expanded` or a `Flexible`, or content
  with a width of its own `GlassTitleItemWidth.fitted`.
- A phone held sideways shows a `GlassNavigationBar.largeTitle` in the row, as
  iOS does, and no large one.
- The bars of a desktop window stand 8 points under its edge. If your app draws
  its own title bar, center the window's buttons at
  `GlassWindowControls.rowCenterOf`, no longer `rowCenter` below the padding.
- Under Increase Contrast and Reduce Transparency, a `GlassButton.clear` writes
  in white on real and fake glass, which these turn dark. A renderer of your own
  says whether its clear glass is, with `GlassRenderer.darkensClearGlass`.
- In a tablet's or a desktop's window, a `GlassSheetSizing.form` sheet whose only
  detent is `GlassSheetDetent.fitted` is a card as tall as its content in the
  middle of the window, where it was a column at the bottom. For the column, name
  its place: `placement: GlassSheetPlacement.center`.
- `SheetZoom` says the corners of a sheet that zooms as they are drawn, in
  `borderRadius`, and `sourceRadius` is gone: a sheet of your own takes them as
  they are.
- A `GlassTabBarAccessoryDetails` you make yourself, such as in a test of an
  `accessoryBuilder`, needs a `place` and the bar's `metrics`.
- `GlassPopUpButton.builder` is a field of its style now:
  `style: GlassPopUpButtonStyle(builder: ...)`. `dart fix` moves it where the
  button has no `style`. A `GlassMenuStyle` given as `style` goes into
  `GlassPopUpButtonStyle(menuStyle: ...)`, and `GlassPopUpButtonDetails` built by
  hand takes a `title` and a `style`.

### New

- **The app:** `GlassApp`, a `WidgetsApp` with the scope, the toaster and glass
  pages in place, which shows its first frame once the glass is loaded.
  `GlassApp.router` takes a router. `GlassApp.themeSpring` is how a new theme
  arrives.
- **In an app on Material or Cupertino:** one `GlassScope` in the `builder` is
  all it takes, `Navigator.pushNamed` in a tab or a column pushes the app's
  named routes, and `dart run apple_liquid_glass:doctor` names what is missing.
- **Scope and renderers:** `GlassScope` gives the app its theme, traits and
  renderer; `AdaptiveGlassRenderer` draws liquid glass where the device
  draws it well and flat glass elsewhere, and `FakeGlassRenderer` a blur
  that bends nothing. All of them fuse close islands by one law.
  `GlassScope` reads the accessibility settings Flutter does not report
  (Reduce Transparency, Show Borders, Prefer Cross-Fade Transitions, the
  Liquid Glass slider) and plays the system's haptics, through FFI.
- **Controls:** buttons, switches, sliders, steppers, segmented controls,
  page controls, text fields and views with the system's edit menu and a
  loupe, search fields, inset grouped lists with swipe actions, date and
  time pickers, wheels, progress and activity indicators, refresh control.
- **Forms:** a text field with a `validator` or an `onSaved` is a field of the
  `Form` above, as a `TextFormField` is.
- `GlassTextFieldStyle.padding` is the space around the text of a field, as a
  text view's is.
- `GlassTextView` takes what a text field does of the keyboard, the cursor and
  the edit menu, with a `placeholder` and a `maxLength`: `onSubmitted` hears a
  `textInputAction`, and a view for code turns the smart quotes and dashes off.
- Every field takes what a chat, a keypad of the app's or a private field needs:
  `contentInsertionConfiguration`, `enableIMEPersonalizedLearning`,
  `hintLocales`, `maxLengthEnforcement`, `enableInteractiveSelection`,
  `showCursor` and `scrollPadding`, and a `GlassTextField` an
  `obscuringCharacter` and the `clearSemanticLabel` a search field has.
- Undo and redo bring back what a field had, whatever its `inputFormatters`
  make of it, and the edit menu goes while the page under it scrolls.
- `GlassKeyboardBar.panel` takes the place of the keyboard, for styles or
  stickers, and gives it back: the bar stays where it stands, and the text keeps
  its focus and its caret.
- A popover can point at the text of a field and let the user type on:
  `GlassAnchor.text` takes the field's focus node and a range, or its caret, and
  `showGlassPopover(takesFocus: false)` leaves the focus and the keyboard where
  they are. `Presentation.takesFocus` is the same for a presentation of your
  own.
- `revealGlassText` scrolls a range of a field into view, clear of the bars:
  the match a search steps to.
- `revealOffsetOf` is where a scroll view shows a part of its content, or a
  `rect` of that part, clear of the bars over it, in a list that grows from the
  bottom too.
- `GlassListRow.destructive` colors a row that signs out or deletes.
- `GlassListAccessory.label` is a text at a row's trailing end that looks like
  its detail and stays there whatever the title and the subtitle say.
- `GlassListSelection` selects the rows of a list as on a desktop: by click,
  Shift-click and Command-click (Control-click outside of Apple's platforms), by
  the arrow, page, Home and End keys and by typed letters, with one Tab stop for
  the whole list. Return, a double click and a screen reader's action "Open"
  open what is selected (`onPrimaryAction`).
- `GlassListSelectionController.selectNext` and `selectPrevious` move the selection as the arrows do
  and scroll to it, for a key of the app's or an action that takes the selected row away.
- `InputZones.takesSpace` says that a space goes on with what is typed on a
  zone, as `TypeSelectFocus.takesSpace` does. A space inside a title typed in a
  menu belongs to it now, and no longer chooses the row the first word led to.
  A letter typed with AltGr goes to a row too, in a menu and in a list.
- A key held on is one press: Space held as it drops a thing does not pick it up
  again, and the sidebar's key does not show and hide it over and over.
- `SliverJumpList` is a `SliverList` that a jump across thousands of rows does
  not lay out all of. The lists of the package are too.
- `KeyShortcut` is a key with its modifiers, Command on Apple's platforms and
  Control elsewhere, to bind and to write: `label` is ⇧⌘K or Ctrl+Shift+K.
- `GlassMenuItem.shortcut` shows its keys in the row on a desktop, and the menu
  answers them.
- A `GlassBarItem` takes a `tooltip` and a `shortcut`: a resting mouse shows both
  under the button, and the keys press it. `GlassTooltipConfiguration.shortcut`
  does so for a region of a tooltip of yours. A navigation bar's back button has
  its hint from `GlassNavigationBar.backButtonTooltip`.
- At the accessibility text sizes a finger that rests on a tab or a button of a
  bar brings it up large in the middle of the window, as iOS's large
  content viewer does, and slides on to the next. `GlassLargeContentViewer` does
  so for a control of yours that does not grow with the text, and
  `RawGlassSelector.largeContentBuilder` for the items of a selector. A hold
  opens a bar button's menu after 1.3 seconds then, and a disabled button shows
  its card pale.
- At those sizes a finger that holds a `GlassSegmentedControl` opens its segments
  in a bubble, one under the other in large text, and a tap on a row selects it.
  Rows that do not fit in the window scroll.
- `GlassBackdropFill.blur` blurs what lies under the box before the matrix, and
  `GlassTextScale.measure` takes a `textWidthBasis`, so that a text that wraps
  can measure as wide as its longest line.
- Space or Enter held down presses a control once, and Escape closes one thing:
  `WidgetsApp` asks again with every repeat of a key, so that a button acted
  thirty times a second and a sheet took the pages under it along.
  `KeyboardUse.keyRepeats` tells an action of yours.
- `KeyboardUse.togglesSelection` and `KeyboardUse.extendsSelection` say what a
  click means with the keys held now, for a grid to select in of your own, and
  `RawGlassListRow.isFocused` shows the ring on a row whose keys are its list's.
- A mouse that drags over the text of a field selects it, on iOS and Android
  too, where a sheet, a page, a row with swipe actions or a thing to drag moved
  with it, and a right click there opens the text's menu, not the one of a
  `GlassContextMenu` around. `PointerDownInput.selectsText` tells it to a
  gesture of yours.
- Of context menus inside each other a right click opens the inner one alone.
- On macOS, Windows and Linux a submenu opens under a mouse that stays on its
  row.
- `GlassSwitchRow` is a row with a switch, which assistive technologies read as
  one.
- `GlassButton.awaitsOnPressed`: a button loads until the work its press started
  is done.
- **A page that knows what scrolls:** the bars of a `GlassPageScaffold` follow
  its scroll view by themselves. A `GlassContentScroll` around it sets the edge
  effects, the keyboard's dismissal and which of nested scroll views to follow.
- **Bars and navigation:** `GlassTabScaffold` (a tab bar, a sidebar on an
  iPad, a tab's list beside its pages), `GlassPageScaffold`,
  `GlassNavigationBar`, `GlassToolbar`, `GlassPageRoute` with zoom from a
  source, `GlassSplitView`, search in a bar or a tab. A page that hides the
  tab bar can turn its glass into a line of the page's own, such as a chat's
  message field and send button (`GlassTabBar.maybeSlotOf`): the tabs become
  the field and the circle beside them the button.
- `GlassTabBarAction.prominent` tints the action beside the tabs, its circle and
  its row in a sidebar, for the one thing an app is about. With a `zoomSource`
  a sheet or a page grows out of the action.
- `GlassTab.group` stands the tabs of a `GlassTabGroup` under a header in the
  sidebar, which hides and shows their rows;
  `GlassTabController.collapsedGroups` is which are collapsed, and
  `GlassTabLayoutState` keeps it. `menuChildren` of a tab or a group is the
  context menu of its row. A bar shows the tabs in their own order.
- `GlassTab.sidebarOnly` stands a tab in the sidebar and leaves it out of the bar,
  for an app with more tabs than a bar has room for. In a shell of your own a
  `GlassTabBar` and a `GlassTabSidebar` take the same destinations, and a bar
  whose `selectedIndex` is null marks no tab.
- `GlassTabs.of(context)` is every tab of the `GlassTabScaffold` around a
  widget, with their groups, and the selected one. Its `select` does what a tap
  on a tab's row does.
- `GlassTabLayout.none` has a `GlassTabScaffold` draw neither its bar nor its
  sidebar, and `chromeBuilder` builds what stands around the tabs instead. They
  keep their state and their pages from the one to the other.
- `GlassTabScaffold.sidebarToggleIcon` is an app's icon for the button that
  shows and hides the sidebar.
- **The column of an iPhone Duo:** the buttons of a page's bars stand down the
  side of the screen, under the clock, and the tabs of a `GlassTabScaffold` at
  the foot (`GlassTabLayout.column`). `GlassBarColumnBehavior.disabled` turns it
  off.
  Buttons with no room there wait in a menu behind an ellipsis. The search tab
  is a circle under the tabs, whose field rises over the keyboard, and the
  `searchField` of a page stands in the row of its title on the inner display
  (`GlassNavigationSearchPlacement`). Of a `GlassSplitView` side by side the
  content has the column, and the list keeps a row of its own. The children of a
  `GlassArrangement` that stand at the column share it, and a full-screen page
  has one of its own.
  The tabs open under a finger that rests on them or goes along them, and show
  their labels. `TabColumnSelectorLayout` stands the items of a
  `RawGlassSelector` of your own one under another, and
  `GlassSelectorItemDetails.opening` tells an item how far they are open.
- **Presentations:** menus and context menus, alerts, action sheets,
  sheets with detents, popovers, full-screen covers and toasts. Menus,
  sheets and pages grow out of their source and follow it as it moves.
- **Reactions above a held view:** `GlassContextMenu.accessoryBuilder` puts a
  view of the app's own above the lifted one, on the edge
  `accessoryAlignment` names. It comes and goes with the menu, which then
  always stands below, also for a right click.
- **A finger on a context menu:** the one that opened it slides onto the rows,
  and once it has been there it stretches the menu past its edge, as it does a
  button's menu, while the lifted view stays where it is. iOS 27 moves the view
  there and leaves the menu still: the package differs on purpose.
- **A held view with round corners:** `GlassContextMenu.borderRadius` says what
  they are. The page that `onPreviewPressed` opens grows out of them and goes
  back into them, and the focus ring and the hover have them.
- `GlassTabBarStyle.itemBuilder` builds each tab of a bar, and a public
  `GlassTabBarItem` is the tab as the bar draws it, in a style of its own or with
  a `child` in place of its glyph and title. A `GlassContextMenu` around one is
  the menu of a held tab.
- **A tab bar of your own:** `RawGlassTabBar` in `raw.dart` is the bar without its
  look, and `GlassTabBar` is built on it: the tabs under their lens, the circle
  it minimizes into, a circle beside it and an accessory above it, each drawn by
  a builder. `GlassTabBarAccessory` is the stock strip of an accessory, and
  `GlassSelectorDetails.minimized` says how far the bar is on its way.
- **Bars in a design of your own:** `capsuleBuilder` of a
  `GlassNavigationBarStyle` and a `GlassToolbarStyle` draws the capsules of
  their items in place of the glass, and `backgroundBuilder` what lies under the
  whole bar. The bar moves them as it moves its own: with a swipe back, as they
  merge, split and change width from page to page, into a menu or a page and
  back, in a search and in the column of an iPhone Duo.
  `GlassBarMetrics.capsuleCornerRadius` gives them corners, and a
  `GlassToolbarStyle` has a `backgroundColor` too. `GlassBarCapsule` and
  `GlassBarBackground` are the stock parts to keep.
- `GlassMenuAnchor.sourceGlassBuilder` draws the body of a control that is no
  glass as its menu takes it along.
- **A sidebar of your own:** `RawGlassTabSidebar` in `raw.dart` is the sidebar
  without its look, and `GlassTabSidebar` is built on it: tabs, headers of groups
  and actions as `GlassTabSidebarEntry`s, their keys, menus and semantics, and how
  far the width has folded it into a rail. `MotionLayout.wayLeftOf` says how far a
  row that slides has to go.
- **A tooltip of your own:** `RawGlassTooltip` in `raw.dart` is the tooltip without
  its look, and `GlassTooltip` is built on it: the wait, the place beside a child
  or a region of it, and the name for screen readers. Its details say in `anchor`
  where the child lies from the panel, so a bubble's tail stays on it.
  `GlassTooltipPanel` is the stock panel, which a `GlassTooltipStyle.builder` may
  put something around.
- **Toasts of your own:** `RawGlassToaster` in `raw.dart` is the toaster without
  its look, and `GlassToaster` is built on it: toasts at any edge, in a layout
  and a motion of your own, that a swipe sends the way you name.
  `GlassToastStyle.builder` draws every `GlassToast` of a theme, and
  `GlassToastBackground` and `GlassToastContent` are the two parts of the stock
  one.
- **Alerts of your own:** `RawGlassAlert` in `raw.dart` is the place and the motion
  of an alert, and `RawGlassAlertActions` the input of its buttons, a finger that
  slides between them, the keys, the focus and a screen reader, both without a
  look. `showGlassAlert` and `GlassAlertActions` are built on them.
  `GlassAlertStyle.backgroundBuilder` and `actionBuilder` draw the background and
  the buttons of the alerts and action sheets of a theme, and
  `GlassAlertBackground` and `GlassAlertActionButton` are the stock ones.
- **A menu on a background of your own:** `GlassMenuStyle.backgroundBuilder`
  draws what a menu and its submenus' cards lie on in place of glass, such as
  paper, and `submenuHeaderBuilder` the title over a submenu's rows. Both get
  the motion as listenables, and the stock parts to keep:
  `GlassMenuBackground`, `GlassMenuSubmenuHeader`. A menu out of a glass button
  fades that button's glass out as your background comes in.
- **A menu of your own:** `RawGlassMenuAnchor` and `RawGlassContextMenu` in
  `raw.dart` are the menus without their look, and `GlassMenuAnchor` and
  `GlassContextMenu` are built on them: the way out of the control or the lifted
  preview and back, the finger, the keys, submenus and semantics, around rows and
  a background that builders draw. They take the same entries, and a
  `GlassMenuLayoutDelegate` says where those stand: in iOS's rows
  (`GlassMenuRowsLayout`), or in a grid or a shape of the app's own.
- **A look for every pop-up button:** `GlassPopUpButtonStyle` holds the look of
  the button, of its menu and the `builder`, on one button or on the theme. A
  label of your own gets the title by itself (`GlassPopUpButtonDetails.title`)
  and keeps the chevrons (`GlassPopUpButtonChevrons`).
- **A menu on an item of a control:** a `GlassContextMenu` around a tab or a
  segment of a `RawGlassSelector`, or around a row of a sidebar's `rowBuilder`,
  is the item's: the context menu key and a screen reader find it on the item,
  it adds no Tab stop, and what it lifts is the item as the lens shows it.
- `GlassSwipeActions` with actions on the leading side alone leaves `trailing`
  out.
- `GlassToastAction` with an `onPressed` dismisses its toast as it acts.
- `showGlassAlert` and `showGlassActionSheet` answer with the `value` of the action
  chosen, such as a case of an enum, and with null when cancelled
  (`GlassAlertCancel`). A `GlassAlertCommand` only runs its `onPressed`.
- `showGlassConfirmation` asks a yes or no and answers with a `bool`. Its other
  button says `GlassLocalizations.cancelButtonLabel` unless given a label, and
  its `routeSettings` name the route it pushes.
- **Glass of your own:** `GlassSurface`, in any shape Flutter or a path draws
  (`outline`, or `LiquidPathShape` wherever a `shape` goes: a button, an
  island, a surface a touch lifts), `GlassContainer` and `GlassIsland` (glass of every
  shape, a path too, that merges, splits and flies between places), also between containers that take turns in one
  place (`GlassContainer.slot`) and on the body of a control
  (`GlassIsland.live`), and uncovers content that stays in its place
  (`carriesChild: false`), the `Raw*` cores in `raw.dart` and the motion laws
  in `motion_laws.dart`.
- **Which renderer draws here:** `GlassRendererScope.pickOf` names the one an
  `AdaptiveGlassRenderer` draws with now, and what asks in its build builds again
  as that changes. A renderer of your own that hands its glass to others says so
  with `GlassRenderer.pickAt` and `picks`.
- **For renderers of your own:** `GlassSurfaceDetails.copyWith` changes one
  thing about a surface and keeps the rest.
- **A presentation a finger can catch:** with `Presentation.catchable` the
  content of one of your own takes touches on its way out too, and
  `PresentedProgress.hold` and `release` move it under a finger.
- **A loupe over a chart, a map or a photo:** `GlassLoupe` enlarges the spot a
  finger is on, wherever the page has scrolled to.
- **A label that follows the lens:** `GlassSelectorItemDetails.lensShare` tells an
  item of a `RawGlassSelector` how much of the lens lies over it.
- **A throw that ends on a stop:** `ScrollDeceleration.glide` carries a dial, a
  ruler or a row of cards to the stop an app picks, at the throw's own speed
  and on its own curve.
- **A list that rests on an item:** `SnapScrollPhysics` lets a throw run past as
  many items as it would in any list, and ends it on one. A mouse wheel goes to
  the next item with a step of any length, and a trackpad's swipe on the web as
  far as it covers, as they turn the pages of a `GlassPageView`; physics of
  your own do so with `WheelScrollPhysics`.
- **A thing that flies across:** `showMotionFlight` sends a cheer to a count or a
  coin into a purse, along with places that scroll, any number at once.
- **On a sheet's edge:** `GlassSheetController.rect` is where the sheet is
  drawn in each frame, so a page's own controls ride on it.
  `pageDragsMoveSheet: false` keeps the sheet where it is under a drag that
  began on the page, such as a map's.
- **Two fingers:** `PinchInteraction` zooms and turns what they hold, one that
  joins or leaves included, with a trackpad's pinch and Control and the wheel.
  `wheelZooms` zooms with the wheel alone, as over a map.
  `PointerScrollInput.oneScroll` is the longest pause between two steps of one
  scroll, for an interaction of your own that counts them.
  An interaction of an app's own hears every finger with `InputKind.pinch`.
  A map or a canvas that fills a page leaves the page's edge to the swipe back
  (`Interaction.goesBeforeDrags`, `PointerDownInput.waitsForGestureAround`).
  A gesture around a list takes the swipes the list has no use for
  (`PointerDownInput.innerScrollDirections`, `Interaction.goesBeforeScrolls`).
- **A finger that reads a chart:** `PointInteraction` says where a finger that
  rests is and goes, and a second one makes it a span. A mouse points by
  resting and spans by dragging. A pinch, a drag and a scroll keep the fingers
  that move at once.
- **A finger that turns a dial:** `TurnInteraction` counts the angle about the
  middle through whole turns, and has the speed around it at the release.
- **Where a finger is:** `FollowInteraction.callbacks` says it from the moment
  the finger lands, for a chart or a grid of an app's own.
- **A drag that goes one way alone:** `DragInteraction.canStart` says whether
  the finger that passed the slop starts it, and leaves the finger to what lies
  around the region where it does not.
- **Where a drag is:** `DragInteractionDetails` has where the finger touched
  (`startPosition`) and where it is (`position`).
- **For controls of your own:** `GlassDynamicColor.resolveStates` reads a color
  of a style in the control's states.
- **A thumb of glass:** `SmallLensMotion.frameAt` gives the glass of the thumb
  of a slider or a switch, for a control of your own.
- **Motion** (`motion.dart`), what every widget moves by: springs that
  keep their velocity when interrupted, `MotionValue`, `withSpring`,
  gestures as pure logic in `InputRegion`, `Matched` geometry, and the
  presentations. `VisibleTickerMode` stops an endless animation while it is
  off the screen, and a value that creeps along a line, such as a timer's
  progress, asks for a frame only once it has moved far enough to show.
- **Motion in the main import:** next to `MotionPosed` and `MotionLayout` it
  has the other widgets that move what a page shows (`MotionNumericText`,
  `MotionContentTransition`, `MotionText`, `SliverMotionList`, `Matched`,
  `MotionDriven`, `MotionVisibility`) and `TimingCurve`. `motion.dart` is for
  gestures, overlays and motions of your own.
- `GlassPage` takes `canPop` and `onPopInvoked`, as Flutter's pages do: the
  owner of a page list says whether a page may go, under a finger too.
- **A page a finger pulls open:** `GlassZoomSource.onOpen` makes the source a
  button that opens a page, on a tap, a key or for a screen reader, and
  `pullToOpen` lets a finger pull the page out of it, turn back and let go, as
  a drag closes it; a sheet or a full-screen page likewise. `PulledOpen` is
  what a presented motion of your own takes the finger by, and `keepTouch` lets
  a touch go on through the push of any route.
- **Parts a source shares with its page:** a `Matched` in a `GlassZoomSource`
  and one of the same identity in the page, the full-screen page or the sheet
  that zooms out of it are one part, which goes with the zoom, under a finger
  too. `MatchedZoom` does it for a presentation of your own.
- **A zoom that covers what lies under it:** the page fades in over its source,
  which stays whole meanwhile, and `GlassZoomSource.backgroundColor` fills the
  growing page where the source's child does not reach.
- **One photo from the grid to the page:** `GlassZoomTarget` marks what the page
  shows of its source, such as the photo in the middle of a viewer, and the
  zoom keeps the two one over the other, also as a pager turns.
- **A second build of a source:** `MotionCopy` around what a presentation of
  your own draws a second time keeps the sources and identities in it where the
  first one stands, as a context menu with a `previewBuilder` does. A `Matched`
  in a tab's icon, in a segment or in a large title shows by that.
- **Trackpads:** a two-finger pan swipes rows, pages, sheets, toasts and a
  calendar's months as a finger does, and drags what an app's own
  `DragInteraction` drags (`trackpadPans`, `InputKind.trackpadPan`).
- **Lists that come in one after another:** `LayoutPlanner.flip` takes
  `appears`, for the children a `MotionLayout` or a `SliverMotionList` starts
  with, and `stagger`, the time between two that enter.
- `LayoutPlan.maskAlong` has the mask of an item go along with another one, so
  rows slide out from under a header that moves itself.
- `InputZone.activatesOnMove` keeps a zone out of a selection that follows the
  focus, such as the header over some of its choices, and
  `CommandInteraction.onContextMenu` hears Shift+F10 and the context menu key.
- **Motion without an end** says so: `MotionPart.isEndless`, true by itself for
  what repeats forever. The actions of `apple_liquid_glass_test` do not wait
  for it, so a test drives a screen with a spinner or typing dots.
- **Drag and drop:** a `SliverMotionDragList` lifts its rows, makes room for what
  is held over it, scrolls at its ends and takes what is dropped, from any list
  of the same type; a `MotionDragLayout` does so for a grid or any other
  layout. A `MotionDragSource` lifts one thing and a `MotionDropTarget` takes
  one, such as a folder or a tab, which opens under a finger that waits. The
  hand has the widget itself, which flies to its new place, or home, at the
  finger's speed. Keys carry it too, and a screen reader is offered "Move to
  Done" from the name of each place and says where a thing is and went.
  `GlassDragLook` is how it looks under a
  `GlassScope`. `MotionEdgeScroll` scrolls a view for a drag of your own.
  A thing with a `GlassContextMenu` is lifted by the hold that opens its menu, as
  on iOS: a finger that goes on to the menu slides onto its rows, and one that
  goes anywhere else takes the thing out of the preview.
  `GlassListSection` and `GlassSliverListSection` take a `GlassListDrag`: their
  rows go from section to section, and each card stays whole around the gap.
  A `MotionSpringLoading` around controls lets a tab, a segment, a back button or
  a row open under a thing that rests on it, and `GlassTabDestination.drop` takes
  what is dropped on a tab.
  `MotionDragSource.lift` lets a control of yours do the same with the finger it
  has, and `MotionDragSource.liftOf` says how lifted the thing around it is.
  `SliverMotionDragList.rowsBuilder` puts a card of yours under the rows,
  `MotionDragLook.tell` words what a screen reader hears of a drag and
  `MotionDragScope.tellMoved` says so of a thing moved with none, as Move up and
  Move down of a reorder grip do; `MotionDragScope.takesFocus` leaves the keys to
  a list that has its own.
- `GlassListLayout.sidebar` is a list with the look of a sidebar, for a column
  beside an app's content: rows on the page with no card and no lines, and a
  selected one on a gray capsule. It has all that the other layouts have:
  sections, swipes, menus, a selection, editing and drags.
- `ListRowHighlightMotion.pressed` is how strongly a list row shows a touch, apart
  from its selection, for a row of yours that answers the two in different ways.
- `GlassLocalizations.yearComesFirst` and `dayPeriodComesFirst` put the wheel of
  the years before the months and that of AM and PM before the hours, for a
  language that says them so; the English order stays the default.
- `GlassLocalizations` has `moveToLabel`, `copyToLabel` and what is said of a
  drag, `pickedUpLabel`, `movedToLabel`, `copiedToLabel`, `positionLabel` and
  `putBackLabel`: a class that extends
  it itself, and not `DefaultGlassLocalizations`, writes them.
- **A list that arrives at the bottom:** `SliverMotionList` works in a reversed
  scroll view, newest first, as a chat or a log has it: a new row comes in and
  moves the others up, and a reader who has scrolled away stays with the rows
  in view.
- **A tile that changes its size in a layout that moves:** `MotionItemSize` lays
  it out at each size its frame has on the way, where it had the new one at
  once and hung out of its place. A row of a list takes them along one `axis`.
- **A box that grows with its content:** `MotionSize` lets its size travel to
  its child's, so what stands below a card that opens moves along.
- **A look that follows the build:** `MotionPosed` moves its child to the
  `MotionPose` a build gives it, with a `from` to enter from, and a
  `MotionValue` takes a `MotionPose`. `MotionPose.copyWith` changes a part of one.
- **A value that follows the build:** `MotionValueBuilder` keeps a
  `MotionValue` of any type that heads for what each build says, such as the
  latest reading of a stream.
- **Items that change with the scroll:** `MotionScrollPosed` gives a child the
  pose of its place in the scroll view, for a carousel with depth, a parallax
  or rows that fade as they leave.
- **A painter that is never a frame late:** `super(repaint: value.inFrame)`
  draws a value in the frame whose layout changed it, such as the lens of a
  tab bar as the window turns. It works for the `reclip` of a `CustomClipper`
  and the `relayout` of a layout delegate too.
- **A render object that rides along:** one that animates its own way in a
  layout that moves finds the `MotionCarrier` above it, and makes up only for
  its way in that.
- **A list that pulls what holds it:** a `ScrollHandoffRegion` with a
  `ScrollHandoff.drag` hands the drags of the scroll views in it to a
  `DragInteraction`, once the content is at its start or while its container is
  on its way, as in a sheet. It asks nothing of their controllers.
- **A movement that answers a change:** `MotionReaction` plays a shake, a
  bounce or keyframes of poses, and a haptic with it, each time its trigger
  changes.
- **A movement that lasts as long as something does:** `MotionIdle` repeats
  keyframes of poses while it is active and on the screen, and eases to rest.
- **A child above the others:** `MotionLayout.raised` draws one child of any
  layout on top, such as a tile under a finger.
- **Hints in a debug build** (`debugWarnWastedFrames`): a drag that builds
  the whole page in every frame, and a motion that runs where no one sees
  it, are printed once, with what to change.
- **Mistakes that say what they are**, in a debug build: a sheet, an alert or a
  toast shown from a context that has left the tree, from an `initState` or
  from above the navigator; two rows, segments or tabs of one id; a picker's
  value outside its rows; a spring of 300 seconds that was meant in
  milliseconds; a menu opened or a refresh started by a controller that nothing
  has taken. And one line in the log for what only looks wrong: glass without a
  `GlassScope`, a list whose own padding lets it start under the bar, a refresh
  control in a list that cannot be pulled, a `MotionSource` that no widget
  holds or several do, islands that share an id, a pop-up button or a segmented
  control whose value none of its choices has.
- **Theming:** `GlassThemeData` with a `GlassTextTheme`, a
  `GlassColorScheme` and a `*Style` per widget, `GlassColors` and
  `GlassDynamicColor`. `GlassTraitsOverride` makes a page and its bars light
  or dark, and a bar's style takes a `brightness` of its own.
- `GlassMenuStyle.backgroundColor` tints the glass of a menu, as the styles of
  popovers, sheets and toasts do theirs.
- `GlassPopoverStyle.backgroundBuilder` draws a popover's background in place of
  its glass, such as a speech bubble, along the content and its arrow.
- `GlassRefreshControlStyle.builder` draws the pull and the spin in place of the
  ticks.
- `GlassAlertStyle.backgroundColor` tints the glass of an alert and an action
  sheet.
- `GlassColorScheme.destructive`: a brand's red, once for alerts, menus,
  swipe actions, lists and a text field's error.
- `GlassColorScheme.background`: the page's color, once for every page, tab,
  sheet and list.
- Tabs outside the lens take `GlassColorScheme.label`.
- **Pages, alerts, popovers and toasts in your own motion:** the `motion` of
  their style takes a spring or a curve for each way and a `ContentTransition`
  they wear, `ContentTransition.pose` among them. A page (`GlassPageStyle`) moves
  the one below along, and a swipe still takes it back.
  `GlassFullScreenTransition.content` gives a full-screen page the same.
- `GlassBarItemStyle.transition`: the items of a navigation bar or a toolbar come
  and go in a `ContentTransition` of your own.
- `GlassNavigationBar.titleItemWidth` makes a title item as wide as its content,
  or keeps it to a width of its own in the room the bar's buttons leave.
- `GlassTextFieldStyle` styles the label, the helper and the error of a field,
  `GlassDatePickerStyle.backgroundColor` tints the glass a compact picker opens,
  and `GlassListContextMenu` takes a `style` for its rows' menus.
- More parts to draw yourself, each a builder in its style that may keep the stock
  part: a compact date picker's label (`GlassDatePickerStyle.labelBuilder`), the
  band of every picker (`GlassPickerStyle.bandBuilder`), a section index's titles
  and ground, and the divider of a split view or a sidebar
  (`GlassColumnDividerStyle.builder`).
- `RenderGlassScrollEdge.fadeAt` is how much of the content a scroll edge band
  of your own takes, on glass as well.
- `GlassScrollIndicatorStyle` colors the scroll indicators of an app and sets how
  thick they are, at rest and under a finger.
- A `styleFrom` takes the whole of its style, so a `builder` goes beside plain
  colors: `GlassButton.styleFrom(foregroundColor: brand, builder: ...)`, a tab
  bar's, a text field's and a search field's too, and `itemBuilder` in the
  bars'. `GlassTextView` and `GlassSectionIndex` have one.
- `GlassBarItemStyle.builder` draws the buttons of every bar from the theme.
- `GlassListRowAnimation.pose` brings a list's rows in and out by poses of your
  own, one after another with a `stagger`, and those it starts with too.
  Its `animation` is the spring or curve the rows and all below them move on.
- `GlassSwipeActionsStyle.motion` has the springs a swiped row and its actions
  move on, and a `stagger` that brings the actions in one after another.
  `GlassSwipeActionDetails.shown` tells a builder how much of its action shows.
- `GlassMenuMetrics.cornerRadius` is the radius of an open menu and its submenus'
  cards, 0 for square ones. `checkSize` and `chevronSize` are the marks of its
  rows, which grow with the text as on iOS.
- `GlassColorScheme.dimming`: what lies over the page behind sheets, alerts and
  context menus, once; the `dimmingColor` of a sheet's, an alert's, a menu's or a
  popover's style is one presentation's own. `Presentation.dimBuilder` draws the
  dim of a presentation of yours.
- `GlassTextTheme.base`: what every text shares, such as figures of one width
  or a fallback font.
- `GlassThemeData.variants`: looks with a name of the app's own, such as a
  danger or a quiet one, that a component wears with `GlassTheme.variantOf`.
- `GlassThemeData.fromSeed`: a brand's accent, text colors and page from one or
  two colors, readable in light, dark and Increase Contrast.
- `dart run apple_liquid_glass:doctor` checks an app's setup, and `--fix` turns
  Flutter GPU on in its platform folders.
- Agent skills (`dart run skills@ get`): building an app, and motion.

## 1.0.0-dev.3

 - **FIX**(deps): restore the Dart SDK upper bound (#272).

    pub.dev rejects published packages without an upper SDK bound, which
    broke the release dry run after #264. Cap at the next major version.

 - **FIX**(deps): loosen sdk constraint to support modern dart versions (#264).

## 1.0.0-dev.2

 - Update a dependency to the latest release.

## 1.0.0-dev.1

- Require `liquid_glass_renderer` 1.0.0-dev.1 for the refined iOS 27 color
  transfer, glint, merged-shape seams, and additive FakeGlass highlights.
  No widget API changes.

## 1.0.0-dev.0

- Adopt the redesigned `liquid_glass_renderer` 1.0 prerelease API and Flutter
  3.47 rendering pipeline.

## 0.2.0-dev.4

 - Update a dependency to the latest release.

## 0.2.0-dev.3

 - Update a dependency to the latest release.

## 0.2.0-dev.2

 - Update a dependency to the latest release.

## 0.2.0-dev.1

 - Upgraded liquid_glass_renderer to 0.2.0-dev.1

## 0.1.0-dev.27

 - Update a dependency to the latest release.

## 0.1.0-dev.26

 - Update a dependency to the latest release.

## 0.1.0-dev.25

 - Update a dependency to the latest release.

## 0.1.0-dev.24

 - Update a dependency to the latest release.

## 0.1.0-dev.23

 - Update a dependency to the latest release.

## 0.1.0-dev.22

 - Update a dependency to the latest release.

## 0.1.0-dev.21

 - Update a dependency to the latest release.

## 0.1.0-dev.20

 - Update a dependency to the latest release.

## 0.1.0-dev.19

 - Update a dependency to the latest release.

## 0.1.0-dev.18

 - Update a dependency to the latest release.

## 0.1.0-dev.17

 - Update a dependency to the latest release.

## 0.1.0-dev.16

 - Update a dependency to the latest release.

## 0.1.0-dev.15

 - Update a dependency to the latest release.

## 0.1.0-dev.14

 - Update a dependency to the latest release.

## 0.1.0-dev.13

 - Update a dependency to the latest release.

## 0.1.0-dev.12

 - Update a dependency to the latest release.

## 0.1.0-dev.11

 - Update a dependency to the latest release.

## 0.1.0-dev.10

 - Update a dependency to the latest release.

## 0.1.0-dev.9

 - Update a dependency to the latest release.

## 0.1.0-dev.8

 - Update a dependency to the latest release.

## 0.1.0-dev.7

 - Update a dependency to the latest release.

## 0.1.0-dev.6

 - Update a dependency to the latest release.

## 0.1.0-dev.5

 - Update a dependency to the latest release.

## 0.1.0-dev.4

 - Update a dependency to the latest release.

## 0.1.0-dev.3

 - Update a dependency to the latest release.

## 0.1.0-dev.2

 - Update a dependency to the latest release.

## 0.1.0-dev.1

 - **FEAT**: add initial version for apple_liquid_glass.

## 0.1.0

- feat: initial commit 🎉
