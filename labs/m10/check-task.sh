#!/usr/bin/env bash
# labs/m10/check-task.sh: score the closing timed task of Day 2. Run it after you stop the timer. Run from labs/m10.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 1 minute.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m10 -n m10-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
addr() { $K get gateway edge -o jsonpath='{.status.addresses[0].value}' 2>/dev/null; }
page() { $K exec probe -- curl -s -m 3 -H "Host: $1" "http://$(addr)/"; }
code() { $K exec probe -- curl -s -m 3 -o /dev/null -w '%{http_code}' -H "Host: $1" "http://$(addr)/"; }
six() { local i; for i in 1 2 3 4 5 6; do page "$1" | grep -q "$2" || return 1; done; }
retry '[ "$($K get gateway edge -o jsonpath="{.status.conditions[?(@.type==\"Programmed\")].status}")" = True ]' && ok "Gateway edge is Programmed" || no "Gateway edge is Programmed"
retry '[ -n "$(addr)" ]' && ok "Gateway edge has an address" || no "Gateway edge has an address"
retry '[ "$($K get httproute billing -o jsonpath="{.status.parents[0].conditions[?(@.type==\"Accepted\")].status}")" = True ] && [ "$($K get httproute billing -o jsonpath="{.status.parents[0].conditions[?(@.type==\"ResolvedRefs\")].status}")" = True ]' && ok "HTTPRoute billing is Accepted and ResolvedRefs" || no "HTTPRoute billing is Accepted and ResolvedRefs"
retry '[ "$($K get httproute ledger -o jsonpath="{.status.parents[0].conditions[?(@.type==\"Accepted\")].status}")" = True ] && [ "$($K get httproute ledger -o jsonpath="{.status.parents[0].conditions[?(@.type==\"ResolvedRefs\")].status}")" = True ]' && ok "HTTPRoute ledger is Accepted and ResolvedRefs" || no "HTTPRoute ledger is Accepted and ResolvedRefs"
retry 'six billing.example.com Emacs' && ok "billing.example.com answers with the billing page (6 of 6)" || no "billing.example.com answers with the billing page (6 of 6)"
retry 'six ledger.example.com Tabs' && ok "ledger.example.com answers with the ledger page (6 of 6)" || no "ledger.example.com answers with the ledger page (6 of 6)"
retry '[ "$(code other.example.com)" = 404 ]' && ok "any other host answers 404" || no "any other host answers 404"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
