#!/usr/bin/env bash
# labs/m8/check-task.sh: score the closing timed task of the Day 4 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# A failing check retries for a while (5 tries, 3 seconds apart), so a run with failures takes about 1 to 2 minutes.
# Run from labs/m8 (cd labs/m8).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m8"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3 4 5; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
ask() { $K -n m8-task exec probe -- dig +short "$1" 2>/dev/null | head -1; }
svcip() { $K -n m8-task get service billing -o jsonpath='{.spec.clusterIP}' 2>/dev/null; }

[ "$($K -n kube-system get deployment coredns -o jsonpath='{.status.readyReplicas}/{.spec.replicas}' 2>/dev/null)" = "2/2" ] && ok "both CoreDNS pods are Ready" || no "both CoreDNS pods are Ready"
retry '[ -n "$(svcip)" ] && [ "$(ask billing.m8-task.svc.cluster.local)" = "$(svcip)" ]' && ok "billing.m8-task.svc.cluster.local answers with the Service address" || no "billing.m8-task.svc.cluster.local answers with the Service address"
retry '[ -n "$(svcip)" ] && [ "$(ask billing-v1.m8-task.svc.cluster.local)" = "$(svcip)" ]' && ok "billing-v1.m8-task.svc.cluster.local answers with the same address" || no "billing-v1.m8-task.svc.cluster.local answers with the same address"
retry '[ "$(ask api.partner.example)" = "10.98.0.7" ]' && ok "api.partner.example answers 10.98.0.7" || no "api.partner.example answers 10.98.0.7"
retry '[ "$(ask legacy.example)" = "10.99.0.99" ]' && ok "legacy.example answers 10.99.0.99" || no "legacy.example answers 10.99.0.99"
retry '[ "$(ask app.corp.example)" = "10.99.0.10" ]' && ok "app.corp.example answers 10.99.0.10" || no "app.corp.example answers 10.99.0.10"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
