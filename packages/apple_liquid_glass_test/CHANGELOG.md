## 1.0.0-beta.1

- `GlassTester` on `WidgetTester`: `settleMotion`, `toggleGlassSwitch`, `stepGlassStepper`,
  `setGlassSlider`, `selectGlassSegment`, `selectGlassSelectorItem`, `selectGlassPage`, `selectGlassWheelRow`,
  `selectGlassDate`, `enterGlassText`, `submitGlassText`, `clearGlassField`, `raiseGlassLoupe`,
  `swipeGlassRow`, `pickGlassSwipeAction`, `closeGlassSwipeActions`, `deleteGlassRow`,
  `insertGlassRow`, `selectGlassRow`, `reorderGlassRow`, `toggleGlassOutlineRow`,
  `liftGlassItem`, `dragGlassItem`, `tapGlassRowDetail`, `tapGlassBarItem`, `popGlassPage`, `swipeGlassPageBack`,
  `startGlassPageBackSwipe`, `openGlassSearch`, `closeGlassSearch`, `selectGlassTab`,
  `toggleGlassTabGroup`, `toggleGlassSidebar`, `scrollGlassContent`, `scrollGlassTo`, `pullGlassRefresh`, `pickGlassMenuItem`,
  `openGlassContextMenu`, `pickGlassContextMenuItem`, `pickGlassAlertAction`,
  `dismissGlassPresentation`, `dismissGlassToast`, `selectGlassSheetDetent`, `dragGlassSheet`,
  `dragGlassSheetAway`, `flingGlassSheet`, `dragGlassZoomClosed`, `closeGlassFullScreen`,
  `holdAndSlideGlassMenu`, `pickGlassIndexTitle`, `showGlassTooltip`;
  `glassPumpStep`, the step of its pumps; `pumpMotionFrames`, a count of frames;
  `expectGlassGolden`, a golden of a widget once its glass has loaded and its motion rested;
  `glassPointer`, the pointer the actions use, a finger or a mouse. An action on a control that is
  disabled, covered or scrolled away fails, and says which it is, and one on a tab or a bar item
  that does not show names those that do.
- `raiseGlassKeyboard` and `lowerGlassKeyboard` ease the inset of the view frame by frame, as a device
  does, so a caret under the keyboard scrolls into view in a test too.
- `setUpGlassGoldens`: the fonts, glass, clock, window and locale of a file of goldens in one line.
- `GlassFrameWorkTester` on `WidgetTester`: `expectFramesRest`, which fails a screen that keeps
  drawing with nothing moving on it, and `watchFrameWork`, the widgets built and the layers
  painted again in a stretch of frames, as a `GlassFrameWork`.
- `GlassContinuityProbe`: reads what each frame draws and names what jumped, as a `GlassJump`:
  the frame, the widget, the value and how far; `cuts` says what the app cuts on purpose. It follows
  islands that run together one by one, on flat glass too.
- `GlassCostTester` on `WidgetTester`: `watchGlassCost`, the passes and reads the glass of a stretch
  of frames takes of the GPU, as a `GlassCost`.
- `GlassFinders` on `CommonFinders`: `find.glassBarItem(keyOrTitle)`, `find.glassTab(idOrTitle)`,
  `find.glassTabGroup(idOrTitle)`, `find.glassListRow(row)`, `find.glassSidebarButton()`.
- `GlassSemanticsFinders` on `CommonSemanticsFinders`: `find.semantics.glassMenuItem(title)`.
- `MotionClockTester` on `WidgetTester`: `runMotionClock`, `expectOnMotionClock` and
  `drawnClocks`, for a tree on a `ManualMotionClock` (re-exported).
- `GlassContainerProbing` on `WidgetTester`: `probeGlassContainer` and `probeGlassContainers`, a
  `GlassContainerProbe` of `GlassContainerBody` values of each `GlassContainerBodyKind`.
- `GlassTestScope`: a `GlassScope` on the flat renderer for goldens; `GlassTestApp`, the shell a
  test pumps a screen in.
- `GlassTestWindow` and `GlassTestWindows`: the windows of an iPhone, an iPhone Duo and an iPad,
  with the time and the camera that cover a Duo's, whose bars stand in its column; `selectGlassTab`
  and `openGlassSearch` find the tabs there too.
- `GlassTestKeyboard` and `GlassKeyboardTester`: `raiseGlassKeyboard`, `dragGlassKeyboard`,
  `lowerGlassKeyboard`, `setGlassKeyboardInset`.
- `GlassAccessibilitySetting` and `GlassAccessibilitySettings`: Dynamic Type sizes and traits.
- An agent skill for widget tests (`dart run skills@ get`).
