#!/usr/bin/env bash
# labs/m13/check-task.sh: score the closing timed task of Day 2. Run it after you stop the timer. Run from labs/m13.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 30 to 60 seconds (not yet measured).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m13"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
# code NAME METHOD URL: prints the HTTP status the pod web gets, 000 when the request times out
code() { local m="-X $1"; [ "$1" = HEAD ] && m="-I"; $K -n m13-task exec web -- curl -s -m 3 $m -o /dev/null -w "%{http_code}" "$2" 2>/dev/null; }
is() { [ "$(code "$2" "$3")" = "$1" ]; }
retry 'is 200 GET http://shop/' && ok "web gets 200 for GET / on shop" || no "web gets 200 for GET / on shop"
retry 'is 200 HEAD http://shop/' && ok "web gets 200 for HEAD / on shop" || no "web gets 200 for HEAD / on shop"
retry 'is 403 DELETE http://shop/' && ok "web gets 403 for DELETE / on shop" || no "web gets 403 for DELETE / on shop"
retry 'is 200 GET http://ext-ok.m13-task.svc.cluster.local./' && ok "web gets 200 from the host ext-ok" || no "web gets 200 from the host ext-ok"
retry 'is 000 GET http://ext-other.m13-task.svc.cluster.local./' && ok "web gets no answer from the host ext-other" || no "web gets no answer from the host ext-other"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
