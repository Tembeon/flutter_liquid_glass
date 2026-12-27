#!/usr/bin/env bash
# Runs one job of the tests, dealt by bin/plan.dart: TEST_JOB, as JSON, holds the packages it tests
# and the files of each. A package that fails does not keep the next from its turn. What the tests
# did goes to the step summary, and what each file took to build/test_times/<job>.json, by which
# the next runs are dealt.
set -euo pipefail
cd "$(dirname "$0")/../.."

export TEST_RESULTS=$PWD/build/test_results
rm -rf "$TEST_RESULTS"
status=0
while read -r run; do
  MELOS_PACKAGES=$(jq -r .package <<<"$run") \
    TEST_FILES=$(jq -r '.files | to_entries[] | [.key, (.value | values)] | @tsv' <<<"$run") \
    melos run test-without-goldens:select --no-select </dev/null || status=1
done < <(jq -c '.runs[]' <<<"${TEST_JOB:?}")

name=$(jq -r .name <<<"$TEST_JOB" | tr -c 'A-Za-z0-9\n' _)
dart tool/ci/bin/report.dart "$TEST_RESULTS" "build/test_times/$name.json"
exit "$status"
