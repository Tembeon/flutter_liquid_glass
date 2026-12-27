@Tags(['alone'])
library;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

class const _Host() extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHost();
}

class _RenderHost() extends RenderProxyBox with MotionResolveHost {
  @override
  void performLayout() {
    super.performLayout();
    scheduleResolve();
  }

  @override
  void resolve() {}
}

// Leaks are collected once every test of the file has run, and a leak
// fails the file then.
class const _Sized(final ValueNotifier<double> width, {super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSized(width);
}

// Lays its child out at the width of last frame's resolve phase.
class _RenderSized(final ValueNotifier<double> width) extends RenderProxyBox {
  this {
    width.addListener(markNeedsLayout);
  }

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tightFor(width: width.value));
    size = constraints.biggest;
  }

  @override
  void dispose() {
    width.removeListener(markNeedsLayout);
    super.dispose();
  }
}

class const _Narrows(final ValueNotifier<double> width)
    extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNarrows(width);
}

class _RenderNarrows(final ValueNotifier<double> width)
    extends RenderBox
    with MotionResolveHost {
  @override
  void performLayout() {
    size = constraints.smallest;
    scheduleResolve();
  }

  @override
  void resolve() => width.value = 50;
}

// Leaks are tracked in every test of the process from here on.
void main() {
  LeakTesting.enable();
  LeakTracking.warnForUnsupportedPlatforms = false;

  testWidgets('a view whose last resolve host goes disposes its resolve '
      'phase', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const _Host());
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const _Host());
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
  });

  testWidgets('the last resolve host may go in the layout its own resolve '
      'brings about', (tester) async {
    final width = ValueNotifier<double>(150);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      _Sized(
        width,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < 100 ? const SizedBox() : _Narrows(width),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(_Narrows), findsNothing);
    var owners = 0;
    tester.binding.renderViews.first.owner!.visitChildren((_) => owners++);
    expect(owners, 0);
  });
}
