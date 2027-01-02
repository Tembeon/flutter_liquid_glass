#!/bin/bash
# record.sh <what to record>
#
# Records demos: see record.dart for the arguments. On a Mac the clips need no
# tester, and each run of the app waits for its own turn. What does need one
# waits here, for one of the machine's three, or on a Mac for the one turn that
# all heavy work shares (tool/ci/heavy.sh). Waiting costs no memory so, and only
# then does Dart start; sheets and stills go ahead of clips.
set -u
cd "$(dirname "$0")/.." || exit 1

words=" $* "
case $words in
  *' --watch '* | *' --check '* | *' --again '* | *' --sweep '*) exec dart tool/record.dart "$@" ;;
  *' --sheet '* | *' --still '*) export GLASS_SLOT_SHORT=1 ;;
  *' --force '*) ;;
  *)
    watcher=$(cat build/record/watcher.pid 2>/dev/null)
    if [ -n "$watcher" ] && kill -0 "$watcher" 2>/dev/null; then
      echo 'A watcher records the clips once your files rest for five minutes.'
      echo 'Check your script with --sheet; --force records the clip now.'
      exit 0
    fi
    ;;
esac
if [ "$(uname)" = Darwin ]; then
  case $words in
    *' --sheet '* | *' --still '* | *' --tester '*) ;;
    *) exec dart tool/record.dart "$@" ;;
  esac
  if [ -z "${GITHUB_ACTIONS:-}" ]; then
    exec ../../tool/ci/heavy.sh dart tool/record.dart "$@"
  fi
fi
exec ../../tool/ci/slot.sh tester 3 dart tool/record.dart "$@"
