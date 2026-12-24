import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A widget of the app's, given to a glass widget; its state is counted.
class const _App() extends StatefulWidget {
  static int made = 0;

  @override
  State<_App> createState() => _AppState();
}

class _AppState() extends State<_App> {
  @override
  void initState() {
    super.initState();
    _App.made++;
  }

  @override
  Widget build(BuildContext context) => const Text('app');
}

class const _Opener(final void Function(BuildContext context) show)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: GlassButton(
      onPressed: () => show(context),
      child: const Text('open'),
    ),
  );
}

/// A widget that takes the app's own widgets, and styles that change what
/// it lays around them.
typedef _Case = ({
  Widget home,
  List<GlassStyle<Object>> styles,
  bool opens,
});

const _red = Color(0xFFFF0000);
const _reds = WidgetStatePropertyAll<Color?>(_red);
const _text = TextStyle(fontSize: 20);
const _texts = WidgetStatePropertyAll<TextStyle?>(_text);

final _cases = <String, _Case>{
  'sheet': (
    home: _Opener(
      (context) =>
          showGlassSheet<void>(context: context, builder: (_) => const _App()),
    ),
    styles: const [GlassSheetStyle(textStyle: _text)],
    opens: true,
  ),
  'popover': (
    home: _Opener(
      (context) => showGlassPopover<void>(
        context: context,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(100, 100, 40, 40)),
        adaptation: GlassPopoverAdaptation.none,
        builder: (_) => const _App(),
      ),
    ),
    styles: const [
      GlassPopoverStyle(
        textStyle: _text,
        backgroundColor: _red,
        margin: EdgeInsets.all(9),
      ),
    ],
    opens: true,
  ),
  for (final border in GlassTextFieldBorderStyle.values)
    'text field, ${border.name}': (
      home: const Center(
        child: GlassTextField(prefix: _App(), suffix: _App()),
      ),
      styles: [
        GlassTextFieldStyle(borderStyle: border, backgroundColor: _reds),
      ],
      opens: false,
    ),
  'button': (
    home: Center(
      child: GlassButton(onPressed: () {}, child: const _App()),
    ),
    styles: const [
      GlassButtonStyle(
        backgroundColor: _reds,
        foregroundColor: _reds,
        textStyle: _texts,
      ),
    ],
    opens: false,
  ),
  'list': (
    home: const Center(
      child: GlassListSection(
        header: _App(),
        footer: _App(),
        children: [
          GlassListRow(
            title: _App(),
            subtitle: _App(),
            detail: _App(),
            leading: _App(),
          ),
          GlassListRow(child: _App()),
        ],
      ),
    ),
    styles: const [
      GlassListStyle(
        backgroundColor: _reds,
        titleTextStyle: _text,
        headerTextStyle: _text,
        contentPadding: EdgeInsets.all(9),
        separatorIndent: 3,
      ),
    ],
    opens: false,
  ),
  'swipe actions': (
    home: Center(
      child: GlassSwipeActions(
        trailing: [GlassSwipeAction(title: 'More', onPressed: () {})],
        child: const _App(),
      ),
    ),
    styles: const [
      GlassSwipeActionsStyle(swipedColor: _red, revealColor: _red),
    ],
    opens: false,
  ),
  'segments': (
    home: Center(
      child: GlassSegmentedControl<int>(
        groupValue: 0,
        onChanged: (_) {},
        segments: const [
          GlassSegment(value: 0, label: _App()),
          GlassSegment(value: 1, label: _App()),
        ],
      ),
    ),
    styles: const [
      GlassSegmentedControlStyle(foregroundColor: _reds, textStyle: _texts),
    ],
    opens: false,
  ),
  'toast': (
    home: const Center(
      child: GlassToast(title: _App(), subtitle: _App(), action: _App()),
    ),
    styles: const [
      GlassToastStyle(backgroundColor: _red, titleTextStyle: _text),
    ],
    opens: false,
  ),
  'page with bars': (
    home: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(
        title: _App(),
        largeTitle: _App(),
      ),
      toolbar: GlassToolbar(
        items: [GlassBarItem(label: const _App(), onPressed: () {})],
      ),
      child: const _App(),
    ),
    styles: const [
      GlassNavigationBarStyle(brightness: .dark, backgroundColor: _red),
      GlassToolbarStyle(brightness: .dark),
    ],
    opens: false,
  ),
  'split view': (
    home: const GlassSplitView(primary: _App(), secondary: _App()),
    styles: const [GlassSplitViewStyle(primaryBackgroundColor: _red)],
    opens: false,
  ),
  'tabs': (
    home: GlassTabScaffold(
      sidebarHeader: const _App(),
      tabs: [
        for (final id in ['a', 'b'])
          GlassTab(
            id: id,
            icon: const _App(),
            label: Text(id),
            builder: (_) => const _App(),
          ),
      ],
    ),
    styles: const [
      GlassTabBarStyle(backgroundColor: _reds, textStyle: _texts),
      GlassTabSidebarStyle(backgroundColor: _red, separatorColor: _red),
    ],
    opens: false,
  ),
};

void main() {
  for (final MapEntry(key: name, value: (:home, :styles, :opens))
      in _cases.entries) {
    for (final window in [
      GlassTestWindows.iPhone,
      GlassTestWindows.iPadPro11,
    ]) {
      testWidgets("the app's widgets keep their state as a style or a label "
          'color comes and goes around them: $name, ${window.name}', (
        tester,
      ) async {
        window.apply(tester);
        final theme = ValueNotifier(const GlassThemeData());
        addTearDown(theme.dispose);
        Widget themed(Widget child) => ValueListenableBuilder(
          valueListenable: theme,
          builder: (context, data, child) =>
              GlassTheme(data: data, child: child!),
          child: child,
        );
        // What is presented follows the themes above its navigator.
        await tester.pumpWidget(
          opens
              ? GlassTestApp(
                  builder: (context, child) => themed(child!),
                  home: home,
                )
              : GlassTestApp(home: themed(home)),
        );
        if (opens) await tester.tap(find.text('open'));
        await tester.settleMotion();
        final made = _App.made;
        for (final data in [
          GlassThemeData(styles: styles),
          const GlassThemeData(),
          const GlassThemeData(colorScheme: GlassColorScheme(label: _red)),
          const GlassThemeData(fontFamily: 'Other'),
          const GlassThemeData(),
        ]) {
          theme.value = data;
          await tester.settleMotion();
          expect(_App.made, made, reason: '$data');
        }
      });
    }
  }

  testWidgets('a page covered by another keeps its bars readable as its '
      'theme starts to set a label color', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final theme = ValueNotifier(const GlassThemeData());
    addTearDown(theme.dispose);
    const page = GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text('Bar')),
      child: Center(child: Text('Body')),
    );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) => ValueListenableBuilder(
          valueListenable: theme,
          builder: (context, data, child) =>
              GlassTheme(data: data, child: child!),
          child: child,
        ),
        home: page,
      ),
    );
    navigator.currentState!
        .push(
          GlassPageRoute<void>(builder: (_) => page),
        )
        .ignore();
    await tester.settleMotion();
    theme.value = const GlassThemeData(
      colorScheme: GlassColorScheme(label: _red),
    );
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    // The title and the back button.
    expect(find.semantics.byLabel('Bar').evaluate(), hasLength(2));
    expect(find.semantics.byLabel('Body').evaluate(), hasLength(1));
  });
}
