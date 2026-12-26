import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PhotosScreen({super.key}) extends StatefulWidget {
  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState() extends State<PhotosScreen> {
  bool selecting = false;
  final picked = <int>{};

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(selecting ? '${picked.length} selected' : 'Library'),
      trailing: [
        GlassBarButton(
          label: Text(selecting ? 'Done' : 'Select'),
          isSelected: selecting,
          onPressed: () => setState(() {
            selecting = !selecting;
            picked.clear();
          }),
        ),
      ],
    ),
    toolbar: selecting
        ? GlassToolbar(
            items: [
              GlassBarButton(
                icon: const Icon(CupertinoIcons.share),
                semanticLabel: 'Share',
                onPressed: picked.isEmpty ? null : () {},
              ),
              const GlassBarSpacer(),
              GlassBarButton(
                icon: const Icon(CupertinoIcons.trash),
                semanticLabel: 'Delete',
                onPressed: picked.isEmpty ? null : () {},
              ),
            ],
          )
        : null,
    child: GridView.count(
      crossAxisCount: 3,
      children: [
        for (var i = 0; i < 30; i++)
          GestureDetector(
            onTap: () => setState(
              () => picked.contains(i) ? picked.remove(i) : picked.add(i),
            ),
            child: ColoredBox(
              color: Color(0xFF000000 + i * 0x081018),
              child: picked.contains(i)
                  ? const Icon(CupertinoIcons.checkmark_circle_fill)
                  : null,
            ),
          ),
      ],
    ),
  );
}
