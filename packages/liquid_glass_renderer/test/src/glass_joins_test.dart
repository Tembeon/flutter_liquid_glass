import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_field_image.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';

import 'shared.dart';

const _pill = LiquidRoundedSuperellipse(radius: 30);
const _left = Rect.fromLTWH(20, 80, 100, 60);

final class _Shape {
  const _Shape(this.rect, {this.tint});

  final Rect rect;
  final Color? tint;
}

Future<List<GlassJoin>> _joins(
  WidgetTester tester,
  List<_Shape> shapes, {
  double blend = 40,
  Offset at = Offset.zero,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: LiquidGlassTheme(
        data: const LiquidGlassThemeData(
          brightness: Brightness.light,
          fallback: LiquidGlassFallback.always,
          standIn: LiquidGlassStandIn.fake,
        ),
        child: LiquidGlassLayer(
          child: Transform.translate(
            offset: at,
            child: LiquidGlassBlendGroup(
              blend: blend,
              child: Stack(
                children: [
                  for (final _Shape(:rect, :tint) in shapes)
                    Positioned.fromRect(
                      rect: rect,
                      child: LiquidGlass(
                        shape: _pill,
                        tint: tint,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.allRenderObjects
      .whereType<RenderConsolidatedFakeGlassLayer>()
      .toSet()
      .single
      .debugJoins;
}

void main() {
  startTestsFresh();

  final right = _left.translate(108, 0);

  testWidgets('shapes join where they fuse, and only there', (tester) async {
    final joins = await _joins(tester, [
      const _Shape(_left),
      _Shape(right),
      _Shape(_left.translate(400, 300)),
    ]);
    expect(joins, hasLength(1));
    final GlassJoin(:members, :rect, :looks) = joins.single;
    expect(members, [0, 1]);
    expect(looks.single.members, [0, 1]);
    // The gap, and no more of either island than lies near it.
    expect(rect.left, lessThan(_left.right));
    expect(rect.right, greaterThan(right.left));
    expect(rect.width, lessThan(80));
    expect(rect.height, lessThan(110));

    expect(
      await _joins(tester, [
        const _Shape(_left),
        _Shape(_left.translate(141, 0)),
      ]),
      isEmpty,
    );
    expect(
      await _joins(tester, [const _Shape(_left), _Shape(right)], blend: 0),
      isEmpty,
    );
  });

  testWidgets('pairs apart join apart, and those that share ground as one', (
    tester,
  ) async {
    Future<List<List<int>>> membersOf(double pitch) async => [
      for (final join in await _joins(tester, [
        for (var i = 0; i < 3; i++) _Shape(_left.translate(i * pitch, 0)),
      ]))
        join.members,
    ];
    expect(await membersOf(108), [
      [0, 1],
      [1, 2],
    ]);
    expect(await membersOf(30), [
      [0, 1, 2],
    ]);
  });

  testWidgets('a group that moves as one keeps what was sampled of it', (
    tester,
  ) async {
    const by = Offset(3.4, -7.2);
    final still = (await _joins(tester, [
      const _Shape(_left),
      _Shape(right),
    ])).single;
    final moved = (await _joins(tester, [
      const _Shape(_left),
      _Shape(right),
    ], at: by)).single;
    expect(moved.field.samples, same(still.field.samples));
    expect(
      moved.field.origin,
      within(from: still.field.origin + by, distance: 1e-9),
    );
    expect(
      moved.rect.topLeft,
      within(from: still.rect.topLeft + by, distance: 1e-9),
    );
    expect(
      moved.field.edge.getBounds().center,
      within(from: still.field.edge.getBounds().center + by, distance: 1e-3),
    );

    final closer = (await _joins(tester, [
      const _Shape(_left),
      _Shape(right.translate(-2, 0)),
    ], at: by)).single;
    expect(closer.field.samples, isNot(same(still.field.samples)));
  });

  testWidgets('a join of two looks shares every point between them', (
    tester,
  ) async {
    final join = (await _joins(tester, [
      const _Shape(_left, tint: Color(0xFFFF0000)),
      _Shape(right, tint: const Color(0xFF0000FF)),
    ])).single;
    final [first, second] = join.looks;
    expect(
      [first.members, second.members],
      [
        [0],
        [1],
      ],
    );
    for (var node = 0; node < first.shares!.length; node++) {
      expect(first.shares![node] + second.shares![node], closeTo(1, 1e-6));
    }
    // Each look's part of the body, to half a pixel past the middle.
    final middle = (_left.right + right.left) / 2;
    expect(first.cell.getBounds().right, closeTo(middle + 0.5, 0.2));
    expect(second.cell.getBounds().left, closeTo(middle - 0.5, 0.2));
  });

  testWidgets('one image holds the nodes of every join a layer draws, as an '
      'image of each would', (tester) async {
    const blue = Color(0xFF007AFF);
    const red = Color(0xFFFF3B30);
    final joins = await _joins(tester, [
      const _Shape(_left, tint: blue),
      _Shape(right, tint: red),
      _Shape(_left.translate(0, 150), tint: blue),
      _Shape(right.translate(0, 150), tint: blue),
      _Shape(_left.translate(0, 300)),
      _Shape(_left.translate(60, 330), tint: red),
    ]);
    expect([for (final join in joins) join.looks.length], [2, 1, 2]);
    const coverages = [
      [0.4, 0.7],
      [0.3],
      [0.6, 0.2],
    ];

    Future<List<List<int>>> texelsOf(
      FakeGlassNodes nodes,
      LiquidGlassField field,
    ) async {
      final bytes = await tester.runAsync(nodes.image.toByteData);
      return [
        for (var row = nodes.top; row < nodes.top + field.rows; row++)
          for (var column = 0; column < field.columns; column++)
            [
              for (var channel = 0; channel < 4; channel++)
                bytes!.getUint8(
                  (row * nodes.image.width + column) * 4 + channel,
                ),
            ],
      ];
    }

    final shared = FakeGlassJoinImages();
    addTearDown(shared.dispose);
    final nodes = shared.of(joins, coverages);
    final images = {
      for (final join in nodes)
        for (final (:face, :edges) in join) ...[face.image, edges.image],
    };
    expect(images, hasLength(1));

    final taken = <(int, int)>{};
    for (final (i, join) in joins.indexed) {
      final GlassJoin(:field, :looks) = join;
      for (final (at, JoinLook(:shares)) in looks.indexed) {
        final (:face, :edges) = nodes[i][at];
        final own = FakeGlassFieldImage();
        addTearDown(own.dispose);
        final image = own.of(field, shares: shares);
        expect(
          await texelsOf(edges, field),
          await texelsOf((image: image, top: 0), field),
          reason: 'the edges of look $at of join $i',
        );
        final alone = FakeGlassJoinImages();
        addTearDown(alone.dispose);
        expect(
          await texelsOf(face, field),
          await texelsOf(
            alone.of([join], [coverages[i]]).single[at].face,
            field,
          ),
          reason: 'the face of look $at of join $i',
        );
        for (final part in {face.top, edges.top}) {
          taken.add((part, part + field.rows));
        }
      }
    }
    final rows = taken.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (i, (top, _)) in rows.indexed.skip(1)) {
      expect(top, greaterThan(rows[i - 1].$2));
    }

    expect(shared.of(joins, coverages), same(nodes));
    expect(shared.of(joins.take(2).toList(), coverages), isNot(same(nodes)));
  });
}
