import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const DunesPage({super.key}) extends StatelessWidget {
  static const _days = [
    ('Merzouga', 'Arrive before the heat'),
    ('First camp', 'Three hours by camel'),
    ('The high dune', 'Up at five for the light'),
    ('Second camp', 'Bread baked in the sand'),
    ('Hassilabied', 'A shower at last'),
    ('Back over the pass', 'Eight hours, two stops'),
  ];

  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Erg Chebbi')),
      child: GlassContentScroll(
        edgeEffects: const GlassScrollEdgeEffects(
          top: GlassScrollEdgeEffect.soft,
        ),
        child: CustomScrollView(
          slivers: [
            const SliverPersistentHeader(delegate: StretchingPhoto()),
            GlassSliverListSection(
              itemCount: _days.length,
              itemBuilder: (context, i) => GlassListRow(
                title: Text(_days[i].$1),
                subtitle: Text(_days[i].$2),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// #docregion look
class const StretchingPhoto() extends SliverPersistentHeaderDelegate {
  @override
  double get maxExtent => 340;

  @override
  double get minExtent => 340;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      SizedBox.expand(
        child: Image(image: Photo.dunes.image, fit: BoxFit.cover),
      );

  @override
  bool shouldRebuild(StretchingPhoto oldDelegate) => false;
}
// #enddocregion look
// #enddocregion

const demo = Demo(child: DunesPage(), frame: DemoFrame.phone);
