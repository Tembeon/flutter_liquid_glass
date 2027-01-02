#!/usr/bin/env bash
# Runs the renderer's device tests on this Mac, one file at a time: those given, or every one but
# the benchmark. Start it in packages/liquid_glass_renderer/example.
#
# The end of `flutter drive` is not enough: its driver hears of the bodies of widget tests alone,
# so it ends well where a `setUpAll` or a plain `test` failed. The log counts every failure, in
# each line after it (`+77 -1: `), at the latest in that of `tearDownAll`. What comes after that
# line, "Some tests failed." too, is lost where the driver stops the app first.
#
# Each waits for its turn among what else is heavy on this Mac (heavy.sh).
set -uo pipefail
ci=$(cd "$(dirname "$0")" && pwd)

if [ $# = 0 ]; then
  for target in integration_test/*_test.dart; do
    [ "$target" = integration_test/benchmark_test.dart ] || set -- "$@" "$target"
  done
fi

log=$(mktemp)
trap 'rm -f "$log"' EXIT
passed='[0-9]:[0-9][0-9] \+[0-9]+( ~[0-9]+)?'
result=0
for target; do
  echo "::group::$target"
  "$ci/heavy.sh" flutter drive --driver=test_driver/backdrop_seed_driver.dart --target="$target" -d macos \
    --enable-impeller --enable-flutter-gpu 2>&1 | tee "$log"
  status=$?
  echo "::endgroup::"
  if grep -qE "$passed -[0-9]+: " "$log"; then
    why="A test or a setUpAll of it failed."
  elif [ $status != 0 ]; then
    why="flutter drive ended with $status."
  elif ! grep -qE "$passed: " "$log"; then
    why="Its log shows no test."
  else
    continue
  fi
  echo "::error file=packages/liquid_glass_renderer/example/$target::$why"
  result=1
done
exit $result
