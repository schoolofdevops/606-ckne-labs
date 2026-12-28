#!/usr/bin/env bash
# labs/m20/check-task.sh: score the closing timed task of Day 1. Run it after you stop the timer. Run from labs/m20.
# About 1 second when everything passes, about 10 seconds when the requests fail (measured on one run).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m20 -n m20-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3 4 5; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
cond() { [ "$($K get httproute task-route -o jsonpath="{.status.parents[0].conditions[?(@.type==\"$1\")].status}" 2>/dev/null)" = "True" ]; }
kind_ok() { [ "$($K get httproute task-route -o jsonpath='{.spec.rules[0].backendRefs[0].kind}' 2>/dev/null)" = "InferencePool" ]; }
all200() { local n; n="$(bash "$HERE/ask.sh" 3 fake-model task-gw-istio m20-task 2>/dev/null | grep -c '^200 ')"; [ "$n" = "3" ]; }
retry "cond Accepted" && ok "the gateway accepts the route" || no "the gateway accepts the route"
retry "cond ResolvedRefs" && ok "the route resolves its backend" || no "the route resolves its backend"
kind_ok && ok "the route still sends to an inference pool" || no "the route still sends to an inference pool"
retry all200 && ok "three requests through the gateway return 200" || no "three requests through the gateway return 200"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
