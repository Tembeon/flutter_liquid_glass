import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Hint({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);
}

void main() {
  for (final inPortal in [false, true]) {
    testWidgets(
      'what does not take the focus leaves it as it comes and goes, '
      '${inPortal ? 'in a portal' : 'as a route'}',
      (tester) async {
        final typing = FocusNode(debugLabel: 'typing');
        addTearDown(typing.dispose);
        final portal = PresentationPortalController();
        final page = GlobalKey();
        final moves = <FocusNode?>[];
        void note() => moves.add(FocusManager.instance.primaryFocus);
        FocusManager.instance.addListener(note);
        addTearDown(() => FocusManager.instance.removeListener(note));
        final hint = Presentation<void, _Hint>(
          motion: (environment) => _Hint(clock: environment.clock),
          builder: (context, motion) =>
              const Focus(child: Text('Hint', key: ValueKey('hint'))),
          modal: (_) => false,
          takesFocus: false,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
              settings: settings,
              pageBuilder: (context, _, _) => builder(context),
            ),
            home: PresentationPortal(
              key: page,
              controller: portal,
              presentation: hint,
              child: Focus(
                focusNode: typing,
                autofocus: true,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(typing.hasPrimaryFocus, isTrue);
        moves.clear();

        final route = PresentationRoute<void>(presentation: hint);
        if (inPortal) {
          portal.present();
        } else {
          showPresentation(page.currentContext!, route).ignore();
        }
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsOneWidget);
        expect(typing.hasPrimaryFocus, isTrue);

        if (inPortal) {
          portal.dismiss(DismissTrigger.programmatic);
        } else {
          route.dismiss(DismissTrigger.programmatic);
        }
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsNothing);
        expect(typing.hasPrimaryFocus, isTrue);
        expect(moves, isEmpty, reason: 'not for one frame');
      },
    );
  }
}
