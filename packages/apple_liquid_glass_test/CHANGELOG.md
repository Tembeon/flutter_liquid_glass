## 1.0.0-dev.1

- `GlassTester` on `WidgetTester`: `settleMotion`, `toggleGlassSwitch`, `stepGlassStepper`,
  `setGlassSlider`, `selectGlassSegment`, `selectGlassPage`, `selectGlassWheelRow`,
  `selectGlassDate`, `enterGlassText`, `clearGlassField`, `swipeGlassRow`,
  `pickGlassSwipeAction`, `tapGlassBarItem`, `selectGlassTab`, `toggleGlassSidebar`,
  `scrollGlassContent`, `pullGlassRefresh`, `pickGlassMenuItem`, `openGlassContextMenu`,
  `pickGlassContextMenuItem`, `pickGlassAlertAction`, `dismissGlassPresentation`,
  `dismissGlassToast`, `selectGlassSheetDetent`.
- `GlassFinders` on `CommonFinders`: `find.glassBarItem(key)`, `find.glassTab(tab)`,
  `find.glassListRow(row)`.
- `GlassSemanticsFinders` on `CommonSemanticsFinders`: `find.semantics.glassMenuItem(title)`.
- `GlassTestScope`: a `GlassScope` on the flat renderer for goldens.
- `MotionClockTester` on `WidgetTester`: `runMotionClock`, `expectOnMotionClock` and
  `drawnFromMotion`, for a tree on a `ManualMotionClock` (re-exported).
