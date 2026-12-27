#!/usr/bin/env bash
# labs/m18/task-prep.sh: prepare the closing timed task of Day 3 (namespace m18-task). Run from labs/m18 after Part 4.
# Removes the earlier task namespace, removes the L2 announcement policy (so BGP is the only way out), narrows the BGP
# advertisement to Services labelled expose=bgp, starts the Deployment ledger and its Service (task-ledger.yaml, a copy
# of task-ledger.orig.yaml). It waits for the router to drop the old Service routes, so the task starts from a steady state.
# About 15 seconds (measured: see planning/lab-tests/m18-notes.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m18"
R=ckne-m18-frr
$K get namespace m18-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m18 cluster. Run bash labs/m18/setup.sh first." >&2; exit 1; }
docker exec "$R" vtysh -c 'show bgp neighbors' 2>/dev/null | grep -q 'BGP state = Established' \
  || { echo "task-prep: the router has no BGP session. Do Part 3 first." >&2; exit 1; }
cd "$HERE"
$K delete ciliuml2announcementpolicies.cilium.io --all --ignore-not-found >/dev/null
$K apply -f - >/dev/null <<'EOF'
apiVersion: cilium.io/v2
kind: CiliumBGPAdvertisement
metadata:
  name: bgp-adv
  labels:
    advertise: bgp
spec:
  advertisements:
  - advertisementType: Service
    service:
      addresses:
      - LoadBalancerIP
    selector:
      matchLabels:
        expose: bgp
EOF
$K delete namespace m18-task --ignore-not-found --wait=true >/dev/null
$K create namespace m18-task >/dev/null
cp task-ledger.orig.yaml task-ledger.yaml
$K apply -f task-app.yaml -f task-ledger.yaml >/dev/null
$K -n m18-task rollout status deployment/ledger --timeout=300s >/dev/null
# Wait for a fact, not a fixed time: the router no longer holds the route of the vote-l2 address.
for i in $(seq 1 30); do
  docker exec "$R" vtysh -c 'show ip route bgp' 2>/dev/null | grep -q '172\.18\.255\.200/32' || break
  sleep 2
done
echo "task-prep: ready. Start your timer now."
