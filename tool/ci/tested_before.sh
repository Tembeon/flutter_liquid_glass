#!/usr/bin/env bash
# Whether a pull request's run of the workflow whose file is $1 has checked all that this commit of
# the branch adds to $2, the head of the branch's last green push run.
#
# A pull request up to date with its base leaves the branch, once merged, with the very files it was
# tested with. The run that tested them began at the branch's head or before it, so it picked every
# package this push would, as long as nothing else waits to be checked: $2 is the commit before
# this one. A run started again by hand checks anew.
set -euo pipefail

[ "${GITHUB_RUN_ATTEMPT:-1}" = 1 ] || exit 1
before=$(git rev-parse HEAD^)
[ "$2" = "$before" ] || exit 1
files=$(git rev-parse 'HEAD^{tree}')

runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$1/runs?event=pull_request&status=success&per_page=100" \
  --jq ".workflow_runs[] | select(.head_commit.tree_id == \"$files\") | \"\(.id) \(.head_sha)\"")
while read -r run head; do
  [ -n "$head" ] || continue
  git fetch --quiet origin "$head" || continue
  git merge-base --is-ancestor "$before" "$head" || continue
  # A draft's run is green with its title and its analysis alone.
  passed=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run/jobs?per_page=100" \
    --jq '.jobs[] | select(.name == "CI passed") | .conclusion')
  if [ "$passed" = success ]; then
    echo "https://github.com/$GITHUB_REPOSITORY/actions/runs/$run"
    exit 0
  fi
done <<<"$runs"
exit 1
