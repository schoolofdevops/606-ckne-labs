#!/usr/bin/env bash
# labs/m21/check-task.sh: score the closing timed task of Day 2. Run it after you stop the timer. Run from labs/m21.
# About 5 to 25 seconds, longer when a request has to time out.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m21"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
code() { $K -n m21-task exec "deploy/$1" -- curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://inventory/ 2>/dev/null; }
running() { [ "$($K -n m21-task get pods --no-headers 2>/dev/null | grep -c ' Running ')" = "5" ]; }
shop() { [ "$(code cart)" = "200" ] && [ "$(code search)" = "200" ] && [ "$(code billing)" = "200" ]; }
scanner_blocked() { [ "$(code scanner)" != "200" ]; }
guarded() { $K -n m21-task get networkpolicy -o jsonpath='{.items[*].spec.podSelector.matchLabels.app}' 2>/dev/null | grep -qw inventory; }
running && ok "the task workloads are running" || no "the task workloads are running"
retry shop && ok "every shop service reaches inventory" || no "every shop service reaches inventory"
scanner_blocked && ok "the scanner is still blocked" || no "the scanner is still blocked"
guarded && ok "inventory still has a policy" || no "inventory still has a policy"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
