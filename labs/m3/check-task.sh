#!/usr/bin/env bash
# labs/m3/check-task.sh: score the closing timed task of the Day 3 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# Run from labs/m3 (cd labs/m3).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m3 -n m3-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# A rollout that is still finishing gets up to 40 seconds to settle.
for _ in 1 2 3 4 5 6 7 8; do
  ready=$($K get deployment catalog -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
  [ "$ready" = "10" ] && break
  sleep 5
done
want=$($K get deployment catalog -o jsonpath='{.spec.replicas}' 2>/dev/null)
[ "$want" = "10" ] && ok "Deployment catalog still asks for 10 replicas" || no "Deployment catalog still asks for 10 replicas (found: ${want:-none})"
[ "$ready" = "10" ] && ok "10 pods of catalog are ready" || no "10 pods of catalog are ready (found: ${ready:-0})"
stuck=$($K get pods -l app=catalog --no-headers 2>/dev/null | grep -c -v ' Running ' || true)
[ "$stuck" = "0" ] && ok "no pod of catalog is waiting or stuck" || no "no pod of catalog is waiting or stuck (not Running: $stuck)"
others=$($K get pods -l app=catalog -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | grep -c -v '^ckne-m3-worker2$' || true)
[ "$others" = "0" ] && ok "every pod of catalog runs on ckne-m3-worker2" || no "every pod of catalog runs on ckne-m3-worker2 (pods elsewhere or not placed: $others)"
bad=$($K get pods -l app=catalog --field-selector status.phase=Running -o jsonpath='{range .items[*]}{.status.podIP}{"\n"}{end}' 2>/dev/null | grep -v '^$' | grep -c -v '^10\.20\.' || true)
[ "$bad" = "0" ] && ok "every pod address of catalog comes from the Cilium pool (it starts with 10.20.)" || no "every pod address of catalog comes from the Cilium pool (it starts with 10.20.) (other addresses: $bad)"

pool=$(kubectl --kubeconfig "$HERE/kubeconfig" --context kind-ckne-m3 -n kube-system get configmap cilium-config -o jsonpath='{.data.cluster-pool-ipv4-cidr}' 2>/dev/null)
extra=$(echo "$pool" | tr ', ' '\n\n' | grep -c '/27$' || true)
[ "$extra" -le 1 ] && ok "the pool list adds no /27 range other than 10.20.2.0/27" || no "the pool list adds no /27 range other than 10.20.2.0/27 (found $extra /27 ranges)"
case " $pool " in *10.20.2.0/27*) ok "the pool list holds 10.20.2.0/27 next to 10.20.0.0/27" ;; *) no "the pool list holds 10.20.2.0/27 next to 10.20.0.0/27" ;; esac

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"
