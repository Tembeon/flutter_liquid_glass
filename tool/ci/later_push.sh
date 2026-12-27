#!/usr/bin/env bash
# Whether a later push of this run's branch waits with a run of its own of the
# workflow whose file is $1. That run checks this one's commits too, so where
# several pull requests are merged one after the other, only the last of them
# has to be checked. A run started again by hand has none that is later.
set -euo pipefail

[ "${GITHUB_RUN_ATTEMPT:-1}" = 1 ] || exit 1
waiting=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$1/runs?event=push&branch=$GITHUB_REF_NAME&per_page=30" \
  --jq '.workflow_runs[] | select(.status != "completed") | .run_number')
for number in $waiting; do
  if [ "$number" -gt "$GITHUB_RUN_NUMBER" ]; then exit 0; fi
done
exit 1
