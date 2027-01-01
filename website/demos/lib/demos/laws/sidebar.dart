import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/laws/_plot.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const ToolPanel(
  final TabSidebarMotion motion, {
  required final Widget page,
  super.key,
}) extends StatefulWidget {
  @override
  State<ToolPanel> createState() => _ToolPanelState();
}

class _ToolPanelState() extends State<ToolPanel> {
  static const _tools = [
    (CupertinoIcons.crop, 'Crop'),
    (CupertinoIcons.sun_max, 'Light'),
    (CupertinoIcons.drop, 'Color'),
    (CupertinoIcons.wand_stars, 'Fix'),
  ];

  var _shown = false;

  late final _panel = widget.motion.select(
    (motion) => Offset((motion.reveal - 1) * motion.side, 0),
  );
  late final _page = widget.motion.select(
    (motion) => Offset(motion.room * motion.side / 2, 0),
  );

  void _toggle() {
    _shown = !_shown;
    widget.motion.show(
      widget.motion.clock.now,
      shown: _shown,
      beside: _shown,
    );
  }

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: widget.motion,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MotionTransition(
            offset: _page,
            child: Center(child: widget.page),
          ),
          MotionTransition(
            offset: _panel,
            child: Align(
              alignment: Alignment.centerLeft,
              child: GlassSurface(
                shape: const LiquidRoundedSuperellipse(radius: 0),
                child: SizedBox(
                  width: widget.motion.side,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (icon, name) in _tools)
                        Flexible(
                          child: SizedBox(
                            height: 48,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 56,
                                  child: Icon(icon, size: 22),
                                ),
                                Text(name),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
// #enddocregion

class const SidebarDemo({super.key}) extends StatefulWidget {
  @override
  State<SidebarDemo> createState() => _SidebarDemoState();
}

class _SidebarDemoState() extends State<SidebarDemo> {
  final _motion = TabSidebarMotion(side: 132);

  @override
  Widget build(BuildContext context) => LawStage(
    photo: Photo.alpine,
    plot: LawPlot(
      law: _motion,
      seconds: 1,
      lines: [
        Line('The side and the page', GlassColors.systemBlue, () {
          return _motion.reveal;
        }),
      ],
    ),
    child: ToolPanel(
      _motion,
      page: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(18),
        child: Image(
          image: Photo.coast.image,
          width: 84,
          height: 112,
          fit: BoxFit.cover,
        ),
      ),
    ),
  );
}

const demo = Demo(
  child: SidebarDemo(),
  frame: DemoFrame.bare,
  height: 380,
  zoom: 1.35,
);
