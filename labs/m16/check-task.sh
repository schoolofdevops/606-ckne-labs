#!/usr/bin/env bash
# labs/m16/check-task.sh: score the closing timed task of Day 1. Run it after you stop the timer. Run from labs/m16.
# Each wire check sends 3 marked requests and captures for 8 seconds, so a full run takes about 20 seconds (measured 17 s).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m16"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
code() { $K -n m16-task exec web -- curl -s -m 3 -o /dev/null -w "%{http_code}" "$1" 2>/dev/null; }
is200() { [ "$(code "$1")" = "200" ]; }
# wire NAME: capture on the worker node while web sends 3 marked requests to NAME; true when no marker was seen in plain text
wire() {
  local out
  out=$(CAP_NS=m16-task CAP_POD=web CAP_URL="http://$1/" CAP_MARKER="ckne-$1-7731" \
    bash "$HERE/capture.sh" eth0 'tcp port 80 or udp port 8472 or udp port 51871' 2>/dev/null)
  echo "$out" | grep -q '^marker lines: 0$' && echo "$out" | grep -q '^packets captured: [1-9]'
}
retry 'is200 http://orders/' && ok "web gets 200 from orders" || no "web gets 200 from orders"
retry 'is200 http://ledger/' && ok "web gets 200 from ledger" || no "web gets 200 from ledger"
wire orders && ok "no plain text of the orders requests on the node network" || no "the orders requests can be read on the node network"
wire ledger && ok "no plain text of the ledger requests on the node network" || no "the ledger requests can be read on the node network"
cfg=$($K -n kube-system get configmap cilium-config -o yaml 2>/dev/null)
echo "$cfg" | grep -q 'enable-wireguard: "true"' && ! echo "$cfg" | grep -q 'encrypt-node: "true"' \
  && ok "the Cilium settings are as the security team set them" || no "the Cilium settings were changed"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
