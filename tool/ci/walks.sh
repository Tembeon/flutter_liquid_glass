#!/usr/bin/env bash
# Random walks of apple_liquid_glass on seeds nobody has walked yet: every test there that takes the
# first of its seeds as a define, from one that the day names. A test run walks the same few seeds
# each time, which hold what was fixed; these look for what was not.
#
#   tool/ci/walks.sh [<shard> [<first seed>]]
#
# A shard, from 1 to 9, walks seeds of its own. The first seed of the 26th of December 2026 in shard
# 2 is 2612262000, and a test names its seed.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD

shard=${1:-1}
first=${2:-$(date -u +%y%m%d)${shard}000}

cd packages/apple_liquid_glass
seeded="fromEnvironment\('[A-Z_]*(FROM|FIRST|SEED)'"
defines=("--dart-define=CONTINUITY_SEEDS=${CONTINUITY_SEEDS:-4}")
while read -r name; do
  defines+=("--dart-define=$name=$first")
done < <(grep -rhoE "$seeded" test | cut -d"'" -f2 | LC_ALL=C sort -u)

# The longest first, so that nothing waits for them at the end.
TEST_FILES=$(
  ls test/continuity_walks/*_test.dart
  grep -rlE "$seeded" --include='*_test.dart' test | LC_ALL=C sort
)
export TEST_FILES MELOS_ROOT_PATH=$root TEST_RESULTS=$root/build/test_results
rm -rf "$TEST_RESULTS"
status=0
"$root/tool/ci/test.sh" "${defines[@]}" || status=$?

cd "$root"
dart tool/ci/bin/report.dart "$TEST_RESULTS"
if ((status != 0)) && [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  cat >>"$GITHUB_STEP_SUMMARY" <<EOF
To repeat one, in \`packages/apple_liquid_glass\`, with the file and the name of the test:

\`\`\`bash
flutter test --enable-impeller --enable-flutter-gpu ${defines[*]} <file> --plain-name '<name>'
\`\`\`
EOF
fi
exit "$status"
