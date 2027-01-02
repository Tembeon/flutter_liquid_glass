#!/usr/bin/env bash
# heavy.sh <command...>
#
# Runs a command that can fill a machine: tests, goldens, device tests, recordings of the demos. On
# GitHub and off a Mac it runs as it is. A Mac has someone at it meanwhile, whom a few of these at
# once leave without cores, memory or GPU, so there, by hand:
#
#   - one runs at a time, whichever clone and session asked, and the others wait their turn
#     (slot.sh). GLASS_AT_ONCE=4 lets four run, for a machine nobody is at;
#   - it runs behind all else the machine does (nice);
#   - it starts only where the machine agrees: ~/.config/liquid_glass/before_heavy, a program of
#     the machine's owner, runs first where there is one. It may wait, and where it fails nothing
#     starts.
#
# What a command run so starts by this runs as it is.
set -euo pipefail

if [ -n "${GITHUB_ACTIONS:-}" ] || [ "$(uname)" != Darwin ]; then exec "$@"; fi

case ${GLASS_HEAVY:-} in
  running) exec "$@" ;;
  in-line)
    asks=${XDG_CONFIG_HOME:-$HOME/.config}/liquid_glass/before_heavy
    if [ -x "$asks" ] && ! "$asks" "$@"; then
      echo "Not started, $asks says no: $*" >&2
      exit 75
    fi
    export GLASS_HEAVY=running
    exec nice -n 10 "$@"
    ;;
  *)
    export GLASS_HEAVY=in-line
    exec "$(dirname "$0")/slot.sh" heavy "${GLASS_AT_ONCE:-1}" "$0" "$@"
    ;;
esac
