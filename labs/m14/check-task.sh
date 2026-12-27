#!/usr/bin/env bash
# labs/m14/check-task.sh: score the closing timed task of Day 3. Run it after you stop the timer. Run from labs/m14.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 13 to 31 seconds; a passing run takes 3 to 9 seconds (measured).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m14"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
web() { $K -n "$1" exec "$2" -- curl -s -m 3 -o /dev/null -f "http://$3"; }
redis() { printf 'PING\r\n' | $K -n "$1" exec -i "$2" -- nc -w 3 "$3" 6379 | grep -q PONG; }
retry 'web m14-task caller api' && ok "caller (in the mesh) reaches api on port 80" || no "caller (in the mesh) reaches api on port 80"
retry 'redis m14-task caller db' && ok "caller (in the mesh) reaches db on port 6379" || no "caller (in the mesh) reaches db on port 6379"
retry '! web m14-task-out plain-client api.m14-task' && ok "plain-client (outside the mesh) is refused by api" || no "plain-client (outside the mesh) is refused by api"
retry '! redis m14-task-out plain-client db.m14-task' && ok "plain-client (outside the mesh) is refused by db" || no "plain-client (outside the mesh) is refused by db"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
