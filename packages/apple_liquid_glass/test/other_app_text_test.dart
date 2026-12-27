import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _plain = 'Plain text';

final _apps = <String, Widget Function(Widget page)>{
  'a MaterialApp': (page) => MaterialApp(
    theme: ThemeData(fontFamily: 'AppFont'),
    builder: (context, child) => GlassScope(child: child!),
    home: page,
  ),
  'a Scaffold': (page) => MaterialApp(
    theme: ThemeData(fontFamily: 'AppFont'),
    builder: (context, child) => GlassScope(child: child!),
    home: Scaffold(body: page),
  ),
  'a CupertinoApp': (page) => CupertinoApp(
    builder: (context, child) => GlassScope(child: child!),
    home: CupertinoPageScaffold(child: page),
  ),
};

void main() {
  for (final MapEntry(key: name, value: app) in _apps.entries) {
    testWidgets(
      'glass in $name writes its labels as in a GlassApp',
      (tester) async {
        final own = await _styles(tester, GlassApp(home: _page));
        final there = await _styles(tester, app(_page));
        if (name == 'a Scaffold') {
          own.remove(_plain);
          expect(there.remove(_plain)!.fontFamily, 'AppFont');
        }
        expect(there, own);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );
  }

  testWidgets('text of a role wears the color and the shadows of the photo it '
      'stands on, and nothing else', (tester) async {
    const shadows = [Shadow(blurRadius: 8)];
    await tester.pumpWidget(
      GlassApp(
        home: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            shadows: shadows,
            fontFamily: 'AppFont',
            letterSpacing: 4,
          ),
          child: const GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Text('Over a photo'),
          ),
        ),
      ),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text('Over a photo'))
        .text
        .style!;
    expect(style.color, const Color(0xFFFFFFFF));
    expect(style.shadows, shadows);
    expect(style.fontFamily, isNot('AppFont'));
    expect(style.letterSpacing, isNot(4));
  });
}

final Widget _page = Center(
  child: Column(
    children: [
      const Text(_plain),
      const GlassDefaultTextStyle(
        role: GlassTextRole.headline,
        style: TextStyle(color: Color(0xFF3478F6)),
        child: Text('A role'),
      ),
      GlassButton(onPressed: () {}, child: const Text('Button')),
      const GlassBadge.text('Badge'),
      GlassSegmentedControl<int>(
        value: 0,
        onChanged: (_) {},
        segments: const [
          GlassSegment(value: 0, label: Text('Day')),
          GlassSegment(value: 1, label: Text('Week')),
        ],
      ),
      const GlassListSection(
        header: Text('Header'),
        footer: Text('Footer'),
        children: [
          GlassListRow(title: Text('Title'), subtitle: Text('Subtitle')),
        ],
      ),
      GlassPicker(
        columns: [
          GlassPickerColumn(
            titles: const ['Row'],
            value: 0,
            onChanged: (_) {},
          ),
        ],
      ),
    ],
  ),
);

Future<Map<String, TextStyle>> _styles(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(app);
  await tester.pump(const Duration(seconds: 1));
  return {
    for (final paragraph
        in tester.allRenderObjects.whereType<RenderParagraph>())
      paragraph.text.toPlainText(): paragraph.text.style!.copyWith(
        inherit: true,
        debugLabel: '',
      ),
  };
}
