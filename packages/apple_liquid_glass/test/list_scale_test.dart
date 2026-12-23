import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

/// An id that counts how often a map or a set asked for it.
@immutable
class const _Id(final int value) {
  static int asked = 0;

  @override
  bool operator ==(Object other) => other is _Id && other.value == value;

  @override
  int get hashCode {
    asked++;
    return value;
  }
}

Widget _rows(List<_Id> ids) => listHost(
  CustomScrollView(
    slivers: [
      RawGlassList(
        ids: ids,
        itemBuilder: (context, id) =>
            SizedBox(height: 50, child: Text('${(id as _Id).value}')),
      ),
    ],
  ),
);

void main() {
  testWidgets('a rebuild that changes no row looks up the rows in view, not '
      'the thousands out of it', (tester) async {
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    await tester.pumpWidget(_rows(ids));

    _Id.asked = 0;
    await tester.pumpWidget(_rows(ids));
    expect(_Id.asked, lessThan(1000), reason: 'the same list');

    _Id.asked = 0;
    await tester.pumpWidget(_rows(List.of(ids)));
    expect(_Id.asked, lessThan(1000), reason: 'an equal list');
  });

  testWidgets('a list the app changes in place shows its rows', (tester) async {
    final ids = [const _Id(0), const _Id(1)];
    await tester.pumpWidget(_rows(ids));
    ids.insert(0, const _Id(2));
    await tester.pumpWidget(_rows(ids));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('2')).dy,
      lessThan(tester.getTopLeft(find.text('0')).dy),
    );
    ids.removeAt(1);
    await tester.pumpWidget(_rows(ids));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNothing);
    expect(
      tester.getTopLeft(find.text('1')).dy -
          tester.getTopLeft(find.text('2')).dy,
      50,
    );
  });
}
