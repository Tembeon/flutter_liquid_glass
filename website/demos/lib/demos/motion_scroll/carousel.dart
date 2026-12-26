import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Records({super.key}) extends StatefulWidget {
  @override
  State<Records> createState() => _RecordsState();
}

class _RecordsState() extends State<Records> {
  static const _photos = [
    Photo.dunes,
    Photo.bloom,
    Photo.coast,
    Photo.aurora,
    Photo.alpine,
    Photo.city,
  ];

  final _pages = PageController(viewportFraction: 0.3, initialPage: 1);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  // #docregion look
  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _pages,
    itemCount: _photos.length,
    itemBuilder: (context, i) => MotionScrollPosed(
      poseAt: (place) => MotionPose(
        scale: 1 - 0.38 * place.away,
        rotation: 0.16 * place.center,
        opacity: 1 - 0.6 * place.away,
      ),
      child: _Cover(_photos[i]),
    ),
  );
  // #enddocregion look
}
// #enddocregion

class const _Cover(final Photo photo) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Image(
        image: photo.image,
        width: 210,
        height: 270,
        fit: BoxFit.cover,
      ),
    ),
  );
}

const demo = Demo(
  child: Records(),
  height: 380,
  narrowest: 700,
  padding: EdgeInsets.zero,
);
