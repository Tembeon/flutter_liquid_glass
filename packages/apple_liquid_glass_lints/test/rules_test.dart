import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:apple_liquid_glass_lints/src/icon_without_label.dart';
import 'package:apple_liquid_glass_lints/src/made_in_build.dart';
import 'package:apple_liquid_glass_lints/src/unresolved_color.dart';
import 'package:test/test.dart';

const _imports =
    "import 'package:flutter/widgets.dart';\n"
    "import 'package:apple_liquid_glass/apple_liquid_glass.dart';\n";

/// The analyzer's own test case of [tested], used without the reflective
/// loader it is made for: that needs dart:mirrors, which `flutter test` lacks.
class _Case(final AnalysisRule tested) extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = tested;
    newPackage('flutter').addFile('lib/widgets.dart', '''
class Color { const Color(int value); }
class Widget { const Widget(); }
class BuildContext {}
class TextStyle { const TextStyle({Color? color}); }
class Text extends Widget {
  const Text(String data, {TextStyle? style});
}
class Icon extends Widget {
  const Icon(Object? icon, {Color? color, String? semanticLabel});
}
class ColoredBox extends Widget {
  const ColoredBox({required Color color, Widget? child});
}
''');
    newPackage('apple_liquid_glass').addFile(
      'lib/apple_liquid_glass.dart',
      '''
import 'package:flutter/widgets.dart';
class GlassDynamicColor extends Color {
  const GlassDynamicColor() : super(0);
  static Color resolve(Color color, BuildContext context) => color;
  GlassDynamicColor resolveFrom(BuildContext context) => this;
}
class GlassColors { static const label = GlassDynamicColor(); }
class GlassButton extends Widget {
  const GlassButton({
    required void Function()? onPressed,
    required Widget child,
    String? semanticLabel,
  });
}
class GlassTooltip extends Widget {
  const GlassTooltip({required String message, required Widget child});
}
class RawGlassTooltip extends Widget {
  const RawGlassTooltip({required String message, required Widget child});
}
class GlassTheme extends Widget { const GlassTheme({TextStyle? body}); }
class GlassSheetController {}
class MotionSource { MotionSource({String? debugLabel}); }
''',
    );
    super.setUp();
  }

  /// Checks that [code] is reported at each [marked] text, in order, and
  /// nowhere else.
  Future<void> reports(String code, [List<String> marked = const []]) {
    final source = '$_imports$code';
    var from = 0;
    return assertDiagnostics(source, [
      for (final text in marked)
        lint((from = source.indexOf(text, from) + 1) - 1, text.length),
    ]);
  }
}

void main() {
  void rule(
    String name,
    AnalysisRule Function() of,
    Map<String, (String, List<String>)> cases,
  ) => group(name, () {
    for (final MapEntry(key: name, value: (code, marked)) in cases.entries) {
      test(name, () async {
        final tested = _Case(of())..setUp();
        addTearDown(tested.tearDown);
        await tested.reports(code, marked);
      });
    }
  });

  rule('glass_icon_without_label', IconWithoutLabel.new, {
    'an icon alone': (
      'final a = GlassButton(onPressed: null, child: Icon(1));',
      ['GlassButton'],
    ),
    'a text, a label, an icon with a label and each tooltip': (
      '''
final a = GlassButton(onPressed: null, child: Text('Add'));
final b = GlassButton(onPressed: null, child: Icon(1), semanticLabel: 'Add');
final c = GlassButton(onPressed: null, child: Icon(1, semanticLabel: 'Add'));
final d = GlassTooltip(
  message: 'Add',
  child: GlassButton(onPressed: null, child: Icon(1)),
);
final e = RawGlassTooltip(
  message: 'Add',
  child: GlassButton(onPressed: null, child: Icon(1)),
);
''',
      [],
    ),
  });

  rule('glass_made_in_build', MadeInBuild.new, {
    'made by a build': (
      r'''
class Page {
  Widget build(BuildContext context) {
    final source = MotionSource(debugLabel: 'x');
    return Text('$source ${GlassSheetController()}');
  }
}
''',
      ['MotionSource', 'GlassSheetController'],
    ),
    'kept in a field, or made by a callback': (
      '''
class Page {
  final source = MotionSource();
  Widget build(BuildContext context) =>
      GlassButton(onPressed: () => MotionSource(), child: Text('Show'));
}
''',
      [],
    ),
  });

  rule('glass_unresolved_color', UnresolvedColor.new, {
    "given to Flutter's widgets": (
      '''
const a = Text('a', style: TextStyle(color: GlassColors.label));
const b = Icon(1, color: GlassColors.label);
const c = ColoredBox(color: GlassColors.label);
''',
      ['GlassColors.label', 'GlassColors.label', 'GlassColors.label'],
    ),
    'resolved, or given to a style of the package': (
      '''
Widget a(BuildContext context) =>
    Icon(1, color: GlassDynamicColor.resolve(GlassColors.label, context));
Widget b(BuildContext context) =>
    Icon(1, color: GlassColors.label.resolveFrom(context));
const c = GlassTheme(body: TextStyle(color: GlassColors.label));
const d = Icon(1, color: Color(3));
''',
      [],
    ),
  });
}
