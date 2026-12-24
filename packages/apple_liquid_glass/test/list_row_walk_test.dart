import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What one row shows; the walk changes one of these at a time.
class _Row(math.Random random) {
  final int length = [3, 12, 40][random.nextInt(3)];
  final bool subtitle = random.nextInt(3) == 0;
  final int detail = [0, 0, 2, 14][random.nextInt(4)];
  final bool leading = random.nextBool();
  final int accessories = random.nextInt(4);
  final bool header = random.nextInt(6) == 0;
  final int level = [0, 0, 1, 4][random.nextInt(4)];
  final bool deletes = random.nextInt(3) == 0;
}

String _words(int length) => ('nnnnn ' * length).substring(0, length);

class const _Rows({
  required final List<_Row> rows,
  required final bool editing,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListEditing(
    editing: editing,
    child: GlassListSection(
      ids: [for (var i = 0; i < rows.length; i++) i],
      onReorderItem: (from, to) {},
      header: const Text('Some header'),
      footer: const Text('Some footer'),
      children: [
        for (final (i, row) in rows.indexed)
          GlassListRow(
            id: i,
            header: row.header,
            indentationLevel: row.level,
            title: Text(_words(row.length)),
            subtitle: row.subtitle ? Text(_words(20)) : null,
            detail: row.detail > 0 ? Text(_words(row.detail)) : null,
            leading: row.leading ? const SizedBox.square(dimension: 22) : null,
            onPressed: i.isEven ? () {} : null,
            accessories: [
              if (row.accessories == 1)
                const GlassListAccessory.disclosureIndicator(),
              if (row.accessories == 2) const GlassListAccessory.checkmark(),
              if (row.accessories == 3) ...[
                GlassListAccessory.custom(
                  GlassSwitch(value: true, onChanged: (_) {}),
                ),
                GlassListAccessory.detail(onPressed: () {}),
              ],
              if (row.deletes) GlassListAccessory.delete(onPressed: () {}),
              const GlassListAccessory.reorder(),
            ],
          ),
      ],
    ),
  );
}

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('FROM');

void main() {
  for (var seed = _from; seed < _from + _seeds; seed++) {
    testWidgets('rows fit their width in every frame as the text size, the '
        'width, the direction and what they show change, seed $seed', (
      tester,
    ) async {
      final random = math.Random(seed);
      var width = 390.0;
      var scale = 1.0;
      var editing = false;
      var direction = TextDirection.ltr;
      var rows = [for (var i = 0; i < 5; i++) _Row(random)];
      final log = <String>[];
      Future<void> show() => tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: Size(width, 3000),
            textScaler: TextScaler.linear(scale),
          ),
          child: Directionality(
            textDirection: direction,
            child: GlassTestScope(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: double.infinity,
                minWidth: width,
                maxWidth: width,
                child: _Rows(rows: rows, editing: editing),
              ),
            ),
          ),
        ),
      );
      void check() {
        final fault = tester.takeException();
        expect(fault, isNull, reason: log.join('\n'));
        for (final text in tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        )) {
          expect(text.size.width, lessThanOrEqualTo(width));
        }
      }

      await show();
      for (var step = 0; step < 40; step++) {
        switch (random.nextInt(5)) {
          case 0:
            scale = random.nextBool() ? scale * 2 : 0.8 + random.nextDouble();
            if (scale > 3.2) scale = 1;
            log.add('scale $scale');
          case 1:
            width = [120.0, 200.0, 320.0, 390.0, 700.0][random.nextInt(5)];
            log.add('width $width');
          case 2:
            editing = !editing;
            log.add('editing $editing');
          case 3:
            direction = direction == .ltr ? .rtl : .ltr;
            log.add('$direction');
          case 4:
            final i = random.nextInt(rows.length);
            rows = [...rows]..[i] = _Row(random);
            log.add('row $i');
        }
        await show();
        check();
        for (var frame = random.nextInt(12); frame > 0; frame--) {
          await tester.pump(glassPumpStep);
          check();
        }
      }
      await tester.settleMotion();
      check();
    });
  }
}
