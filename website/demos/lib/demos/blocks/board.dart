import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart' show MotionNumericText;
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
/// What a card says. Cards are told apart as objects, so two may have the same
/// title.
class Chore(final String title, final Bed bed, {final Photo? photo}) {}

enum Bed(final String label, final GlassDynamicColor color) {
  glasshouse('Glasshouse', GlassColors.systemGreen),
  orchard('Orchard', GlassColors.systemOrange),
  pond('Pond', GlassColors.systemCyan),
}

class BoardColumn(final String name, var List<Chore> chores) {}

class const BoardPage({super.key}) extends StatefulWidget {
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState() extends State<BoardPage> {
  final _columns = [
    BoardColumn('This week', [
      Chore('Pick the first plums', Bed.orchard, photo: Photo.bloom),
      Chore('Water the ferns', Bed.glasshouse),
      Chore('Skim the pond', Bed.pond),
      Chore('Tie up the tomatoes', Bed.glasshouse),
    ]),
    BoardColumn('Under way', [
      Chore('Mend the jetty', Bed.pond, photo: Photo.coast),
      Chore('Prune the pears', Bed.orchard),
    ]),
    BoardColumn('Done', [Chore('Sweep the glasshouse', Bed.glasshouse)]),
  ];
  var _compost = 0;

  // #docregion change
  /// The one place a drop changes the board. A null column is the compost.
  void _drop(MotionDrop<Chore> drop, BoardColumn? to) => setState(() {
    for (final column in _columns) {
      column.chores = drop.outOf(column.chores);
    }
    if (to == null) {
      _compost += drop.items.length;
    } else {
      to.chores = drop.into(to.chores);
    }
  });
  // #enddocregion change

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Garden')),
    child: Builder(
      builder: (context) => Stack(
        children: [
          ListView(
            scrollDirection: Axis.horizontal,
            padding: MediaQuery.paddingOf(
              context,
            ).add(const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 76)),
            children: [
              for (final column in _columns)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: SizedBox(width: 272, child: _column(column)),
                ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(minimum: const EdgeInsets.all(16), child: _bin()),
          ),
        ],
      ),
    ),
  );

  // #docregion column
  Widget _column(BoardColumn column) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassColors.tertiarySystemFill.resolveFrom(context),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(column),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(26),
            ),
            child: CustomScrollView(
              slivers: [
                SliverMotionDragList<Chore>(
                  label: column.name,
                  items: column.chores,
                  margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  borderRadius: BorderRadius.circular(18),
                  itemBuilder: (context, chore) => ChoreCard(chore),
                  onDrop: (drop) => _drop(drop, column),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  // #enddocregion column

  Widget _title(BoardColumn column) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
    child: Row(
      children: [
        Expanded(
          child: GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Semantics(header: true, child: Text(column.name)),
          ),
        ),
        GlassDefaultTextStyle(
          role: GlassTextRole.subheadline,
          child: MotionNumericText('${column.chores.length}'),
        ),
      ],
    ),
  );

  // #docregion bin
  /// Glass that swells while a card is held over it.
  Widget _bin() => MotionDropTarget<Chore>(
    label: 'Compost',
    reach: const EdgeInsets.all(16),
    onDrop: (drop) => _drop(drop, null),
    builder: (context, phase, child) => MotionPosed(
      pose: switch (phase) {
        MotionDropPhase.idle => MotionPose.identity,
        MotionDropPhase.offered => const MotionPose(scale: 1.06),
        MotionDropPhase.over => const MotionPose(scale: 1.24),
      },
      animation: Spring.bouncy,
      child: child,
    ),
    child: GlassSurface(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const Icon(CupertinoIcons.arrow_3_trianglepath, size: 20),
            Text(_compost == 0 ? 'Compost' : 'Compost $_compost'),
          ],
        ),
      ),
    ),
  );
  // #enddocregion bin
}

class const ChoreCard(final Chore chore, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: ColoredBox(
      color: GlassColors.tertiarySystemBackground.resolveFrom(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chore.photo case final photo?)
            Image(
              image: photo.image,
              height: 96,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [Text(chore.title), _BedLabel(chore.bed)],
            ),
          ),
        ],
      ),
    ),
  );
}

class const _BedLabel(final Bed bed) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: bed.color.resolveFrom(context),
          shape: BoxShape.circle,
        ),
      ),
      Flexible(
        child: GlassDefaultTextStyle(
          role: GlassTextRole.footnote,
          child: Text(bed.label),
        ),
      ),
    ],
  );
}
// #enddocregion

const demo = Demo(child: BoardPage(), frame: DemoFrame.phone);
