import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

const _placeholder = 'Name';

Widget _list(
  TextEditingController name, {
  Widget? subtitle,
  Widget? detail,
  TextScaler textScaler = TextScaler.noScaling,
}) => listHost(
  textScaler: textScaler,
  Overlay.wrap(
    child: IntrinsicHeight(
      child: GlassListSection(
        children: [
          GlassListRow(
            title: GlassTextField(controller: name, placeholder: _placeholder),
            subtitle: subtitle,
            detail: detail,
          ),
          const GlassListRow(title: Text('Fern')),
        ],
      ),
    ),
  ),
);

void main() {
  for (final (what, subtitle, detail) in [
    ('alone', null, null),
    ('over a subtitle, beside a detail', 'Shown to others', 'Required'),
  ]) {
    for (final scale in [1.0, 53 / 17]) {
      testWidgets('a text field as the title of a row, $what, is laid out and '
          'edited as in a page, text scaled by '
          '${scale.toStringAsFixed(2)}', (tester) async {
        final name = TextEditingController();
        addTearDown(name.dispose);
        await tester.pumpWidget(
          _list(
            name,
            subtitle: subtitle == null ? null : Text(subtitle),
            detail: detail == null ? null : Text(detail),
            textScaler: TextScaler.linear(scale),
          ),
        );
        final row = tester.getRect(find.byType(GlassListRow).first);
        final empty = tester.getRect(find.byType(EditableText));
        expect(empty.width, greaterThan(100));
        expect(row.expandToInclude(empty), row);

        await tester.tap(find.byType(EditableText));
        await tester.settleMotion();
        await tester.enterText(find.byType(EditableText), 'Ada');
        await tester.settleMotion();
        expect(name.text, 'Ada');
        expect(tester.getRect(find.byType(EditableText)), empty);
        expect(tester.getRect(find.byType(GlassListRow).first), row);
      });
    }
  }
}
