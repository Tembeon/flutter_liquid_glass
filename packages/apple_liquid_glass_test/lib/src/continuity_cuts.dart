part of 'continuity.dart';

// Whether [jump] is one the package makes on purpose, each where its law or its
// documentation says so, under Reduce Motion where [reduced]; [ends] is the
// side its words end at, [fades] whether less of it shows than before,
// [scaled] whether it is drawn at another scale than before, and [seen] in how
// many frames it has been drawn; [time] is how long its frame took, in frames,
// and [menu] whether a menu's glass is drawn in that frame or the one before;
// [inGlass] is whether it lies all over glass that was there in the frame
// before; [replaced] is whether it is in a page or a sheet that comes out of
// its source as another goes, or in that one, [landed] whether it is in one
// that is gone after it stood, [inBarItem] whether it is in an item of a bar
// that shows something in both frames, and [besideMenu] whether it is in a bar
// that a menu drawn in that frame or the one before comes out of.
bool _packageCuts(
  GlassJump jump, {
  required bool reduced,
  required String ends,
  required bool fades,
  required bool scaled,
  required double time,
  required int seen,
  required bool menu,
  required bool inGlass,
  required bool replaced,
  required bool landed,
  required bool inBarItem,
  required bool besideMenu,
}) {
  final GlassJump(widget: item, value: what) = jump;
  bool of(String owner) => item.contains(owner);
  // The first of its names are of what draws it, the last of what holds it.
  final drawn = item.split(' < ').take(5).join();
  // A handle of a selection: of a field of glass, and of Flutter's own.
  final handle = of('_RenderHandlesWithText') || of('_SelectionHandleOverlay');
  return
  // "Opened again on its way back, it comes out of its source once more, and
  // the last one is gone" (`GlassPageRoute`), and so does a sheet.
  replaced ||
      // "Where nothing shows the source any more it lands where that stood, and
      // is gone" (`GlassPageRoute`).
      landed && what == 'vanishes' ||
      // "The share of its way on which a zoom has faded in what it goes to"
      // (`ZoomTuning.crossfade`) takes a page seven frames, its first among
      // them: one of a tenth of a second brings all of it.
      of('_ZoomBox') && what == 'appears' && time > 6 ||
      // "What that page shows in it stands there whole from the first frame"
      // (`GlassBarItem`).
      inBarItem && const {'appears', 'vanishes'}.contains(what) ||
      // A caret blinks.
      of('_RenderEditableCustomPaint') ||
      // "A jump of the content shows or hides it at once, as UIKit does", as
      // does a bar that comes or goes over content (`GlassContentScroll`), and
      // the indicator ends where the bars leave the content.
      of('RenderGlassScrollEdge') ||
      of('RenderGlassScrollIndicator') ||
      // "A switch each way, as iOS switches the color of a label's text"
      // (`GlassTintDimming`).
      const {'red', 'green', 'blue'}.contains(what) &&
          (item.startsWith('"') ||
              drawn.contains('Glass') ||
              item.startsWith('stroke') && of('_BarItem')) ||
      // The tint of a prominent button too, "dimmed at 0.8 of its alpha" while
      // a presentation is over it.
      (of('_Bodies') ||
              of('RawGlassButton') ||
              drawn.contains('RenderFlatGlass')) &&
          what == 'opacity' &&
          ((jump.from / jump.to - 0.8).abs() < 0.01 ||
              (jump.to / jump.from - 0.8).abs() < 0.01) ||
      // "Which dims at once under a new touch and fades where a finger lifts"
      // (`_PressedFill`).
      drawn.contains('_PressedFill') && fades && what == 'opacity' ||
      // "A touch dims the fill and the label to 0.75 of their alpha at once",
      // "The label also returns at once" (`GlassButton`), and so does the fill
      // of an alert's button, "at pressedFillOpacity of itself while pressed".
      what == 'opacity' &&
          (of('GlassButtonFill') || of('GlassPopUpButtonChevrons')) &&
          (math.min(jump.from, jump.to) / math.max(jump.from, jump.to) - 0.75)
                  .abs() <
              0.01 ||
      what == 'opacity' &&
          of('GlassAlertActionButton') &&
          (math.min(jump.from, jump.to) - 0.4).abs() < 0.01 ||
      // A calendar marks the day that is picked at once, and its arrows show at
      // once whether a month lies there.
      of('_RenderDayCell') && const {'appears', 'vanishes'}.contains(what) ||
      of('GlassDatePickerArrowChevron') && what == 'opacity' ||
      // The handles of a selection go with it at once.
      handle && what == 'vanishes' ||
      // Each stands where the selection ends, between two letters:
      // along the line it steps from one to the next under a
      // finger, and to another word as that is selected.
      handle && const {'left', 'right'}.contains(what) ||
      // "The bottom accessory takes its new place at once as the bar minimizes
      // or expands, as UIKit's does under Prefer Cross-Fade Transitions"
      // (`TabBarMinimizeMotion.crossFades`).
      reduced && of('_Accessory') ||
      // A menu's glass hands one body to another as it opens and closes
      // (`MenuMotion`), which the `menu` tests hold to what was measured.
      of('MenuBackground') ||
      // "UISegmentedControl disables its sliding selection: each segment shows
      // its own, so the selection appears on the new segment" under Reduce
      // Motion (`LensTuning.travelSpring`).
      reduced &&
          (of('GlassSelectorLens') || of('RawGlassSelector')) &&
          of('GlassSegmentedControl') ||
      reduced && of('_SegmentLabel') && what == 'opacity' ||
      // "It goes within two frames of the start and comes back as late", as a
      // tab bar minimizes (`TabBarMinimizeMotion.lensGoneAt`).
      of('GlassSelectorLens') && of('_TabBarNode') && what == 'opacity' ||
      // The platter of a lens that lifts turns into the glass over it
      // (`_LiquidLens`), two frames after the lens sets off: a spring from
      // rest, of which it shows the first 12 points at most. How it goes on
      // the glass shows, which nothing here reads.
      of('_LiquidLens') &&
          fades &&
          (what == 'opacity' ||
              const {'left', 'right'}.contains(what) &&
                  jump.size < 20 * math.max(1, time)) ||
      // "There is no motion" (`RawGlassStepper`).
      of('GlassStepperSign') && what == 'opacity' ||
      // "It appears at full strength, without a fade. A scroll that takes the
      // touch removes it at once" (`ListRowHighlightMotion`).
      (of('GlassHighlightPaint < GlassListRowBody') ||
              drawn.contains('RenderGlassHighlightPaint') &&
                  of('RawGlassListRow')) &&
          const {'appears', 'vanishes', 'opacity'}.contains(what) ||
      // A row held by its grip is lifted at once, and what lies under it shows
      // through its fill, at 0.8 (`RawGlassList`).
      of('_LiftShadow') &&
          of('_ReorderItem') &&
          what == 'opacity' &&
          (jump.from < jump.to ? jump.from / jump.to : jump.to / jump.from) >
              0.79 ||
      // "The row, while it is swiped over the swiped color" (`_SwipedRow`).
      item.startsWith('fill (_RenderSwipedRow') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // Typed text stands there with its placeholder gone.
      (item.contains('(RenderEditable <') ||
              of('_TextFieldLook') ||
              of('_SearchFieldLook') ||
              of('_VisibilityScope') && of('RawGlassTextField')) &&
          const {'appears', 'vanishes'}.contains(what) ||
      // The menu's glass takes over from that of its button, and the ring of
      // the focus around it, and hands both back.
      menu &&
          (drawn.contains('RenderFlatGlass') ||
              drawn.contains('RenderGlassHighlight')) &&
          of('GlassSource') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // So it does from the capsule of a bar that its item stands in, with all
      // that lies in the capsule.
      (menu && of('_BarIslands') || besideMenu) &&
          const {'appears', 'vanishes'}.contains(what) ||
      // A menu marks the row that is chosen at once, on its way out.
      menu &&
          of('GlassMenuCheckmark') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // The chevron of a menu's row turns into that of its card's title, and is
      // drawn anew where the rows no longer scroll: it goes with the words
      // beside it, which are held.
      menu &&
          item.startsWith('stroke') &&
          (of('_KeptReading') || of('_MenuCardHeader')) &&
          const {'appears', 'vanishes'}.contains(what) ||
      // What the button shows fades ahead of the glass, from the first frame of
      // the menu on (`MenuTuning.fadeLead`).
      menu && of('GlassSourceContent') && what == 'opacity' ||
      // "Under Reduce Motion it slides and the source stays in place", which a
      // sheet that hid it before Reduce Motion gives back at once
      // (`SheetMotion`).
      reduced && of('GlassSource') && what == 'appears' ||
      // "The first frame that shows it again shows it as it left, and so does
      // the second for an AnimationController; from then on it is where it
      // would be" (`VisibleTickerMode`).
      seen < 4 && of('_EffectiveTickerMode < _Watched') ||
      // A menu that closes is struck at 1450 points a second and more, and its
      // rows go with it the farther the lower they stand
      // (`MenuTuning.closeKickImpulse`): the frame it is struck in moves the
      // last of seven by 42 points, one of a sixteenth of that by 5, and a long
      // frame has it go on for as long.
      (of('_MenuElement') || of('_KeptReading') || of('_MenuCardHeader')) &&
          fades &&
          const {'left', 'top', 'right', 'bottom'}.contains(what) &&
          jump.size < 50 * math.max(1, time) ||
      // "How a badge appears, changes and leaves is not reproduced"
      // (`GlassBadge`).
      of('GlassBadge') ||
      // A shadow lies under what casts it, and shows as that goes.
      item.startsWith('shadow') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // The bar's titles are gone two frames into its morph into a search.
      of('_TabTitle') ||
      // A title cut to less room or more is other text at its end, and so is
      // the hint of a search field, cut once for the room it comes to rest with
      // (`SearchFieldGrowth`).
      (of('GlassBarTitleNode') || of('_RestingRoom')) && what == ends ||
      // Under a page that covers the screen a zoom draws the page's own ground,
      // which nobody sees, and as the page goes the dim over the page below.
      of('_RenderZoom') && jump.from == 1 ||
      // A number is one line at rest, and digits by themselves as it rolls:
      // along the line it comes apart and together, across it nothing jumps.
      drawn.contains('RenderMotionNumericText') &&
          const {'left', 'right', 'appears', 'vanishes'}.contains(what) ||
      // A calendar's title names another month as its page passes the middle,
      // and its chevron stands behind the name.
      of('GlassDatePickerTitleLabel') && (what == 'left' || what == 'right') ||
      // "The line under a row of a list, which hides while that row or the next
      // one is swiped" (`SwipeLine`).
      of('_RenderRowSeparator') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // Spokes light up one after another, a step at a time.
      of('_RenderSpokes') ||
      // So does the spinner of a refresh, whose spokes lie within 30 points.
      of('_RefreshLook') && (jump.to - jump.from).abs() < 30 ||
      // "A page change is instant, as UIKit's is" (`PageControlMotion`).
      of('GlassPageControlIndicators') && what == 'opacity' ||
      // "Under Reduce Motion it switches at once" (`PartPresence`), and "that
      // the sliding island stays opaque" as it slides out from its neighbour
      // (`GlassIslandAppearance.reduced`).
      reduced && (of('GlassBarTitleNode') || of('_IslandContent')) ||
      // "The sliding island stays opaque": it comes out of its neighbour at
      // full size, from under it, where the two are one glass
      // (`GlassIslandAppearance.reduced`).
      reduced &&
          of('_Bodies') &&
          const {'appears', 'vanishes'}.contains(what) ||
      // "An island that grows out of a neighbour comes out of its glass: its
      // own is whole from the first frame" (`GlassContainer`).
      what == 'appears' &&
          inGlass &&
          drawn.contains('Glass') &&
          (of('_IslandBox') || of('_Bodies')) ||
      // "An island turned to leave while it is still in its neighbour for the
      // stagger snaps to its full state", as does one that still materializes
      // (`GlassContainer`).
      of('_Bodies') &&
          !of('_BarIslands') &&
          what == 'opacity' &&
          jump.to > jump.from ||
      // "Under Reduce Motion it stands there at once" (`RawGlassPopover`): on
      // another side or as large as other content. It has no scale there, which
      // one on its way as the setting is switched keeps from where it set out.
      reduced && of('RawGlassPopover') && !scaled ||
      reduced && of('GlassAlertActionButton');
}
