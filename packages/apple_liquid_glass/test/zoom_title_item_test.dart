import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched.dart'
    show RenderMatched;
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show ZoomSourceLook;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page or a sheet that zooms out of the title item of a bar, whose face and
// name it shares with the page.

const _step = Duration(milliseconds: 16);

Widget _part(String id, Widget child) => Matched(id: id, child: child);

Widget _face(double side) => _part(
  'face',
  SizedBox.square(
    dimension: side,
    child: const ColoredBox(color: Color(0xFFD0402B)),
  ),
);

Widget _home(MotionSource source, String name, GlassTitleItemWidth width) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Chat'),
        titleItem: GlassBarButton(
          zoomSource: source,
          semanticLabel: 'Contact',
          onPressed: () {},
          label: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              _face(30),
              Flexible(
                child: _part(
                  'name',
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
        titleItemWidth: width,
      ),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );

Widget _contact(BuildContext _) => ColoredBox(
  key: const Key('page'),
  color: const Color(0xFFFFFFFF),
  child: Align(
    alignment: const Alignment(0, -0.6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [_face(120), _part('name', const Text('Name'))],
    ),
  ),
);

enum _Side() {
  bar,
  look,
  page,
}

/// Where each part of [side] is drawn, by its id; one that draws nothing is
/// left out.
Map<String, Rect> _parts(_Side side) {
  final parts = <String, Rect>{};
  for (final element in find.byType(Matched, skipOffstage: false).evaluate()) {
    final Matched(:id) = element.widget as Matched;
    if (id is! String || _sideOf(element) != side) continue;
    final box = element.renderObject! as RenderMatched;
    if (box.absent) continue;
    parts[id] = box.debugPresented?.rect ?? box.restGeometry().rect;
  }
  return parts;
}

_Side _sideOf(Element part) {
  var side = _Side.bar;
  part.visitAncestorElements((element) {
    if (element.widget is ZoomSourceLook) side = _Side.look;
    if (element.widget.key == const Key('page')) side = _Side.page;
    return side == _Side.bar;
  });
  return side;
}

Matcher _at(Map<String, Rect> parts) => equals({
  for (final MapEntry(:key, :value) in parts.entries)
    key: rectMoreOrLessEquals(value, epsilon: 0.01),
});

void main() {
  for (final sheet in [false, true]) {
    for (final direction in TextDirection.values) {
      for (final (what, name, width) in [
        ('as wide as its name', 'Anna', const GlassTitleItemWidth.fitted()),
        (
          'that cuts its name',
          'Persian buttercups in pots',
          const GlassTitleItemWidth.fitted(max: 216),
        ),
        ('that fills the bar', 'Anna', const GlassTitleItemWidth.fill()),
      ]) {
        testWidgets(
          'a ${sheet ? 'sheet' : 'page'} zooms out of a title item $what and '
          'back with the face and the name in it, ${direction.name}',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final source = MotionSource();
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              GlassTestApp(
                navigatorKey: navigator,
                textDirection: direction,
                home: _home(source, name, width),
              ),
            );
            await tester.settleMotion();
            final rest = _parts(_Side.bar);
            expect(rest.keys, {'face', 'name'});

            navigator.currentState!
                .push(
                  sheet
                      ? glassSheetRoute<void>(
                          context: navigator.currentContext!,
                          source: source,
                          builder: _contact,
                        )
                      : GlassPageRoute<void>(source: source, builder: _contact),
                )
                .ignore();
            await tester.pump();
            expect(_parts(_Side.look), _at(rest));
            for (var frame = 0; frame < 30; frame++) {
              await tester.pump(_step);
              expect(
                _parts(_Side.look),
                _at(_parts(_Side.page)),
                reason: 'frame $frame in',
              );
            }
            await tester.settleMotion();

            navigator.currentState!.pop();
            await tester.pump();
            // The look takes its size as it comes over the page.
            await tester.pump(_step);
            for (var frame = 1; ; frame++) {
              await tester.pump(_step);
              final page = _parts(_Side.page);
              if (!find.byKey(const Key('page')).tryEvaluate()) break;
              expect(page.keys, {'face', 'name'}, reason: 'frame $frame back');
              expect(
                _parts(_Side.look),
                _at(page),
                reason: 'frame $frame back',
              );
            }
            expect(_parts(_Side.bar), _at(rest));
          },
        );
      }
    }
  }
}
