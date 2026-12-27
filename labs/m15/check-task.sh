#!/usr/bin/env bash
# labs/m15/check-task.sh: score the closing timed task of Day 4. Run it after you stop the timer. Run from labs/m15.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 30 to 60 seconds (measured: 13 to 22 seconds with a wrong fix, 7 seconds when it passes).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m15"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
web() { $K -n m15-task exec "$1" -- curl -s -m 3 -o /dev/null -f "http://api"; }
redis() { $K -n m15-task exec "$1" -- sh -c 'echo PING | nc -w 3 db 6379' | grep -q PONG; }
retry 'web web' && ok "web reaches api on port 80" || no "web reaches api on port 80"
retry 'redis web' && ok "web reaches db on port 6379" || no "web reaches db on port 6379"
retry 'redis report' && ok "report reaches db on port 6379" || no "report reaches db on port 6379"
retry '! web report' && ok "report is refused by api" || no "report is refused by api"
retry '! web other' && ok "other is refused by api" || no "other is refused by api"
retry '! redis other' && ok "other is refused by db" || no "other is refused by db"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
