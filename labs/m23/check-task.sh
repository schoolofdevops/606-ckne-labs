#!/usr/bin/env bash
# labs/m23/check-task.sh: score the closing timed task of Day 4. Run it after you stop the timer. Run from labs/m23.
# About 15 seconds when it passes, longer when a request is slow.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m23"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
running() { [ "$($K -n m23-lab get pods --no-headers 2>/dev/null | grep -E '^(productpage|details|reviews|ratings)-' | grep -c ' Running ')" = "4" ]; }
named() { [ -f "$HERE/slow-hop.txt" ] && [ "$(tr -d ' \t\r\n' < "$HERE/slow-hop.txt" 2>/dev/null | tr 'A-Z' 'a-z')" = "details" ]; }
fast() {
  local t
  t="$($K -n m23-lab exec deploy/client -- curl -s -o /dev/null -w '%{time_total}' --max-time 10 http://productpage:9080/productpage 2>/dev/null)"
  [ -n "$t" ] && awk -v t="$t" 'BEGIN { exit !(t < 1.0) }'
}
traced() { [ -n "$($K -n m23-lab get telemetry -o name 2>/dev/null)" ]; }
running && ok "the four application pods are running" || no "the four application pods are running"
named && ok "slow-hop.txt holds the right answer" || no "slow-hop.txt holds the right answer"
retry fast && ok "a page request takes less than 1 second" || no "a page request takes less than 1 second"
traced && ok "tracing is still on in m23-lab" || no "tracing is still on in m23-lab"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
