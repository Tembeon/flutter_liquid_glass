// Every bench a phone runs in one app: debug.bench.cfg `app` picks the grid,
// the journey through the gallery or the shots, so one APK a backend serves
// them all.

import 'package:apple_liquid_glass_example/bench/app_bench.dart' as journey;
import 'package:apple_liquid_glass_example/bench/bench_config.dart';
import 'package:apple_liquid_glass_example/bench/grid_bench.dart' as grid;
import 'package:apple_liquid_glass_example/bench/mode_shots.dart' as shots;

void main() => switch (benchConfig['app']) {
  'journey' => journey.main(),
  'shots' => shots.main(),
  _ => grid.main(),
};
