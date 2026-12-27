#!/usr/bin/env bash
# Runs one job of the tests, dealt by bin/plan.dart: TEST_JOB, as JSON, holds the packages it tests
# and the files of each. A package that fails does not keep the next from its turn. What the tests
# did goes to the step summary, and what each file took to build/test_times/<job>.json, by which
# the next runs are dealt.
#
# A file that failed beside others in a process is tested again by itself, and that decides: what
# another file left there is no fault of the change. The summary tells of it.
set -euo pipefail
cd "$(dirname "$0")/../.."

results=$PWD/build/test_results
rm -rf "$results"

# test_run <run as JSON> <folder for its report> <whether files share a process>
test_run() {
  MELOS_PACKAGES=$(jq -r .package <<<"$1") \
    TEST_FILES=$(jq -r '.files | to_entries[] | [.key, (.value | values)] | @tsv' <<<"$1") \
    TEST_RESULTS=$2 TEST_TOGETHER=$3 \
    melos run test-without-goldens:select --no-select </dev/null
}

status=0
together=$(jq -r .together <<<"${TEST_JOB:?}")
while read -r run; do
  if test_run "$run" "$results/first" "$together"; then continue; fi
  if [ "$together" = true ] &&
    again=$(dart tool/ci/bin/again.dart "$results/first" "$(jq -r .package <<<"$run")") &&
    test_run "$again" "$results/alone" false; then continue; fi
  status=1
done < <(jq -c '.runs[]' <<<"$TEST_JOB")

name=$(jq -r .name <<<"$TEST_JOB" | tr -c 'A-Za-z0-9\n' _)
dart tool/ci/bin/report.dart "$results" "build/test_times/$name.json"
exit "$status"
