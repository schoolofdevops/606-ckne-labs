#!/usr/bin/env bash
# labs/m19/task-prep.sh: prepare the closing timed task of Day 4 (namespace m19-task in BOTH clusters). Run from labs/m19 after Part 4.
# Removes the earlier task namespaces, then starts the Deployment ledger (2 pods) and a client pod in each cluster, and
# the Service ledger of each cluster (task-ledger-a.yaml and task-ledger-b.yaml, copies of the *.orig.yaml files).
# About 20 seconds (measured: see planning/lab-tests/m19.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
A="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m19-a"
B="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m19-b"
$A get namespace m19-lab >/dev/null 2>&1 && $B get namespace m19-lab >/dev/null 2>&1 \
  || { echo "task-prep: the two clusters are not there. Run bash labs/m19/setup.sh first." >&2; exit 1; }
[ "$($A -n m19-lab get svc vote -o jsonpath='{.metadata.annotations.service\.cilium\.io/global}' 2>/dev/null)" = "true" ] \
  || { echo "task-prep: the Service vote is not global yet. Do Part 3 first." >&2; exit 1; }
cd "$HERE"
for x in a b; do
  K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m19-$x"
  $K delete namespace m19-task --ignore-not-found --wait=true >/dev/null
  $K create namespace m19-task >/dev/null
  # A new namespace gets its default ServiceAccount a moment later; pods cannot start before it exists.
  for i in $(seq 30); do $K -n m19-task get serviceaccount default >/dev/null 2>&1 && break; sleep 1; done
  cp "task-ledger-$x.orig.yaml" "task-ledger-$x.yaml"
  $K apply -f "task-app-$x.yaml" -f "task-ledger-$x.yaml" >/dev/null
done
for x in a b; do
  K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m19-$x"
  $K -n m19-task rollout status deployment/ledger --timeout=300s >/dev/null
  $K -n m19-task wait --for=condition=Ready pod/client --timeout=300s >/dev/null
done
# Let Cilium settle before the timer starts.
sleep 5
echo "task-prep: ready. Start your timer now."
