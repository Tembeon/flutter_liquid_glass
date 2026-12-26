import 'dart:async';

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _key = ValueKey('opener');

final class _Card({required final bool instant}) extends Motion with Presented {
  late final Presence _show = own(Presence(openAnimation: Spring.snappy));

  @override
  PresenceStatus get presence => _show.status;

  @override
  void open(double t) => _show.open(t);

  @override
  bool leave(double t) {
    if (instant) {
      _show.snap(t, 0);
      return false;
    }
    _show.leave(t);
    return true;
  }
}

void main() {
  for (final instant in [false, true]) {
    testFaults(
      Subject(
        'A portal whose content goes ${instant ? 'at once' : 'on a spring'}',
        build: (app) => _Portal(app: app, instant: instant),
        uses: {
          'shown and dismissed': (tester) async {
            final state = tester.state<_PortalState>(find.byType(_Portal));
            state.portal.present();
            await tester.pumpMotionFrames(60);
            await tester.tapAt(const Offset(20, 20));
            await tester.pumpMotionFrames(60);
            state.portal.dismiss(DismissTrigger.programmatic);
          },
        },
      ),
    );
    testFaults(
      Subject(
        'A route that goes ${instant ? 'at once' : 'on a spring'}',
        build: (app) => Builder(
          builder: (context) => GestureDetector(
            key: _key,
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(
              showPresentation(
                context,
                PresentationRoute<void>(
                  presentation: Presentation(
                    motion: (_) => _Card(instant: instant),
                    dismiss: DismissPolicy.allButOutside,
                    onDismissAttempt: (_) => app.add('veto'),
                    onDismissed: (_) => app.add('dismissed'),
                    builder: (context, motion) =>
                        const Center(child: Text('Content')),
                  ),
                ),
              ),
            ),
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
        uses: {
          'shown, held and closed': (tester) async {
            await tester.tapAt(tester.getCenter(find.byKey(_key)));
            await tester.pumpMotionFrames(60);
            await tester.tapAt(const Offset(20, 20));
            await tester.pumpMotionFrames(20);
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          },
        },
      ),
    );
  }
}

class const _Portal({
  required final AppCalls app,
  required final bool instant,
}) extends StatefulWidget {
  @override
  State<_Portal> createState() => _PortalState();
}

class _PortalState() extends State<_Portal> {
  final portal = PresentationPortalController();

  @override
  Widget build(BuildContext context) => PresentationPortal(
    controller: portal,
    presentation: Presentation<Object?, _Card>(
      motion: (_) => _Card(instant: widget.instant),
      dismiss: DismissPolicy.allButOutside,
      onDismissAttempt: (_) => widget.app.add('veto'),
      onDismissed: (_) => widget.app.add('dismissed'),
      builder: (context, motion) => const Center(child: Text('Content')),
    ),
    child: const SizedBox(width: 100, height: 100),
  );
}
