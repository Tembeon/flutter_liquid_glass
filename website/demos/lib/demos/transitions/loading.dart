import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Place({super.key}) extends StatefulWidget {
  @override
  State<Place> createState() => _PlaceState();
}

class _PlaceState() extends State<Place> {
  var _loaded = false;

  // #docregion look
  static const _pulse = MotionKeyframes(
    duration: 0.8,
    autoreverses: true,
    curve: Curves.easeInOut,
    stops: [
      KeyframeStop(0, MotionPose.identity),
      KeyframeStop(1, MotionPose(opacity: 0.4)),
    ],
  );

  Widget _card() => MotionContentTransition(
    child: _loaded
        ? const _Details(key: ValueKey('details'))
        : const MotionIdle(
            key: ValueKey('placeholder'),
            keyframes: _pulse,
            child: _Placeholder(),
          ),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _loaded = !_loaded),
    child: _card(),
  );
}
// #enddocregion

class const _Line({
  required final Widget photo,
  required final List<Widget> text,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Row(
      spacing: 14,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox.square(dimension: 84, child: photo),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: text,
        ),
      ],
    ),
  );
}

class const _Placeholder() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final color = GlassDynamicColor.resolve(GlassColors.systemGray4, context);
    Widget bar(double width) => Container(
      width: width,
      height: 16,
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: color),
    );
    return _Line(
      photo: ColoredBox(color: color),
      text: [bar(150), bar(110)],
    );
  }
}

class const _Details({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _Line(
    photo: Image(image: Photo.coast.image, fit: BoxFit.cover),
    text: [
      Text(
        'Cliff path',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: GlassDynamicColor.resolve(GlassColors.label, context),
        ),
      ),
      Text(
        '6 km, two hours on foot',
        style: TextStyle(
          fontSize: 15,
          color: GlassDynamicColor.resolve(GlassColors.secondaryLabel, context),
        ),
      ),
    ],
  );
}

const demo = Demo(child: Place(), height: 260, zoom: 1.6);
