import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// A collection the package hands out is a copy or cannot be changed: a change
// made to it would reach the state behind it and tell nobody.

void main() {
  test("a selection's value changes through the controller alone", () {
    final given = {'Fern'};
    final selection = GlassListSelectionController<String>(given);
    addTearDown(selection.dispose);
    given.add('Fig');
    expect(selection.value, {'Fern'});
    expect(() => selection.value.add('Fig'), throwsUnsupportedError);
    for (final change in [
      () => selection.toggle('Fig'),
      () => selection.select('Oak'),
      () => selection.deselect('Fig'),
      () => selection.value = {'Yew'},
      selection.clear,
    ]) {
      change();
      expect(() => selection.value.add('Ash'), throwsUnsupportedError);
    }
  });

  test('a selection set again to its own value tells nobody', () {
    final selection = GlassListSelectionController<String>({'Fern'});
    addTearDown(selection.dispose);
    var heard = 0;
    selection.addListener(() => heard++);
    final kept = selection.value;
    selection.value = kept;
    expect(heard, 0);
    selection.value = {'Fern'};
    expect(heard, 1);
  });

  test("a sheet's heights cannot be changed from outside its motion", () {
    final given = SheetMotion(heights: [300, 600], width: 400, initial: 0);
    expect(given.heights.clear, throwsUnsupportedError);
    final motion = SheetMotion.presented();
    for (final height in [300.0, 200.0]) {
      final detent = GlassSheetDetent.height(height);
      motion.layout(
        0,
        SheetLayout(
          size: const Size(400, 800),
          detents: [detent, GlassSheetDetent.large],
          selected: detent,
        ),
      );
      expect(motion.heights, [height, 800]);
      expect(motion.heights.clear, throwsUnsupportedError);
    }
  });

  test("a lens's slots change through their setter alone", () {
    final motion = LensMotion.tabBar(
      slots: const [LensSlot(center: 20, width: 40)],
      selected: 0,
      height: 54,
    );
    expect(motion.slots.clear, throwsUnsupportedError);
    motion.slots = const [LensSlot(center: 30, width: 60)];
    expect(motion.slots.clear, throwsUnsupportedError);
  });
}
