#!/usr/bin/env bash
# labs/m9/check-task.sh: score the closing timed task of Day 1. Run it after you stop the timer. Run from labs/m9.
# A failing check retries (5 tries, 3 seconds apart), so a run with failures takes about 1 minute.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m9 -n m9-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3 4 5; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
get() { $K exec probe -- curl -s -m 3 -o /dev/null -w '%{http_code}' http://billing; }
all6() { local i; for i in 1 2 3 4 5 6; do [ "$(get)" = 200 ] || return 1; done; }
[ "$($K get deployment billing -o jsonpath='{.status.readyReplicas}/{.spec.replicas}' 2>/dev/null)" = "2/2" ] && ok "Deployment billing has 2 of 2 pods ready" || no "Deployment billing has 2 of 2 pods ready"
retry '[ "$($K get endpoints billing -o jsonpath="{.subsets[0].addresses[*].ip}" | wc -w | tr -d " ")" = 2 ]' && ok "Service billing has 2 endpoints" || no "Service billing has 2 endpoints"
retry all6 && ok "6 requests from pod probe to http://billing all return 200" || no "6 requests from pod probe to http://billing all return 200"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
