#!/usr/bin/env bash
# Tests the package in the working directory: `flutter test` with Impeller, Flutter GPU and the
# arguments given.
#
# On GitHub it reports as `expanded` does, which names the failed tests in the last lines of the
# log; the reporter `flutter test` takes there ends on their count alone, after every test that
# passed.
set -euo pipefail

exec flutter test --enable-impeller --enable-flutter-gpu \
  ${GITHUB_ACTIONS:+--reporter=expanded} "$@"
