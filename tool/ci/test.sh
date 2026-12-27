#!/usr/bin/env bash
# Tests the package in the working directory: `flutter test` with Impeller, Flutter GPU and the
# arguments given.
#
# With TEST_FILES it tests those files of the package, one a line, each followed by a tab and the
# seconds it takes where they are known, and starts them in that order (test_job.sh). By hand,
# TEST_SHARD, such as 2/3, takes every third from the second on, for a package too long to test in
# one go. (`flutter test --total-shards` cuts the tests of each file instead, and every shard
# compiles and loads every file.)
#
# With TEST_RESULTS, a folder, it leaves a report there for bin/report.dart.
#
# With TEST_TOGETHER=true the files run many to a process, which takes half the time: each process
# compiles Flutter and the package anew (bin/bundle.dart). They share static state then, so the
# run that is to find a test that leans on another file goes without (full.yaml).
#
# On GitHub it reports as `expanded` does, which names the failed tests in the last lines of the
# log; the reporter `flutter test` takes there ends on their count alone, after every test that
# passed. A Linux runner there tests as many files at once as it has cores but one, where
# `flutter test` leaves two free: 46 files of apple_liquid_glass take 140 s on four cores in place
# of 180 to 202, and no less with four at once, for the compiler's sake. Bundles are compiled at
# the start, so they take all four. Coverage keeps to two, for the memory it takes.
set -euo pipefail

# `nproc` counts the cores the job may use, not those of its machine.
cores=$(nproc 2>/dev/null || sysctl -n hw.ncpu)
together=${TEST_TOGETHER:-false}

options=()
if [ -n "${GITHUB_ACTIONS:-}" ]; then options+=(--reporter=expanded); fi
if [[ " $* " != *" --coverage "* ]]; then
  if [ "$together" = true ] && ((cores <= 4)); then
    options+=(--concurrency="$cores")
  elif [ -n "${GITHUB_ACTIONS:-}" ] && [ "$(uname)" = Linux ] && ((cores > 2)); then
    options+=(--concurrency=$((cores - 1)))
  fi
fi

if [ -n "${TEST_RESULTS:-}" ]; then
  mkdir -p "$TEST_RESULTS"
  package=${PWD#"${MELOS_ROOT_PATH:?}/"}
  options+=("--file-reporter=json:$TEST_RESULTS/${package//\//%2F}.json")
fi

files=()
if [ -n "${TEST_FILES:-}" ]; then
  while IFS= read -r file; do
    files+=("$file")
  done <<<"$TEST_FILES"
elif [ -n "${TEST_SHARD:-}" ]; then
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

if [ "$together" = true ]; then
  if [ ${#files[@]} -eq 0 ]; then
    while IFS= read -r file; do
      files+=("$file")
    done < <(find test -name '*_test.dart' | LC_ALL=C sort)
  fi
  trap 'find test -type d -name .bundles -prune -exec rm -r {} +' EXIT
  bundled=$(printf '%s\n' "${files[@]}" | dart "$(dirname "$0")/bin/bundle.dart" "$cores")
  files=()
  while IFS= read -r file; do
    files+=("$file")
  done <<<"$bundled"
fi

flutter test --enable-impeller --enable-flutter-gpu \
  ${options[@]+"${options[@]}"} "$@" ${files[@]+"${files[@]%%$'\t'*}"}
