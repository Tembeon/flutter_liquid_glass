import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_bar/_notes.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Notebook({super.key}) extends StatefulWidget {
  @override
  State<Notebook> createState() => _NotebookState();
}

class _NotebookState() extends State<Notebook> {
  // The glyph stands at the middle of the bar.
  static final _metrics = GlassTabBarMetrics.compact.copyWith(glyphCenter: 31);
  static const _tabs = [
    ('Today', CupertinoIcons.sun_max_fill),
    ('Garden', CupertinoIcons.tree),
    ('Journal', CupertinoIcons.book_fill),
  ];

  var _tab = 0;
  var _added = 0;

  @override
  Widget build(BuildContext context) => GlassFloatingTabBar.custom(
    height: _metrics.height,
    backgroundColor: paper,
    // #docregion look
    bar: Builder(
      builder: (context) => RawGlassTabBar(
        itemCount: _tabs.length,
        itemLabels: [for (final (name, _) in _tabs) name],
        selectedIndex: _tab,
        onChanged: (index) => setState(() => _tab = index),
        metrics: _metrics,
        minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
        scroll: GlassContentScroll.maybeFollowedOf(context),
        statusBarTaps: GlassContentScroll.maybeStatusBarTapsOf(context),
        itemBuilder: (context, item) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Icon(
            _tabs[item.index].$2,
            size: 26,
            color: item.states.contains(WidgetState.selected) ? paper : ink,
          ),
        ),
        builder: (context, details) => CustomPaint(
          painter: _Strip(details),
          child: details.items(
            lens: CustomPaint(
              painter: _Blot(details.lens),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        trailingBuilder: (context, details) => RawGlassButton(
          onPressed: () => setState(() => _added++),
          semanticLabel: 'Write a note',
          builder: (context, details) => DecoratedBox(
            decoration: const ShapeDecoration(
              color: ink,
              shape: CircleBorder(),
            ),
            child: Center(child: details.label),
          ),
          child: const Icon(CupertinoIcons.pencil, size: 26, color: paper),
        ),
      ),
    ),
    // #enddocregion look
    child: Notes(name: _tabs[_tab].$1, added: _added),
  );
}

RRect _capsule(Rect rect) =>
    RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2));

// The bar, which fills with ink on its way into the circle.
class _Strip(final GlassSelectorDetails details) extends CustomPainter {
  this
    : super(
        repaint: Listenable.merge([
          details.body.inFrame,
          details.minimized.inFrame,
        ]),
      );

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _capsule(details.body.value.rect ?? Offset.zero & size);
    final filled = details.minimized.value.clamp(0.0, 1.0);
    canvas
      ..drawRRect(shape, Paint()..color = Color.lerp(line, ink, filled)!)
      ..drawRRect(
        shape.deflate(1),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Strip old) => details != old.details;
}

class _Blot(final ValueListenable<GlassFrame> lens) extends CustomPainter {
  this : super(repaint: lens.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = lens.value;
    if (frame.rect case final rect?) {
      canvas.drawRRect(
        _capsule(rect),
        Paint()..color = ink.withValues(alpha: frame.drawnOpacity),
      );
    }
  }

  @override
  bool shouldRepaint(_Blot old) => lens != old.lens;
}
// #enddocregion

const demo = Demo(child: Notebook(), frame: DemoFrame.phone);
