import 'package:apple_liquid_glass/src/surfaces/scroll_edge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a soft band dissolves over min(system + 120, frame), whole for '
      'system / (system + 120) of it (bars passport, iOS 27.2 simulator)', () {
    final inline = ScrollEdgeTuning.softFade(156, system: 62);
    expect(inline.start, moreOrLessEquals(62 / 182));
    expect(inline.end, 1);
    final prompt = ScrollEdgeTuning.softFade(190, system: 62);
    expect(prompt.start * 190, moreOrLessEquals(62));
    expect(prompt.end * 190, moreOrLessEquals(182));
    final bottom = ScrollEdgeTuning.softFade(126, system: 0);
    expect(bottom.start, 0);
    expect(bottom.end * 126, moreOrLessEquals(120));
  });

  test("a hard band's frost is whole down to max(system, pocket - 64) of its "
      'pocket, then dissolves to a quarter at its inner side (bars passport, '
      'iOS 27.2 simulator)', () {
    expect(ScrollEdgeTuning.hardFloor, 0.25);
    expect(
      ScrollEdgeTuning.hardFrostStart(116, system: 62),
      moreOrLessEquals(0.5345, epsilon: 1e-4),
    );
    expect(
      ScrollEdgeTuning.hardFrostStart(150, system: 62),
      moreOrLessEquals(0.5733, epsilon: 1e-4),
    );
    expect(
      ScrollEdgeTuning.hardFrostStart(250, system: 0),
      moreOrLessEquals(0.744, epsilon: 1e-4),
    );
    expect(
      ScrollEdgeTuning.hardFrostStart(205, system: 0),
      moreOrLessEquals(0.688, epsilon: 1e-3),
    );
    expect(ScrollEdgeTuning.hardFrostStart(62, system: 62), 1);
  });
}
