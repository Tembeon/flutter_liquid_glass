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

  testWidgets('what a form finds wrong is read as it appears where the system '
      'takes no announcement', (tester) async {
    final semantics = tester.ensureSemantics();
    final features = tester.platformDispatcher;
    addTearDown(features.clearAccessibilityFeaturesTestValue);
    Future<bool> live({required bool announces}) async {
      features.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        supportsAnnounce: announces,
      );
      await _pump(
        tester,
        GlassTextField(key: UniqueKey(), validator: _needsText),
      );
      _form.currentState!.validate();
      await tester.pump();
      final node = tester.getSemantics(find.text('Say something'));
      return node.flagsCollection.isLiveRegion;
    }

    expect(await live(announces: false), isTrue);
    expect(await live(announces: true), isFalse);
    semantics.dispose();
    await tester.pump(const Duration(seconds: 1));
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

  testWidgets('the form reads the text of the controller given last, and of '
      'none taken away', (tester) async {
    final first = TextEditingController(text: 'Sage');
    final second = TextEditingController(text: 'Thyme');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    String? saved;
    Future<void> give(TextEditingController? text) => _pump(
      tester,
      GlassTextField(controller: text, onSaved: (text) => saved = text),
    );
    String? read() {
      _form.currentState!.save();
      return saved;
    }

    await give(first);
    await give(second);
    expect(read(), 'Thyme');
    first.text = 'Mint';
    expect(read(), 'Thyme');
    second.text = 'Dill';
    expect(read(), 'Dill');

    await give(null);
    second.text = 'Basil';
    expect(read(), 'Dill');
    await tester.enterText(_editable, 'Chives');
    expect(read(), 'Chives');

    await give(first);
    expect(read(), 'Mint');
    first.text = 'Rue';
    expect(read(), 'Rue');

    await tester.pumpWidget(const SizedBox());
    first.text = 'Lovage';
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a text checked once the user edits it is not checked for a '
      'caret that moves, nor for a reset', (tester) async {
    String? never(String text) => 'Not $text';
    final text = TextEditingController(text: 'Mint');
    addTearDown(text.dispose);
    await _pump(
      tester,
      GlassTextField(
        controller: text,
        validator: never,
        autovalidateMode: AutovalidateMode.onUserInteraction,
      ),
    );
    text.selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    expect(find.text('Not Mint'), findsNothing);
    await tester.enterText(_editable, 'Sage');
    await tester.pump();
    expect(find.text('Not Sage'), findsOneWidget);
    _form.currentState!.reset();
    await tester.pump();
    expect(text.text, 'Mint');
    expect(find.text('Not Mint'), findsNothing);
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
