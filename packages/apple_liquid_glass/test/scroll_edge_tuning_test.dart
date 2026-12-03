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
}
