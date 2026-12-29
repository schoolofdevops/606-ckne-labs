#!/usr/bin/env bash
# labs/m22/check-task.sh: score the closing timed task of Day 3. Run it after you stop the timer. Run from labs/m22.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 10 to 30 seconds, and a passing run 3 to 10 seconds.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m22"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
reach() { $K -n m22-task exec "$1" -- nc -z -w 3 stock 80; }
evidence() {
  [ -s "$HERE/evidence.json" ] \
    && grep -Eq '"verdict": ?"DROPPED"' "$HERE/evidence.json" \
    && grep -q 'orders' "$HERE/evidence.json" \
    && grep -q 'stock' "$HERE/evidence.json"
}
retry 'reach deploy/orders' && ok "orders reaches stock on port 80" || no "orders reaches stock on port 80"
retry '! reach pod/intruder' && ok "intruder is refused by stock on port 80" || no "intruder is refused by stock on port 80"
evidence && ok "evidence.json holds the dropped flows between orders and stock" || no "evidence.json holds the dropped flows between orders and stock"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
