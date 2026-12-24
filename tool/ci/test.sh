#!/usr/bin/env bash
# Tests the package in the working directory: `flutter test` with Impeller, Flutter GPU and the
# arguments given.
#
# With TEST_SHARD, such as 2/3, it runs that shard of the package's test files: every third, from
# the second on, in the order of their paths, so the files of a folder, which cost alike, are
# spread over the shards. (`flutter test --total-shards` cuts the tests of each file instead, and
# every shard compiles and loads every file.)
#
# On GitHub it reports as `expanded` does, which names the failed tests in the last lines of the
# log; the reporter `flutter test` takes there ends on their count alone, after every test that
# passed.
set -euo pipefail

files=()
if [ -n "${TEST_SHARD:-}" ]; then
  if ! [[ $TEST_SHARD =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] ||
    ((BASH_REMATCH[1] > BASH_REMATCH[2])); then
    echo "TEST_SHARD is \"$TEST_SHARD\", which names no shard of a count, such as 2/3." >&2
    exit 64
  fi
  shard=${BASH_REMATCH[1]}
  count=${BASH_REMATCH[2]}
  while IFS= read -r file; do
    files+=("$file")
  done < <(find test -name '*_test.dart' | LC_ALL=C sort |
    awk -v shard="$shard" -v count="$count" 'NR % count == shard % count')
  if [ ${#files[@]} -eq 0 ]; then
    echo "Shard $TEST_SHARD of $PWD has no test files." >&2
    exit 64
  fi
fi

exec flutter test --enable-impeller --enable-flutter-gpu \
  ${GITHUB_ACTIONS:+--reporter=expanded} "$@" ${files[@]+"${files[@]}"}
