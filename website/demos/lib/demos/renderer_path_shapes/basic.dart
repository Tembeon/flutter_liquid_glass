import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

// #docregion
// #docregion look
Path _bubble(Size size) {
  final bottom = size.height - 18;
  return Path()
    ..addRRect(
      RRect.fromLTRBR(0, 0, size.width, bottom, const Radius.circular(32)),
    )
    ..moveTo(84, bottom - 8)
    ..quadraticBezierTo(60, bottom + 14, 30, size.height)
    ..quadraticBezierTo(46, bottom + 2, 40, bottom - 8)
    ..close();
}

Path _heart(Size size) {
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(w / 2, h)
    ..cubicTo(w * 0.1, h * 0.72, w * 0.16, 0, w * 0.36, 0)
    ..cubicTo(w * 0.44, 0, w * 0.49, h * 0.08, w / 2, h * 0.2)
    ..cubicTo(w * 0.51, h * 0.08, w * 0.56, 0, w * 0.64, 0)
    ..cubicTo(w * 0.84, 0, w * 0.9, h * 0.72, w / 2, h)
    ..close();
}

class const Message({super.key}) extends StatefulWidget {
  @override
  State<Message> createState() => _MessageState();
}

class _MessageState() extends State<Message> {
  static const _said = LiquidPathShape(_bubble);
  static const _loved = LiquidPathShape(_heart);

  var _isLoved = false;

  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    child: TweenAnimationBuilder(
      tween: Tween<double>(end: _isLoved ? 1 : 0),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
      builder: (context, love, child) => LiquidGlass(
        shape: ShapeBorder.lerp(_said, _loved, love)! as LiquidShape,
        tint: const Color(0xFFFF2D55).withValues(alpha: love * 0.8),
        child: child!,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _isLoved = !_isLoved),
        child: const SizedBox(
          width: 280,
          height: 170,
          child: Align(
            alignment: Alignment(0, -0.2),
            child: Text(
              'On my way!',
              style: TextStyle(
                color: Color(0xFFFFFFFF),
                fontSize: 26,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
// #enddocregion look
// #enddocregion

const demo = Demo(child: Message(), backdrop: Backdrop.dunes, height: 280);
