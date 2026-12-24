import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const DayTiles({super.key}) extends StatefulWidget {
  @override
  State<DayTiles> createState() => _DayTilesState();
}

class _DayTilesState() extends State<DayTiles> {
  static const _tiles = {
    'Heart': (icon: CupertinoIcons.heart_fill, says: '62 beats a minute'),
    'Sleep': (icon: CupertinoIcons.moon_fill, says: '7 hours, 41 minutes'),
    'Steps': (icon: CupertinoIcons.flame_fill, says: '8,412 of 10,000'),
  };

  final _wide = {'Heart'};

  // #docregion look
  void _resize(String name) => withSpring(
    Spring.snappy,
    () => setState(() => _wide.remove(name) || _wide.add(name)),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 320,
    child: MotionLayout(
      layoutBuilder: (context, children) =>
          Wrap(spacing: 10, runSpacing: 10, children: children),
      children: [
        for (final MapEntry(key: name, value: tile) in _tiles.entries)
          MotionItemSize(
            key: ValueKey(name),
            child: SizedBox(
              width: _wide.contains(name) ? 320 : 155,
              height: 76,
              child: GestureDetector(
                onTap: () => _resize(name),
                child: _Tile(name, icon: tile.icon, says: tile.says),
              ),
            ),
          ),
      ],
    ),
  );
  // #enddocregion look
}

class const _Tile(
  final String name, {
  required final IconData icon,
  required final String says,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: GlassDynamicColor.resolve(
          GlassColors.secondarySystemGroupedBackground,
          context,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 12,
          children: [
            Icon(icon, size: 24, color: GlassTheme.tintOf(context)),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    style: GlassTheme.textStyleOf(
                      context,
                      GlassTextRole.headline,
                    ).copyWith(color: colors.label),
                  ),
                  Text(
                    says,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTheme.textStyleOf(
                      context,
                      GlassTextRole.footnote,
                    ).copyWith(color: colors.secondaryLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// #enddocregion

const demo = Demo(child: DayTiles(), height: 300);
