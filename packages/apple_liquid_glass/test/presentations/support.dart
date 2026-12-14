import 'dart:async';
import 'dart:ui' show SemanticsAction, SemanticsRole, Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// An app whose home holds an opener: a focusable box with [opener] as its
/// node, that overlays are shown from and that focus returns to.
Widget overlayApp(
  GlobalKey<NavigatorState> navigator, {
  required FocusNode opener,
  TextDirection direction = TextDirection.ltr,
}) => GlassTestApp(
  navigatorKey: navigator,
  textDirection: direction,
  home: ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Center(
      child: Focus(
        focusNode: opener,
        child: const SizedBox(width: 80, height: 40, child: Text('Opener')),
      ),
    ),
  ),
);

/// An iPad window of [size] at 2x with the safe area of
/// [GlassTestWindows.iPadPro11], on a display as large.
GlassTestWindow iPadWindow(Size size) => GlassTestWindow(
  'iPad window ${size.width.round()} x ${size.height.round()}',
  size: size,
  padding: GlassTestWindows.iPadPro11.padding,
  devicePixelRatio: 2,
);

/// A Mac window of 800 by 600 points at 2x, where a mouse shows tooltips.
const macWindow = GlassTestWindow(
  'Mac window 800 x 600',
  size: Size(800, 600),
  devicePixelRatio: 2,
);

/// The window the toast tests lay out: 400 by 800 points at 1x under a 50
/// point status bar.
const toastWindow = GlassTestWindow(
  '400 x 800 at 1x',
  size: Size(400, 800),
  padding: EdgeInsets.only(top: 50),
  devicePixelRatio: 1,
);

/// Reads [MotionClock]'s engine time from [tester]'s clock until the test
/// ends, so motion that starts between frames starts at the test's time.
void motionOnTestClock(WidgetTester tester) {
  MotionClock.debugEngineNow = () =>
      Duration(microseconds: tester.binding.clock.now().microsecondsSinceEpoch);
  addTearDown(() => MotionClock.debugEngineNow = null);
}

/// A window of [size] at 3x with the safe area of [GlassTestWindows.iPhone],
/// as the popover tests lay out each screen they present on.
GlassTestWindow screenWindow(Size size) => GlassTestWindow(
  '${size.width.round()} x ${size.height.round()}',
  size: size,
  padding: GlassTestWindows.iPhone.padding,
);

/// The key of [sheetContent], by which the sheet helpers find a sheet.
const sheetContentKey = Key('content');

/// A sheet's content that fills the sheet.
Widget sheetContent(BuildContext context) =>
    const SizedBox.expand(key: sheetContentKey, child: Text('sheet'));

/// The rect of the content keyed [sheetContentKey].
Rect sheetRect(WidgetTester tester) =>
    tester.getRect(find.byKey(sheetContentKey));

/// The sheet around the content keyed [sheetContentKey].
GlassSheet sheetOf(WidgetTester tester) =>
    GlassSheet.of(tester.element(find.byKey(sheetContentKey)));

/// The motion of the one sheet shown.
SheetMotion sheetMotion(WidgetTester tester) =>
    tester.widget<RawGlassSheet>(find.byType(RawGlassSheet)).motion;

/// The color of the page under [presentSheet]'s opener.
const sheetPageColor = Color(0xFFF2F2F7);

/// Pumps a page of [sheetPageColor] whose `present` text, 80 points down,
/// calls [show], and a `page` text below it that calls [onPageTap]; then
/// taps `present` and, if [settle], waits for the motion to rest.
Future<void> presentSheet(
  WidgetTester tester,
  FutureOr<Object?> Function(BuildContext context) show, {
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  GlassThemeData theme = const GlassThemeData(),
  GlassKeyboardReader? keyboardReader,
  VoidCallback? onPageTap,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    GlassTestApp(
      traits: traits,
      theme: theme,
      keyboardReader: keyboardReader,
      home: sheetOpener(show, onPageTap: onPageTap),
    ),
  );
  await tester.tap(find.text('present'));
  if (settle) await tester.settleMotion();
}

/// [presentSheet]'s page, for an app a test builds itself.
Widget sheetOpener(
  FutureOr<Object?> Function(BuildContext context) show, {
  VoidCallback? onPageTap,
}) => Builder(
  builder: (context) => ColoredBox(
    color: sheetPageColor,
    child: Column(
      children: [
        const SizedBox(height: 80),
        GestureDetector(
          onTap: () => unawaited(Future.value(show(context))),
          child: const Text('present'),
        ),
        const SizedBox(height: 20),
        GestureDetector(onTap: onPageTap, child: const Text('page')),
      ],
    ),
  ),
);

/// Whether [element] shows: no hidden [MotionVisibility] lies above it.
bool isShown(Element element) {
  var shown = true;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is MotionVisibility && !widget.visible.value) shown = false;
    return shown;
  });
  return shown;
}

/// The opacity of the black dim a presentation lays over the page.
double pageDim(WidgetTester tester) => tester
    .widget<MotionTransition>(
      find
          .ancestor(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is ColoredBox &&
                  widget.color == const Color(0xFF000000),
            ),
            matching: find.byType(MotionTransition),
          )
          .first,
    )
    .opacity!
    .value;

/// Whether the semantics node labelled [label] has the input focus.
bool isFocusedLabel(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.bySemanticsLabel(label))
        .getSemanticsData()
        .flagsCollection
        .isFocused ==
    Tristate.isTrue;

/// Sends [key] down and up, then pumps two frames.
Future<void> pressKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await tester.pump(glassPumpStep);
}

/// Sends Android's back gesture message [method] at [progress].
Future<void> backGesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
}) async {
  final message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, <String, Object?>{
      'touchOffset': const <double>[5, 300],
      'progress': progress,
      'swipeEdge': 0,
    }),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    message,
    (_) {},
  );
}

/// Runs a back gesture to [progress] and leaves it there, frames pumped
/// between its updates.
Future<void> backTo(WidgetTester tester, double progress) async {
  await backGesture(tester, 'startBackGesture');
  await tester.pump(glassPumpStep);
  for (final p in [progress / 2, progress]) {
    await backGesture(tester, 'updateBackGestureProgress', progress: p);
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
  }
}

/// The semantics node of the route an overlay opened: the one that scopes
/// a route and has [role].
SemanticsNode routeNode(WidgetTester tester, SemanticsRole role) {
  SemanticsNode? found;
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.scopesRoute && data.role == role) {
      found = node;
      return false;
    }
    node.visitChildren(visit);
    return found == null;
  }

  visit(_root(tester));
  if (found == null) throw TestFailure('no route has the role $role');
  return found!;
}

/// The label of the semantics node that has the input focus, or null.
String? focusedLabel(WidgetTester tester) {
  String? found;
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isFocused == Tristate.isTrue) {
      found = data.label;
      return false;
    }
    node.visitChildren(visit);
    return found == null;
  }

  visit(_root(tester));
  return found;
}

SemanticsNode _root(WidgetTester tester) =>
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;

/// Performs [action] on the semantics node [finder] finds.
void perform(WidgetTester tester, Finder finder, SemanticsAction action) {
  final node = tester.getSemantics(finder);
  node.owner!.performAction(node.id, action);
}
