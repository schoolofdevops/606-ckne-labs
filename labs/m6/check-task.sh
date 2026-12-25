#!/usr/bin/env bash
# labs/m6/check-task.sh: score the closing timed task of the Day 2 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# A failing check retries for a while, so a run with failures takes from a few seconds to a little over a minute.
# Run from labs/m6 (cd labs/m6).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m6 -n m6-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# retry CMD: run a shell command up to 5 times, 3 seconds apart; succeed on the first success
retry() { local i; for i in 1 2 3 4 5; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }

ready_pods() { $K get deployment api -o jsonpath='{.status.readyReplicas}/{.status.replicas}/{.status.updatedReplicas}' 2>/dev/null; }
ready_endpoints() { $K get endpointslice -l kubernetes.io/service-name=api -o jsonpath='{range .items[*].endpoints[*]}{.conditions.ready}{"\n"}{end}' 2>/dev/null | grep -c true; }

retry '[ "$(ready_pods)" = "3/3/3" ]' && ok "the three pods of Deployment api are Ready" || no "the three pods of Deployment api are Ready"
retry '[ "$(ready_endpoints)" = 3 ]' && ok "the Service api has three ready endpoints" || no "the Service api has three ready endpoints"
retry '$K exec probe -- wget -q -T 3 -O /dev/null http://api' && ok "probe fetches http://api and gets an answer" || no "probe fetches http://api and gets an answer"
retry '$K exec probe -- wget -q -T 3 -O - http://ledger | grep -q "Tabs vs Spaces"' && ok "probe fetches http://ledger and gets the page of the container outside the cluster" || no "probe fetches http://ledger and gets the page of the container outside the cluster"

sel=$($K get service ledger -o jsonpath='{.spec.selector}' 2>/dev/null)
[ -z "$sel" ] && $K get service ledger >/dev/null 2>&1 && ok "the Service ledger still has no selector" || no "the Service ledger still has no selector"

pnr=$($K get service api -o jsonpath='{.spec.publishNotReadyAddresses}' 2>/dev/null)
[ "$pnr" != true ] && $K get service api >/dev/null 2>&1 && ok "the Service api does not publish not-ready addresses" || no "the Service api does not publish not-ready addresses"

probe=$($K get deployment api -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}' 2>/dev/null)
[ -n "$probe" ] && ok "the pods of api still have a readiness probe" || no "the pods of api still have a readiness probe"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
