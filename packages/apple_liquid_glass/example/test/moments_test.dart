import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/moments/add_row_page.dart';
import 'package:apple_liquid_glass_example/moments/island_page.dart';
import 'package:apple_liquid_glass_example/moments/player_page.dart';
import 'package:apple_liquid_glass_example/moments/reactions_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Future<MotionHapticRecorder> _open(
  WidgetTester tester,
  Widget page, {
  GalleryRenderer renderer = GalleryRenderer.flat,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final haptics = MotionHapticRecorder();
  await tester.pumpWidget(
    MotionHapticScope(
      player: haptics,
      child: GalleryApp(
        settings: GallerySettings(renderer: renderer),
        home: MotionTraitsOverride(
          reduceMotion: reduceMotion ? true : null,
          child: Directionality(textDirection: direction, child: page),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return haptics;
}

/// Moves [finger] by [by] in [frames] frames of [frame], with the stamps a
/// real one has, so that its release has a speed.
Future<Duration> _move(
  WidgetTester tester,
  TestGesture finger,
  Offset by, {
  int frames = 15,
  Duration frame = _frame,
}) async {
  for (var i = 1; i <= frames; i++) {
    await finger.moveBy(by / frames.toDouble(), timeStamp: frame * i);
    await tester.pump(frame);
  }
  return frame * frames;
}

Finder _label(Pattern label) => find.bySemanticsLabel(label).first;

void main() {
  setUp(MotionClock.debugReset);

  group('Player', () {
    // The player is in the tree while it is out of its capsule at all.
    bool isOpen() => find
        .byWidgetPredicate(
          (widget) => widget is ClipRSuperellipse && widget.clipper != null,
        )
        .evaluate()
        .isNotEmpty;

    Future<void> pullOut(WidgetTester tester) async {
      final finger = await tester.startGesture(const Offset(200, 810));
      final at = await _move(tester, finger, const Offset(0, -420));
      await finger.up(timeStamp: at);
      await tester.settleMotion();
    }

    testWidgets('a finger pulls it out of its capsule, or lets it go back', (
      tester,
    ) async {
      await _open(tester, const PlayerPage());
      final finger = await tester.startGesture(const Offset(200, 810));
      await _move(tester, finger, const Offset(0, -120));
      expect(isOpen(), isTrue);
      // Held still, and let go low: it goes home.
      await tester.pump(const Duration(milliseconds: 100));
      await finger.up(timeStamp: const Duration(milliseconds: 400));
      await tester.settleMotion();
      expect(isOpen(), isFalse);

      await pullOut(tester);
      expect(isOpen(), isTrue);
    });

    testWidgets('its lyrics scroll, and at their top put it away', (
      tester,
    ) async {
      await _open(tester, const PlayerPage());
      await pullOut(tester);
      await tester.tap(_label('Lyrics'));
      await tester.settleMotion();
      final list = tester.state<ScrollableState>(find.byType(Scrollable).last);

      await tester.drag(find.byType(ListView), const Offset(0, -120));
      await tester.settleMotion();
      expect(list.position.pixels, greaterThan(50));
      expect(isOpen(), isTrue);

      // One finger takes the list to its top and then the player with it.
      final finger = await tester.startGesture(const Offset(200, 300));
      final at = await _move(tester, finger, const Offset(0, 480));
      expect(list.position.pixels, 0);
      await finger.up(timeStamp: at);
      await tester.settleMotion();
      expect(isOpen(), isFalse);
    });

    testWidgets('it is caught on its way home and thrown back', (
      tester,
    ) async {
      await _open(tester, const PlayerPage());
      await pullOut(tester);
      final first = await tester.startGesture(const Offset(200, 200));
      await first.up(
        timeStamp: await _move(tester, first, const Offset(0, 320)),
      );
      await tester.pumpMotionFrames(4);

      final second = await tester.startGesture(const Offset(200, 740));
      final at = await _move(tester, second, const Offset(0, -300));
      expect(isOpen(), isTrue);
      await second.up(timeStamp: at);
      await tester.settleMotion();
      expect(isOpen(), isTrue);
    });

    testWidgets('keys open it, and Escape closes it', (tester) async {
      await _open(tester, const PlayerPage());
      await tester.tap(_label('Harbors, Mira Lund'));
      await tester.settleMotion();
      expect(isOpen(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(isOpen(), isFalse);
      expect(tester.takeException(), isNull);
    });

    test('it stands at the same place at 60 and 120 frames a second', () {
      PlayerMotion opened(double step) {
        final motion = PlayerMotion(
          room: const Size(400, 800),
          safe: EdgeInsets.zero,
          isRtl: false,
          corner: 0,
        );
        motion
          ..sourceMoved(
            0,
            const SourceGeometry(rect: Rect.fromLTWH(20, 700, 360, 56)),
          )
          ..open(0);
        for (var t = step; t < 0.2001; t += step) {
          motion.advance(t);
        }
        return motion;
      }

      final slow = opened(1 / 60);
      final fast = opened(1 / 120);
      expect(slow.progress, inExclusiveRange(0.2, 1));
      expect(slow.cover.width, closeTo(fast.cover.width, 0.01));
      expect(slow.title.$1.dy, closeTo(fast.title.$1.dy, 0.01));
    });

    test('its title never lies on its cover, in either direction', () {
      for (final isRtl in [false, true]) {
        final motion =
            PlayerMotion(
              room: const Size(400, 800),
              safe: const EdgeInsets.only(top: 60),
              isRtl: isRtl,
              corner: 0,
            )..sourceMoved(
              0,
              const SourceGeometry(rect: Rect.fromLTWH(20, 700, 360, 56)),
            );
        motion
          ..open(0)
          ..grab(0);
        for (var y = 0.0; y <= 700; y += 10) {
          motion.pull(y / 700, -y);
          final (at, scale) = motion.title;
          final cover = motion.cover;
          final start = isRtl ? 400 - at.dx : at.dx;
          final beside = isRtl
              ? start < cover.left - 4
              : start > cover.right + 4;
          final under = at.dy - 9 * scale >= cover.bottom - 1;
          expect(beside || under, isTrue, reason: '$y: $at $cover');
        }
      }
    });
  });

  group('Status island', () {
    List<Object?> islands(WidgetTester tester) => [
      for (final body
          in tester
              .probeGlassContainers(
                find.descendant(
                  of: find.byType(IslandPage),
                  matching: find.byType(GlassContainer),
                ),
              )
              .expand((container) => container.islands))
        if (body.id case final id? when '$id'.startsWith('_Activity')) '$id',
    ];
    const timer = '_Activity.timer';
    const call = '_Activity.call';
    const download = '_Activity.download';

    testWidgets('a second activity splits it, and its end heals it', (
      tester,
    ) async {
      await _open(tester, const IslandPage());
      expect(islands(tester), isEmpty);
      await tester.tap(find.text('Start timer'));
      await tester.pumpMotionFrames(40);
      expect(islands(tester), [timer]);
      await tester.tap(find.text('Start call'));
      await tester.pumpMotionFrames(40);
      expect(islands(tester), unorderedEquals([timer, call]));

      // The round one opens over both.
      await tester.tap(_label('Timer'));
      await tester.pumpMotionFrames(40);
      expect(islands(tester), [timer]);
      expect(find.bySemanticsLabel('End'), findsWidgets);

      await tester.tap(find.text('End call'));
      await tester.tap(find.text('End timer'));
      await tester.settleMotion();
      expect(islands(tester), isEmpty);
    });

    testWidgets('a photo thrown at it becomes a download, one thrown away '
        'comes back', (tester) async {
      final haptics = await _open(tester, const IslandPage());
      final photo = _label('Coast, photo');
      final home = tester.getCenter(photo);

      Future<void> fling(Offset by) async {
        final finger = await tester.startGesture(home);
        final at = await _move(tester, finger, by, frames: 10);
        await finger.up(timeStamp: at);
      }

      await fling(const Offset(60, 120));
      await tester.settleMotion();
      expect(tester.getCenter(photo).dy, closeTo(home.dy, 0.5));
      expect(islands(tester), isEmpty);

      await fling(const Offset(0, -160));
      await tester.pumpMotionFrames(40);
      expect(islands(tester), [download]);
      expect(haptics.played, contains(MotionHaptic.softImpact));

      await tester.pump(const Duration(seconds: 4));
      await tester.settleMotion();
      expect(islands(tester), isEmpty);
      expect(tester.getCenter(photo).dy, closeTo(home.dy, 0.5));
    });

    testWidgets('the islands keep their spring beside the bar that starts '
        'with them', (tester) async {
      await _open(tester, const IslandPage());
      await tester.tap(find.text('Start call'));
      await tester.pumpMotionFrames(40);
      tester.semantics.tap(find.semantics.byLabel('Coast, photo'));
      // The bar fills for four seconds. The islands have long come to rest.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpMotionFrames(60);
      final [wide, round] = tester
          .probeGlassContainers(find.byType(GlassContainer))
          .expand((container) => container.islands)
          .where((body) => '${body.id}'.startsWith('_Activity'))
          .toList();
      expect(wide.rect.width, closeTo(168, 1));
      expect(round.rect.width, closeTo(36, 1));
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.text('End call'));
      await tester.settleMotion();
    });

    testWidgets('a screen reader hears what happened, not the counting', (
      tester,
    ) async {
      await _open(tester, const IslandPage());
      await tester.tap(find.text('Start timer'));
      await tester.pumpMotionFrames(80);
      final news = find.semantics.byPredicate(
        (node) => node.getSemanticsData().flagsCollection.isLiveRegion,
      );
      expect(news, findsOne);
      expect(find.semantics.byLabel('Timer started'), findsOne);
      await tester.tap(find.text('End timer'));
      await tester.settleMotion();
      expect(find.semantics.byLabel('Timer ended'), findsOne);
    });
  });

  group('Reactions', () {
    const text = 'Took forty photos. One is good.';
    String reactionTo(WidgetTester tester) => tester
        .getSemantics(find.bySemanticsLabel(text).first)
        .getSemanticsData()
        .value;

    testWidgets('one finger holds a message, slides onto an emoji and leaves '
        'it there', (tester) async {
      for (final (direction, by) in const [
        (TextDirection.ltr, Offset(-60, -70)),
        (TextDirection.rtl, Offset(60, -70)),
      ]) {
        final haptics = await _open(
          tester,
          const ReactionsPage(),
          direction: direction,
        );
        final message = tester.getRect(find.text(text));
        final start = Offset(
          direction == TextDirection.ltr ? message.left : message.right,
          message.center.dy,
        );
        final finger = await tester.startGesture(start - Offset(by.dx, 0));
        await tester.pumpMotionFrames(60);
        expect(haptics.played, [MotionHaptic.mediumImpact]);
        await _move(tester, finger, by);
        await finger.up();
        await tester.settleMotion();

        expect(reactionTo(tester), 'Heart', reason: '$direction');
        expect(haptics.played, contains(MotionHaptic.selection));
        expect(haptics.played.last, MotionHaptic.rigidImpact);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the message lifts off at the size the finger pressed it to, '
        'its lines broken as they were', (tester) async {
      await _open(tester, const ReactionsPage());
      double drawn(Finder message) {
        final box = tester.renderObject<RenderBox>(message);
        return MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ).width;
      }

      final atRest = tester.getSize(find.text(text));
      final finger = await tester.startGesture(
        tester.getCenter(find.text(text)),
      );
      var pressed = atRest.width;
      while (find.text(text).evaluate().length == 1) {
        pressed = drawn(find.text(text));
        await tester.pumpMotionFrames(1);
      }
      expect(pressed, lessThan(atRest.width * 0.98));
      final lifted = find.text(text).last;
      expect(drawn(lifted), moreOrLessEquals(pressed, epsilon: 1));
      expect(tester.getSize(lifted), atRest);
      await tester.pumpMotionFrames(40);
      expect(drawn(lifted), greaterThan(atRest.width * 1.03));
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('keys open the strip, move along it and pick', (tester) async {
      await _open(tester, const ReactionsPage());
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(ReactionsPage),
            matching: find.text(text),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(reactionTo(tester), 'Laughter');
    });

    testWidgets('under Reduce Motion the emoji is there at once', (
      tester,
    ) async {
      await _open(tester, const ReactionsPage(), reduceMotion: true);
      final finger = await tester.startGesture(
        tester.getCenter(find.text(text)),
      );
      await tester.pumpMotionFrames(40);
      await finger.up();
      await tester.settleMotion();
      tester.semantics.tap(find.semantics.byLabel('Fire'));
      await tester.pumpMotionFrames(2);
      expect(reactionTo(tester), 'Fire');
      await tester.settleMotion();
    });
  });

  group('Add a row', () {
    List<String> rows(WidgetTester tester) {
      final names =
          find
              .byWidgetPredicate(
                (widget) =>
                    widget is GlassButton &&
                    (widget.semanticLabel?.startsWith('Done: ') ?? false),
              )
              .evaluate()
              .toList()
            ..sort((a, b) {
              double top(Element row) => (row.renderObject! as RenderBox)
                  .localToGlobal(Offset.zero)
                  .dy;
              return top(a).compareTo(top(b));
            });
      return [
        for (final row in names)
          (row.widget as GlassButton).semanticLabel!.substring(6),
      ];
    }

    testWidgets('it lands where the rows made room, a tap adds at the end', (
      tester,
    ) async {
      final haptics = await _open(tester, const AddRowPage());
      final button = tester.getCenter(_label('Add a row'));
      final second = tester.getCenter(find.text('Order seed trays')).dy;
      var third = tester.getCenter(find.text('Turn the compost')).dy;
      final finger = await tester.startGesture(button);
      await _move(
        tester,
        finger,
        Offset(-120, third - button.dy),
        frames: 24,
      );
      await tester.pumpMotionFrames(20);
      third = tester.getCenter(find.text('Turn the compost')).dy;
      expect(third - second, greaterThan(120));
      expect(haptics.played, contains(MotionHaptic.selection));

      await finger.up();
      await tester.pump(_frame);
      expect(rows(tester)[2], 'Repot the mint');
      await tester.settleMotion();
      expect(
        tester.getCenter(find.text('Turn the compost')).dy,
        closeTo(third, 2),
      );

      await tester.tapAt(button);
      await tester.settleMotion();
      expect(rows(tester).last, 'Mulch the beds');

      await tester.tap(_label('Done: Repot the mint'));
      await tester.settleMotion();
      expect(rows(tester), hasLength(5));
    });

    // A row is 68 points tall, so none whose middle is nearer than half of that
    // stands under the middle of the button.
    testWidgets('the rows make room under the button, wherever it is led', (
      tester,
    ) async {
      await _open(tester, const AddRowPage());
      final names = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(MotionLayout),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data!)
          .toList();
      expect(names, hasLength(4));
      double middleOf(String name) => tester.getCenter(find.text(name)).dy;
      final button = _label('Add a row');
      final top = middleOf(names.first);
      final bottom = middleOf(names.last);
      final finger = await tester.startGesture(tester.getCenter(button));
      await _move(
        tester,
        finger,
        Offset(-120, bottom - tester.getCenter(button).dy),
      );
      for (final by in [-9.0, 9.0]) {
        for (var y = 0.0; y < bottom - top; y += by.abs()) {
          await finger.moveBy(Offset(0, by));
          await tester.settleMotion();
          final at = tester.getCenter(button).dy;
          for (final name in names) {
            expect(
              (middleOf(name) - at).abs(),
              greaterThanOrEqualTo(33.5),
              reason: '$name under the button at $at',
            );
          }
        }
      }
      await finger.up();
      await tester.settleMotion();
    });

    // A frame that draws a row where it is to be, before the row sets out from
    // where it was, shows as a flash.
    testWidgets('a row that makes room never jumps, whichever way it goes', (
      tester,
    ) async {
      await _open(tester, const AddRowPage());
      const names = [
        'Water the basil',
        'Order seed trays',
        'Turn the compost',
        'Call the nursery',
      ];
      List<double> middles() => [
        for (final name in names) tester.getCenter(find.text(name)).dy,
      ];
      final button = tester.getCenter(_label('Add a row'));
      final finger = await tester.startGesture(button);
      var last = middles();
      final way = last.first - button.dy;
      for (final (by, frames) in [(way, 60), (-way, 60)]) {
        for (var i = 0; i < frames; i++) {
          await finger.moveBy(Offset(0, by / frames));
          await tester.pump(_frame);
          final now = middles();
          for (final (at, name) in names.indexed) {
            expect(
              (now[at] - last[at]).abs(),
              lessThan(20),
              reason: '$name went from ${last[at]} to ${now[at]} in a frame',
            );
          }
          last = now;
        }
      }
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('let go beside the list it flies home and adds nothing', (
      tester,
    ) async {
      await _open(tester, const AddRowPage());
      final button = tester.getCenter(_label('Add a row'));
      final finger = await tester.startGesture(button);
      final at = await _move(tester, finger, const Offset(-90, -100));
      await finger.up(timeStamp: at);
      await tester.settleMotion();
      expect(rows(tester), hasLength(4));
      expect(tester.getCenter(_label('Add a row')), button);
    });

    testWidgets('the arrows move the gap, and Enter drops the row there', (
      tester,
    ) async {
      await _open(tester, const AddRowPage());
      final node = tester.getSemantics(_label('Add a row'));
      expect(node.getSemanticsData().value, 'At the end');
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is InputRegion &&
                  widget.semantics?.label == 'Add a row',
            ),
            matching: find.byType(GlassSurface),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.settleMotion();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
      expect(
        tester.getSemantics(_label('Add a row')).getSemanticsData().value,
        'After Water the basil',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(rows(tester)[1], 'Repot the mint');
    });
  });

  // Real glass with `--enable-impeller --enable-flutter-gpu`.
  group('what a moment costs', () {
    Future<(GlassCost, GlassFrameWork)> watch(
      WidgetTester tester,
      Future<void> Function() act,
    ) async {
      late GlassFrameWork work;
      final cost = await tester.watchGlassCost(
        () async => work = await tester.watchFrameWork(act),
      );
      return (cost, work);
    }

    // The most passes of a frame, reads and widgets built again in a frame,
    // as counted, with a little room for the widgets.
    for (final (name, page, from, by, passes, reads, built) in const [
      ('Player', PlayerPage(), Offset(200, 810), Offset(0, -420), 6, 2, 60),
      (
        'Status island',
        IslandPage(),
        Offset(200, 480),
        Offset(0, -160),
        13,
        3,
        240,
      ),
      ('Reactions', ReactionsPage(), null, Offset(20, -70), 3, 2, 160),
      (
        'Add a row',
        AddRowPage(),
        Offset(348, 810),
        Offset(-150, -500),
        6,
        2,
        160,
      ),
    ]) {
      testWidgets(name, (tester) async {
        await _open(tester, page, renderer: GalleryRenderer.liquid);
        final (cost, work) = await watch(tester, () async {
          final finger = await tester.startGesture(
            from ??
                tester.getCenter(find.text('Took forty photos. One is good.')),
          );
          if (from == null) await tester.pumpMotionFrames(40);
          final at = await _move(tester, finger, by);
          await finger.up(timeStamp: at);
          await tester.pumpMotionFrames(40);
        });
        expect(cost.backdropReads, 0, reason: '$cost');
        expect(cost.passes, lessThanOrEqualTo(passes), reason: '$cost');
        expect(cost.reads, lessThanOrEqualTo(reads), reason: '$cost');
        expect(work.mostRebuilt, lessThan(built), reason: '$work');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  });
}
