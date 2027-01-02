import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_paper.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_window.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Binder({super.key}) extends StatefulWidget {
  @override
  State<Binder> createState() => _BinderState();
}

class _BinderState() extends State<Binder> {
  static const _loose = {
    'Today': CupertinoIcons.sun_max_fill,
    'Letters': CupertinoIcons.envelope_fill,
  };
  static const _garden = {
    'Beds': CupertinoIcons.tree,
    'Weather': CupertinoIcons.cloud_rain_fill,
    'Birds': CupertinoIcons.eye_fill,
  };

  var _page = 'Today';
  var _open = true;
  var _folded = false;

  GlassTabSidebarEntry<String> _tab(String name) => GlassTabSidebarEntry.tab(
    id: name,
    semanticLabel: name,
    isSelected: name == _page,
    onPressed: () => setState(() => _page = name),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ink,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MotionValueBuilder<double>(
          value: _folded ? 72 : 250,
          builder: (context, width, child) => ValueListenableBuilder(
            valueListenable: width,
            builder: (context, width, child) =>
                SizedBox(width: width, child: child),
            child: child,
          ),
          // #docregion look
          child: RawGlassTabSidebar<String>(
            railWidth: 72,
            minWidth: 250,
            entries: [
              GlassTabSidebarEntry.action(
                id: 'fold',
                semanticLabel: _folded ? 'Open the binder' : 'Fold the binder',
                onPressed: () => setState(() => _folded = !_folded),
              ),
              for (final name in _loose.keys) _tab(name),
              GlassTabSidebarEntry.header(
                id: 'garden',
                semanticLabel: 'Garden',
                expanded: _open,
                onExpandedChanged: (open) => withSpring(
                  Spring.smooth,
                  () => setState(() => _open = open),
                ),
              ),
              if (_open)
                for (final name in _garden.keys) _tab(name),
            ],
            builder: (context, details) {
              Widget flag(String id, String title, Widget glyph) => details.row(
                id,
                child: Flag(
                  title: title,
                  glyph: glyph,
                  selected: id == _page,
                  open: details.open,
                  states: details.states(id),
                ),
              );
              return details.rows(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  children: [
                    MotionLayout(
                      layoutBuilder: (context, children) =>
                          Column(children: children),
                      children: [
                        flag(
                          'fold',
                          'My binder',
                          const Icon(CupertinoIcons.book_fill),
                        ),
                        for (final MapEntry(:key, :value) in _loose.entries)
                          flag(key, key, Icon(value)),
                        flag(
                          'garden',
                          'Garden',
                          MotionPosed(
                            pose: MotionPose(rotation: _open ? math.pi / 2 : 0),
                            child: const Icon(CupertinoIcons.chevron_right),
                          ),
                        ),
                        if (_open)
                          for (final MapEntry(:key, :value) in _garden.entries)
                            flag(key, key, Icon(value)),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          // #enddocregion look
        ),
        Expanded(child: PaperPage(_page)),
      ],
    ),
  );
}

// A divider of the binder: it is of the page's paper where it is the page's,
// and its title fades as the sidebar folds.
class const Flag({
  required final String title,
  required final Widget glyph,
  required final bool selected,
  required final double open,
  required final ValueListenable<Set<WidgetState>> states,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: states,
    builder: (context, states, child) {
      final touched =
          states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.hovered);
      return Container(
        height: 50,
        margin: const EdgeInsetsDirectional.only(start: 10, bottom: 4),
        decoration: BoxDecoration(
          color: selected
              ? paper
              : touched
              ? faded
              : null,
          borderRadius: const BorderRadiusDirectional.horizontal(
            start: Radius.circular(14),
          ),
          border: states.contains(WidgetState.focused)
              ? Border.all(color: line, width: 2)
              : null,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: selected ? ink : paper, size: 22),
          child: DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: selected ? ink : paper,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            child: child!,
          ),
        ),
      );
    },
    child: Row(
      children: [
        SizedBox(width: 62, child: Center(child: glyph)),
        Expanded(
          child: Opacity(opacity: open, child: Text(title)),
        ),
      ],
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: TitleBarRoom(child: Binder()),
  frame: DemoFrame.window,
  height: 560,
);
