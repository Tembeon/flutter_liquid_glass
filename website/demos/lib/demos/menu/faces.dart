import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/menu/_faces.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion look
final class PersonItem(final Person person, {super.state, super.onPressed})
    extends GlassMenuItem {
  this : super(title: person.name);
}

class const WateringTurn({super.key}) extends StatefulWidget {
  @override
  State<WateringTurn> createState() => _WateringTurnState();
}

class _WateringTurnState() extends State<WateringTurn> {
  var _turn = people.first;

  @override
  Widget build(BuildContext context) => RawGlassMenuAnchor(
    menuChildren: [
      for (final person in people)
        PersonItem(
          person,
          state: person == _turn
              ? GlassMenuItemState.on
              : GlassMenuItemState.off,
          onPressed: () => setState(() => _turn = person),
        ),
    ],
    layout: const FacesLayout(),
    rowBuilder: (context, details) => switch (details.entry) {
      PersonItem(:final person) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 4,
        children: [Face(person, size: 52), Text(person.name)],
      ),
      _ => const SizedBox.shrink(),
    },
    highlightBuilder: (context, details) =>
        CustomPaint(painter: Sun(details.rrect)),
    backgroundBuilder: (context, details) =>
        CustomPaint(painter: Sticker(details.frame)),
    textStyle: const TextStyle(
      color: ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    builder: (context, controller, child) => RawGlassButton(
      onPressed: controller.open,
      semanticLabel: 'Watering today: ${_turn.name}',
      builder: (context, details) => CustomPaint(
        painter: Sticker(details.body),
        child: details.label,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 18, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [Face(_turn, size: 36), Text('${_turn.name} waters')],
        ),
      ),
    ),
  );
}

/// Three faces in a row, each in a cell of its own.
class const FacesLayout() extends GlassMenuLayoutDelegate {
  static const _perRow = 3;
  static const _cell = Size(88, 96);
  static const _inset = 10.0;

  @override
  GlassMenuMetrics get metrics =>
      GlassMenuMetrics(width: _cell.width * _perRow + 2 * _inset);

  @override
  MenuLayout layOut(GlassMenuCard card) {
    final faces = card.specs.whereType<MenuRowSpec>().toList();
    final columns = card.textDirection == TextDirection.rtl
        ? const [2, 1, 0]
        : const [0, 1, 2];
    Rect at(int i) =>
        Offset(
          _inset + _cell.width * columns[i % _perRow],
          _inset + _cell.height * (i ~/ _perRow),
        ) &
        _cell;
    return MenuLayout(
      width: metrics.width,
      height: _cell.height * (faces.length / _perRow).ceil() + 2 * _inset,
      elements: [
        for (final (i, face) in faces.indexed)
          MenuPlaced(
            kind: MenuPlacedKind.medium,
            rect: at(i),
            entry: face.entry,
            target: i,
          ),
      ],
      targets: [
        for (final (i, face) in faces.indexed)
          MenuTarget(rect: at(i), entry: face.entry, element: i),
      ],
    );
  }

  @override
  RRect highlightOf(MenuTarget target, MenuPlaced? element) =>
      RRect.fromRectAndRadius(
        target.rect.deflate(4),
        const Radius.circular(20),
      );

  @override
  bool shouldRelayout(FacesLayout oldLayout) => false;
}
// #enddocregion look
// #enddocregion

const demo = Demo(
  child: Align(alignment: Alignment.topCenter, child: WateringTurn()),
  backdrop: Backdrop.color(Color(0xFFFF8A5B)),
  height: 400,
  zoom: 1.5,
);
