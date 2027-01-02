#!/usr/bin/env bash
# The tests that say something only where the engine is not Impeller with Flutter GPU, which every
# other run has:
#
#   - the renderer without full glass, for want of Impeller and for want of Flutter GPU;
#   - the pixels Skia draws, as the web does, in the files that skip them under Impeller;
#   - the test kit, which apps run with a plain `flutter test`.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD

reporter=()
[ -z "${GITHUB_ACTIONS:-}" ] || reporter+=(--reporter=expanded)
fallback=--dart-define=EXPECT_FLUTTER_GPU_FALLBACK=true
skia_only='skip: ui.ImageFilter.isShaderFilterSupported'

run() {
  local package=$1
  shift
  echo "$package: flutter test $*"
  (cd "packages/$package" && "$root/tool/ci/heavy.sh" flutter test ${reporter[@]+"${reporter[@]}"} "$@")
}

skia_files() {
  local found file
  found=$(cd "packages/$1" && grep -rlF --include='*_test.dart' "$skia_only" test | LC_ALL=C sort)
  files=()
  while IFS= read -r file; do files+=("$file"); done <<<"$found"
}

run liquid_glass_renderer --enable-impeller $fallback test/src/flutter_gpu_fallback_test.dart
skia_files liquid_glass_renderer
run liquid_glass_renderer --no-enable-impeller $fallback \
  test/src/flutter_gpu_fallback_test.dart "${files[@]}"
skia_files apple_liquid_glass
run apple_liquid_glass --no-enable-impeller "${files[@]}"
run apple_liquid_glass_test --no-enable-impeller --exclude-tags=golden
