#!/usr/bin/env bash
# labs/m18/check-task.sh: score the closing timed task of Day 3. Run it after you stop the timer. Run from labs/m18.
# Under 5 seconds when it passes; about 30 seconds when a request has to time out (measured, see planning/lab-tests/m18-notes.md).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m18"
R=ckne-m18-frr
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
addr() { $K -n m18-task get svc ledger -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null; }
addr_set() { [ -n "$(addr)" ]; }
session() { docker exec "$R" vtysh -c 'show bgp neighbors' 2>/dev/null | grep -q 'BGP state = Established'; }
route() { local a; a="$(addr)"; [ -n "$a" ] && docker exec "$R" vtysh -c 'show ip route bgp' 2>/dev/null | grep -q "$a/32"; }
get200() { local a; a="$(addr)"; [ -n "$a" ] && [ "$(docker exec "$R" wget -q -S -O /dev/null -T 3 "http://$a/" 2>&1 | head -n 1 | grep -c ' 200')" = "1" ]; }
retry session && ok "the router has a BGP session with the cluster" || no "the router has a BGP session with the cluster"
retry addr_set && ok "ledger has an external address" || no "ledger has an external address"
retry route && ok "the router has a BGP route to the ledger address" || no "the router has a BGP route to the ledger address"
retry get200 && ok "the router gets 200 from the ledger address" || no "the router gets 200 from the ledger address"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
