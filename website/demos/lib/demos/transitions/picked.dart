import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Covers({super.key}) extends StatefulWidget {
  @override
  State<Covers> createState() => _CoversState();
}

class _CoversState() extends State<Covers> {
  static const _photos = [
    Photo.dunes,
    Photo.coast,
    Photo.aurora,
    Photo.bloom,
    Photo.alpine,
  ];

  Photo? _picked;

  void _pick(Photo photo) =>
      setState(() => _picked = _picked == photo ? null : photo);

  // #docregion look
  Widget _cover(Photo photo) => GestureDetector(
    onTap: () => _pick(photo),
    child: MotionPosed(
      pose: switch (_picked) {
        null => MotionPose.identity,
        final picked when picked == photo => const MotionPose(
          offset: Offset(0, -16),
          scale: 1.18,
          rotation: -0.07,
        ),
        _ => const MotionPose(scale: 0.88, opacity: 0.5),
      },
      animation: Spring.bouncy,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image(
          image: photo.image,
          width: 72,
          height: 96,
          fit: BoxFit.cover,
        ),
      ),
    ),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [for (final photo in _photos) _cover(photo)],
  );
}
// #enddocregion

const demo = Demo(child: Covers(), height: 300, zoom: 1.5, narrowest: 460);
