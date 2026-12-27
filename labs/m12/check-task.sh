#!/usr/bin/env bash
# labs/m12/check-task.sh: score the closing timed task of Day 1. Run it after you stop the timer. Run from labs/m12.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 20 to 45 seconds.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m12"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
reach() { $K -n "$1" exec "$2" -- nc -z -w 3 "$3" 6379; }
retry 'reach m12-task api db' && ok "api reaches db on 6379" || no "api reaches db on 6379"
retry 'reach m12-task-b backup db.m12-task' && ok "backup in m12-task-b reaches db on 6379" || no "backup in m12-task-b reaches db on 6379"
retry '! reach m12-task-b report db.m12-task' && ok "report in m12-task-b is blocked from db" || no "report in m12-task-b is blocked from db"
retry '! reach m12-task other db' && ok "other in m12-task is blocked from db" || no "other in m12-task is blocked from db"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
