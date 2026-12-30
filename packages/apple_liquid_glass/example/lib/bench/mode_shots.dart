// Every scene of the grid and every page of the catalog at rest in one mode
// (debug.bench.cfg `renderer`), for pixels to compare between modes, backends
// and phones. At each stop the app prints `SHOT <name>` and waits until the
// Mac, once it has its screenshot, sets debug.bench.ack to the name. With
// `images=1` the app also writes what it draws into an image, which takes
// another path than the screen, to its external files.

import 'dart:async';
import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/bench/bench_config.dart';
import 'package:apple_liquid_glass_example/bench/grid.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

final _settings = GallerySettings(
  renderer: GalleryRenderer.values.byName(benchConfig['renderer'] ?? 'liquid'),
  brightness: benchConfig['dark'] == '1' ? Brightness.dark : Brightness.light,
);

var _errors = 0;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    _errors++;
    debugPrint('SHOT_ERROR ${details.exceptionAsString()}');
    previous?.call(details);
  };
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  debugPrint('SHOT_SUPPORT ${await precacheGlass(warmUp: true)}');
  try {
    if (benchConfig['pages'] == '1') {
      await _pages();
    } else {
      await _grid();
    }
  } on Object catch (error, stack) {
    debugPrint('SHOT_FAILED $error\n$stack');
  }
  debugPrint('SHOT_DONE errors=$_errors');
}

Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

Future<void> _stop(String name) async {
  debugPrint('SHOT $name');
  for (var i = 0; i < 300; i++) {
    await _wait(100);
    final ack = await Process.run('getprop', ['debug.bench.ack']);
    if ((ack.stdout as String).trim() == name) return;
  }
  debugPrint('SHOT_LATE $name');
}

Future<void> _grid() async {
  final stage = GridStageController();
  final runner = GridRunner(stage: stage, setGlass: ({required on}) {});
  final renderer = ValueNotifier(_settings.renderer.renderer);
  runApp(
    TickerMode(
      enabled: true,
      child: GridApp(
        renderer: renderer,
        home: GridStage(controller: stage),
      ),
    ),
  );
  await _wait(1500);
  for (final cell in gridCells) {
    // These two never stand still, and one cell is there twice.
    if (cell.glass == GridGlass.fade || cell.content == GridContent.video) {
      continue;
    }
    if (cell.speed == 0) continue;
    await runner.hold(
      cell,
      offset: 733,
      shoot: () async {
        await _stop('grid_${cell.name}');
        if (benchConfig['images'] != '1') return;
        final folder = benchConfig['out'];
        if (folder == null) return;
        await File(
          '$folder/grid_${cell.name}.png',
        ).writeAsBytes(await runner.picture());
      },
    );
  }
}

Future<void> _pages() async {
  final page = ValueNotifier<Widget>(const SizedBox());
  runApp(
    GalleryApp(
      settings: _settings,
      home: ValueListenableBuilder(
        valueListenable: page,
        builder: (context, page, _) => page,
      ),
    ),
  );
  await _wait(1500);
  for (final (_, components) in ComponentsPage.sections) {
    for (final (_, _, name, _, build) in components) {
      page.value = KeyedSubtree(key: ValueKey(name), child: build());
      await _wait(2500);
      await _stop('page_${name.toLowerCase().replaceAll(' ', '_')}');
    }
  }
}
