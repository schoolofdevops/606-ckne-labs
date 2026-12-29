#!/usr/bin/env bash
# labs/m22/fault.sh: Part 2 of the lab. Applies policies.yaml (a policy on redis that lets only reader in, and an egress
# policy on lookup that does not allow DNS), then waits until both faults show on the nodes. About 6 seconds.
# Run from labs/m22. The third fault (probe, a Service port where nothing listens) is already in app.yaml.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m22"
$K get namespace m22-lab >/dev/null 2>&1 || { echo "fault: no ckne-m22 cluster. Run bash labs/m22/setup.sh first." >&2; exit 1; }
$K apply -f "$HERE/policies.yaml" >/dev/null
# Policy changes reach the nodes a few seconds late: wait until report is really refused and lookup cannot ask for names.
for i in $(seq 1 20); do
  r=0; l=0
  $K -n m22-lab exec deploy/report -- nc -z -w 2 redis 6379 >/dev/null 2>&1 || r=1
  $K -n m22-lab exec deploy/lookup -- nslookup -timeout=2 -retry=1 vote >/dev/null 2>&1 || l=1
  [ "$r" = 1 ] && [ "$l" = 1 ] && break
  sleep 2
done
echo "fault: policies applied (redis-ingress, lookup-egress). Callers report and lookup are now refused."
