import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _form = GlobalKey<FormState>();
final _editable = find.byType(EditableText);

String? _needsText(String text) => text.isEmpty ? 'Say something' : null;

Future<void> _pump(WidgetTester tester, GlassTextField field) =>
    tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: Form(
            key: _form,
            child: SizedBox(width: 300, child: field),
          ),
        ),
      ),
    );

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a form checks and saves the text', (tester) async {
    String? saved;
    await _pump(
      tester,
      GlassTextField(validator: _needsText, onSaved: (text) => saved = text),
    );
    expect(find.text('Say something'), findsNothing);
    expect(_form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Say something'), findsOneWidget);

    await tester.enterText(_editable, 'Basil');
    expect(_form.currentState!.validate(), isTrue);
    _form.currentState!.save();
    await tester.pump();
    expect(saved, 'Basil');
    expect(find.text('Say something'), findsNothing);
  });

  testWidgets('a form resets the text to where it began', (tester) async {
    final heard = <String>[];
    await _pump(
      tester,
      GlassTextField(
        initialValue: 'Mint',
        validator: _needsText,
        onChanged: heard.add,
      ),
    );
    expect(find.text('Mint'), findsOneWidget);
    await tester.enterText(_editable, '');
    _form.currentState!.validate();
    await tester.pump();
    expect(find.text('Say something'), findsOneWidget);

    _form.currentState!.reset();
    await tester.pump();
    expect(find.text('Mint'), findsOneWidget);
    expect(find.text('Say something'), findsNothing);
    expect(heard, ['', 'Mint']);
  });

  testWidgets('it reads and resets the controller it is given', (tester) async {
    final text = TextEditingController(text: 'Mint');
    addTearDown(text.dispose);
    String? saved;
    await _pump(
      tester,
      GlassTextField(controller: text, onSaved: (text) => saved = text),
    );
    text.text = 'Sage';
    _form.currentState!.save();
    expect(saved, 'Sage');
    _form.currentState!.reset();
    expect(text.text, 'Mint');
  });

  testWidgets('it keeps the text as the controller comes and goes', (
    tester,
  ) async {
    final text = TextEditingController(text: 'Sage');
    addTearDown(text.dispose);
    await _pump(
      tester,
      GlassTextField(controller: text, validator: _needsText),
    );
    await _pump(tester, const GlassTextField(validator: _needsText));
    expect(find.text('Sage'), findsOneWidget);
    text.text = 'Thyme';
    await _pump(
      tester,
      GlassTextField(controller: text, validator: _needsText),
    );
    expect(find.text('Thyme'), findsOneWidget);
  });

  testWidgets("an error of the app's stands over the validator's, and does "
      'not hold the form', (tester) async {
    GlassTextField field(String text) => GlassTextField(
      key: ValueKey(text),
      initialValue: text,
      validator: _needsText,
      errorText: 'This address is taken',
    );
    await _pump(tester, field('ida@example.com'));
    expect(_form.currentState!.validate(), isTrue);
    await tester.pump();
    expect(find.text('This address is taken'), findsOneWidget);

    await _pump(tester, field(''));
    expect(_form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('This address is taken'), findsOneWidget);
  });

  testWidgets('it checks unasked once the focus leaves', (tester) async {
    await _pump(
      tester,
      const GlassTextField(
        validator: _needsText,
        autovalidateMode: AutovalidateMode.onUnfocus,
        autofocus: true,
      ),
    );
    await tester.pump();
    expect(find.text('Say something'), findsNothing);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Say something'), findsOneWidget);
  });

  testWidgets('its own text comes back with the app', (tester) async {
    String? saved;
    await tester.pumpWidget(
      GlassApp(
        renderer: const FlatGlassRenderer(),
        restorationScopeId: 'app',
        home: Form(
          key: _form,
          child: GlassTextField(
            onSaved: (text) => saved = text,
            restorationId: 'name',
          ),
        ),
      ),
    );
    await tester.enterText(_editable, 'Basil');
    await tester.pump();
    await tester.restartAndRestore();
    expect(find.text('Basil'), findsOneWidget);
    _form.currentState!.save();
    expect(saved, 'Basil');
  });
}
