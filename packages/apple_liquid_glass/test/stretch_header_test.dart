import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The header of the page scaffold page's sample: a sliver of Flutter's that
/// takes the room a pull opens above the content.
final class const _Photo({required final double extent})
    extends SliverPersistentHeaderDelegate {
  @override
  double get maxExtent => extent;

  @override
  double get minExtent => extent;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand(
        key: Key('photo'),
        child: ColoredBox(color: Color(0xFF336699)),
      );

  @override
  bool shouldRebuild(_Photo oldDelegate) => extent != oldDelegate.extent;
}

void main() {
  testWidgets('a photo header in a page runs under its bar and grows as the '
      'list is pulled down, its top on the screen', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Coast')),
          child: CustomScrollView(
            slivers: [
              const SliverPersistentHeader(delegate: _Photo(extent: 300)),
              GlassSliverListSection(
                itemCount: 30,
                itemBuilder: (context, i) => GlassListRow(title: Text('$i')),
              ),
            ],
          ),
        ),
      ),
    );
    Rect photo() => tester.getRect(find.byKey(const Key('photo')));
    expect(photo().top, 0);
    expect(photo().height, 300);
    final finger = await tester.startGesture(const Offset(200, 500));
    await finger.moveBy(const Offset(0, 40));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
    }
    expect(photo().top, 0);
    expect(photo().height, greaterThan(360));
    await finger.up();
    await tester.pumpAndSettle();
    expect(photo().height, 300);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
