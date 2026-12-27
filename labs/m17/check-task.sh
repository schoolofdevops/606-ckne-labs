#!/usr/bin/env bash
# labs/m17/check-task.sh: score the closing timed task of Day 2. Run it after you stop the timer. Run from labs/m17.
# About 10 seconds when a line fails (three tries, 3 seconds apart), about 7 seconds when all pass. The FAIL lines say what is not met, not why.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m17"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
EXTIP=$(docker inspect ckne-m17-ext --format '{{.NetworkSettings.Networks.kind.IPAddress}}' 2>/dev/null)
GWIP=$($K get node ckne-m17-worker2 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null)
seen() { $K -n m17-task exec billing -- curl -s -m 3 "http://$EXTIP/" 2>/dev/null | tr -d '\r\n '; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
reach() { [ -n "$(seen)" ]; }
viagw() { [ -n "$GWIP" ] && [ "$(seen)" = "$GWIP" ]; }
stays() { [ "$($K -n m17-task get pod billing -o jsonpath='{.spec.nodeName}' 2>/dev/null)" = "ckne-m17-worker" ]; }
retry reach && ok "billing reaches the outside server" || no "billing reaches the outside server"
retry viagw && ok "the outside server sees the address of the gateway node" || no "the outside server sees the address of the gateway node"
stays && ok "billing still runs on the worker node" || no "billing still runs on the worker node"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
