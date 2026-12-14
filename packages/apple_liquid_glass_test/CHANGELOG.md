## 1.0.0-dev.1

- `GlassTester` on `WidgetTester`: `settleMotion`, `toggleGlassSwitch`, `stepGlassStepper`,
  `setGlassSlider`, `selectGlassSegment`, `selectGlassSelectorItem`, `selectGlassPage`, `selectGlassWheelRow`,
  `selectGlassDate`, `enterGlassText`, `submitGlassText`, `clearGlassField`, `raiseGlassLoupe`,
  `swipeGlassRow`, `pickGlassSwipeAction`, `closeGlassSwipeActions`, `deleteGlassRow`,
  `insertGlassRow`, `selectGlassRow`, `reorderGlassRow`, `toggleGlassOutlineRow`,
  `tapGlassRowDetail`, `tapGlassBarItem`, `popGlassPage`, `swipeGlassPageBack`,
  `startGlassPageBackSwipe`, `openGlassSearch`, `closeGlassSearch`, `selectGlassTab`,
  `toggleGlassSidebar`, `scrollGlassContent`, `pullGlassRefresh`, `pickGlassMenuItem`,
  `openGlassContextMenu`, `pickGlassContextMenuItem`, `pickGlassAlertAction`,
  `dismissGlassPresentation`, `dismissGlassToast`, `selectGlassSheetDetent`, `showGlassTooltip`;
  `glassPumpStep`, the step of its pumps.
- `GlassFinders` on `CommonFinders`: `find.glassBarItem(key)`, `find.glassTab(tab)`,
  `find.glassListRow(row)`.
- `GlassSemanticsFinders` on `CommonSemanticsFinders`: `find.semantics.glassMenuItem(title)`.
- `MotionClockTester` on `WidgetTester`: `runMotionClock`, `expectOnMotionClock` and
  `drawnClocks`, for a tree on a `ManualMotionClock` (re-exported).
- `GlassContainerProbing` on `WidgetTester`: `probeGlassContainer`, a `GlassContainerProbe` of
  `GlassContainerBody` values of each `GlassContainerBodyKind`.
- `GlassTestScope`: a `GlassScope` on the flat renderer for goldens.
