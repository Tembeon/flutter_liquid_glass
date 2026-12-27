import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

void main() => runRoundedClipReadTests(SubmittedSceneBinding());

/// Shared host/device workload: what reads its backdrop inside a rounded
/// sheet, after a scroll view's rect clip that cuts nothing, keeps to the
/// sheet's corners, and so does what glass draws after its read and what the
/// sheet paints after the glass. Impeller 3.50 drops the rounded clip from a
/// backdrop read there, and from what the pass the read restarts draws next:
/// Flutter's own `BackdropFilter` fills the corners.
void runRoundedClipReadTests(SubmittedSceneCapture binding) {
  for (final copies in [false, true]) {
    for (final (reader, sheet, faded) in [
      for (final reader in _Reader.values)
        for (final sheet in _Sheet.values)
          for (final faded in [false, true]) (reader, sheet, faded),
    ]) {
      testWidgets(
        '${reader.description} ${faded ? 'in an opacity ' : ''}'
        'in a rounded sheet ${sheet.description}'
        'over a scroll view '
        'keeps to its corners (copies=$copies)',
        (tester) async {
          registerAppLayer();
          await tester.runAsync(precacheLiquidGlass);
          final oldSize = (binding.captureWidth, binding.captureHeight);
          tester.view
            ..physicalSize = _view
            ..devicePixelRatio = 1;
          addTearDown(() {
            tester.view.reset();
            binding
              ..captureNextScene = false
              ..captured = null
              ..captureWidth = oldSize.$1
              ..captureHeight = oldSize.$2;
          });
          binding
            ..captureWidth = _view.width.toInt()
            ..captureHeight = _view.height.toInt();
          debugLiquidGlassReadsCopies = copies;

          Future<Uint8List> capture(_Reader? reader, [_After? after]) async {
            await tester.pumpWidget(
              _scene(reader?.shown(faded: faded), sheet, after),
            );
            await tester.pump();
            final pixels = await binding.nextFramePixels(tester);
            await tester.pumpWidget(const SizedBox());
            return pixels.bytes;
          }

          final plain = await capture(null);
          for (final after in [null, ..._After.values]) {
            final shot = await capture(reader, after);
            int apart(Offset point) {
              final at =
                  ((point.dy.toInt() * _view.width.toInt()) +
                      point.dx.toInt()) *
                  4;
              var most = 0;
              for (var channel = 0; channel < 3; channel++) {
                final d = (shot[at + channel] - plain[at + channel]).abs();
                if (d > most) most = d;
              }
              return most;
            }

            final what = after?.description ?? 'the reader';
            expect(
              apart(const Offset(140, 68)),
              greaterThan(faded ? 10 : 20),
              reason: '$what draws inside the sheet.',
            );
            for (final corner in _corners) {
              expect(
                apart(corner),
                lessThanOrEqualTo(1),
                reason:
                    'With $what, a corner of the sheet at $corner is left as '
                    'it was.',
              );
            }
          }
        },
        skip: reader.isReal && skipProperGlassTests,
        tags: copies ? 'composer' : null,
      );
    }
  }
}

enum _Reader {
  filter('a LiquidGlassBackdropFilter'),
  real('real glass'),
  realContent('real glass with content'),
  fake('fake glass'),
  fakeContent('fake glass with content');

  const _Reader(this.description);

  final String description;

  bool get isReal => this == real || this == realContent;

  bool get hasContent => this == realContent || this == fakeContent;

  Widget shown({required bool faded}) =>
      faded ? Opacity(opacity: 0.6, child: _widget) : _widget;

  Widget get _widget => switch (this) {
    filter => const LiquidGlassBackdropFilter(
      effect: LiquidGlassFilterEffect.frost(sigma: 8),
      child: SizedBox.expand(),
    ),
    _ => RawGlassLayer(
      fake: !isReal,
      settings: const GlassOptics(blur: 8),
      child: RawGlass(
        shape: const LiquidRoundedRectangle(radius: 0),
        child: hasContent
            ? const ColoredBox(color: Color(0x80FF0000))
            : const SizedBox.expand(),
      ),
    ),
  };
}

/// Where a cover over the whole sheet is painted after the reader.
enum _After {
  beside('a cover painted beside the reader'),
  ownLayer('a cover in a layer of its own'),
  pastBoundary('a cover after a repaint boundary with the reader'),
  pastClip('a cover after a clip with the reader'),
  pastReader('a cover after a second reader');

  const _After(this.description);

  final String description;

  Widget sheet(Widget read) {
    const cover = ColoredBox(color: Color(0x8000A000));
    return Stack(
      fit: StackFit.expand,
      children: [
        _cutsNothing,
        ...switch (this) {
          beside => [read, cover],
          ownLayer => [read, const RepaintBoundary(child: cover)],
          pastBoundary => [
            RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [read, const Text('')],
              ),
            ),
            cover,
          ],
          pastClip => [ClipOval(child: read), cover],
          pastReader => [read, _cutsNothing, read, cover],
        },
      ],
    );
  }
}

/// What a scroll view adds: a clip that cuts nothing of the sheet.
const Widget _cutsNothing = ClipRect(
  child: CustomPaint(painter: _Spot(), child: SizedBox.expand()),
);

const _view = Size(320, 240);

const _sheet = Rect.fromLTWH(40, 60, 200, 120);

/// Points in the sheet's rect but outside its rounded corners.
const _corners = [
  Offset(41, 61),
  Offset(238, 61),
  Offset(41, 178),
  Offset(238, 178),
  Offset(44, 64),
];

enum _Sheet {
  plain(''),
  registered("that an app's layer clips "),
  unfiltered('that a dropped filter lies in ');

  const _Sheet(this.description);

  final String description;

  Widget around(Widget child) => switch (this) {
    registered => AppLayered(radius: 30, child: child),
    plain || unfiltered => ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(30)),
      child: this == plain
          ? child
          : filteredBy(droppedFilters.values.first, child),
    ),
  };
}

Widget _scene(Widget? reader, _Sheet sheet, _After? after) {
  final content =
      after?.sheet(reader!) ??
      Stack(fit: StackFit.expand, children: [_cutsNothing, ?reader]);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var row = 0; row < 30; row++)
                Expanded(
                  child: ColoredBox(
                    color: row.isEven
                        ? const Color(0xFF101010)
                        : const Color(0xFFF0F0F0),
                  ),
                ),
            ],
          ),
        ),
        Positioned.fromRect(rect: _sheet, child: sheet.around(content)),
      ],
    ),
  );
}

class _Spot extends CustomPainter {
  const _Spot();

  @override
  void paint(ui.Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromCenter(center: size.center(Offset.zero), width: 20, height: 20),
    Paint()..color = const Color(0x80FF0000),
  );

  @override
  bool shouldRepaint(_Spot oldDelegate) => false;
}
