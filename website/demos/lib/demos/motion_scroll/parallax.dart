import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Postcards({super.key}) extends StatelessWidget {
  static const _photos = [
    Photo.coast,
    Photo.alpine,
    Photo.bloom,
    Photo.dunes,
    Photo.aurora,
    Photo.city,
  ];

  // #docregion look
  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.all(20),
    itemCount: _photos.length,
    separatorBuilder: (context, i) => const SizedBox(width: 16),
    itemBuilder: (context, i) => ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        width: 204,
        child: OverflowBox(
          maxWidth: 620,
          child: MotionScrollPosed(
            poseAt: (place) => MotionPose(
              offset: place.along(-110 * place.center),
            ),
            child: Image(
              image: _photos[i].image,
              width: 620,
              height: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    ),
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(
  child: Postcards(),
  height: 380,
  padding: EdgeInsets.symmetric(vertical: 10),
);
